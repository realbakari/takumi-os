#!/usr/bin/env bash
# Screens, text size and the night light. Sourced by commands/display/* and the Palette's display
# provider; runs on bash 3.2. See docs/display.md.
#
# A screen's scale, turn and place are read from niri (`niri msg --json outputs`) and changed through
# it (`niri msg output`), which niri forgets as soon as its config changes. What you keep is written
# whole to ~/.config/niri/takumi/outputs.kdl, which niri includes and watches. Text size and the night
# light live in ~/.config/takumi/display.toml, written whole too, so the file always reads the same.

declare -F greeter_reading >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/greeter.sh"
display_config="$HOME/.config/takumi/display.toml"
display_outputs="$HOME/.config/niri/takumi/outputs.kdl"
display_shell="$HOME/.config/takumi/shell.toml"
display_phase="$HOME/.config/takumi/phase.toml"
display_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"

display_scales="100 125 150 175 200 250 300"   # percent: the steps "Bigger" and "Smaller" walk; dense laptop
                                               # panels and 4K screens want the top ones
display_text_sizes="11 13 15 17 20"   # the shell's font_size; 13 is the size the shell was drawn at
display_warm=3800                     # the night light's colour, in kelvin; 6500 is daylight

# display_screens: one line per screen that is on, the built-in one first, then by name:
#   name  label  percent  transform  x  y  width  height
# The label is for sentences: "the built-in screen", or the monitor's model. The transform is niri's
# word (Normal, 90, 180, 270, Flipped, Flipped90, …); x, y, width and height are logical, after scale.
display_screens() { niri msg --json outputs | display_screen_rows; }
display_screen_rows() {
  jq -r '
    [ .[] | select(.logical != null) ] | sort_by([(.name | startswith("eDP") | not), .name]) | .[]
    | (.make // "" | split(" ") | .[0] // "" | ascii_downcase) as $mk
    | (if (.name | startswith("eDP")) then "the built-in screen"
       elif $mk != "" and $mk != "unknown" and (.model // "" | ascii_downcase | contains($mk)) then .model
       else ([.make, .model] | map(select(. != null and . != "" and . != "Unknown")) | join(" ")) end) as $label
    | [ .name, (if $label == "" then .name else $label end), (.logical.scale * 100 | round), .logical.transform,
        .logical.x, .logical.y, .logical.width, .logical.height ]
    | @tsv'
}
# display_modes <name>: the screen's modes, the most pixels first, then the fastest:
#   WxH  refresh in mHz  preferred (1 or 0)  current (1 or 0)
display_modes() {
  niri msg --json outputs | jq -r --arg n "$1" '
    ([ .[] | select(.name == $n) ][0] // {}) as $o | ($o.current_mode // -1) as $cur
    | ($o.modes // []) | to_entries
    | sort_by([-(.value.width * .value.height), -.value.refresh_rate])[]
    | [ "\(.value.width)x\(.value.height)", .value.refresh_rate,
        (if .value.is_preferred then 1 else 0 end), (if .key == $cur then 1 else 0 end) ] | @tsv'
}
# display_hz <mHz>: a refresh rate in words ("60 Hz", "59.94 Hz"); display_mode_arg <WxH> <mHz>: niri's form.
display_hz() {
  declare -F words_size >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
  words_size "$(awk -v m="$1" 'BEGIN { h = m / 1000; r = int(h + 0.5); if (h - r < 0.01 && r - h < 0.01) printf "%d Hz", r; else printf "%.2f Hz", h }')"
}
display_mode_arg() { awk -v s="$1" -v m="$2" 'BEGIN { printf "%s@%.3f", s, m / 1000 }'; }
# display_pick_mode <want>, on display_modes' lines: "WxH<TAB>mHz" for native (the screen's own), smoother
# (the fastest at the current size, when faster than now), WxH (the fastest at that size) or WxH@Hz (the
# nearest to that rate at that size); nothing when there is none.
display_pick_mode() {
  awk -F '\t' -v want="$1" '
    { size[NR] = $1; hz[NR] = $2; pref[NR] = $3; if ($4 == 1) { csize = $1; chz = $2 } }
    END {
      if (want == "native") { for (i = 1; i <= NR; i++) if (pref[i] == 1) { print size[i] "\t" hz[i]; exit } exit }
      if (want == "smoother") { b = 0; for (i = 1; i <= NR; i++) if (size[i] == csize && hz[i] > hz[b] + 0) b = i
                                if (b && hz[b] > chz + 500) print size[b] "\t" hz[b]; exit }
      split(want, w, "@"); b = 0
      for (i = 1; i <= NR; i++) {
        if (size[i] != w[1]) continue
        d = (w[2] == "") ? -hz[i] : (hz[i] - w[2] * 1000) * (hz[i] - w[2] * 1000)
        if (!b || d < bd) { b = i; bd = d }
      }
      if (b) print size[b] "\t" hz[b]
    }'
}

# display_builtin: the built-in screen's port and whether it is on ("eDP-1<TAB>on" or "eDP-1<TAB>off"),
# or nothing on a computer without one. It is off when niri turned it off, by hand or at the lid.
display_builtin() {
  niri msg --json outputs | jq -r '[ .[] | select(.name | test("^(eDP|LVDS|DSI)")) ] | sort_by(.name) | .[0] // empty
    | [ .name, (if .logical != null then "on" else "off" end) ] | @tsv'
}
# --- A monitor that stays blank (takumi display wake, docs/display.md) --------------------------------------------
# display_externals: every monitor niri sees that is not the built-in screen, lit or not, by name:
#   name  label  on, dark or off  how many sizes it says it can show  WxH shown now  its rate in mHz  its key
# Dark is a monitor niri could not switch on: niri still lists it, without a place on the desktop, and does not try
# another size by itself. Off is one your own config keeps off (`off` in its output block). Empty fields are "-".
display_externals() {
  local name label state count size hz key
  niri msg --json outputs | jq -r '
    def known: . != null and . != "" and . != "Unknown";
    [ .[] | select(.name | test("^(eDP|LVDS|DSI)") | not) ] | sort_by(.name)[]
    | (.make // "" | split(" ") | .[0] // "" | ascii_downcase) as $mk
    | (if $mk != "" and $mk != "unknown" and (.model // "" | ascii_downcase | contains($mk)) then .model
       else ([.make, .model] | map(select(known)) | join(" ")) end) as $label
    | ((.modes // [])[.current_mode // -1] // null) as $m
    | [ .name, (if $label == "" then .name else $label end), (if .logical != null then "on" else "dark" end), (.modes // [] | length),
        (if .logical != null and $m then "\($m.width)x\($m.height)" else "-" end), (if .logical != null and $m then $m.refresh_rate else "-" end),
        "\(.make // "Unknown") \(.model // "Unknown") \(if (.serial | known) then .serial else "Unknown" end)" ] | @tsv' |
  while IFS=$'\t' read -r name label state count size hz key; do
    [[ $state == dark ]] && display_kept_off "$name" "$key" && state=off
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$label" "$state" "$count" "$size" "$hz" "$key"
  done
}
# display_kept_off <port> <make model serial>: true when outputs.kdl or your overrides.kdl keep that screen off.
display_kept_off() {
  local f; local -a files=()
  for f in "$display_outputs" "$(dirname "$display_outputs")/overrides.kdl"; do [[ -f "$f" ]] && files+=("$f"); done
  (( ${#files[@]} )) || return 1
  port=$1 key=$2 awk '
    /^[ \t]*\/\// { next }
    /^[ \t]*output[ \t]+"/ { k = $0; sub(/^[^"]*"/, "", k); sub(/".*/, "", k); mine = (tolower(k) == tolower(ENVIRON["port"]) || tolower(k) == tolower(ENVIRON["key"])) }
    mine && /(^|[ \t{;])off[ \t]*(;|\}|$)/ { found = 1 }
    /^\}/ { mine = 0 }
    END { exit !found }' "${files[@]}"
}
# display_wake_steps [WxH mHz], on display_modes' lines: the sizes to try on a monitor that shows nothing, the
# monitor's own first and then the ones nearly every monitor and cable carries, each at 60 Hz or the nearest under
# it: "WxH<TAB>mHz". With the size it is sent now, only what asks less of the cable.
display_wake_steps() {
  awk -F '\t' -v cs="${1:-}" -v ch="${2:-}" '
    function rate(s, h,   p) { split(s, p, "x"); return p[1] * p[2] * h }
    { if ($3 == 1 && own == "") own = $1
      if (!($1 in hz)) hz[$1] = $2
      else if (hz[$1] > 60500 ? $2 < hz[$1] : ($2 <= 60500 && $2 > hz[$1])) hz[$1] = $2 }
    END {
      top = (cs != "" ? rate(cs, ch) : 0); own = (own == "" ? "none" : own)
      n = split(own " 1920x1080 1280x720 1024x768 640x480", want, " ")
      for (i = 1; i <= n; i++) {
        s = want[i]
        if (!(s in hz) || (s in given)) continue
        if (top && rate(s, hz[s]) >= top * 0.97) continue
        given[s] = 1; print s "\t" hz[s]
      }
    }'
}
# display_light <port> <WxH> <mHz>: niri sends that size; true once the monitor is on with it, within three seconds.
display_light() {
  niri msg output "$1" mode "$(display_mode_arg "$2" "$3")" >/dev/null 2>&1 || return 1
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    display_externals 2>/dev/null | awk -F '\t' -v n="$1" -v s="$2" -v h="$3" '$1 == n && $3 == "on" && $5 == s && $6 == h { ok = 1 } END { exit !ok }' && return 0
    sleep "${TAKUMI_WAKE_TICK:-0.2}"
  done
  return 1
}
# display_light_any <port>: the first of its sizes that switches a dark monitor on: "WxH<TAB>mHz", 1 when none does.
display_light_any() {
  local size hz modes
  modes=$(display_modes "$1") || return 1
  while IFS=$'\t' read -r size hz; do
    [[ -n "$size" ]] || continue
    display_light "$1" "$size" "$hz" && { printf '%s\t%s\n' "$size" "$hz"; return 0; }
  done < <(display_wake_steps <<< "$modes")
  return 1
}
# display_look_again: the kernel asks every port again what is plugged into it, and niri hears of it. It takes root,
# so a unit does only that (default/systemd/system/takumi-monitors.service), and polkit lets the person at the
# computer start it without a password.
display_look_again() { systemctl start --no-ask-password takumi-monitors.service >/dev/null 2>&1; }

# display_lid_closed: true when a laptop's lid is shut (ACPI says so); TAKUMI_LID stands in for it in tests.
display_lid_closed() {
  local f
  for f in ${TAKUMI_LID:-/proc/acpi/button/lid/*/state}; do [[ -r "$f" ]] && grep -q closed "$f" && return 0; done
  return 1
}
display_builtin_marker="$display_run/builtin-off"   # "<guard pid> <port>" while the built-in screen is off by hand
display_builtin_kept="$HOME/.local/state/takumi/builtin-off"   # the monitors it stays off with, one "make model serial" a line
display_builtin_wanted="$display_run/builtin-wanted"           # there once the lid was opened: on until the next login

# display_pick <name>: that screen's line from display_screens on stdin.
display_pick() { awk -F '\t' -v n="$1" '$1 == n'; }

# display_place <name> <x> <y>, on display_screens' lines: where a screen dropped at x,y (logical, its top left
# corner) comes to rest, as "<x> <y> <right|left|above|below> <the screen it touches>". It touches the nearest
# side of another screen, sharing at least a quarter of the shorter edge, so the pointer crosses where they
# meet; within a quarter of that edge of lining up tops, bottoms, left or right edges, or centres, it lines
# up. A place that would cover a third screen is not taken. Nothing when no place is free. The Display deck's
# map snaps the same way, in shell/Look/Place.js; test/display holds the two to the same answers.
display_place() {
  awk -F '\t' -v me="$1" -v px="$2" -v py="$3" '
    function fl(v) { return v == int(v) ? v : (v < 0 ? int(v) - 1 : int(v)) }
    function lo(a, b) { return a < b ? a : b }
    # along <drop> <their start> <their length> <my length>: my start along the shared edge
    function along(p, s, l, mine,   m, t, c, best, i, d) {
      m = fl(lo(l, mine) / 4); t = m
      c[1] = s; c[2] = s + l - mine; c[3] = s + fl((l - mine) / 2)
      best = p
      for (i = 1; i <= 3; i++) { d = p - c[i]; if (d < 0) d = -d; if (d <= t) { t = d; best = c[i] } }
      if (best < s - mine + m) best = s - mine + m
      if (best > s + l - m) best = s + l - m
      return best
    }
    function free(x, y,   j) {
      for (j = 1; j <= n; j++) if (x < X[j] + W[j] && X[j] < x + w && y < Y[j] + H[j] && Y[j] < y + h) return 0
      return 1
    }
    function try_(x, y, side, j,   d) {
      if (!free(x, y)) return
      d = (x - px) * (x - px) + (y - py) * (y - py)
      if (!found || d < bd) { found = 1; bd = d; bx = x; by = y; bs = side; bo = N[j] }
    }
    $1 == me { w = $7 + 0; h = $8 + 0; next }
    $1 != "" { n++; N[n] = $1; X[n] = $5 + 0; Y[n] = $6 + 0; W[n] = $7 + 0; H[n] = $8 + 0 }
    END {
      if (!w) exit
      for (j = 1; j <= n; j++) {
        try_(X[j] + W[j], along(py, Y[j], H[j], h), "right", j)
        try_(X[j] - w,    along(py, Y[j], H[j], h), "left", j)
        try_(along(px, X[j], W[j], w), Y[j] + H[j], "below", j)
        try_(along(px, X[j], W[j], w), Y[j] - h,    "above", j)
      }
      if (found) print bx, by, bs, bo
    }'
}

# display_next <list> <current> <bigger|smaller>: the list's next value above or below the current one.
display_next() {
  local v best=""
  for v in $1; do
    case "$3" in
      bigger)  (( v > $2 )) && { best=$v; break; } ;;
      smaller) (( v < $2 )) && best=$v ;;
    esac
  done
  printf '%s' "$best"
}
# display_factor <percent>: niri's scale for a percent: 125 is 1.25, 100 is 1.
display_factor() { awk -v p="$1" 'BEGIN { printf "%g", p / 100 }'; }
# display_transform_word <niri's transform>: the word niri's config and `niri msg output` take.
display_transform_word() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^flipped\([0-9]\)/flipped-\1/'; }
# display_next_turn <niri's transform>: a quarter turn on; a flipped screen goes back to normal.
display_next_turn() { case "$1" in Normal) echo 90 ;; 90) echo 180 ;; 180) echo 270 ;; *) echo normal ;; esac; }

# display_change <kept> <apply> <undo> [after] [port scale]: a change to a screen is a conversation (lib/core.sh).
# <apply>, <undo> and <after> are functions. The change shows at once; yes keeps it (outputs.kdl, then
# <after>), no or ten seconds of silence undo it. Exits 0 kept, 3 went back, 1 when niri would not make
# the change.
display_change() {
  display_undo=$3; display_decided=no; display_after=${4:-}
  "$2" >/dev/null 2>&1 || core_fail 1 "The screen did not change"
  trap '[[ $display_decided == yes ]] || $display_undo >/dev/null 2>&1' EXIT   # killed mid-question: back
  local rc=0 secs=${TAKUMI_DISPLAY_KEEP:-10}
  core_confirm_within "$secs" "Keep this?" || rc=$?
  if (( rc == 0 )); then
    display_persist "${5:-}" "${6:-}"; display_decided=yes
    [[ -z "$display_after" ]] || "$display_after"
    core_done "$1"; exit 0
  fi
  $display_undo >/dev/null 2>&1 || true
  display_decided=yes; core_done "Went back"; exit 3
}
# display_keys: "<port><TAB><name in outputs.kdl>" for each screen that is on. A monitor is kept under its
# make, model and serial, which niri matches as well as a port, so its scale and place follow it to any
# port and another monitor on that port does not inherit them. The built-in screen, a monitor that does
# not say what it is, and two that say the same are kept under their port.
display_keys() { niri msg --json outputs | display_key_rows; }
display_key_rows() {
  jq -r '
    def known: . != null and . != "" and . != "Unknown";
    [ .[] | select(.logical != null)
      | ((.modes // [])[.current_mode // -1] // null) as $m
      | { name, key: (if (.name | test("^(eDP|LVDS|DSI)")) or ((.make | known) and (.model | known) | not) then .name
                      else "\(.make) \(.model) \(if (.serial | known) then .serial else "Unknown" end)" end),
          mode: (if $m == null or $m.is_preferred then "" else "\($m.width)x\($m.height)@\($m.refresh_rate)" end) } ]
    | group_by(.key) | map(if length > 1 then map(.key = .name) else . end) | add // []
    | .[] | [.name, .key, .mode] | @tsv'
}
# display_layout <logical width>: the column widths a screen that wide gets, as lines for its output block, or
# nothing. niri reads a layout inside an output block (since 25.11,
# https://github.com/niri-wm/niri/wiki/Configuration:-Outputs), and only from the block that screen is kept in,
# so such a screen is kept even when you changed nothing on it (display_fit). The defaults in defaults.kdl
# (half the screen, presets of a third, a half and two thirds) suit most laptops. On a small one a half is too
# narrow for a web page or an app's list beside its page; on a wide one it is a wide window, and moving between
# apps means long slides along the strip:
#   under 1500 logical pixels (1366 by 768, 1440 by 900): windows open at two thirds, the next one looking in from
#     the side, and the presets are a half, two thirds and the whole screen
#   2400 and wider (a 27-inch 1440p screen, a 4K one at 150%): a quarter joins the presets
#   3200 and wider (an ultrawide, a 4K screen at 100%): windows open at a third, and a quarter joins the presets
display_small=1500 display_wide=2400 display_very_wide=3200
display_layout() {
  local w=${1:-0}
  if (( w > 0 && w < display_small )); then
    printf '    layout {\n        default-column-width { proportion 0.66667; }\n'
    printf '        preset-column-widths {\n            proportion 0.5\n            proportion 0.66667\n            proportion 1.0\n        }\n    }\n'
    return 0
  fi
  (( w >= display_wide )) || return 0
  printf '    layout {\n'
  (( w >= display_very_wide )) && printf '        default-column-width { proportion 0.33333; }\n'
  printf '        preset-column-widths {\n            proportion 0.25\n            proportion 0.33333\n            proportion 0.5\n            proportion 0.66667\n        }\n    }\n'
}
# display_persist: outputs.kdl, so niri starts the same way next time: every screen that is on as it is
# now, and what was kept for screens that are not plugged in. niri watches the file; the reload is asked
# for all the same.
display_persist() {
  local snapshot screens keys name label pct transform x y w h key mode
  # The connector, mode, scale and monitor identity must come from the same
  # layout. A hot-unplug during confirmation must not save a different setup.
  snapshot=$(niri msg --json outputs)
  screens=$(display_screen_rows <<< "$snapshot")
  if [[ -n "${1:-}" && "$(display_pick "$1" <<< "$screens" | cut -f3)" != "$2" ]]; then
    core_fail 1 "The screen did not change"
  fi
  keys=$(display_key_rows <<< "$snapshot")
  mkdir -p "$(dirname "$display_outputs")"
  {
    printf '// Your screens, as you kept them in the Core. Written by takumi display; see docs/display.md.\n'
    while IFS=$'\t' read -r name label pct transform x y w h; do
      [[ -n "$name" ]] || continue
      key=$(awk -F '\t' -v n="$name" '$1 == n { print $2 }' <<< "$keys")
      mode=$(awk -F '\t' -v n="$name" '$1 == n { print $3 }' <<< "$keys")
      printf 'output "%s" {\n' "${key:-$name}"
      # A mode only when it is not the screen's own, so a better one a new cable brings is taken.
      [[ -n "$mode" ]] && printf '    mode "%s"\n' "$(display_mode_arg "${mode%@*}" "${mode#*@}")"
      printf '    scale %s\n    transform "%s"\n    position x=%s y=%s\n' \
        "$(display_factor "$pct")" "$(display_transform_word "$transform")" "$x" "$y"
      display_layout "$w"
      printf '}\n'
    done <<< "$screens"
    # A block for a screen that is on, under its port or its name, was just written again; the rest stay.
    [[ -f "$display_outputs" ]] && on=$(cut -f1,2 <<< "$keys" | tr '\t' '\n') awk '
      BEGIN { n = split(ENVIRON["on"], o, "\n"); for (i = 1; i <= n; i++) if (o[i] != "") written[o[i]] = 1 }
      /^output "/ { k = $0; sub(/^output "/, "", k); sub(/" *\{ *$/, "", k); keep = !(k in written); inside = 1 }
      inside && keep { print }
      /^\}/ { inside = 0 }' "$display_outputs"
  } > "$display_outputs.tmp"
  mv "$display_outputs.tmp" "$display_outputs"
  display_vrr || true
  niri msg action load-config-file >/dev/null 2>&1 || true
}

# --- A refresh rate that follows the game ------------------------------------------------------------------------
# A screen that can vary its refresh rate (FreeSync, G-Sync Compatible, Adaptive-Sync) shows a game's frames as
# they come, without tearing or stutter. niri turns it on only while a window its rules mark is on that screen
# (on-demand): the games' rule is in defaults.kdl, so the desktop keeps its steady rate
# (https://github.com/niri-wm/niri/wiki/Configuration:-Outputs, Configuration:-Window-Rules).

# display_vrr_keys: the outputs.kdl names of the screens that are on and can vary their refresh rate.
display_vrr_keys() {
  local can
  can=$(niri msg --json outputs 2>/dev/null | jq -r '.[] | select(.logical != null and .vrr_supported == true) | .name' 2>/dev/null) || return 0
  [[ -n "$can" ]] || return 0
  display_keys | CAN=$can awk -F '\t' 'BEGIN { n = split(ENVIRON["CAN"], c, "\n"); for (i = 1; i <= n; i++) ok[c[i]] = 1 } ($1 in ok) { print $2 }'
}

# display_vrr: each such screen's block in outputs.kdl says on-demand: added to a block that says nothing of it,
# or as a block of its own, which leaves every other setting niri's. A block that says it already, either way, is
# yours and stays. True when the file changed.
display_vrr() {
  local keys key f=$display_outputs changed=1
  keys=$(display_vrr_keys); [[ -n "$keys" ]] || return 1
  mkdir -p "$(dirname "$f")"
  [[ -f "$f" ]] || printf '// Your screens, as you kept them in the Core. Written by takumi display; see docs/display.md.\n' > "$f"
  while IFS= read -r key; do
    [[ -n "$key" ]] || continue
    if grep -qF "output \"$key\" {" "$f"; then
      K=$key awk '
        index($0, "output \"" ENVIRON["K"] "\" {") == 1 { inside = 1; start = NR }
        inside && /variable-refresh-rate/ { has = 1 }
        inside && /^\}/ { inside = 0; if (!has) need = start }
        { line[NR] = $0 }
        END { for (i = 1; i <= NR; i++) { print line[i]; if (i == need) print "    variable-refresh-rate on-demand=true" } exit !need }' "$f" > "$f.tmp" \
        && { mv "$f.tmp" "$f"; changed=0; } || rm -f "$f.tmp"
    else
      printf 'output "%s" {\n    variable-refresh-rate on-demand=true\n}\n' "$key" >> "$f"; changed=0
    fi
  done <<< "$keys"
  return $changed
}

# display_setting <table> <key> <default>: a value from display.toml, a number or a quoted word.
display_setting() {
  local v=""
  [[ -f "$display_config" ]] && v=$(sed -n "/^\[$1\]/,/^\[/s/^$2 *= *\"\{0,1\}\([A-Za-z0-9.]*\).*/\1/p" "$display_config" | head -n 1)
  printf '%s' "${v:-$3}"
}
display_text_size() { display_setting text size 13; }
display_nightlight_mode() { display_setting nightlight mode off; }
# display_save <text size> <night light mode>: display.toml, written whole, so it reads the same
# however it got there (config/takumi/display.toml is this with the defaults).
display_save() {
  mkdir -p "$(dirname "$display_config")"
  {
    printf '# Text size and the night light, as set from the Core. See docs/display.md.\n'
    printf '# Screens (scale, turn, arrangement) are in ~/.config/niri/takumi/outputs.kdl.\n\n'
    printf '[text]\nsize = %s          # 11, 13, 15, 17 or 20; the Core and your apps follow\n\n' "$1"
    printf '[nightlight]\nmode = "%s"       # off | on | schedule: warm from dusk to dawn, on the clock in phase.toml\n' "$2"
  } > "$display_config.tmp"
  mv "$display_config.tmp" "$display_config"
}
# display_clock <dawn|dusk>: the time from phase.toml's schedule, the clock the sky follows.
display_clock() {
  local v=""
  [[ -f "$display_phase" ]] && v=$(sed -n "/^\[schedule\]/,/^\[/s/^$1 *= *\"\([0-9][0-9]:[0-9][0-9]\)\".*/\1/p" "$display_phase" | head -n 1)
  case "$1" in dawn) printf '%s' "${v:-05:30}" ;; *) printf '%s' "${v:-17:30}" ;; esac
}

# display_set_text <size>: the Core's font_size (shell.toml, which the shell watches) and the apps'
# text scale (gsettings; 13 is 1.00). Other lines of shell.toml are kept.
display_set_text() {
  display_save "$1" "$(display_nightlight_mode)"
  mkdir -p "$(dirname "$display_shell")"
  [[ -f "$display_shell" ]] || : > "$display_shell"
  awk -v n="$1" '/^font_size[[:space:]]*=/ { print "font_size = " n; seen = 1; next } { print } END { if (!seen) print "font_size = " n }' \
    "$display_shell" > "$display_shell.tmp"
  mv "$display_shell.tmp" "$display_shell"
  greeter_reading
  command -v gsettings >/dev/null && gsettings set org.gnome.desktop.interface text-scaling-factor "$(awk -v n="$1" 'BEGIN { printf "%.2f", n / 13 }')" 2>/dev/null || true
}

# External monitors' brightness goes over DDC/CI (ddcutil, which needs the i2c-dev module), and slowly: the
# monitors found are kept for ten minutes in $display_run/ddc. display_ddc_displays [--cached]: the numbers
# ddcutil knows them by; --cached never waits on ddcutil (the Palette), it looks again in the background.
# Beside them, $display_run/ddc-names holds "<number><tab><connector>" (DP-1, without its card) for the monitors
# whose DRM connector ddcutil names, so one screen's brightness can be read and set by itself.
display_ddc_detect() {
  command -v ddcutil >/dev/null || return 0
  mkdir -p "$display_run"
  ddcutil detect --brief 2>/dev/null > "$display_run/ddc.out" || true
  awk '/^Display [0-9]+/ { n = $2; print n } /DRM connector:/ && n != "" { c = $NF; sub(/^card[0-9]+-/, "", c); print n "\t" c > names }' \
      names="$display_run/ddc-names.tmp" "$display_run/ddc.out" > "$display_run/ddc.tmp"
  touch "$display_run/ddc-names.tmp"
  mv "$display_run/ddc-names.tmp" "$display_run/ddc-names"; mv "$display_run/ddc.tmp" "$display_run/ddc"; rm -f "$display_run/ddc.out"
}
display_ddc_displays() {
  command -v ddcutil >/dev/null || return 0
  if [[ ! -f "$display_run/ddc" ]]; then
    if [[ "${1:-}" == --cached ]]; then (display_ddc_detect >/dev/null 2>&1 &); return 0; fi
    display_ddc_detect
  elif [[ -n "$(find "$display_run/ddc" -mmin +10 2>/dev/null)" ]]; then (display_ddc_detect >/dev/null 2>&1 &); fi
  cat "$display_run/ddc" 2>/dev/null || true
}
# display_light_read [ddc number]: read the hardware range once, including for a write.
# A monitor can have 50 or 255 levels. A backlight can have as few as seven.
display_light_read() {
  local v
  if [[ -n "${1:-}" ]]; then
    v=$(ddcutil --display "$1" getvcp 10 --brief 2>/dev/null) || return 1
    [[ "$v" =~ ^VCP[[:space:]]+10[[:space:]]+C[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]*$ ]] || return 1
    display_raw=${BASH_REMATCH[1]} display_max=${BASH_REMATCH[2]}
  else
    display_raw=$(brightnessctl get 2>/dev/null) || return 1
    display_max=$(brightnessctl max 2>/dev/null) || return 1
  fi
  [[ "$display_raw" =~ ^[0-9]{1,10}$ && "$display_max" =~ ^[0-9]{1,10}$ ]] || return 1
  display_raw=$((10#$display_raw)) display_max=$((10#$display_max))
  (( display_max > 0 && display_raw <= display_max )) || return 1
  display_light_percent
}
display_light_percent() {
  display_pct=$(( (display_raw * 100 + display_max / 2) / display_max ))
  (( display_raw == 0 || display_pct > 0 )) || display_pct=1
}
# Round once in hardware units. A key press moves at least one level unless already
# at a limit, and dimming never turns a lit screen off. Explicit zero is still zero.
display_light_target() {  # <up|down|percent> [step]
  local delta=$(( (display_max * ${2:-5} + 50) / 100 ))
  (( delta > 0 )) || delta=1
  case "$1" in
    up) display_target=$(( display_raw + delta )) ;;
    down) display_target=$(( display_raw - delta ))
          if (( display_raw == 0 )); then display_target=0; return; fi ;;
    0) display_target=0; return ;;
    *) display_target=$(( (display_max * $1 + 50) / 100 )) ;;
  esac
  (( display_target >= 1 )) || display_target=1
  (( display_target <= display_max )) || display_target=$display_max
}
# The first external monitor's brightness, in percent of its own range.
display_ddc_get() {
  local d=${1:-}
  [[ -n "$d" ]] || d=$(display_ddc_displays | head -n 1)
  if [[ -n "$d" ]] && display_light_read "$d"; then printf '%s' "$display_pct"; fi
}
# display_ddc_for <connector>: the number ddcutil knows the monitor on that connector (DP-1) by, or nothing.
display_ddc_for() {
  display_ddc_displays >/dev/null
  awk -F '\t' -v c="$1" '$2 == c { print $1; exit }' "$display_run/ddc-names" 2>/dev/null || true
}
# display_is_builtin <connector>: the laptop's own screen, whose brightness is the backlight's.
display_is_builtin() { case "$1" in eDP* | LVDS* | DSI*) return 0 ;; *) return 1 ;; esac; }

# The night light is one wlsunset, known by its pid file. It runs on the phase clock, warm from dusk
# to dawn, over half an hour each way. "on" keeps it warm all day: wlsunset refuses two equal
# temperatures, so the day is one kelvin cooler, which no eye sees.
display_nightlight_pid() { cat "$display_run/nightlight.pid" 2>/dev/null || true; }
display_nightlight_running() { local p; p=$(display_nightlight_pid); [[ -n "$p" ]] && kill -0 "$p" 2>/dev/null; }
display_nightlight_stop() {
  local p; p=$(display_nightlight_pid)
  [[ -n "$p" ]] && kill "$p" 2>/dev/null || true
  rm -f "$display_run/nightlight.pid"
}
display_nightlight_start() {  # <on|schedule>
  local high=6500 cmd
  [[ "$1" == on ]] && high=$((display_warm + 1))
  display_nightlight_stop
  mkdir -p "$display_run"
  cmd=(wlsunset -t "$display_warm" -T "$high" -S "$(display_clock dawn)" -s "$(display_clock dusk)" -d 1800)
  command -v setsid >/dev/null && cmd=(setsid "${cmd[@]}")   # its own session, so it outlives the Core
  "${cmd[@]}" </dev/null >/dev/null 2>&1 &
  echo $! > "$display_run/nightlight.pid"
}
