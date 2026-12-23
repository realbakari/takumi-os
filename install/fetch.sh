#!/usr/bin/env bash
# What `curl -fsSL https://www.bakarimustafa.com/takumi/install.sh | bash` runs. Fetches the repo and hands off to install/run.sh.
set -euo pipefail

[[ $EUID -ne 0 ]] || { echo "Run as your user, not root. The installer uses sudo where it must." >&2; exit 1; }
[[ -f /etc/arch-release ]] || { echo "Takumi installs on Arch Linux only." >&2; exit 1; }

repo=${TAKUMI_REPO:-https://github.com/realbakari/takumi-os.git}
ref=${TAKUMI_REF:-stable}   # the version that passed every test (docs/updates.md)
dest=${TAKUMI_PATH:-$HOME/.local/share/takumi}

command -v git >/dev/null || sudo pacman -Sy --needed --noconfirm git   # pacman
if [[ -z "${TAKUMI_REF:-}" ]] && [[ -z "$(git ls-remote "$repo" refs/heads/stable)" ]]; then
  echo "No version of Takumi has passed its tests yet: installing the newest one." >&2; ref=main
fi
if [[ -d "$dest/.git" ]]; then
  git -C "$dest" fetch -q origin "$ref" && git -C "$dest" checkout -q "$ref" && git -C "$dest" pull -q --ff-only
else
  rm -rf "$dest"; git clone -q --branch "$ref" "$repo" "$dest"
fi
exec bash "$dest/install/run.sh" "$@"
