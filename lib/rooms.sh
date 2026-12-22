#!/usr/bin/env bash
# Takumi rooms: helpers shared by the takumi-room-* commands. Sourced, never run. See docs/atomic-rooms.md.
#
# A room is a bootable Btrfs subvolume, @rooms/<YYYYMMDD-HHMMSS>. Each room keeps its own kernel in its own
# /boot; staging copies it to the boot partition (ESP) under /takumi/<room>/ beside a boot entry, so going
# back to a room brings back that room's kernel too. Room state lives outside the rooms, in
# /var/lib/takumi/state/<room>, so a snapshot never inherits it.

TAKUMI_TOP=${TAKUMI_TOP:-/var/lib/takumi/.btrfs-top}
TAKUMI_STATE=${TAKUMI_STATE:-/var/lib/takumi/state}
# Secure Boot with this computer's own keys (docs/security.md): sbctl's folder, and the mark, shared by every room,
# that Secure Boot was set up with them, so every room must start as a signed unified kernel image.
rooms_sbctl=${TAKUMI_SBCTL_DIR:-/var/lib/sbctl}
rooms_sb_mark=${TAKUMI_SECURE_BOOT_MARK:-/var/lib/takumi/secure-boot}

rooms_current() { findmnt -no OPTIONS / | sed -n 's/.*subvol=\/@rooms\/\([^,]*\).*/\1/p'; }
rooms_rootdev() { findmnt -no SOURCE / | sed 's/\[.*//'; }
# / is on an encrypted disk (the setup disc's installs: docs/encryption.md).
rooms_encrypted() { [[ "$(lsblk -ndo TYPE "$(rooms_rootdev)" 2>/dev/null)" == crypt ]]; }
# systemd-detect-virt needs root to look at /proc/1/root; as a user it fails, which would read as "no".
rooms_in_chroot() { if [[ $EUID -eq 0 ]]; then systemd-detect-virt --chroot --quiet; else sudo systemd-detect-virt --chroot --quiet; fi; }

# Where the boot partition is mounted. /efi on Takumi installs; /boot on a system converted before the move.
# TAKUMI_ESP names it outright (the tests).
rooms_esp() {
  local m
  [[ -n "${TAKUMI_ESP:-}" ]] && { echo "$TAKUMI_ESP"; return 0; }
  for m in /efi /boot /boot/efi; do
    [[ "$(findmnt -no FSTYPE "$m" 2>/dev/null)" == vfat ]] && { echo "$m"; return 0; }
  done
  return 1
}

rooms_mount_top() {
  mountpoint -q "$TAKUMI_TOP" && return 0
  mkdir -p "$TAKUMI_TOP"
  mount -o subvolid=5,noatime "$(rooms_rootdev)" "$TAKUMI_TOP"
}
rooms_path() { echo "$TAKUMI_TOP/@rooms/$1"; }
rooms_names() { [[ -d "$TAKUMI_TOP/@rooms" ]] || return 0; find "$TAKUMI_TOP/@rooms" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort; }

state_get() { local f="$TAKUMI_STATE/$1"; [[ -f "$f" ]] || return 0; sed -n "s/^$2=//p" "$f" | tail -n 1; }
state_set() {
  mkdir -p "$TAKUMI_STATE"
  local f="$TAKUMI_STATE/$1"; touch "$f"
  if grep -q "^$2=" "$f"; then sed -i "s|^$2=.*|$2=$3|" "$f"; else printf '%s=%s\n' "$2" "$3" >> "$f"; fi
}

# The default boot entry's room, from systemd-boot. No pipe into head: under pipefail a cut-off producer fails. Only
# root reads the boot partition; as yourself, the name comes from the variable bootctl set-default writes (four bytes
# of attributes, then UTF-16: https://systemd.io/BOOT_LOADER_INTERFACE/), which everyone may read.
rooms_default() {
  local ids var=${TAKUMI_EFIVARS:-/sys/firmware/efi/efivars}/LoaderEntryDefault-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f
  ids=$(bootctl list --json=short 2>/dev/null | jq -r '.[] | select(.isDefault == true) | .id' 2>/dev/null) || true
  [[ -n "$ids" || ! -r "$var" ]] || ids=$(tail -c +5 "$var" 2>/dev/null | tr -d '\000') || true
  awk 'match($0, /^takumi-[0-9]{8}-[0-9]{6}/) { print substr($0, 8, 15); exit }' <<< "$ids"
}

