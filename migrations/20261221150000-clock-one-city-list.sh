#!/usr/bin/env bash
# Migration: your cities are one list now, world-clocks.json, read and written by Clock, takumi clock add and
# remove, and Today (lib/clock.sh, clock_world; docs/time.md). Before, takumi clock add wrote clock.toml and Clock
# its own file, and neither saw the other's. A city clock.toml has and the list does not (by name, in any case)
# is put at the list's end, so nothing added either way is lost. No list yet: nothing to do, it is made from
# clock.toml the first time it is needed.
set -euo pipefail
toml="$HOME/.config/takumi/clock.toml" world="$HOME/.config/takumi/world-clocks.json"
[[ -s "$world" && -f "$toml" ]] || exit 0
command -v jq >/dev/null || exit 0
jq -e 'type == "array"' "$world" >/dev/null 2>&1 || exit 0
extra=$(sed -n 's/^cities[[:space:]]*=[[:space:]]*\[\(.*\)\].*/\1/p' "$toml" | grep -o '"[^"]*"' | tr -d '"' |
  jq -Rnc '[inputs | select(test("^[^|]+\\|[^|]+$")) | split("|") | {city: .[0], zone: .[1]}]')
[[ "$extra" != "[]" ]] || exit 0
jq --argjson extra "$extra" '
  (map(.city // "" | ascii_downcase)) as $have
  | . + [$extra[] | select((.city | ascii_downcase) as $c | $have | index($c) | not)]' "$world" > "$world.tmp"
mv "$world.tmp" "$world"
