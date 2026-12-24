#!/usr/bin/env bash
# Build Takumi's setup disc: an image that starts the setup screen, written as it is to a USB stick or given
# to a virtual machine as its CD. It carries every package an install needs, so installing needs no
# network. Run as root on Arch Linux (x86_64) or Arch Linux ARM (aarch64); the image is for the architecture
# it is built on. See docs/iso.md.
#
#   sudo install/iso/build.sh [out-dir]    takumi-<version>-<arch>.iso and its .sha256 (default ./out)
#
#   install/iso/build.sh --packages <arch>   what the disc runs and what it installs, without building
#
#   TAKUMI_ISO_WORK=<dir>   scratch space, about 15 GB (default /var/tmp/takumi-iso)
#   TAKUMI_ISO_DEBUG=1      a root shell on the serial console while it runs, for testing in a VM only
#   TAKUMI_ISO_LOOK=0       the setup screen alone, without the desktop to look around in first (a smaller disc)
#   TAKUMI_ISO_SIGN_KEY=<key.pem> TAKUMI_ISO_SIGN_CERT=<cert.pem>
#                           sign the disc for Secure Boot with this key: systemd-boot, and the setup system as one
#                           unified kernel image; it starts on firmware that holds the certificate (docs/iso.md)
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
src=$(cd -- "$here/../.." && pwd)
# The packages a list names for an architecture: a bracketed architecture after a name keeps it to that one.
packages() { sed 's/#.*//' "${@:2}" | awk -v a="[$1]" 'NF == 1 || (NF == 2 && $2 == a) { print $1 }'; }
if [[ "${1:-}" == --packages ]]; then
  a=${2:?usage: build.sh --packages <x86_64|aarch64>}
  echo "live: $(packages "$a" "$here/live.txt" | tr '\n' ' ')"
  echo "target: $( { packages "$a" "$here/target.txt"; packages "$a" "$src/install/packages/base.txt" "$src/install/packages/desktop.txt"; } | sort -u | tr '\n' ' ')"
  exit 0
fi
out=$(realpath -m "${1:-$PWD/out}")
work=${TAKUMI_ISO_WORK:-/var/tmp/takumi-iso}
arch=$(uname -m)
version=$(< "$src/version")
say() { printf '== %s\n' "$*"; }
die() { printf 'build: %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root: sudo $0"
case "$arch" in
  x86_64)  efi_src=systemd-bootx64.efi;  efi_name=BOOTX64.EFI;  kimage=vmlinuz-linux; serial=ttyS0;   stub=linuxx64.efi.stub ;;
  aarch64) efi_src=systemd-bootaa64.efi; efi_name=BOOTAA64.EFI; kimage=Image;         serial=ttyAMA0; stub=linuxaa64.efi.stub ;;
  *) die "no image for $arch" ;;