# When this start began, as state keeps times (2026-11-08T09:30:00Z), from the kernel's btime. Nothing if unknown.
# TAKUMI_PROC names another /proc (the tests).
rooms_boot_time() {
  local b
  b=$(awk '$1 == "btime" { print $2 }' "${TAKUMI_PROC:-/proc}/stat" 2>/dev/null || true)
  [[ "$b" =~ ^[0-9]+$ ]] || return 0
  date -u -d "@$b" +%FT%TZ 2>/dev/null || date -u -r "$b" +%FT%TZ
}

# When the system in use last had an update, as seconds since 1970; nothing when nobody knows. An update is built in a
# room of its own, and pacman writes its log inside that room, under the /var/log every room shares: the shared log
# (<log>) only knows the updates made in place. So the room in use says when it was made ready ("staged"); a restore
# point, or a room from before that was kept, is as old as the room it was copied from. The newer of the two counts.
rooms_epoch() {   # "2026-12-22T03:32:39Z", "2026-12-09T20:58:11+1000" or "2026-12-09 20:58" (local) → seconds
  local t=$1
  date -d "$t" +%s 2>/dev/null && return 0
  case "$t" in   # BSD date, for the tests on a Mac
    *Z) TZ=UTC date -j -f %Y-%m-%dT%H:%M:%SZ "$t" +%s 2>/dev/null ;;
    *T*) date -j -f %Y-%m-%dT%H:%M:%S%z "$t" +%s 2>/dev/null ;;
    *) date -j -f '%Y-%m-%d %H:%M' "$t" +%s 2>/dev/null ;;
  esac || true
}
rooms_updated() {   # <log>
  local n when hops=0 room="" log=""
  n=$(rooms_current 2>/dev/null || true)
  while [[ -n "$n" ]] && (( hops < 40 )); do
    when=$(state_get "$n" staged)
    if [[ -n "$when" ]]; then room=$(rooms_epoch "$when"); break; fi
    n=$(state_get "$n" parent); hops=$((hops + 1))
  done
  if [[ -r "$1" ]]; then
    when=$(awk '/starting full system upgrade/ { t = $0 } END { if (match(t, /^\[[^]]*\]/)) print substr(t, 2, RLENGTH - 2) }' "$1")
    [[ -z "$when" ]] || log=$(rooms_epoch "$when")
  fi
  if [[ -n "$room" ]] && (( room > ${log:-0} )); then echo "$room"; elif [[ -n "$log" ]]; then echo "$log"; fi
}
# rooms_days <seconds> [now]: whole days on the calendar between the two: yesterday is 1 whatever the hour.
rooms_days() {
  local a b
  a=$(date -d "@$1" +%Y-%m-%d 2>/dev/null || date -r "$1" +%Y-%m-%d)
  b=${2:-$(date +%s)}; b=$(date -d "@$b" +%Y-%m-%d 2>/dev/null || date -r "$b" +%Y-%m-%d)
  echo $(( ( $(rooms_epoch "$b 00:00") - $(rooms_epoch "$a 00:00") + 43200 ) / 86400 ))
}

# rooms_esp_private <fstab>: the fstab with the boot partition (/efi, and Windows's at /boot/efi) mounted for root
# alone. FAT keeps no owners or modes, so the mount says them, and without a word everyone may read it, the seed
# systemd-boot starts the kernel's random numbers from too (bootctl(1), random-seed). Nothing else in it changes.
rooms_esp_private() {
  awk '
    $1 !~ /^#/ && ($2 == "/efi" || $2 == "/boot/efi") && $3 == "vfat" {
      n = split($4, o, ","); keep = ""
      for (i = 1; i <= n; i++) if (o[i] !~ /^(fmask|dmask|umask)=/) keep = keep o[i] ","
      $4 = keep "fmask=0077,dmask=0077"
    }
    { print }' "$1"
}

# "20261108-093000" → "Sun 8 Nov 09:30"; a restore point says so, by its name when it has one:
# "Mon 9 Nov 10:00 (Before trying Docker)", "Mon 9 Nov 10:00 (restore point)". Its names are English ones whatever the
# formats are: the lines round it are, and the letters are ones every firmware can draw in the boot menu.
rooms_label() {
  local n=$1 when name
  when=$(LC_ALL=C date -d "${n:0:4}-${n:4:2}-${n:6:2} ${n:9:2}:${n:11:2} UTC" '+%a %-d %b %H:%M' 2>/dev/null || echo "$n")
  if [[ "$(state_get "$n" point)" == yes ]]; then
    name=$(state_get "$n" name)
    echo "$when (${name:-restore point})"
  else
    echo "$when"
  fi
}

