#!/usr/bin/env bash
set -euo pipefail
[[ -f /etc/arch-release ]] || { echo "not Arch"; exit 1; }
[[ $EUID -ne 0 ]] || { echo "run as a user"; exit 1; }
# The setup disc installs from its own packages (TAKUMI_OFFLINE=1, commands/setup/install).
# Online means a place the packages come from answers: the first mirror pacman would use, then the
# Arch package mirror, then archlinux.org. One website being down is not the network being down.
online() {
  local first
  first=$(sed -n 's/^[[:space:]]*Server[[:space:]]*=[[:space:]]*\(https\{0,1\}:\/\/[^/$]*\).*/\1/p' /etc/pacman.d/mirrorlist 2>/dev/null | head -n 1 || true)
  for url in ${first:+"$first/"} https://geo.mirror.pkgbuild.com/ https://archlinux.org/; do
    curl -fsS --max-time 10 -o /dev/null "$url" 2>/dev/null && return 0
  done
  return 1
}
[[ "${TAKUMI_OFFLINE:-}" == 1 ]] || online || { echo "no network: no package mirror answers"; exit 1; }
free_gib=$(( $(df --output=avail / | tail -1) / 1048576 ))
(( free_gib >= 10 )) || { echo "need 10 GiB free on /, have $free_gib"; exit 1; }
sudo -v   # one prompt; later steps reuse the timestamp (no prompt in the VM: NOPASSWD)
