#!/usr/bin/env bash
set -euo pipefail
sudo install -Dm644 "$TAKUMI_PATH/default/wayland-sessions/takumi.desktop" /usr/share/wayland-sessions/takumi.desktop
sudo install -Dm755 "$TAKUMI_PATH/default/takumi-session"                 /usr/bin/takumi-session
for u in "$TAKUMI_PATH"/default/systemd/user/*; do sudo install -Dm644 "$u" "/usr/lib/systemd/user/$(basename "$u")"; done
for a in "$TAKUMI_PATH"/default/applications/*.desktop; do [[ -f "$a" ]] && sudo install -Dm644 "$a" "/usr/share/applications/$(basename "$a")"; done   # /usr/share/applications/takumi-*.desktop: Takumi's own apps
sudo install -Dm644 "$TAKUMI_PATH/default/mime/takumi.xml" /usr/share/mime/packages/takumi.xml   # a table of Grid's is a kind of file
if command -v update-mime-database >/dev/null; then sudo update-mime-database /usr/share/mime; fi   # /usr/share/mime/globs2 and the rest it makes from the packages
# /usr/share/applications/mimeinfo.cache, including new handlers on existing installations.
if command -v update-desktop-database >/dev/null; then sudo update-desktop-database /usr/share/applications; fi
# /usr/local/share takes precedence without replacing another file manager's packaged activator.
sudo install -Dm644 "$TAKUMI_PATH/default/files/manager.py" /usr/share/takumi/files/manager.py
sudo install -Dm644 "$TAKUMI_PATH/default/files/org.freedesktop.FileManager1.service" /usr/local/share/dbus-1/services/org.freedesktop.FileManager1.service
sudo install -Dm644 "$TAKUMI_PATH/default/files/chooser.py" /usr/share/takumi/files/chooser.py
# Quick preview for other apps (Space in Nautilus and GNOME apps) shows Takumi's Peek, found before sushi's.
sudo install -Dm644 "$TAKUMI_PATH/default/files/previewer.py" /usr/share/takumi/files/previewer.py
sudo install -Dm644 "$TAKUMI_PATH/default/files/org.gnome.NautilusPreviewer.service" /usr/local/share/dbus-1/services/org.gnome.NautilusPreviewer.service
sudo install -Dm644 "$TAKUMI_PATH/default/files/org.freedesktop.impl.portal.desktop.takumi.service" /usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.takumi.service
sudo install -Dm644 "$TAKUMI_PATH/default/files/takumi.portal" /usr/share/xdg-desktop-portal/portals/takumi.portal
# Sharing the screen asked in the Core (docs/approvals.md): Takumi's second portal backend.
sudo install -Dm644 "$TAKUMI_PATH/default/portal/core.py" /usr/share/takumi/portal/core.py
sudo install -Dm644 "$TAKUMI_PATH/default/portal/org.freedesktop.impl.portal.desktop.takumi.core.service" /usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.takumi.core.service
sudo install -Dm644 "$TAKUMI_PATH/default/portal/takumi-core.portal" /usr/share/xdg-desktop-portal/portals/takumi-core.portal
# The keyring's passwords asked in the Core, found before gcr-prompter's own activators (docs/approvals.md).
sudo install -Dm644 "$TAKUMI_PATH/default/keyring/prompter.py" /usr/share/takumi/keyring/prompter.py
for n in SystemPrompter PrivatePrompter; do
  sudo install -Dm644 "$TAKUMI_PATH/default/keyring/org.gnome.keyring.$n.service" "/usr/local/share/dbus-1/services/org.gnome.keyring.$n.service"
done
# GnuPG's passphrases asked in the Core: Arch's pinentry reads this first (docs/approvals.md).
sudo install -Dm644 "$TAKUMI_PATH/etc/pinentry/preexec" /etc/pinentry/preexec
# SSH keys kept by gcr's agent, which asks for a key's passphrase through the prompter above; its socket sets
# SSH_AUTH_SOCK for the session. Enabled for every account, as file links (the installer runs in a chroot).
if [[ -f /usr/lib/systemd/user/gcr-ssh-agent.socket ]]; then
  sudo systemctl --global enable gcr-ssh-agent.socket >/dev/null 2>&1 || true   # /etc/systemd/user/sockets.target.wants/gcr-ssh-agent.socket
fi
sudo install -Dm644 "$TAKUMI_PATH/etc/xdg/xdg-desktop-portal/niri-portals.conf" /etc/xdg/xdg-desktop-portal/niri-portals.conf
# /etc/xdg/xdg-desktop-portal/takumi-portals.conf for direct compositor sessions
sudo install -Dm644 "$TAKUMI_PATH/etc/xdg/xdg-desktop-portal/takumi-portals.conf" /etc/xdg/xdg-desktop-portal/takumi-portals.conf
# The login screen: greetd with Takumi's greeter, unless another login manager is already in charge.
. "$TAKUMI_PATH/lib/rooms.sh"
# One password when the disk is encrypted: it was opened with its owner's password a moment ago, so the
# first session since the computer started opens without asking again (greetd's initial_session runs once per
# start; docs/encryption.md). After a logout, the login screen asks.
greetd_cfg=$(cat "$TAKUMI_PATH/default/greetd/config.toml")
owner=$(awk -F: '$3 >= 1000 && $3 < 60000 && $6 ~ /^\/home\// { print $1; exit }' /etc/passwd)
if rooms_encrypted && [[ -n "$owner" ]]; then
  greetd_cfg+=$'\n\n[initial_session]\ncommand = "takumi session start"\nuser = "'"$owner"$'"\n'
fi
sudo install -d /usr/share/takumi/greetd
printf '%s\n' "$greetd_cfg" | sudo tee /usr/share/takumi/greetd/config.toml >/dev/null   # /usr/share/takumi/greetd/config.toml
sudo install -Dm644 "$TAKUMI_PATH/default/systemd/system/greetd.service.d/takumi.conf" /etc/systemd/system/greetd.service.d/takumi.conf
sudo install -Dm644 "$TAKUMI_PATH/shell/greeter.qml" /usr/share/takumi/shell/greeter.qml
# Decided from files, not from systemctl's view: the installer runs in a chroot, where systemctl cannot
# list units, and asking it once made every fresh install boot to a text console.
dm=/etc/systemd/system/display-manager.service
if [[ -e "$dm" && "$(readlink -f "$dm")" != */greetd.service ]]; then
  echo "login: another login manager is in charge ($(basename "$(readlink -f "$dm")")); pick the Takumi session there"
elif [[ -f /usr/lib/systemd/system/greetd.service ]]; then
  sudo systemctl enable greetd.service   # /etc/systemd/system/display-manager.service
  [[ "$(readlink -f "$dm")" == */greetd.service ]] || { echo "login: greetd could not be enabled" >&2; exit 1; }
  sudo install -d -m 0700 -o greeter -g greeter /var/cache/takumi/greeter   # /var/cache/takumi/greeter: its caches, kept between boots
  echo "login: the Takumi login screen is on"
else
  echo "login: greetd is not installed; the computer starts to a text login" >&2
  exit 1
fi