# rooms_when <name>: the same for a sentence, its day as the person's language writes one (lib/words.sh, where it is
# loaded): "22. Dez 05:54", "12月22日 05:54". In English it is rooms_label's. The boot menu keeps rooms_label.
rooms_when() {
  local n=$1 e name when
  declare -F words_day >/dev/null && [[ -n "$(words_language)" ]] || { rooms_label "$n"; return 0; }
  e=$(date -d "${n:0:4}-${n:4:2}-${n:6:2} ${n:9:2}:${n:11:2} UTC" +%s 2>/dev/null || date -j -u -f '%Y%m%d-%H%M%S' "$n" +%s 2>/dev/null) || e=""
  [[ -n "$e" ]] || { rooms_label "$n"; return 0; }
  when="$(words_day "$e") $(date -d "@$e" +%H:%M 2>/dev/null || date -r "$e" +%H:%M)"
  if [[ "$(state_get "$n" point)" == yes ]]; then
    name=$(state_get "$n" name)
    [[ -n "$name" ]] || words -v name "restore point"
    when="$when ($name)"
  fi
  echo "$when"
}

# A restore point's name as state keeps it: one line, no character state_set's sed or a boot entry would
# misread, at most 48 characters.
rooms_point_name() { printf '%s' "$*" | tr -d '|&\\/\000-\037' | sed -e 's/^ *//' -e 's/ *$//' | awk '{ print substr($0, 1, 48); exit }'; }

# rooms_undo <the room that starts now> <the one chosen>: notes how the choice goes back (lib/undo.sh).
rooms_undo() {
  local r
  for r in $(rooms_names); do
    [[ "$r" != "$2" && "$(state_get "$r" status)" == staged ]] || continue
    undo_part "The update that was ready no longer starts by itself: get it again" room use "$1"; return 0
  done
  undo_note room use "$1"
}
# The room "Go back to the previous system" starts: a restore point saved in the running room, or else the
# newest good room older than it (one you went back from counts as good). Nothing when there is none.
rooms_previous() {
  local cur n st
  cur=$(rooms_current)
  for n in $(rooms_names | sort -r); do
    [[ "$n" != "$cur" ]] || continue
    st=$(state_get "$n" status)
    [[ "$st" == good || "$st" == left ]] || continue
    if [[ "$(state_get "$n" point)" == yes ]]; then
      [[ "$(state_get "$n" parent)" == "$cur" ]] && { echo "$n"; return 0; }
    elif [[ "$n" < "$cur" ]]; then
      echo "$n"; return 0
    fi
  done
  return 0
}

# The kernel image and initramfs inside a room. x86_64 Arch: vmlinuz-linux; Arch Linux ARM: Image.
rooms_kernel() {
  local r=$1 k
  for k in vmlinuz-linux Image vmlinuz-linux-lts; do [[ -f "$r/boot/$k" ]] && { echo "$r/boot/$k"; return 0; }; done
  return 1
}
rooms_initramfs() {
  local r=$1 i
  for i in initramfs-linux.img initramfs-linux-lts.img; do [[ -f "$r/boot/$i" ]] && { echo "$r/boot/$i"; return 0; }; done
  return 1
}

# Kernel options for a room: the room's /etc/kernel/cmdline when it has one, else the running system's,
# minus anything that names a room or an image. Then this room's subvolume.
rooms_cmdline() {
  local r=$1 name=$2 src
  if [[ -s "$r/etc/kernel/cmdline" ]]; then src=$(cat "$r/etc/kernel/cmdline"); else src=$(cat /proc/cmdline); fi
  awk -v room="$name" '{
    for (i = 1; i <= NF; i++) if ($i !~ /^(BOOT_IMAGE|initrd|rootflags)=/) printf "%s ", $i
  } END { printf "rootflags=subvol=/@rooms/%s\n", room }' <<< "$src"
}

# rooms_entry <room>: the room's boot entry on the ESP ($1 the ESP), with or without boot tries; nothing if none.
rooms_entry() {
  local esp=$1 name=$2 f
  for f in "$esp/loader/entries/takumi-$name.conf" "$esp/loader/entries/takumi-$name+"*.conf; do
    [[ -f "$f" ]] && { echo "$f"; return 0; }
  done
  return 0
}
# What is written so far reaches the boot partition before the next step counts on it. FAT keeps no journal.
rooms_esp_sync() { sync -f "$1" 2>/dev/null || sync; }