esac
missing=()
for t in pacstrap arch-chroot mksquashfs xorriso mkfs.fat mmd mcopy repo-add jq; do command -v "$t" >/dev/null || missing+=("$t"); done
(( ${#missing[@]} == 0 )) || die "missing ${missing[*]}: pacman -S arch-install-scripts squashfs-tools libisoburn mtools dosfstools jq"
# Signing: both files or neither, readable, and the tools that sign; asked for and not possible stops the build, so
# a disc meant to be signed is never made without it.
sign_key=${TAKUMI_ISO_SIGN_KEY:-} sign_cert=${TAKUMI_ISO_SIGN_CERT:-} sbsign=""
if [[ -n "$sign_key$sign_cert" ]]; then
  [[ -n "$sign_key" && -n "$sign_cert" ]] || die "signing needs both TAKUMI_ISO_SIGN_KEY and TAKUMI_ISO_SIGN_CERT"
  [[ -r "$sign_key" && -r "$sign_cert" ]] || die "the signing key or certificate cannot be read: $sign_key, $sign_cert"
  command -v ukify >/dev/null || die "signing needs ukify: pacman -S systemd-ukify"
  for s in /usr/lib/systemd/systemd-sbsign "$(command -v systemd-sbsign || true)"; do [[ -x "$s" ]] && { sbsign=$s; break; }; done
  [[ -n "$sbsign" ]] || die "signing needs systemd-sbsign (systemd 257 or later)"
fi

# A run that stopped half way can leave pacstrap's or arch-chroot's mounts in the work space: never delete
# through one.
while read -r m; do [[ -n "$m" ]] && { umount -R "$m" 2>/dev/null || umount -l "$m"; }; done \
  < <(findmnt -rno TARGET | awk -v w="$work/" 'index($0 "/", w) == 1' | sort -r)
[[ -z "$(findmnt -rno TARGET | awk -v w="$work/" 'index($0 "/", w) == 1')" ]] || die "something is still mounted under $work"
rm -rf "$work"
root=$work/root disc=$work/disc boot=$work/boot
mkdir -p "$root" "$disc/takumi/repo" "$boot" "$work/db" "$out"

# The disc's ISO 9660 UUID is the moment it was made (YYYY-MM-DD-hh-mm-ss-cc); the live system finds its
# disc by it.
stamp=$(date -u +%Y%m%d%H%M%S)00
uuid=${stamp:0:4}-${stamp:4:2}-${stamp:6:2}-${stamp:8:2}-${stamp:10:2}-${stamp:12:2}-${stamp:14:2}
label=TAKUMI_$(printf '%s' "$version" | tr -c 'A-Za-z0-9' _ | tr a-z A-Z)

look=${TAKUMI_ISO_LOOK:-1}
# What this architecture's repositories carry, asked of a package database of the build's own.
pacman --dbpath "$work/db" -Sy >/dev/null
carries() { pacman --dbpath "$work/db" -Si "$1" >/dev/null 2>&1; }

say "the setup system ($arch)"
# Look around first (docs/iso.md): the setup system is the whole Takumi desktop too, as the package lists name
# it, so a person can use it from the disc before installing. A package the repositories lack is left out, as
# from the packages an install needs, below.
desk=() runs=" $(packages "$arch" "$here/live.txt" | tr '\n' ' ') "
if [[ $look == 1 ]]; then
  for p in $(packages "$arch" "$src/install/packages/base.txt" "$src/install/packages/desktop.txt" | sort -u); do
    [[ "$runs" == *" $p "* ]] && continue
    if carries "$p"; then desk+=("$p"); fi
  done
fi
# shellcheck disable=SC2046
pacstrap -c -G "$root" $(packages "$arch" "$here/live.txt") ${desk[@]+"${desk[@]}"} >"$work/pacstrap.log" 2>&1 \
  || { tail -n 20 "$work/pacstrap.log" >&2; die "pacstrap failed; see $work/pacstrap.log"; }
# Owned by root, whoever the build's checkout belongs to: sudo refuses a sudoers.d that is not root's, and
# /etc must never be the live user's.
rsync -a --no-owner --no-group "$here/root/" "$root/"
chmod 440 "$root/etc/sudoers.d/takumi-live"
# The live user's home is memory of its own, empty at every start: looking around, its migrations build it.
printf 'tmpfs /home/live tmpfs rw,nosuid,nodev,mode=0700,uid=1000,gid=1000 0 0\n' >> "$root/etc/fstab"
mkdir -p "$root/etc/takumi"
echo "$uuid" > "$root/etc/takumi/live-media"
printf 'version=%s\narch=%s\nbuilt=%s\n' "$version" "$arch" "$uuid" > "$root/etc/takumi/live"
echo takumi-setup > "$root/etc/hostname"
echo LANG=en_US.UTF-8 > "$root/etc/locale.conf"
# Every first-start setting is set, so systemd never stops to ask on the console behind the splash.
ln -sf /usr/share/zoneinfo/UTC "$root/etc/localtime"
echo KEYMAP=us > "$root/etc/vconsole.conf"
sed -i 's/^#\(en_US.UTF-8 UTF-8\)/\1/' "$root/etc/locale.gen"
# The new computer's first update needs a mirror; pacstrap copies this list to it.
if ! grep -q '^Server' "$root/etc/pacman.d/mirrorlist"; then
  case "$arch" in
    x86_64)  echo 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch' ;;
    aarch64) echo 'Server = http://mirror.archlinuxarm.org/$arch/$repo' ;;
  esac >> "$root/etc/pacman.d/mirrorlist"
fi

# Takumi itself: the tree the installer copies to the new computer, and what the setup screen draws with.
t=$root/usr/share/takumi
mkdir -p "$t/lib"
rsync -a --no-owner --no-group --exclude .git --exclude /preview --exclude /out "$src/" "$t/source/"
# The commit the disc carries, so an install knows when Takumi itself is newer (docs/updates.md).
git -C "$src" rev-parse HEAD 2>/dev/null > "$t/source/.commit" || rm -f "$t/source/.commit"
rsync -a --no-owner --no-group "$src/shell/" "$t/shell/"
rsync -a --no-owner --no-group "$src/themes/" "$t/themes/"
# Takumi's own words in each language: the setup screen changes to the one chosen (docs/languages.md).
mkdir -p "$t/default"; rsync -a --no-owner --no-group "$src/default/words/" "$t/default/words/"
install -m644 "$src"/lib/*.sh "$t/lib/"
install -Dm644 "$src/lib/kata/project.py" "$t/lib/kata/project.py"
install -m755 "$src/bin/takumi" "$root/usr/bin/takumi"
ln -sf takumi "$root/usr/bin/tk"
install -d "$root/usr/lib/takumi"
rsync -a --no-owner --no-group "$src/commands/" "$root/usr/lib/takumi/commands/"
cp "$src/version" "$t/version"
for phase in dawn day dusk night; do
  HOME=/nonexistent TAKUMI_RENDER_OUT="$t/setup/$phase" TAKUMI_RENDER_PALETTE_ONLY=1 \
    "$src/commands/theme/render" "$(< "$src/config/takumi/theme")" "$phase" >/dev/null
done
install -d "$root/usr/share/plymouth/themes/takumi"
install -m644 "$src"/default/plymouth/takumi/* "$root/usr/share/plymouth/themes/takumi/"
printf '[Daemon]\nTheme=takumi\nShowDelay=0\nDeviceTimeout=8\n' > "$root/etc/plymouth/plymouthd.conf"

arch-chroot "$root" /bin/bash -e >"$work/chroot.log" 2>&1 <<'CH' || { tail -n 20 "$work/chroot.log" >&2; die "setting up the setup system failed"; }
locale-gen
groupadd -g 1000 live
useradd -M -u 1000 -g live -G video,input -s /bin/bash -c "Takumi setup" live
passwd -l live
passwd -l root
systemctl enable greetd NetworkManager systemd-timesyncd
CH
# Looking around: Takumi's own system files, as the installer's system step puts them on any computer
# (install/steps/20-system.sh: the shell, the settings a home starts with, the migrations, the services), and
# the session, as install/steps/40-session.sh installs it but without its login screen: the disc keeps its own
# greetd. The guide is drawn as install/steps/50-user.sh draws it; the migrations that step runs go into a
# home that is thrown away.
if [[ $look == 1 ]]; then
  arch-chroot "$root" /bin/bash -e >>"$work/chroot.log" 2>&1 <<'CH' || { tail -n 20 "$work/chroot.log" >&2; die "putting Takumi's desktop on the disc failed"; }
export TAKUMI_PATH=/usr/share/takumi/source TAKUMI_IN_CHROOT=1
bash "$TAKUMI_PATH/install/steps/20-system.sh"
install -Dm644 "$TAKUMI_PATH/default/wayland-sessions/takumi.desktop" /usr/share/wayland-sessions/takumi.desktop
install -Dm755 "$TAKUMI_PATH/default/takumi-session" /usr/bin/takumi-session
for u in "$TAKUMI_PATH"/default/systemd/user/*; do install -Dm644 "$u" "/usr/lib/systemd/user/$(basename "$u")"; done
home=$(mktemp -d); HOME=$home bash "$TAKUMI_PATH/install/steps/50-user.sh"; rm -rf "$home"
CH
fi
kver=""
for d in "$root"/usr/lib/modules/*/; do [[ -f "$d/modules.dep" ]] && kver=$(basename "$d"); done
[[ -n "$kver" ]] || die "the setup system has no kernel"
arch-chroot "$root" mkinitcpio -k "$kver" -g /boot/takumi-live.img >>"$work/chroot.log" 2>&1 \
  || { tail -n 20 "$work/chroot.log" >&2; die "the initramfs did not build"; }

say "the packages an install needs"
# Plus what Takumi's hardware fixes install (default/hardware), so the computer the disc meets is set up
# offline; 32-bit libraries stay off the disc.
hw=$("$src/commands/hardware/detect" --all --data "$src/default/hardware" 2>/dev/null \
  | jq -r --arg a "$arch" '.matches[] | select((.match.arch // [$a]) | index($a)) | .apply.packages // [] | .[] | select(startswith("lib32-") | not)' 2>/dev/null || true)
want=$( { packages "$arch" "$here/target.txt"; packages "$arch" "$src/install/packages/base.txt" "$src/install/packages/desktop.txt"; printf '%s\n' $hw; } | sed '/^$/d' | sort -u)
carried=() skipped=()
for p in $want; do
  if carries "$p"; then carried+=("$p"); else skipped+=("$p"); fi
done
(( ${#skipped[@]} == 0 )) || echo "   not in the $arch repositories, left out: ${skipped[*]}"
# What this computer's own cache already holds is copied rather than fetched again.
while read -r f; do
  if [[ -f "/var/cache/pacman/pkg/$f" ]]; then
    cp "/var/cache/pacman/pkg/$f" "$disc/takumi/repo/"
    if [[ -f "/var/cache/pacman/pkg/$f.sig" ]]; then cp "/var/cache/pacman/pkg/$f.sig" "$disc/takumi/repo/"; fi
  fi
done < <(pacman --dbpath "$work/db" -Sp --print-format '%f' "${carried[@]}")
pacman --dbpath "$work/db" --cachedir "$disc/takumi/repo" -Sw --noconfirm "${carried[@]}" >"$work/repo.log" 2>&1 \
  || { tail -n 20 "$work/repo.log" >&2; die "downloading packages failed; see $work/repo.log"; }
shopt -s nullglob
pkgs=("$disc"/takumi/repo/*.pkg.tar.zst "$disc"/takumi/repo/*.pkg.tar.xz)
shopt -u nullglob
repo-add -q "$disc/takumi/repo/takumi-media.db.tar.zst" "${pkgs[@]}"
# What the setup installs, in one go: the three lists, as far as this architecture carries them.
printf '%s\n' "${carried[@]}" > "$t/setup/packages"

say "the boot partition"
opts="quiet splash loglevel=0 udev.log_level=0 rd.udev.log_level=0 systemd.show_status=false rd.systemd.show_status=false vt.global_cursor_default=0 initramfs_async=0"
opts+=" plymouth.ignore-serial-consoles vt.default_red=11 vt.default_grn=15 vt.default_blu=20 systemd.tty.term.console=dumb"
opts+=" systemd.volatile=overlay systemd.gpt_auto=0 rd.systemd.gpt_auto=0 systemd.firstboot=no"
[[ "${TAKUMI_ISO_DEBUG:-}" == 1 ]] && opts+=" console=tty0 console=$serial systemd.debug_shell=$serial"
printf 'timeout 0\ndefault takumi.conf\n' > "$boot/loader.conf"
if [[ -n "$sign_key" ]]; then
  # Signed with the key given (docs/iso.md, "Secure Boot"): systemd-boot, and the setup system as one unified
  # kernel image, its initramfs and options inside it, so the firmware checks all of it. systemd's own signing
  # tool, through ukify (https://www.freedesktop.org/software/systemd/man/latest/ukify.html,
  # https://www.freedesktop.org/software/systemd/man/latest/systemd-sbsign.html).
  "$sbsign" sign --private-key="$sign_key" --certificate="$sign_cert" \
    --output="$boot/$efi_name" "$root/usr/lib/systemd/boot/efi/$efi_src" >/dev/null || die "systemd-boot could not be signed"
  ukify build --config=/dev/null --linux="$root/boot/$kimage" --initrd="$root/boot/takumi-live.img" --cmdline="$opts" \
    --stub="$root/usr/lib/systemd/boot/efi/$stub" --os-release=@"$root/usr/lib/os-release" \
    --no-sign-kernel --signtool=systemd-sbsign --secureboot-private-key="$sign_key" --secureboot-certificate="$sign_cert" \
    --output="$boot/takumi.efi" >/dev/null || die "the setup system's signed image could not be built"
  printf 'title    Takumi setup\nsort-key takumi\nuki      /takumi/takumi.efi\n' > "$boot/takumi.conf"
  files=("$boot/takumi.efi")
else
  cp "$root/usr/lib/systemd/boot/efi/$efi_src" "$boot/$efi_name"
  cp "$root/boot/$kimage" "$boot/linux"
  cp "$root/boot/takumi-live.img" "$boot/initramfs.img"
  printf 'title    Takumi setup\nsort-key takumi\nlinux    /takumi/linux\ninitrd   /takumi/initramfs.img\noptions  %s\n' "$opts" > "$boot/takumi.conf"
  files=("$boot/linux" "$boot/initramfs.img")
fi
esp=$work/esp.img
kib=$(( $(du -sk "$boot" | cut -f1) * 11 / 10 + 4096 ))
mkfs.fat -C -n TAKUMI_EFI "$esp" "$kib" >/dev/null
mmd -i "$esp" ::/EFI ::/EFI/BOOT ::/loader ::/loader/entries ::/takumi
mcopy -i "$esp" "$boot/$efi_name" ::/EFI/BOOT/
mcopy -i "$esp" "$boot/loader.conf" ::/loader/
mcopy -i "$esp" "$boot/takumi.conf" ::/loader/entries/
mcopy -i "$esp" "${files[@]}" ::/takumi/

say "the system image"
# The setup system's own kernel must read its image: Arch's x86_64 kernel reads zstd; Arch Linux ARM's reads xz
# but not zstd ("Filesystem uses zstd compression. This is not supported").
case "$arch" in x86_64) comp=(-comp zstd -Xcompression-level 15) ;; *) comp=(-comp xz) ;; esac
mksquashfs "$root" "$disc/takumi/root.sfs" -noappend -no-progress "${comp[@]}" -b 1M \
  -wildcards -e 'boot/*' 'var/cache/pacman/pkg/*' 'var/lib/pacman/sync/*' >"$work/squashfs.log" 2>&1 \
  || { tail -n 20 "$work/squashfs.log" >&2; die "mksquashfs failed"; }

say "the disc"
iso=$out/takumi-$version-$arch.iso
rm -f "$iso" "$iso.sha256"
# An El Torito boot image for a CD drive, and the same boot partition in the GPT for a USB stick
# (xorrisofs(1): -append_partition, -appended_part_as_gpt, -e --interval:appended_partition_2).
xorriso -no_rc -as mkisofs -iso-level 3 -rational-rock -volid "$label" \
  -appid "Takumi OS $version setup" -publisher "Takumi OS" --modification-date="$stamp" \
  -partition_offset 16 -append_partition 2 C12A7328-F81F-11D2-BA4B-00A0C93EC93B "$esp" -appended_part_as_gpt \
  -e --interval:appended_partition_2:all:: -no-emul-boot \
  -o "$iso" "$disc" >"$work/xorriso.log" 2>&1 || { tail -n 20 "$work/xorriso.log" >&2; die "xorriso failed"; }
( cd "$out" && sha256sum "$(basename "$iso")" > "$(basename "$iso").sha256" )
[[ "${TAKUMI_ISO_KEEP:-}" == 1 ]] || rm -rf "$root" "$disc" "$boot" "$esp"
say "$iso, $(du -h "$iso" | cut -f1), disc $uuid"
