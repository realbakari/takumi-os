#!/usr/bin/env bash
set -euo pipefail
# Drop-ins we own outright. Each path is listed so the step reads as a manifest.
sudo install -Dm644 "$TAKUMI_PATH/etc/keyd/default.conf"            /etc/keyd/default.conf
sudo install -Dm644 "$TAKUMI_PATH/default/keyd/default.conf"        /usr/share/takumi/default/keyd/default.conf
sudo install -Dm440 "$TAKUMI_PATH/etc/sudoers.d/takumi"             /etc/sudoers.d/takumi
sudo install -Dm644 "$TAKUMI_PATH/etc/sysctl.d/90-takumi.conf"      /etc/sysctl.d/90-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/firefox/policies/policies.json" /etc/firefox/policies/policies.json
sudo install -Dm644 "$TAKUMI_PATH/etc/udev/rules.d/60-takumi-iosched.rules" /etc/udev/rules.d/60-takumi-iosched.rules
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system/plocate-updatedb.timer.d/takumi.conf" /etc/systemd/system/plocate-updatedb.timer.d/takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/pacman.d/hooks/takumi-room-notice.hook" /etc/pacman.d/hooks/takumi-room-notice.hook
sudo install -Dm644 "$TAKUMI_PATH/etc/pacman.d/hooks/95-takumi-room-kernel.hook" /etc/pacman.d/hooks/95-takumi-room-kernel.hook
sudo install -Dm644 "$TAKUMI_PATH/etc/tmpfiles.d/systemd-nspawn.conf"  /etc/tmpfiles.d/systemd-nspawn.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/tmpfiles.d/portables.conf"       /etc/tmpfiles.d/portables.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/tmpfiles.d/takumi-hugepages.conf" /etc/tmpfiles.d/takumi-hugepages.conf
sudo systemd-tmpfiles --create /etc/tmpfiles.d/takumi-hugepages.conf >/dev/null 2>&1 || true   # /sys/kernel/mm/transparent_hugepage/enabled
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/journald.conf.d/10-takumi.conf" /etc/systemd/journald.conf.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/default/tmpfiles/takumi.conf"         /usr/lib/tmpfiles.d/takumi.conf
for l in "$TAKUMI_PATH"/lib/*.sh; do sudo install -Dm644 "$l" "/usr/share/takumi/lib/$(basename "$l")"; done   # rooms.sh, wifi.sh
for l in "$TAKUMI_PATH"/lib/hands/*.py; do sudo install -Dm644 "$l" "/usr/share/takumi/lib/hands/$(basename "$l")"; done   # Hands' engine, eyes and hands (docs/hands.md)
sudo install -Dm644 "$TAKUMI_PATH/install/shelf.tsv"                   /usr/share/takumi/shelf.tsv
for u in "$TAKUMI_PATH"/default/systemd/system/*.service "$TAKUMI_PATH"/default/systemd/system/*.path; do sudo install -Dm644 "$u" "/usr/lib/systemd/system/$(basename "$u")"; done
[[ -d /run/systemd/system ]] && sudo systemd-tmpfiles --create /usr/lib/tmpfiles.d/takumi.conf >/dev/null 2>&1 || true
sudo install -Dm644 "$TAKUMI_PATH/etc/zram-generator.conf"          /etc/systemd/zram-generator.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/modules-load.d/takumi-ddc.conf"   /etc/modules-load.d/takumi-ddc.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system.conf.d/10-takumi.conf"      /etc/systemd/system.conf.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/user.conf.d/10-takumi.conf"        /etc/systemd/user.conf.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system/user@.service.d/10-takumi.conf" /etc/systemd/system/user@.service.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/logind.conf.d/10-takumi-power-key.conf" /etc/systemd/logind.conf.d/10-takumi-power-key.conf
# The desktop survives an app that eats the memory: systemd-oomd stops the app, not the desktop (docs/tuning.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/oomd.conf.d/10-takumi.conf"        /etc/systemd/oomd.conf.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/user/app.slice.d/10-takumi.conf"   /etc/systemd/user/app.slice.d/10-takumi.conf
# /etc/systemd/user/session.slice.d/10-takumi.conf: the desktop itself never goes to swap and comes first for the
# processor, and an eighth of the memory is kept for it (docs/tuning.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/user/session.slice.d/10-takumi.conf" /etc/systemd/user/session.slice.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system/user.slice.d/10-takumi.conf"  /etc/systemd/system/user.slice.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/system/user-.slice.d/10-takumi.conf" /etc/systemd/system/user-.slice.d/10-takumi.conf
# /etc/systemd/user/niri.service.d/10-takumi.conf: when the kernel has to stop a program, the apps go before niri.
sudo install -Dm644 "$TAKUMI_PATH/etc/systemd/user/niri.service.d/10-takumi.conf" /etc/systemd/user/niri.service.d/10-takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/default/pam/takumi-lock"         /etc/pam.d/takumi-lock
sudo mkdir -p /usr/share/takumi
sudo rsync -ac --delete "$TAKUMI_PATH/themes/"         /usr/share/takumi/themes/
sudo rsync -ac --delete "$TAKUMI_PATH/default/app-colours/" /usr/share/takumi/app-colours/
sudo rsync -ac --delete "$TAKUMI_PATH/default/app-icons/" /usr/share/takumi/app-icons/   # /usr/share/takumi/app-icons: the icons inside apps
sudo rsync -ac --delete "$TAKUMI_PATH/default/app-faces/" /usr/share/takumi/app-faces/   # /usr/share/takumi/app-faces: Takumi's own app icons
sudo rm -rf /usr/share/takumi/default/themed   # /usr/share/takumi/default/themed: where the templates lived before app-colours
sudo rsync -a --delete "$TAKUMI_PATH/default/shell/" /usr/share/takumi/default/shell/   # /usr/share/takumi/default/shell/title.bash, title.zsh: terminal titles
sudo rsync -a --delete "$TAKUMI_PATH/default/palette/" /usr/share/takumi/default/palette/   # /usr/share/takumi/default/palette/emoji.tsv
sudo rsync -a --delete "$TAKUMI_PATH/default/words/" /usr/share/takumi/default/words/   # /usr/share/takumi/default/words/<code>.json: Takumi's own words in each language
sudo rsync -a --delete "$TAKUMI_PATH/default/kata/" /usr/share/takumi/default/kata/   # /usr/share/takumi/default/kata/<name>.kata: the katas Takumi comes with
sudo rsync -a --delete "$TAKUMI_PATH/default/movein/" /usr/share/takumi/movein/   # /usr/share/takumi/movein/apps.tsv: Move in's apps you used, and what Takumi has for each
sudo rsync -a --delete "$TAKUMI_PATH/default/coding-agents/" /usr/share/takumi/coding-agents/   # /usr/share/takumi/coding-agents/takumi/SKILL.md
# Sound (docs/sound.md): Bluetooth headsets connect and take the sound; the two qualities; speaker tunings.
sudo install -Dm644 "$TAKUMI_PATH/default/wireplumber/wireplumber.conf.d/60-takumi-bluetooth.conf" /usr/share/wireplumber/wireplumber.conf.d/60-takumi-bluetooth.conf
# Software-only volume on every card is gone: it left each card's own volume and mute where the driver started
# them, often muted, so nothing came out (docs/sound.md). A room built from an older one still has the file.
sudo rm -f /usr/share/wireplumber/wireplumber.conf.d/60-takumi-alsa-soft-mixer.conf   # /usr/share/wireplumber/wireplumber.conf.d/60-takumi-alsa-soft-mixer.conf
sudo install -Dm644 "$TAKUMI_PATH/default/pipewire/pipewire-pulse.conf.d/60-takumi-new-devices.conf" /usr/share/pipewire/pipewire-pulse.conf.d/60-takumi-new-devices.conf
sudo install -Dm644 "$TAKUMI_PATH/default/pipewire/studio.conf"   /usr/share/takumi/default/pipewire/studio.conf
sudo install -Dm644 "$TAKUMI_PATH/default/pipewire/balanced.conf" /usr/share/takumi/default/pipewire/balanced.conf
sudo rsync -a --delete "$TAKUMI_PATH/default/audio/" /usr/share/takumi/default/audio/   # /usr/share/takumi/default/audio/tunings/<name>.conf
# This computer's fixes, as data (docs/hardware.md): every update applies them to the room it builds.
sudo rsync -a --delete "$TAKUMI_PATH/default/hardware/" /usr/share/takumi/default/hardware/   # /usr/share/takumi/default/hardware/*.toml, read by takumi hardware
sudo mkdir -p /usr/share/takumi/default/connections   # /usr/share/takumi/default/connections: where Connections draws each country
sudo rsync -a --delete "$TAKUMI_PATH/default/connections/" /usr/share/takumi/default/connections/   # /usr/share/takumi/default/connections/countries.tsv, read by takumi connections
sudo mkdir -p /usr/share/takumi/default/intent   # /usr/share/takumi/default/intent: the models the assistant can run here
sudo rsync -a --delete "$TAKUMI_PATH/default/intent/" /usr/share/takumi/default/intent/   # /usr/share/takumi/default/intent/models.tsv, read by takumi model
sudo mkdir -p /usr/share/takumi/default/clock   # /usr/share/takumi/default/clock: Takumi's own table of cities and their time zones
sudo rsync -a --delete "$TAKUMI_PATH/default/clock/" /usr/share/takumi/default/clock/   # /usr/share/takumi/default/clock/cities.tsv, read by lib/clock.sh (clock_find)
# Hibernating with an update waiting wakes the system that hibernated; sleeping unmounts FUSE shares and
# clears keyboard lights before hibernating (docs/power.md).
sudo install -Dm755 "$TAKUMI_PATH/default/systemd/system-sleep/takumi-rooms" /usr/lib/systemd/system-sleep/takumi-rooms   # /usr/lib/systemd/system-sleep/takumi-rooms
sudo install -Dm755 "$TAKUMI_PATH/default/systemd/system-sleep/takumi-sleep" /usr/lib/systemd/system-sleep/takumi-sleep   # /usr/lib/systemd/system-sleep/takumi-sleep
# Printers on the network are found by their .local names (docs/printing.md).
grep -q mdns_minimal /etc/nsswitch.conf || sudo sed -i '/^hosts:/ s/ resolve/ mdns_minimal [NOTFOUND=return] resolve/' /etc/nsswitch.conf   # /etc/nsswitch.conf
# The time zone follows a new network when you asked for that (docs/time.md).
sudo install -Dm755 "$TAKUMI_PATH/default/networkmanager/dispatcher.d/90-takumi-clock" /usr/lib/NetworkManager/dispatcher.d/90-takumi-clock   # /usr/lib/NetworkManager/dispatcher.d/90-takumi-clock
# Updates prepared on the charger start their build through polkit, without a password (docs/updates.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/polkit-1/rules.d/50-takumi-update.rules" /etc/polkit-1/rules.d/50-takumi-update.rules
# Allowing a Thunderbolt dock asks for the password in the Core, never silently (docs/hardware.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/polkit-1/rules.d/50-takumi-bolt.rules" /etc/polkit-1/rules.d/50-takumi-bolt.rules
# /etc/polkit-1/rules.d/50-takumi-monitors.rules: a blank monitor is looked for again without a password (docs/display.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/polkit-1/rules.d/50-takumi-monitors.rules" /etc/polkit-1/rules.d/50-takumi-monitors.rules
# Steady Wi-Fi: its power saving off on the charger, on on battery (docs/wifi.md); udev runs it when the charger
# comes or goes (default/udev/80-takumi-wifi-power.rules, below).
sudo install -Dm755 "$TAKUMI_PATH/default/networkmanager/dispatcher.d/80-takumi-wifi-power" /usr/lib/NetworkManager/dispatcher.d/80-takumi-wifi-power   # /usr/lib/NetworkManager/dispatcher.d/80-takumi-wifi-power
# The microphone key's light (docs/laptop-keys.md), the Wi-Fi's power saving following the charger, a charge limit
# lifted once coming back when the charger goes (docs/power.md), and a Wi-Fi card
# that appears given the time zone's country (docs/wifi.md).
for r in "$TAKUMI_PATH"/default/udev/*.rules; do sudo install -Dm644 "$r" "/usr/lib/udev/rules.d/$(basename "$r")"; done   # /usr/lib/udev/rules.d/70-takumi-micmute.rules, 70-takumi-kbd-colour.rules, 80-takumi-wifi-power.rules, 80-takumi-wifi-country.rules, 80-takumi-charge-once.rules
# Not inside the installer's chroot, where /run is the live disc's: udev and systemd there are not this system's.
live=yes; [[ "${TAKUMI_IN_CHROOT:-}" == 1 || ! -d /run/systemd/system ]] && live=no
if [[ $live == yes ]]; then
  sudo udevadm control --reload || true
  sudo udevadm trigger --subsystem-match=leds --action=add || true
  sudo udevadm trigger --subsystem-match=power_supply --action=change || true
fi
sudo rsync -a --delete "$TAKUMI_PATH/migrations/"     /usr/share/takumi/migrations/
sudo rsync -a --delete "$TAKUMI_PATH/install/packages/" /usr/share/takumi/packages/   # the lists a room upgrade reads
sudo rsync -a --delete "$TAKUMI_PATH/config/"         /usr/share/takumi/config/
sudo rsync -ac --delete "$TAKUMI_PATH/shell/"          /usr/share/takumi/shell/
# The terminal's engine (native/terminal, docs/terminal.md): built with Qt's own qmake in a scratch copy, then put
# where QML finds it (lib/terminal.sh: as many files at once as the memory holds). If it cannot be built, what the
# compiler said is kept in /usr/share/takumi/terminal-build.log, takumi terminal open opens foot, and builds it then.
term_build=$(mktemp -d)
if . "$TAKUMI_PATH/lib/terminal.sh" && cp -a "$TAKUMI_PATH/native/terminal/." "$term_build/" && terminal_make "$term_build" "$term_build/build.log"; then
  sudo install -Dm755 "$term_build/Takumi/Terminal/libtakumiterminal.so" /usr/lib/qt6/qml/Takumi/Terminal/libtakumiterminal.so   # /usr/lib/qt6/qml/Takumi/Terminal/libtakumiterminal.so
  sudo install -Dm644 "$term_build/Takumi/Terminal/qmldir" /usr/lib/qt6/qml/Takumi/Terminal/qmldir   # /usr/lib/qt6/qml/Takumi/Terminal/qmldir
  sudo rm -f /usr/share/takumi/terminal-build.log   # /usr/share/takumi/terminal-build.log, why an earlier build failed
else
  echo "The terminal's engine did not build; Super+Return opens foot until it does (takumi terminal build)" >&2
  tail -n 40 "$term_build/build.log" 2>/dev/null | sudo tee /usr/share/takumi/terminal-build.log >/dev/null || true   # /usr/share/takumi/terminal-build.log
fi
rm -rf "${term_build:?}"
sudo install -m644 "$TAKUMI_PATH/version" /usr/share/takumi/version
# The commit this system was installed from, so an update knows when Takumi itself is newer (docs/updates.md):
# given by takumi room takumi, else read from the checkout.
commit=${TAKUMI_COMMIT:-$(git -C "$TAKUMI_PATH" rev-parse HEAD 2>/dev/null || true)}
if [[ "$commit" =~ ^[0-9a-f]{40}$ ]]; then printf '%s\n' "$commit" | sudo tee /usr/share/takumi/commit >/dev/null; fi   # /usr/share/takumi/commit
sudo install -m755 "$TAKUMI_PATH/bin/takumi" /usr/bin/takumi
sudo ln -sf takumi /usr/bin/tk
sudo mkdir -p /usr/lib/takumi
sudo rsync -ac --delete "$TAKUMI_PATH/commands/" /usr/lib/takumi/commands/   # /usr/lib/takumi/commands/<group>/<name>
# Commands lived in /usr/bin as takumi-<group>-<name> before; those copies go. takumi-session is not a command.
for old in /usr/bin/takumi-*; do
  if [[ -f "$old" && "$old" != /usr/bin/takumi-session ]]; then sudo rm -f -- "$old"; fi   # /usr/bin/takumi-<group>-<name>
done
sudo systemctl enable keyd NetworkManager bluetooth systemd-timesyncd
# Bluetooth controllers that keep a pairing only with the computer's privacy on (Xbox controllers on LE firmware):
# "Privacy = device" in BlueZ's main.conf, which has no folder for drop-ins, only when it sets no Privacy of its own
# (bt_with_privacy in lib/bluetooth.sh, docs/bluetooth.md). bluetoothd is not restarted for it: that would drop a
# Bluetooth keyboard in the middle of a reinstall. It reads the file at its next start, the next boot at the latest.
if [[ -f /etc/bluetooth/main.conf ]] && conf=$(. "$TAKUMI_PATH/lib/bluetooth.sh"; bt_with_privacy < /etc/bluetooth/main.conf); then
  printf '%s\n' "$conf" | sudo tee /etc/bluetooth/main.conf >/dev/null   # /etc/bluetooth/main.conf
fi
# Printing, network printers and power profiles, when their packages are present. Decided from files:
# in the installer's chroot systemctl cannot list units, and asking it left these off on every new install.
# takumi-wifi-country: Wi-Fi follows the country of the time zone (docs/wifi.md).
for u in cups.socket avahi-daemon.service power-profiles-daemon.service rtkit-daemon.service NetworkManager-dispatcher.service takumi-room-carry.service systemd-oomd.service takumi-wifi-country.service takumi-wifi-country.path; do
  [[ -f "/usr/lib/systemd/system/$u" ]] && sudo systemctl enable "$u" >/dev/null 2>&1 || true   # /etc/systemd/system/*.wants/$u
done
[[ -d /run/systemd/system ]] && sudo systemctl start keyd NetworkManager bluetooth systemd-timesyncd || true   # not in a chroot
[[ -d /run/systemd/system && -f /usr/lib/systemd/system/systemd-oomd.service ]] && sudo systemctl start systemd-oomd.service || true
[[ $live == yes ]] && sudo systemctl daemon-reload || true