# Rooms start as one signed unified kernel image (UKI) each once this computer has its own Secure Boot keys, or
# Secure Boot was set up with them (the mark): the kernel, its initramfs, microcode and the room's own kernel
# options in one file the firmware checks whole. Otherwise as a kernel and an initramfs side by side.
rooms_signed() { [[ -f "$rooms_sb_mark" || -f "$rooms_sbctl/keys/db/db.key" ]]; }

# rooms_uki <room root> <room> <file>: the room's unified kernel image, built by ukify from the room's own kernel,
# microcode, initramfs, systemd-stub and os-release, with the room's own kernel options inside it. --config=/dev/null:
# nothing but these. https://www.freedesktop.org/software/systemd/man/latest/ukify.html
rooms_uki() {
  local r=$1 name=$2 out=$3 k i u stub osrel args
  k=$(rooms_kernel "$r") || return 1
  i=$(rooms_initramfs "$r") || return 1
  args=(build --config=/dev/null --linux="$k")
  # Microcode first: the kernel looks for it at the start of the initramfs.
  for u in intel-ucode.img amd-ucode.img; do [[ -f "$r/boot/$u" ]] && args+=(--initrd="$r/boot/$u"); done
  args+=(--initrd="$i" --cmdline="$(rooms_cmdline "$r" "$name")")
  case "$(uname -m)" in x86_64) stub=$r/usr/lib/systemd/boot/efi/linuxx64.efi.stub ;; *) stub=$r/usr/lib/systemd/boot/efi/linuxaa64.efi.stub ;; esac
  [[ -f "$stub" ]] && args+=(--stub="$stub")
  for osrel in "$r/usr/lib/os-release" "$r/etc/os-release"; do [[ -f "$osrel" ]] && { args+=(--os-release=@"$osrel"); break; }; done
  args+=(--output="$out")
  ukify "${args[@]}" >/dev/null 2>&1 && [[ -s "$out" ]]
}

