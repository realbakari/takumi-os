#!/usr/bin/env bash
set -euo pipefail
# The boot (docs/boot.md): Takumi's splash, no menu unless you hold a key, and a kernel that keeps its
# messages to itself. Safe to run again.
. "$TAKUMI_PATH/lib/rooms.sh"
# An encrypted disk is opened in the initramfs, with the keyboard its password was typed on (docs/encryption.md).
if rooms_encrypted; then
  sudo install -Dm644 "$TAKUMI_PATH/etc/mkinitcpio.conf.d/takumi-encrypt.conf" /etc/mkinitcpio.conf.d/takumi-encrypt.conf   # /etc/mkinitcpio.conf.d/takumi-encrypt.conf
fi
# With Secure Boot a room is one signed image, and systemd prepares records in the security chip from the initramfs:
# it waits for the chip first (docs/boot.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system/systemd-tpm2-setup-early.service.d/takumi.conf" /etc/systemd/system/systemd-tpm2-setup-early.service.d/takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/mkinitcpio.conf.d/takumi-tpm.conf" /etc/mkinitcpio.conf.d/takumi-tpm.conf   # /etc/mkinitcpio.conf.d/takumi-tpm.conf
if ! command -v plymouth >/dev/null; then
  echo "boot: plymouth is not installed; the computer starts with text"
  if rooms_encrypted; then
    sudo mkinitcpio -P >/dev/null 2>&1 || { echo "boot: the initramfs could not be rebuilt" >&2; exit 1; }
    [[ -n "$(rooms_current)" && -z "${TAKUMI_ROOM_BUILD:-}" ]] && sudo takumi room kernel-sync
  fi
  exit 0
fi
theme=/usr/share/plymouth/themes/takumi
sudo install -d "$theme"
sudo rm -f "$theme"/{watermark,entry,bullet,lock,horizon,light,glow}.png                      # the pictures of the splash before this one
sudo install -m644 "$TAKUMI_PATH"/default/plymouth/takumi/* "$theme/"                      # /usr/share/plymouth/themes/takumi/*
printf '[Daemon]\nTheme=takumi\nShowDelay=0\nDeviceTimeout=8\n' | sudo tee /etc/plymouth/plymouthd.conf >/dev/null   # /etc/plymouth/plymouthd.conf
# The password field's words, in the computer's language (default/words): the language setup chose, from
# /etc/locale.conf. The initramfs carries one font, Inter, which has no Japanese or Chinese, so those stay English.
lang=$(sed -n 's/^LANG=//p' /etc/locale.conf 2>/dev/null | tr -d '"' | head -n 1)
case "${lang%%_*}" in ja|zh) lang=en_US ;; esac
export TAKUMI_LANGUAGE=${lang:-en_US}
. "$TAKUMI_PATH/lib/words.sh"
script=$(cat "$theme/takumi.script")
for pair in "password|Password" "checking|Checking…" "wrong|Wrong password. Try again" "caps|Caps Lock is on" "updating|Putting the update in place" "keep_on|Keep the computer on" "restarting|Restarting" "shutting_down|Shutting down"; do
  w=$(words "${pair#*|}"); w=${w//\\/}; w=${w//\"/}
  script=$(printf '%s\n' "$script" | awk -v k="words.${pair%%|*} = " -v v="$w" 'index($0, k) == 1 { print k "\"" v "\";"; next } { print }')
done
printf '%s\n' "$script" | sudo tee "$theme/takumi.script" >/dev/null   # /usr/share/plymouth/themes/takumi/takumi.script
sudo install -Dm644 "$TAKUMI_PATH/etc/mkinitcpio.conf.d/takumi-plymouth.conf" /etc/mkinitcpio.conf.d/takumi-plymouth.conf

# Quiet: the splash instead of kernel and service messages; a serial console, when there is one, still gets them.
# loglevel=0, udev.log_level=0 and systemd.show_status=false (in both the initramfs and the system) keep the console
# silent during boot, restart and shutdown while every message still reaches the journal; Esc during the splash shows
# them. initramfs_async=0 keeps Linux 7.1+'s async initramfs unpack from racing /init and plymouthd
# (https://docs.kernel.org/admin-guide/kernel-parameters.html).
# The text console's black is the splash's night (#0b0f14), so the moment between the splash and the login
# screen, when the console shows, stays the same dark instead of flashing black. And the console is a plain
# terminal to systemd (systemd.tty.term.console, see kernel-command-line(7)): it is sent no escape codes and
# asked nothing, so no step of the start waits on an answer the splash is holding.
cmdline=/etc/kernel/cmdline
if [[ -s "$cmdline" ]]; then
  # Replace earlier, noisier Takumi options on machines already installed.
  for old in loglevel=3 rd.udev.log_level=3 systemd.show_status=auto; do
    if grep -qE "(^| )$old( |$)" "$cmdline"; then
      sudo sed -i -E "s/(^| )$old( |$)/ /g; s/^ +//; s/ +\$//; s/  +/ /g" "$cmdline"   # /etc/kernel/cmdline
    fi
  done
  for opt in quiet splash loglevel=0 udev.log_level=0 rd.udev.log_level=0 systemd.show_status=false rd.systemd.show_status=false vt.global_cursor_default=0 plymouth.ignore-serial-consoles initramfs_async=0 \
             vt.default_red=11 vt.default_grn=15 vt.default_blu=20 systemd.tty.term.console=dumb zswap.enabled=0; do
    grep -qE "(^| )$opt( |$)" "$cmdline" || sudo sed -i "s/[[:space:]]*\$/ $opt/" "$cmdline"   # /etc/kernel/cmdline
  done
fi

# The boot partition is root's alone (rooms_esp_private in lib/rooms.sh), from the next start.
if [[ -f /etc/fstab ]]; then
  private=$(rooms_esp_private /etc/fstab)
  [[ -z "$private" || "$private" == "$(cat /etc/fstab)" ]] || printf '%s\n' "$private" | sudo tee /etc/fstab >/dev/null   # /etc/fstab
fi

# No menu: systemd-boot starts the default at once; holding Space while it starts shows the rooms.
esp=$(rooms_esp || true)
if [[ -n "$esp" && -f "$esp/loader/loader.conf" ]]; then
  if grep -q '^timeout' "$esp/loader/loader.conf"; then sudo sed -i 's/^timeout.*/timeout 0/' "$esp/loader/loader.conf"   # <esp>/loader/loader.conf
  else echo 'timeout 0' | sudo tee -a "$esp/loader/loader.conf" >/dev/null; fi                                            # <esp>/loader/loader.conf
fi

sudo mkinitcpio -P >/dev/null 2>&1 || { echo "boot: the initramfs could not be rebuilt" >&2; exit 1; }
# The running room's boot entry gets the new initramfs and options (in an install's chroot too). In a room an
# update is preparing (TAKUMI_ROOM_BUILD, takumi room takumi), staging the room puts them there instead.
[[ -n "$(rooms_current)" && -z "${TAKUMI_ROOM_BUILD:-}" ]] && sudo takumi room kernel-sync
echo "boot: Takumi's splash, no menu, quiet"
