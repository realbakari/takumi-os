#!/usr/bin/env bash
# Everyday jobs on one file (takumi pdf sign, takumi video trim): which file, where what is made from it goes, and
# times as people say them. Sourced by commands, not run; bash 3.2 (the tests use fakes on macOS). See
# docs/documents.md and docs/capture.md.

# files_lower <text>: in lower case.
files_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# files_has_ext <file> <ext...>: true when its name ends in one of them, in any case.
files_has_ext() {
  local l e; l=$(files_lower "$1"); shift
  for e in "$@"; do [[ "$l" == *."$e" ]] && return 0; done
  return 1
}

# files_newest <ext list, as "pdf" or "mp4 mov"> <dir...>: the newest file with one of those endings in the folders
# (not below them), leaving out what Takumi made from another ("(signed)", "(trimmed)", "(small)"). Nothing when
# there is none.
files_newest() {
  local exts=$1 d f newest=""; shift
  for d in "$@"; do
    for f in "$d"/*; do
      [[ -f "$f" ]] || continue
      # shellcheck disable=SC2086 # one ending per word
      files_has_ext "$f" $exts || continue
      case "$f" in *" (signed"*|*" (trimmed"*|*" (small"*) continue ;; esac
      if [[ -z "$newest" || "$f" -nt "$newest" ]]; then newest=$f; fi
    done
  done
  [[ -z "$newest" ]] || printf '%s\n' "$newest"
}

# files_copied <ext list>: the first file copied in Files (Super+C) with one of those endings. Nothing otherwise.
files_copied() {
  local exts=$1 types u
  command -v wl-paste >/dev/null || return 0
  types=$(wl-paste --list-types 2>/dev/null || true)
  grep -qx 'text/uri-list' <<< "$types" || return 0
  while IFS= read -r u; do
    case "$u" in file://*) ;; *) continue ;; esac
    u=${u#file://}; u=${u#localhost}
    u=$(printf '%b' "$(printf '%s' "$u" | sed 's/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
    # shellcheck disable=SC2086 # one ending per word
    if [[ -f "$u" ]] && files_has_ext "$u" $exts; then printf '%s\n' "$u"; return 0; fi
  done <<< "$(wl-paste --no-newline --type text/uri-list 2>/dev/null | tr -d '\r')"
  return 0
}

# files_choose <title> <folder> <filter name> <ext...>: the file chooser (zenity, GTK, so it wears the theme), opening
# in that folder. Prints the path; returns 1 when nothing was chosen, 2 when there is no chooser to open.
files_choose() {
  local title=$1 dir=$2 name=$3 globs="" e; shift 3
  command -v zenity >/dev/null && [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 2
  for e in "$@"; do globs="$globs *.$e *.$(printf '%s' "$e" | tr '[:lower:]' '[:upper:]')"; done
  # In the Core, the Core steps aside for the chooser; its next question brings it back.
  if [[ "${TAKUMI_CORE:-}" == 1 ]]; then qs -c takumi ipc --any-display call core close >/dev/null 2>&1 || true; fi
  zenity --file-selection --title="$title" --filename="$dir/" --file-filter="$name |$globs" 2>/dev/null
}

# files_beside <file> <word> [ext]: where what is made from it goes, next to it and never over anything:
# "contract (signed).pdf", then "contract (signed 2).pdf". With an ext, that ending instead of its own. A folder
# that cannot be written to (a phone, a read-only drive) sends it to Downloads.
files_beside() {
  local d b e out n=2
  d=$(dirname "$1"); b=$(basename "$1"); e=${3:-${b##*.}}; b=${b%.*}
  [[ -w "$d" ]] || { d="$HOME/Downloads"; mkdir -p "$d"; }
  out="$d/$b ($2).$e"
  while [[ -e "$out" ]]; do out="$d/$b ($2 $n).$e"; n=$((n + 1)); done
  printf '%s\n' "$out"
}

# files_show <file>: Files opens on its folder with it selected; without Files, its folder opens. Nothing happens
# without a desktop to open it on.
files_show() {
  [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 0
  if command -v nautilus >/dev/null; then files_detach nautilus --select "$1"
  elif command -v xdg-open >/dev/null; then files_detach xdg-open "$(dirname "$1")"; fi
  return 0
}
# files_open <file>: it opens in the app for its kind.
files_open() {
  [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 0
  command -v xdg-open >/dev/null && files_detach xdg-open "$1"
  return 0
}
files_detach() {
  if command -v setsid >/dev/null; then setsid "$@" </dev/null >/dev/null 2>&1 &
  else "$@" </dev/null >/dev/null 2>&1 & fi
}

# --- Times, as people say them ---

# files_seconds <text>: a moment in a video as seconds (up to three decimals): "12", "0:12", "1:02:03", "1:02.5",
# "90s", "2 min", "1m30s", "1 minute and 30 seconds", "start". Prints "end" for "end" or "the end". Returns 1 for
# anything else.
files_seconds() {
  local t total=0 n u num='([0-9]+(\.[0-9]+)?)' re
  t=$(files_lower "$1" | tr -s ' \t' '  ' | sed 's/^ *//; s/ *$//; s/^at //; s/^from //; s/^the //')
  case "$t" in
    "") return 1 ;;
    start | beginning | begin | "0") echo 0; return 0 ;;
    end | finish) echo end; return 0 ;;
  esac
  if [[ "$t" =~ ^([0-9]+):([0-5][0-9]):([0-5][0-9](\.[0-9]+)?)$ ]]; then
    awk -v h="${BASH_REMATCH[1]}" -v m="${BASH_REMATCH[2]}" -v s="${BASH_REMATCH[3]}" 'BEGIN { printf "%.3f\n", h * 3600 + m * 60 + s }'
    return 0
  fi
  if [[ "$t" =~ ^([0-9]+):([0-5]?[0-9](\.[0-9]+)?)$ ]]; then
    awk -v m="${BASH_REMATCH[1]}" -v s="${BASH_REMATCH[2]}" 'BEGIN { printf "%.3f\n", m * 60 + s }'
    return 0
  fi
  if [[ "$t" =~ ^$num$ ]]; then awk -v s="$t" 'BEGIN { printf "%.3f\n", s }'; return 0; fi
  # Numbers with their units: "1m30s", "1 minute and 30 seconds", "2 min".
  t=$(printf '%s' "$t" | sed 's/,/ /g; s/ and / /g; s/^half a minute/30 seconds/; s/^an* /1 /; s/^hour$/1 hour/; s/^minute$/1 minute/; s/^second$/1 second/; s/ //g')
  re="^${num}(hours|hour|hrs|hr|h|minutes|minute|mins|min|m|seconds|second|secs|sec|s)(.*)$"
  [[ "$t" =~ $re ]] || return 1
  while [[ -n "$t" ]]; do
    [[ "$t" =~ $re ]] || return 1
    n=${BASH_REMATCH[1]}; u=${BASH_REMATCH[3]}; t=${BASH_REMATCH[4]}
    case "$u" in h*) u=3600 ;; m*) u=60 ;; *) u=1 ;; esac
    total=$(awk -v a="$total" -v n="$n" -v u="$u" 'BEGIN { printf "%.3f", a + n * u }')
  done
  printf '%s\n' "$total"
}