# Copy a room's kernel to the ESP and write its entry. $2: boot tries for a new room ("" for none).
# Nothing the entry names now is ever written over, so a power cut at any moment leaves an entry that starts
# (docs/atomic-rooms.md, "Updates that cannot be broken halfway"; docs/models/README.md). The kernel and
# initramfs go into whichever of two slots, /takumi/<room>/a or /takumi/<room>/b, the entry does not name (a signed
# image: b or c, below); the new entry is written beside the old one and renamed over it; then the other slot and
# older entries go.
rooms_write_entry() {
  local name=$1 tries=${2:-} esp r k i base slot slots old dir u file f uki=no body
  esp=$(rooms_esp) || { echo "rooms: no boot partition found" >&2; return 1; }
  r=$(rooms_path "$name")
  # The room this runs in (an install's chroot included) is /; TAKUMI_ROOM_ROOT names another (the tests).
  [[ "$name" == "$(rooms_current)" ]] && r=${TAKUMI_ROOM_ROOT:-/}
  k=$(rooms_kernel "$r") || { echo "rooms: room $name has no kernel in /boot" >&2; return 1; }
  i=$(rooms_initramfs "$r") || { echo "rooms: room $name has no initramfs in /boot" >&2; return 1; }
  # Secure Boot: nothing unsigned is written once it is set up, and nothing is signed with a key that is not here.
  if rooms_signed; then
    uki=yes
    [[ -f "$rooms_sbctl/keys/db/db.key" ]] || { echo "rooms: room $name cannot be signed for Secure Boot: this computer's key ($rooms_sbctl/keys/db/db.key) is not here" >&2; return 1; }
    command -v sbctl >/dev/null || { echo "rooms: room $name cannot be signed for Secure Boot: sbctl is not installed" >&2; return 1; }
    command -v ukify >/dev/null || { echo "rooms: room $name cannot be made into one signed image: ukify (systemd-ukify) is not installed" >&2; return 1; }
  fi
  base="$esp/takumi/$name"
  old=$(rooms_entry "$esp" "$name")
  # A kernel goes in slot a or b, an image in b or c: never a, which the rooms code inside a room made before
  # images empties first whenever its entry names no kernel in a, so going back to such a room and choosing
  # another from it never removes the image that room's entry still names.
  slots="a b"; [[ $uki == yes ]] && slots="b c"
  slot=${slots%% *}
  [[ -n "$old" ]] && grep -qE "^(linux|uki|efi)[[:space:]]+/takumi/$name/$slot/" "$old" && slot=${slots##* }
  dir="$base/$slot"
  # Every step returns on failure by itself: a caller without set -e must never reach the rename.
  rm -rf "$dir" && mkdir -p "$dir" "$esp/loader/entries" || return 1
  if [[ $uki == yes ]]; then
    rooms_uki "$r" "$name" "$dir/takumi-$name.efi" || { echo "rooms: room $name's unified kernel image could not be built" >&2; return 1; }
    sbctl sign "$dir/takumi-$name.efi" >/dev/null || { echo "rooms: room $name's unified kernel image could not be signed for Secure Boot" >&2; return 1; }
    # No options line: systemd-stub starts the kernel with the options inside the signed image.
    body="uki        /takumi/$name/$slot/takumi-$name.efi"$'\n'
  else
    install -m644 "$k" "$dir/linux" || { echo "rooms: room $name's kernel could not be copied to the boot partition" >&2; return 1; }
    install -m644 "$i" "$dir/initramfs.img" || { echo "rooms: room $name's initramfs could not be copied to the boot partition" >&2; return 1; }
    body="linux      /takumi/$name/$slot/linux"$'\n'
    for u in intel-ucode.img amd-ucode.img; do
      [[ -f "$r/boot/$u" ]] || continue
      install -m644 "$r/boot/$u" "$dir/$u" || { echo "rooms: $u could not be copied to the boot partition" >&2; return 1; }
      body+="initrd     /takumi/$name/$slot/$u"$'\n'
    done
    body+="initrd     /takumi/$name/$slot/initramfs.img"$'\n'
    body+="options    $(rooms_cmdline "$r" "$name")"$'\n'
  fi
  rooms_esp_sync "$esp"
  file="$esp/loader/entries/takumi-$name${tries:++$tries}.conf"
  # systemd-boot reads only names that end in .conf, so the .new file is not an entry until it is renamed.
  {
    printf 'title      Takumi \xc2\xb7 %s\n' "$(rooms_label "$name")"
    printf 'sort-key   takumi\nversion    %s\n' "$name"
    printf '%s' "$body"
  } > "$file.new" || { rm -f "$file.new"; echo "rooms: room $name's boot entry could not be written" >&2; return 1; }
  rooms_esp_sync "$esp"
  mv -f "$file.new" "$file" || return 1
  rooms_esp_sync "$esp"
  # Now the old entry (under another number of tries) and the files only it named can go.
  for f in "$esp/loader/entries/takumi-$name.conf" "$esp/loader/entries/takumi-$name+"*.conf; do
    [[ -f "$f" && "$f" != "$file" ]] && rm -f "$f"
  done
  for f in "$base"/* "$base"/.[!.]*; do
    [[ -e "$f" && "$f" != "$dir" ]] && rm -rf "$f"
  done
  return 0
}

# rooms_sign_all: every room with a boot entry gets it written again as rooms_write_entry writes it now (a signed
# unified kernel image once Secure Boot is set up), keeping its boot tries, so a staged room stays staged and
# going back to any room starts a signed image. A restore point gets its entry when it is chosen. As root. On
# failure, says which room and returns 1.
rooms_sign_all() {
  local esp n e tries
  esp=$(rooms_esp) || { echo "rooms: no boot partition found" >&2; return 1; }
  for n in $(rooms_names); do
    e=$(rooms_entry "$esp" "$n"); [[ -n "$e" ]] || continue
    tries=$(sed -n 's/.*+\([0-9][0-9]*\)\(-[0-9][0-9]*\)\{0,1\}\.conf$/\1/p' <<< "${e##*/}")
    rooms_write_entry "$n" "$tries" || { echo "rooms: room $n could not be written as a signed image" >&2; return 1; }
  done
}

