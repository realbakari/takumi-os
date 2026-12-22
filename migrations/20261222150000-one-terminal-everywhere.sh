#!/usr/bin/env bash
# Migration: Takumi's terminal wherever a terminal opens. niri's defaults float the drop-down by its title too (it is
# Takumi's own terminal now, takumi window drop); defaults.kdl is refreshed, the old one kept beside it. And a home
# that chose "Terminal" while that meant foot (~/.config/xdg-terminals.list) gets the Terminal of now; another
# terminal chosen there stays, and takumi app default terminal foot still chooses foot.
set -euo pipefail
f="$HOME/.config/niri/takumi/defaults.kdl"
src=""
for d in "$(dirname "$(readlink -f "$0")")/../config/niri/takumi" /usr/share/takumi/config/niri/takumi; do
  [[ -f "$d/defaults.kdl" ]] && { src="$d/defaults.kdl"; break; }
done
if [[ -n "$src" && -f "$f" ]] && ! cmp -s "$src" "$f"; then
  cp "$f" "$f.bak-$(date +%Y%m%d%H%M%S)"
  cp "$src" "$f"
fi
l="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-terminals.list"
if [[ -f "$l" && "$(grep -v '^[[:space:]]*\(#\|$\)' "$l" | head -n 1)" == foot.desktop ]]; then
  t=$(mktemp "$l.XXXXXX")
  { echo takumi-terminal.desktop; grep -vx 'takumi-terminal.desktop' "$l" || true; } > "$t"
  mv "$t" "$l"
fi