# files_range <text> <duration>: a whole stretch said at once, as "<start> <end>" in seconds: "first 30 seconds",
# "last 10 seconds", "0:12 to 1:05", "0:12-1:05", "from 1:00 until the end". Returns 1 when the text is not a
# stretch (a single moment is not).
files_range() {
  local t a b dur=$2
  t=$(files_lower "$1" | tr -s ' \t' '  ' | sed 's/^ *//; s/ *$//; s/^keep //; s/^just //; s/^only //; s/^the //')
  case "$t" in
    first\ * | last\ *)
      a=$(files_seconds "${t#* }") || return 1
      [[ "$a" != end ]] || return 1
      if [[ "$t" == first* ]]; then printf '0 %s\n' "$a"
      else awk -v d="$dur" -v a="$a" 'BEGIN { s = d - a; if (s < 0) s = 0; printf "%.3f %.3f\n", s, d }'; fi
      return 0 ;;
  esac
  t=$(printf '%s' "$t" | sed 's/ until / to /; s/ till / to /; s/ through / to /; s/ - / to /; s/–/ to /')
  if [[ "$t" != *" to "* && "$t" =~ ^[0-9:.]+-[0-9:.]+$ ]]; then t="${t%%-*} to ${t#*-}"; fi
  [[ "$t" == *" to "* ]] || return 1
  a=$(files_seconds "${t%% to *}") || return 1
  b=$(files_seconds "${t#* to }") || return 1
  [[ "$a" != end ]] || return 1
  [[ "$b" != end ]] || b=$dur
  printf '%s %s\n' "$a" "$b"
}

# files_clock <seconds>: as a clock reads it, to the nearest second: "0:12", "2:31", "1:02:03".
files_clock() {
  awk -v s="$1" 'BEGIN {
    t = int(s + 0.5); h = int(t / 3600); m = int((t % 3600) / 60); x = t % 60
    print (h > 0) ? sprintf("%d:%02d:%02d", h, m, x) : sprintf("%d:%02d", m, x) }'
}