# rooms_boot_ready: what chooses the next start works here: bootctl is installed, runs, and finds the boot
# partition, and that partition is mounted where Takumi writes the rooms' kernels. Otherwise why not, in words,
# and 1. Checked before an update builds anything; bootctl --print-esp-path needs no root.
# https://www.freedesktop.org/software/systemd/man/latest/bootctl.html
rooms_boot_ready() {
  command -v bootctl >/dev/null 2>&1 || { echo "bootctl, which chooses the system that starts, is not installed"; return 1; }
  bootctl --print-esp-path >/dev/null 2>&1 || { echo "bootctl cannot find the boot partition"; return 1; }
  rooms_esp >/dev/null || { echo "the boot partition is not mounted at /efi or /boot"; return 1; }
  # With Secure Boot a room is one signed image: no build without the tools that make and sign it.
  if rooms_signed; then
    command -v ukify >/dev/null 2>&1 || { echo "ukify (systemd-ukify), which makes each system one signed image for Secure Boot, is not installed"; return 1; }
    command -v sbctl >/dev/null 2>&1 || { echo "sbctl, which signs each system for Secure Boot, is not installed"; return 1; }
  fi
}

# rooms_bootable <room>: the room can start: its boot entry is on the boot partition, and every kernel,
# initramfs or unified image the entry names is there, readable and not empty. Otherwise why not, in words,
# and 1. Checked before a room is chosen for the next start.
rooms_bootable() {
  local name=$1 esp entry key path _rest kernel=no
  esp=$(rooms_esp) || { echo "the boot partition was not found"; return 1; }
  entry=$(rooms_entry "$esp" "$name")
  [[ -n "$entry" ]] || { echo "its boot entry is not on the boot partition"; return 1; }
  while read -r key path _rest; do
    case "$key" in linux|efi|uki) kernel=yes ;; initrd) ;; *) continue ;; esac
    [[ -f "$esp$path" && -r "$esp$path" && -s "$esp$path" ]] || { echo "$path, which its boot entry names, is missing or empty"; return 1; }
  done < "$entry"
  [[ $kernel == yes ]] || { echo "its boot entry names no kernel"; return 1; }
}

# Delete a room: nested subvolumes first (deepest first), then the room, its kernel copy, entry and state.
rooms_delete() {
  local name=$1 r esp sub
  r=$(rooms_path "$name")
  if [[ -d "$r" ]]; then
    while read -r sub; do
      [[ -n "$sub" ]] && btrfs subvolume delete "$TAKUMI_TOP/$sub" >/dev/null
    done < <(btrfs subvolume list -o "$r" 2>/dev/null | awk '{print $NF}' | sort -r)
    btrfs subvolume delete "$r" >/dev/null
  fi
  if esp=$(rooms_esp); then
    # The entry first, so no entry is ever left naming files that are gone.
    rm -f "$esp/loader/entries/takumi-$name.conf" "$esp/loader/entries/takumi-$name+"*.conf "$esp/loader/entries/takumi-$name"*.conf.new
    rm -rf "${esp:?}/takumi/$name"
  fi
  rm -f "$TAKUMI_STATE/$name"
}

# What a new room inherits from the running one at the last moment: things people change between
# preparing an update and restarting into it.
TAKUMI_CARRY=(
  /etc/NetworkManager/system-connections /var/lib/bluetooth
  /etc/passwd /etc/shadow /etc/group /etc/gshadow
  /etc/hostname /etc/localtime /etc/locale.conf /etc/vconsole.conf
  /var/lib/fprint /etc/cups/printers.conf
  /etc/systemd/logind.conf.d/takumi-lid.conf /etc/systemd/sleep.conf.d/takumi.conf
  /etc/ufw/user.rules /etc/ufw/user6.rules /etc/ufw/ufw.conf /etc/default/ufw /etc/takumi/firewall /var/lib/tailscale
  /var/lib/sbctl /etc/dkms/framework.conf.d/takumi-secure-boot.conf
)
rooms_carry() {
  local r p; r=$(rooms_path "$1")
  for p in "${TAKUMI_CARRY[@]}"; do
    [[ -e "$p" ]] || continue
    mkdir -p "$r$(dirname "$p")"
    if [[ -d "$p" ]]; then rsync -a --delete "$p/" "$r$p/"; else cp -a "$p" "$r$p"; fi
  done
}

# updates_among <names as JSON>: "Firefox and the Takumi kernel among them", each name in the person's language.
updates_among() {
  local names=() one list=""
  while IFS= read -r one; do [[ -z "$one" ]] || { words_as_is one "$one"; names+=("$one"); }; done < <(jq -r '.[]?' <<< "${1:-[]}")
  case "${#names[@]}" in
    0) return 0 ;;
    1) words "{name} among them" name="${names[0]}" ;;
    *) for one in "${names[@]:0:${#names[@]}-1}"; do list+="${list:+, }$one"; done
       words "{names} and {last} among them" names="$list" last="${names[${#names[@]}-1]}" ;;
  esac
}
