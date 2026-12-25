#!/usr/bin/env bash
# Everyday jobs on one file (takumi pdf sign, takumi video trim): which file, where what is made from it goes, and
# times as people say them. Sourced by commands, not run; bash 3.2 (the tests use fakes on macOS). See
# docs/documents.md and docs/capture.md.

declare -F undo_note >/dev/null || . "$(dirname -- "${BASH_SOURCE[0]}")/undo.sh"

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

# files_pick <mode> <title> <folder> <name> <several> [<type name> <ext…>]: Takumi's own file chooser
# (shell/apps/chooser.qml, the window apps get through the desktop portal), a Quickshell window of its own,
# opening in <folder>. mode is open, save (with <name> filled in) or folder; several is 1 to open more than one
# file. With a type, only files with those extensions (either case) are shown. Prints each path chosen, one a
# line: an existing file to open, a folder, or where to save in a folder that can be written to. Returns 1 when
# nothing was chosen, 2 when there is no chooser to open (no Quickshell, no display, or the window missing).
files_pick() {
  local mode=$1 title=$2 dir=$3 name=$4 several=$5 labels="[]" rules="" qml="" c run p any=1
  shift 5
  for c in "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")/../shell/apps/chooser.qml" /usr/share/takumi/shell/apps/chooser.qml; do
    [[ -f "$c" ]] && { qml=$(cd "$(dirname -- "$c")" && pwd)/chooser.qml; break; }
  done
  [[ -n "$qml" ]] && command -v qs >/dev/null && command -v jq >/dev/null && [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 2
  if (( $# )); then
    labels=$(jq -cn --arg l "$1" '[$l]'); shift
    # The rules the folder reader matches each name against (lib/files.sh's listing): one type, its globs.
    [[ "$mode" == open ]] && rules=$(printf '%s\n' "$@" | jq -Rsc '[[split("\n")[] | select(. != "") | (., ascii_upcase) | [0, "*." + .]] | unique]')
  fi
  [[ -d "$dir" ]] || dir=$HOME
  run=$(mktemp -d "${XDG_RUNTIME_DIR:-/nonexistent}/takumi-choose.XXXXXX" 2>/dev/null || mktemp -d "${TMPDIR:-/tmp}/takumi-choose.XXXXXX") || return 2
  # In the Core, the Core steps aside for the chooser; its next question brings it back.
  if [[ "${TAKUMI_CORE:-}" == 1 ]]; then qs -c takumi ipc --any-display call core close >/dev/null 2>&1 || true; fi
  TAKUMI_FILES_START=$dir TAKUMI_CHOOSER_MODE=$mode TAKUMI_CHOOSER_TITLE=$title TAKUMI_CHOOSER_NAME=$name \
    TAKUMI_CHOOSER_APP="" TAKUMI_CHOOSER_FILTERS=$labels TAKUMI_CHOOSER_RULES=$rules TAKUMI_CHOOSER_FILTER=0 \
    TAKUMI_CHOOSER_MULTIPLE=$several TAKUMI_CHOOSER_RESULT=$run/answer qs -p "$qml" </dev/null >/dev/null 2>&1 || true
  # The answer is a folder and names in it. Only what still holds is printed: a name with no slash or line
  # break, a file that is there to open, a folder that is there, a folder that can be written to for a save.
  while IFS= read -r p; do
    case "$mode" in
      open) [[ -f "$p" ]] || continue ;;
      folder) [[ -d "$p" ]] || continue ;;
      *) [[ -d "${p%/*}/" && -w "${p%/*}/" && ! -d "$p" ]] || continue ;;
    esac
    printf '%s\n' "$p"; any=0
  done < <(jq -r 'def ok: type == "string" and . != "" and . != "." and . != ".." and (test("[/\n\r]") | not);
      (.folder | select(type == "string" and startswith("/")) | rtrimstr("/")) as $f
      | if (.names | type) == "array" then .names[] | select(ok) | "\($f)/\(.)"
        elif .name == "" then (if $f == "" then "/" else $f end)
        else .name | select(ok) | "\($f)/\(.)" end' "$run/answer" 2>/dev/null)
  rm -rf "${run:?}"
  return "$any"
}

# files_choose <title> <folder> <filter name> <ext…>: one file to open, in Takumi's chooser (files_pick).
files_choose() { local title=$1 dir=$2; shift 2; files_pick open "$title" "$dir" "" 0 "$@"; }

# files_beside <file> <word> [ext]: where what is made from it goes, next to it and never over anything:
# "contract (signed).pdf", then "contract (signed 2).pdf". With an ext, that ending instead of its own. A folder
# that cannot be written to (a phone, a read-only drive) sends it to Downloads.
files_beside() {
  local d b e out n=2
  d=$(dirname -- "$1"); b=$(basename -- "$1"); e=${3:-${b##*.}}; b=${b%.*}
  [[ -w "$d" ]] || { d="$HOME/Downloads"; mkdir -p "$d"; }
  out="$d/$b ($2).$e"
  while [[ -e "$out" ]]; do out="$d/$b ($2 $n).$e"; n=$((n + 1)); done
  printf '%s\n' "$out"
}

# All reveals use the same route as a browser download. The launcher honours
# a different file manager if one was chosen. Saving a file also works headless.
files_show() {
  [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 0
  files_detach takumi files --reveal "$1"
}
# files_open <file>: it opens in the app for its kind.
files_open() {
  [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 0
  if [[ -d "$1" ]]; then files_detach takumi files --folders "$1"
  elif command -v xdg-open >/dev/null; then files_detach xdg-open "$1"; fi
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

# --- Files, the window (shell/apps/files.qml, commands/files/*, docs/files.md) ---
# What the window shows and does to a folder, said as JSON a line at a time: a folder's items, the places down
# its side, a file's preview, and copying, moving, renaming and the Trash. Nothing here deletes: what goes, goes
# to the Trash, and every change says where it put things so the window can take it back.

files_state() { printf '%s/takumi/files' "${XDG_STATE_HOME:-$HOME/.local/state}"; }
files_run() { printf '%s/takumi-files' "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"; }
# The home Trash, as the freedesktop.org Trash specification places it
# (https://specifications.freedesktop.org/trash-spec/latest/).
files_trash_dir() { printf '%s/Trash' "${XDG_DATA_HOME:-$HOME/.local/share}"; }

# files_speak: the words a command says to a person (lib/words.sh), read only when there is something to say.
files_speak() { declare -F words >/dev/null || . "$(dirname -- "${BASH_SOURCE[0]}")/words.sh"; }

# files_human <bytes>: a size as people read it, on one scale: 0 bytes, 512 bytes, 14 KB, 3.2 MB, 41 GB.
files_human() {
  declare -F words_size >/dev/null || . "$(dirname -- "${BASH_SOURCE[0]}")/words.sh"
  words_size "$(awk -v b="${1:-0}" 'BEGIN {
    if (b < 1024) { printf "%d %s\n", b, (b == 1 ? "byte" : "bytes"); exit }
    split("KB MB GB TB PB", u, " "); i = 0
    while (b >= 1024 && i < 5) { b /= 1024; i++ }
    if (b < 10) printf "%.1f %s\n", b, u[i]; else printf "%d %s\n", b + 0.5, u[i] }')"
}

# files_mount <path>: the mount point the path is on (df's last column).
files_mount() { df -P "$1" 2>/dev/null | awk 'NR == 2 { print $NF }'; }

# files_bytes <path…>: how much the paths hold on the disk, in bytes (du, in kilobytes, so the same on every
# system). Always a number, and never a failure: what cannot be read, or is not there yet, counts as what du
# could read of it, so a script under set -e is not stopped by one unreadable file.
files_bytes() { { du -sk "$@" 2>/dev/null || true; } | awk '{ s += $1 } END { printf "%.0f\n", s * 1024 }'; }

# files_free_name <folder> <name>: the name, or the first of "name 2.ext", "name 3.ext"… that is free in the
# folder. A folder, or a name whose only dot leads, gets its number at the end: "Photos 2", ".bashrc 2".
files_free_name() {
  local dir=$1 name=$2 stem ext n=2 try
  [[ -e "$dir/$name" || -L "$dir/$name" ]] || { printf '%s\n' "$name"; return 0; }
  stem=$name; ext=""
  if [[ ! -d "$dir/$name" && "$name" == ?*.* && "${name%.*}" != "" ]]; then stem=${name%.*}; ext=.${name##*.}; fi
  [[ "$ext" == "" || "$stem" != ?*.tar ]] || { stem=${stem%.tar}; ext=.tar$ext; }        # one ending of two
  # "notes 2.txt" copied again is "notes 3.txt", not "notes 2 2.txt".
  # But "Track 08" and "Invoice 2024" end in a number of their own: a copy's is one figure, or follows a name that is here too.
  if [[ "$stem" =~ ^(.*[^ ])\ ([1-9][0-9]{0,5})$ && ( ${#BASH_REMATCH[2]} == 1 || -e "$dir/${BASH_REMATCH[1]}$ext" || -L "$dir/${BASH_REMATCH[1]}$ext" ) ]]; then stem=${BASH_REMATCH[1]}; n=$(( BASH_REMATCH[2] + 1 )); fi
  while :; do
    try="$stem $n$ext"
    [[ -e "$dir/$try" || -L "$dir/$try" ]] || { printf '%s\n' "$try"; return 0; }
    n=$((n + 1))
  done
}

# files_name_ok <name>: a name a file can have here: not empty, no slash, not "." or "..", no newline, at most
# 255 bytes.
files_name_ok() {
  local n=$1
  [[ -n "$n" && "$n" != . && "$n" != .. && "$n" != */* && "$n" != *$'\n'* ]] || return 1
  (( $(printf '%s' "$n" | wc -c) <= 255 ))
}

# files_abs <path>: the path made absolute, without following its last part.
files_abs() {
  local d b
  d=$(dirname -- "$1"); b=$(basename -- "$1")
  d=$(cd -- "$d" 2>/dev/null && pwd -P) || return 1
  if [[ "$d" == / ]]; then printf '/%s\n' "$b"; else printf '%s/%s\n' "$d" "$b"; fi
}

# files_json_line <key=value…>: one JSON object, every value a string except those written key:=<json>.
files_json_line() {
  local args=() a k
  for a in "$@"; do
    if [[ "$a" == *:=* ]]; then k=${a%%:=*}; args+=(--argjson "$k" "${a#*:=}")
    else k=${a%%=*}; args+=(--arg "$k" "${a#*=}"); fi
  done
  jq -cn ${args[@]+"${args[@]}"} '$ARGS.named'
}

# files_python <mode> <args…>: the part of Files written in Python: a folder's items (list), the same again
# whenever it changes (watch), and a file's preview (peek). Python reads a folder of ten thousand names in a
# blink and writes JSON for any name a file system allows.
files_python() {
  command -v python3 >/dev/null || { echo "Files needs python3" >&2; return 1; }
  TAKUMI_FILES_WHAT="$(dirname -- "${BASH_SOURCE[0]}")/files/what.py" python3 -I - "$@" <<'PY'
import json, os, stat, sys, time, subprocess, hashlib, shutil
import importlib.util
sys.dont_write_bytecode = True
try:      # what a file truly is, from its contents (lib/files/what.py); without it the name is all there is to go by
    _spec = importlib.util.spec_from_file_location("what", os.environ["TAKUMI_FILES_WHAT"])
    what = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(what)
except (OSError, KeyError): what = None

KINDS = {
    "picture": "png jpg jpeg gif webp bmp tif tiff svg heic heif avif jxl ico raw cr2 nef arw dng psd xcf kra",
    "video":   "mp4 mkv webm mov avi m4v mpg mpeg ogv 3gp wmv flv",
    "audio":   "mp3 flac ogg oga opus wav m4a aac wma aiff aif mid midi",
    "pdf":     "pdf",
    "text":    "txt md markdown rst org log csv tsv json toml yaml yml ini conf cfg xml html htm css js mjs ts tsx jsx "
               "py sh bash zsh fish c h cc cpp hpp rs go java kt swift rb php pl lua sql qml kdl nix tex srt vtt diff patch desktop",
    "document": "doc docx odt rtf pages epub",
    "sheet":   "xls xlsx ods numbers",
    "slides":  "ppt pptx odp key",
    "archive": "zip tar gz tgz bz2 xz zst 7z rar iso img dmg deb rpm pkg",
    "app":     "appimage flatpakref exe msi apk",
}
BY_EXT = {e: k for k, v in KINDS.items() for e in v.split()}

# Languages, the way GitHub's Linguist names them (https://github.com/github-linguist/linguist, MIT): by ending
# or whole name, each with Linguist's colour and its type. "p" programming, "m" markup, "d" data, "t" prose.
# The colour is only ever drawn in the language's own mark; a short mark is what the grid's sheet carries.
LANGS = [
    # name            colour     type mark    endings, and whole names
    ("Python",       "#3572A5", "p", "py",   "py pyw pyi", "SConstruct"),
    ("JavaScript",   "#f1e05a", "p", "js",   "js mjs cjs", ""),
    ("TypeScript",   "#3178c6", "p", "ts",   "ts mts cts", ""),
    ("TSX",          "#3178c6", "p", "tsx",  "tsx", ""),
    ("JSX",          "#f1e05a", "p", "jsx",  "jsx", ""),
    ("Rust",         "#dea584", "p", "rs",   "rs", ""),
    ("Go",           "#00ADD8", "p", "go",   "go", ""),
    ("C",            "#555555", "p", "c",    "c h", ""),
    ("C++",          "#f34b7d", "p", "c++",  "cc cpp cxx hpp hh hxx", ""),
    ("C#",           "#178600", "p", "c#",   "cs", ""),
    ("Objective-C",  "#438eff", "p", "m",    "m mm", ""),
    ("Java",         "#b07219", "p", "java", "java", ""),
    ("Kotlin",       "#A97BFF", "p", "kt",   "kt kts", ""),
    ("Scala",        "#c22d40", "p", "sc",   "scala", ""),
    ("Groovy",       "#4298b8", "p", "gy",   "groovy gradle", ""),
    ("Swift",        "#F05138", "p", "sw",   "swift", ""),
    ("Dart",         "#00B4AB", "p", "dart", "dart", ""),
    ("Ruby",         "#701516", "p", "rb",   "rb rake gemspec", "Gemfile Rakefile"),
    ("PHP",          "#4F5D95", "p", "php",  "php", ""),
    ("Perl",         "#0298c3", "p", "pl",   "pl pm", ""),
    ("Lua",          "#000080", "p", "lua",  "lua", ""),
    ("Shell",        "#89e051", "p", "sh",   "sh bash zsh ksh", "PKGBUILD .bashrc .zshrc .profile .bash_profile"),
    ("Fish",         "#4aae47", "p", "fish", "fish", ""),
    ("PowerShell",   "#012456", "p", "ps",   "ps1 psm1", ""),
    ("Batchfile",    "#C1F12E", "p", "bat",  "bat cmd", ""),
    ("Haskell",      "#5e5086", "p", "hs",   "hs", ""),
    ("OCaml",        "#ef7a08", "p", "ml",   "ml mli", ""),
    ("F#",           "#b845fc", "p", "f#",   "fs fsx", ""),
    ("Elixir",       "#6e4a7e", "p", "ex",   "ex exs", ""),
    ("Erlang",       "#B83998", "p", "erl",  "erl hrl", ""),
    ("Clojure",      "#db5855", "p", "clj",  "clj cljs cljc edn", ""),
    ("Emacs Lisp",   "#c065db", "p", "el",   "el", ".emacs"),
    ("Vim Script",   "#199f4b", "p", "vim",  "vim", ".vimrc"),
    ("Zig",          "#ec915c", "p", "zig",  "zig", ""),
    ("Nim",          "#ffc200", "p", "nim",  "nim", ""),
    ("Julia",        "#a270ba", "p", "jl",   "jl", ""),
    ("R",            "#198CE7", "p", "r",    "r", ""),
    ("Nix",          "#7e7eff", "p", "nix",  "nix", ""),
    ("QML",          "#44a51c", "p", "qml",  "qml", "qmldir"),
    ("GLSL",         "#5686a5", "p", "glsl", "glsl frag vert", ""),
    ("Assembly",     "#6E4C13", "p", "asm",  "asm s", ""),
    ("Solidity",     "#AA6746", "p", "sol",  "sol", ""),
    ("SQL",          "#e38c00", "d", "sql",  "sql", ""),
    ("Makefile",     "#427819", "p", "make", "mk mak", "Makefile GNUmakefile makefile"),
    ("CMake",        "#DA3434", "p", "cm",   "cmake", "CMakeLists.txt"),
    ("Dockerfile",   "#384d54", "p", "dock", "dockerfile", "Dockerfile Containerfile"),
    ("Jupyter Notebook", "#DA5B0B", "m", "nb", "ipynb", ""),
    ("HTML",         "#e34c26", "m", "html", "html htm xhtml", ""),
    ("CSS",          "#663399", "m", "css",  "css", ""),
    ("SCSS",         "#c6538c", "m", "scss", "scss", ""),
    ("Vue",          "#41b883", "m", "vue",  "vue", ""),
    ("Svelte",       "#ff3e00", "m", "sv",   "svelte", ""),
    ("TeX",          "#3D6117", "m", "tex",  "tex sty cls", ""),
    ("XML",          "#0060ac", "d", "xml",  "xml plist xsd", ""),
    ("JSON",         "#292929", "d", "json", "json jsonc geojson", ""),
    ("YAML",         "#cb171e", "d", "yml",  "yml yaml", ""),
    ("TOML",         "#9c4221", "d", "toml", "toml", "Cargo.lock"),
    ("INI",          "#d1dbe0", "d", "ini",  "ini cfg", ""),
    ("GraphQL",      "#e10098", "d", "gql",  "graphql gql", ""),
    ("CSV",          "#237346", "d", "csv",  "csv tsv", ""),
    ("Markdown",     "#083fa1", "t", "md",   "md markdown", ""),
    ("reStructuredText", "#141414", "t", "rst", "rst", ""),
]
LANG_EXT, LANG_NAME = {}, {}
for _l in LANGS:
    for _e in _l[4].split(): LANG_EXT.setdefault(_e, _l)
    for _n in _l[5].split(): LANG_NAME[_n] = _l

def lang_of(name):
    if name in LANG_NAME: return LANG_NAME[name]
    low = name.lower()
    ext = low.rsplit(".", 1)[1] if "." in low[1:] else ""
    return LANG_EXT.get(ext)

SHEBANG = {"sh": "Shell", "bash": "Shell", "zsh": "Shell", "ksh": "Shell", "dash": "Shell", "fish": "Fish", "python": "Python", "node": "JavaScript",
           "perl": "Perl", "ruby": "Ruby", "lua": "Lua", "php": "PHP", "Rscript": "R", "make": "Makefile"}
def tongue(path, t):
    # The language of a text whose name says none: a script's first line, its form, else Magika where it is installed.
    if t["type"] == "script":
        with open(path, "rb") as f: line = f.readline(200).decode("utf-8", "replace")[2:].split()
        said = [os.path.basename(w) for w in line if not w.startswith("-")]
        word = said[1] if len(said) > 1 and said[0] == "env" else said[0] if said else ""
        lang = SHEBANG.get(word) or SHEBANG.get(word.rstrip("0123456789."))
    else: lang = {"html": "HTML", "xml": "XML", "json": "JSON"}.get(t["type"]) or (what.spoken(path) if t["type"] == "text" else None)
    return next((l for l in LANGS if l[0] == lang), None)

def far(folder):
    # A folder on another computer, where every file read is a wait.
    try:
        with open("/proc/self/mounts", encoding="utf-8", errors="replace") as f: rows = [l.split()[1:3] for l in f]
    except OSError: return False
    here = os.path.realpath(folder) + "/"
    on = [(m.replace("\\040", " ").rstrip("/") + "/", t) for m, t in rows]
    best = max((r for r in on if here.startswith(r[0])), key=lambda r: len(r[0]), default=("", ""))
    return best[1].startswith(("fuse", "nfs", "cifs", "smb", "9p", "ceph", "afs")) and best[1] != "fuseblk"

# What the files with a name that says nothing are, read once each while they stay as they were.
KNOWN, MOST = {}, 300
def nameless(path, st):
    key = (st.st_dev, st.st_ino, st.st_mtime_ns, st.st_size)
    if key not in KNOWN:
        if len(KNOWN) > 5000: KNOWN.clear()
        t = what.look(path, deep=True); KNOWN[key] = t["kind"] if t else "other"
    return KNOWN[key]

def with_lang(item, name):
    # A file in a language says which, its colour and its mark; programming and markup are code, prose text.
    l = lang_of(name)
    if not l or item["kind"] in ("folder", "link"): return item
    item["lang"], item["tint"], item["mark"], item["code"] = l[0], l[1], l[3], l[2]
    if item["kind"] in ("text", "program", "other"): item["kind"] = "text" if l[2] == "t" else "code"
    return item

def kind_of(name, mode):
    if stat.S_ISDIR(mode): return "folder"
    low = name.lower()
    for double in (".tar.gz", ".tar.xz", ".tar.zst", ".tar.bz2"):
        if low.endswith(double): return "archive"
    ext = low.rsplit(".", 1)[1] if "." in low[1:] else ""
    if ext in BY_EXT: return BY_EXT[ext]
    if mode & 0o111 and stat.S_ISREG(mode): return "program"
    return "other"

def hidden_names(folder):
    # A folder's own .hidden file names more it keeps out of sight, one a line (GTK's convention).
    try:
        with open(os.path.join(folder, ".hidden"), encoding="utf-8", errors="replace") as f:
            return {l.rstrip("\n") for l in f if l.strip()}
    except OSError:
        return set()

def disk_of(folder):
    try:
        v = os.statvfs(folder)
    except OSError:
        return None
    mount = os.path.realpath(folder)
    while not os.path.ismount(mount):
        mount = os.path.dirname(mount)
    return {"size": v.f_blocks * v.f_frsize, "free": v.f_bavail * v.f_frsize, "mount": mount}

def entries(folder):
    out = []
    with os.scandir(folder) as it:
        for e in it:
            link = e.is_symlink()
            try:
                st = e.stat(follow_symlinks=True); broken = False
            except OSError:
                st = e.stat(follow_symlinks=False); broken = True
            out.append((e, st, link, broken))
    return out

# The portal supplies each format's alternatives. Match once per snapshot so
# switching the format in the chooser never restarts the watcher or reads a file.
rules = json.loads(os.environ.get("TAKUMI_CHOOSER_RULES") or "[]")
if rules:
    from fnmatch import fnmatchcase
    want_mime = any(kind == 1 for group in rules for kind, _ in group)
    if want_mime:
        try:
            from gi.repository import Gio
            def mime_for(name):
                content, _ = Gio.content_type_guess(name, None)
                return Gio.content_type_get_mime_type(content) or ""
        except ImportError:
            import mimetypes
            def mime_for(name):
                return mimetypes.guess_type(name)[0] or ""

    def matches(name):
        mime = mime_for(name) if want_mime else ""
        return [i for i, group in enumerate(rules)
                if any(fnmatchcase(mime if kind == 1 else name, pattern) for kind, pattern in group)]

def listing(folder):
    folder = os.path.abspath(folder)
    items, hide = [], hidden_names(folder)
    read = 0 if what is None or far(folder) else MOST
    for e, st, link, broken in entries(folder):
        k = "link" if broken else kind_of(e.name, st.st_mode)
        if k == "other" and read > 0 and stat.S_ISREG(st.st_mode) and st.st_size and not lang_of(e.name):
            read -= 1; k = nameless(e.path, st)
        item = {"name": e.name, "kind": k, "size": 0 if k == "folder" else st.st_size,
                "modified": int(st.st_mtime), "hidden": e.name.startswith(".") or e.name in hide,
                "link": link}
        with_lang(item, e.name)
        if k == "folder":
            try: item["count"] = sum(1 for n in os.listdir(e.path) if not n.startswith("."))
            except OSError: item["count"] = None
        elif rules:
            item["filters"] = matches(e.name)
        items.append(item)
    items.sort(key=lambda i: (i["kind"] != "folder", i["name"].casefold()))
    parent = os.path.dirname(folder) if folder != "/" else ""
    return {"folder": folder, "name": os.path.basename(folder) or "/", "parent": parent,
            "writable": os.access(folder, os.W_OK), "disk": disk_of(folder), "items": items,
            "read": int(time.time())}

def say(j):
    # A name in an old encoding is no text: its own letters are shown as "?", and the rest of the folder still opens.
    sys.stdout.reconfigure(errors="replace")
    sys.stdout.write(json.dumps(j, ensure_ascii=False, separators=(",", ":")) + "\n"); sys.stdout.flush()

def signature(folder):
    st = os.stat(folder)
    return (st.st_mtime_ns, tuple(sorted((e.name, s.st_mtime_ns, s.st_size) for e, s, _, _ in entries(folder))))

def watch(folder, every):
    # Said once at the start and again each time something in the folder changes; read every second.
    folder, ppid, last = os.path.abspath(folder), os.getppid(), None
    while True:
        try:
            sig = signature(folder)
            if sig != last:
                last = sig; say(listing(folder))
        except FileNotFoundError:
            say({"event": "gone", "folder": folder}); return 0
        except PermissionError:
            say({"event": "refused", "folder": folder}); return 0
        time.sleep(every)
        if os.getppid() != ppid: return 0   # whoever asked has gone

def cache_for(path, word):
    st = os.stat(path)
    key = hashlib.sha1(("%s|%d|%d|%s" % (path, st.st_mtime_ns, st.st_size, word)).encode()).hexdigest()[:20]
    d = os.environ["TAKUMI_FILES_RUN"] + "/peek"
    os.makedirs(d, mode=0o700, exist_ok=True)
    return d + "/" + key + ".png"

def run(cmd):
    try: return subprocess.run(cmd, capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.TimeoutExpired): return None

def pixels(path):
    """A picture's width and height from its first bytes, without unpacking it; None for a format not known here."""
    with open(path, "rb") as f:
        b = f.read(32)
        if b[:8] == b"\x89PNG\r\n\x1a\n": return int.from_bytes(b[16:20], "big"), int.from_bytes(b[20:24], "big")
        if b[:4] == b"GIF8": return int.from_bytes(b[6:8], "little"), int.from_bytes(b[8:10], "little")
        if b[:4] == b"RIFF" and b[8:16] == b"WEBPVP8X": return 1 + int.from_bytes(b[24:27], "little"), 1 + int.from_bytes(b[27:30], "little")
        if b[:2] != b"\xff\xd8": return None
        f.seek(2)
        for _ in range(200):                      # a JPEG's parts, until the one that says its size
            m = f.read(4)
            if len(m) < 4 or m[0] != 0xff: return None
            n = int.from_bytes(m[2:4], "big")
            if 0xc0 <= m[1] <= 0xcf and m[1] not in (0xc4, 0xc8, 0xcc):
                s = f.read(5); return int.from_bytes(s[3:5], "big"), int.from_bytes(s[1:3], "big")
            f.seek(n - 2, 1)
    return None

def peek(path):
    path = os.path.abspath(path)
    st = os.stat(path)
    k = kind_of(os.path.basename(path), st.st_mode)
    out = with_lang({"path": path, "kind": k, "size": st.st_size, "modified": int(st.st_mtime)}, os.path.basename(path))
    k = out["kind"]
    truth = what.judge(path) if what and stat.S_ISREG(st.st_mode) else None
    if truth:
        out["truth"] = truth
        if truth["wrong"] or k in ("other", "program") and truth["type"]:
            k = out["kind"] = truth["kind"] if k != "program" or truth["type"] != "script" else k
            for w in ("lang", "tint", "mark", "code") if truth["wrong"] else (): out.pop(w, None)
            if truth["kind"] == "text" and (not truth["wrong"] or truth["type"] != "text"):
                l = tongue(path, truth)
                if l: out.update(lang=l[0], tint=l[1], mark=l[3], code=l[2], kind="text" if l[2] == "t" else "code"); k = out["kind"]
    if k == "folder":
        names = os.listdir(path)
        out["count"] = sum(1 for n in names if not n.startswith("."))
        out["names"] = sorted((n for n in names if not n.startswith(".")), key=str.casefold)[:12]
        return out
    if k == "pdf":
        info = run(["pdfinfo", path]) if shutil.which("pdfinfo") else None
        if info and info.returncode == 0:
            for l in info.stdout.splitlines():
                if l.startswith("Pages:"): out["pages"] = int(l.split()[1])
                if l.startswith("Title:") and l[6:].strip(): out["title"] = l[6:].strip()
        if shutil.which("pdftoppm"):
            png = cache_for(path, "pdf")
            if not os.path.exists(png):
                r = run(["pdftoppm", "-f", "1", "-l", "1", "-png", "-singlefile", "-scale-to", "1400", path, png[:-4]])
            if os.path.exists(png): out["image"] = png
        return out
    if k in ("video", "audio") and shutil.which("ffprobe"):
        r = run(["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", path])
        try: j = json.loads(r.stdout) if r else {}
        except ValueError: j = {}
        fmt = j.get("format", {})
        if fmt.get("duration"): out["seconds"] = float(fmt["duration"])
        tags = {k2.lower(): v for k2, v in (fmt.get("tags") or {}).items()}
        for t in ("title", "artist", "album"):
            if tags.get(t): out[t] = tags[t]
        for s in j.get("streams", []):
            if s.get("codec_type") == "video" and s.get("width") and k == "video":
                out["width"], out["height"] = s["width"], s["height"]; break
        if k == "video" and shutil.which("ffmpeg"):
            png = cache_for(path, "frame")
            if not os.path.exists(png):
                at = "%.2f" % (out.get("seconds", 0) * 0.1)
                run(["ffmpeg", "-v", "error", "-ss", at, "-i", path, "-frames:v", "1", "-vf", "scale=1280:-2", "-y", png])
            if os.path.exists(png): out["image"] = png
        return out
    if k == "archive":
        return inside(path, out)
    if k == "picture":
        got = pixels(path)
        if got and got[0] and got[1]: out["width"], out["height"] = got
        return out
    if k in ("text", "code", "other", "program") and st.st_size >= 0:
        with open(path, "rb") as f: head = f.read(16384)
        if b"\0" in head:
            if k in ("text", "code"): out["binary"] = True
            return out
        text = head.decode("utf-8", errors="replace")
        if k != "code": out["kind"] = "text"
        out["text"] = text if len(head) < 16384 else text[:text.rfind("\n") + 1 or len(text)]
        out["whole"] = st.st_size <= 16384
        out["lines"] = text.count("\n") + (0 if text.endswith("\n") or not text else 1) if out["whole"] else None
        return out
    return out

def found(root, words, most, hidden):
    # Paths a finder (fd or find) gives, NUL apart, on fd 3: each whose name holds every word, in any case and
    # order, said as it comes, with the folder it is in under root ("" for root itself). Hidden ones (a dot, or
    # named in their folder's .hidden) are left out unless asked for. At most `most`; one more makes "more".
    root, want = os.path.abspath(root), [w for w in words.casefold().split() if w]
    count, more, buf, hides = 0, False, b"", {}
    def hidden_by(path):
        rel = os.path.relpath(path, root).split(os.sep)
        if any(p.startswith(".") for p in rel): return True
        d = os.path.dirname(path)
        if d not in hides: hides[d] = hidden_names(d)
        return os.path.basename(path) in hides[d]
    def take(raw):
        nonlocal count, more
        path = os.path.normpath(os.fsdecode(raw))
        if not path.startswith(root + os.sep if root != "/" else "/") or path == root: return True
        name = os.path.basename(path)
        if not all(w in name.casefold() for w in want): return True
        if not hidden and hidden_by(path): return True
        if count >= most: more = True; return False
        try:
            try: st, broken = os.stat(path), False
            except OSError: st, broken = os.lstat(path), True
        except OSError:
            return True
        k = "link" if broken else kind_of(name, st.st_mode)
        where = os.path.relpath(os.path.dirname(path), root)
        item = {"event": "found", "name": name, "path": path, "within": "" if where == "." else where, "kind": k,
                "size": 0 if k == "folder" else st.st_size, "modified": int(st.st_mtime), "hidden": hidden_by(path)}
        try: say(with_lang(item, name))
        except UnicodeEncodeError: return True
        count += 1
        return True
    going, src = True, os.fdopen(3, "rb", buffering=0)   # stdin is this program; the paths come on fd 3
    while going:
        chunk = src.read(65536)
        if not chunk: break
        buf += chunk
        *whole, buf = buf.split(b"\0")
        for raw in whole:
            if raw and not take(raw): going = False; break
    if going and buf: take(buf)
    say({"event": "done", "folder": root, "words": words, "count": count, "more": more})

def inside(path, out):
    # What an archive holds, read by bsdtar without taking anything out: its first names with their sizes, how
    # many files and folders, and how much they come to once out. bsdtar -tv says a line an entry, as ls -l does:
    # mode, links, owner, group, size, month, day, time or year, then the name ("a -> b" for a link).
    if not shutil.which("bsdtar"): out["inside"] = "nobsdtar"; return out
    r = run(["bsdtar", "-tvf", path])
    if r is None or r.returncode != 0: out["inside"] = "unreadable"; return out
    names, files, folders, total = [], 0, 0, 0
    for l in r.stdout.splitlines():
        f = l.split(None, 8)
        if len(f) < 9: continue
        folder = f[0].startswith("d")
        name = f[8].split(" -> ")[0] if f[0].startswith("l") else f[8]
        name = name.split(" link to ")[0].rstrip("/")
        size = int(f[4]) if f[4].isdigit() else 0
        if folder: folders += 1
        else: files += 1; total += size
        if len(names) < 200: names.append({"name": name, "size": size, "folder": folder})
    out.update({"inside": "read", "entries": names, "files": files, "folders": folders, "bytes": total,
                "whole": len(names) == files + folders})
    return out

mode = sys.argv[1]
try:
    if mode == "found": found(sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5] == "yes")
    elif mode == "list": say(listing(sys.argv[2]))
    elif mode == "watch": sys.exit(watch(sys.argv[2], float(os.environ.get("TAKUMI_FILES_EVERY", "1"))))
    elif mode == "peek": say(peek(sys.argv[2]))
    elif mode == "what":
        for p in sys.argv[2:]:
            st = os.stat(p); d = stat.S_ISDIR(st.st_mode)
            t = what.judge(p, os.path.basename(os.path.abspath(p))) if what and not d else None
            if t and t["type"] in ("text", "script", "html", "xml", "json") and not lang_of(os.path.basename(p)):
                l = tongue(p, t)
                if l: t["lang"] = l[0]
            say({"path": os.path.abspath(p), "folder": d, "empty": not d and st.st_size == 0, "truth": t})
except FileNotFoundError:
    sys.stderr.write("There is no %s\n" % sys.argv[2]); sys.exit(4)
except NotADirectoryError:
    sys.stderr.write("%s is not a folder\n" % sys.argv[2]); sys.exit(2)
except PermissionError:
    sys.stderr.write("%s cannot be read\n" % sys.argv[2]); sys.exit(3)
except (BrokenPipeError, KeyboardInterrupt):
    sys.exit(0)
PY
}

files_list() { files_python list "$1"; }
files_watch() { files_python watch "$1"; }
files_what() { files_python what "$@"; }
# files_judged <file>: what its contents say against its name, in words, and nothing when they agree. Sets files_true
# (its true MIME type) for a file under a wrong name, and files_risky=yes for a program under a name that hides it.
files_judged() {
  local j name what says
  files_true="" files_risky=no files_said=""
  [[ -f "$1" ]] || return 0
  j=$(files_what "$1" 2>/dev/null) && [[ -n "$j" ]] || return 0
  [[ "$(jq -r '.truth | (.wrong // false) or (.risky // false)' <<< "$j")" == true ]] || return 0
  name=$(basename -- "$1"); files_speak
  what=$(jq -r '.truth.name' <<< "$j"); says=$(jq -r '.truth.says' <<< "$j")
  files_true=$(jq -r '.truth.mime // ""' <<< "$j")
  [[ "$(jq -r .truth.risky <<< "$j")" != true ]] || files_risky=yes
  [[ -z "$what" ]] || what=$(words "$what")
  if [[ -n "$says" ]]; then words -v files_said "{name} is not {ext}. Its contents: {what}" name="$name" ext="$says" what="$what"
  else words -v files_said "{name} is a program with a name made to hide it" name="$name"; fi
}
files_peek() { TAKUMI_FILES_RUN=$(files_run) files_python peek "$1"; }

# files_finder <folder> <word> <hidden: yes|no>: every path below the folder whose name holds the word, in any
# case, NUL apart, as they are found: by fd (https://github.com/sharkdp/fd) where it is installed, which Takumi
# ships, else by find. Neither leaves the folder's disk; .gitignore is not followed, so both find the same.
# TAKUMI_FILES_FINDER=find uses find (the tests).
files_finder() {
  local root=$1 w=$2 hidden=$3 fd="" pat
  if [[ "${TAKUMI_FILES_FINDER:-}" != find ]]; then
    for fd in fd fdfind ""; do
      [[ -n "$fd" ]] || break
      # Debian's fd is another program (fdclone); sharkdp's fd says "fd 10.2.0".
      case "$("$fd" --version 2>/dev/null)" in "fd "* | "fdfind "*) break ;; esac
    done
  fi
  if [[ -n "$fd" ]]; then
    local a=(-0 --fixed-strings --ignore-case --no-ignore --one-file-system)
    [[ "$hidden" == yes ]] && a+=(--hidden)
    "$fd" "${a[@]}" -- "$w" "$root" 2>/dev/null
  else
    # A word's * ? [ and \ are themselves, not a pattern.
    pat=$(printf '%s' "$w" | sed 's/[][*?\\]/\\&/g')
    # -H: a folder reached through a link is looked in, and what is found keeps the link's path.
    if [[ "$hidden" == yes ]]; then find -H "$root" -xdev -mindepth 1 -iname "*$pat*" -print0 2>/dev/null
    else find -H "$root" -xdev -mindepth 1 -name '.*' -prune -o -iname "*$pat*" -print0 2>/dev/null; fi
  fi
  return 0
}

# files_find <folder> <words> <hidden: yes|no> <most>: the names below the folder holding every word, as JSON
# lines while they are found: {"event":"found","name","path","within","kind","size","modified","hidden",…}, "within"
# the folder it is in under the one searched; then {"event":"done","folder","words","count","more"}. The finder
# looks for the longest word; the rest are checked in Python. It stops at most; "more" says there were others.
files_find() {
  local root=$1 words=$2 hidden=$3 most=$4 w longest="" ws=()
  # Words typed with a Japanese input are split by an ideographic space (U+3000), or by a no-break space
  # (U+00A0); both are spaces here, as they are to Python's split. Byte escapes, for bash 3.2.
  words=${words//$'\xe3\x80\x80'/ }; words=${words//$'\xc2\xa0'/ }
  read -r -a ws <<< "$words"
  for w in ${ws[@]+"${ws[@]}"}; do if (( ${#w} > ${#longest} )); then longest=$w; fi; done
  [[ -n "$longest" ]] || return 2
  files_python found "$root" "$words" "$most" "$hidden" 3< <(files_finder "$root" "$longest" "$hidden")
}

# files_places: what runs down the window's side, as one JSON object: the folders everyone has (Home, then the
# ones user-dirs names, in that order), the folders you or Takumi kept (GTK's bookmarks: the cloud folders are
# there), the drives plugged in (takumi drive --json), the Trash with how much is in it, and this computer's disk.
files_places() {
  local out="" p name k path label t files n
  add() { out+=$(files_json_line "$@")$'\n'; }
  add name="Home" path="$HOME" kind=home
  for k in DESKTOP DOCUMENTS DOWNLOAD PICTURES MUSIC VIDEOS; do
    p=""
    command -v xdg-user-dir >/dev/null && p=$(xdg-user-dir "$k" 2>/dev/null || true)
    if [[ -z "$p" || "$p" == "$HOME" || "$p" == "$HOME/" ]]; then
      case $k in DESKTOP) p=$HOME/Desktop ;; DOCUMENTS) p=$HOME/Documents ;; DOWNLOAD) p=$HOME/Downloads ;;
        PICTURES) p=$HOME/Pictures ;; MUSIC) p=$HOME/Music ;; VIDEOS) p=$HOME/Videos ;; esac
    fi
    [[ -d "$p" ]] || continue
    case $k in DESKTOP) t=desktop ;; DOCUMENTS) t=documents ;; DOWNLOAD) t=downloads ;; PICTURES) t=pictures ;; MUSIC) t=music ;; VIDEOS) t=videos ;; esac
    add name="$(basename -- "$p")" path="$p" kind="$t"
  done
  if [[ -f "$HOME/.config/gtk-3.0/bookmarks" ]]; then
    while IFS= read -r line; do
      [[ "$line" == file://* ]] || continue
      path=${line%% *}; label=""; [[ "$line" == *" "* ]] && label=${line#* }
      path=${path#file://}
      path=$(printf '%b' "$(printf '%s' "$path" | sed 's/\\/\\\\/g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
      [[ -d "$path" ]] || continue
      [[ -n "$label" ]] || label=$(basename -- "$path")
      add name="$label" path="$path" kind=kept
    done < "$HOME/.config/gtk-3.0/bookmarks"
  fi
  files=$(files_trash_dir)/files; n=0
  [[ -d "$files" ]] && n=$(find "$files" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -d ' ')
  local trash; trash=$(files_json_line path="$files" count:="$n")
  local drives="[]" d
  if d=$(takumi drive --json 2>/dev/null) && [[ -n "$d" ]]; then drives=$(jq -cs '.' <<< "$d" 2>/dev/null || echo "[]"); fi
  local disk; disk=$(df -Pk "$HOME" 2>/dev/null | awk 'NR == 2 { printf "{\"size\":%.0f,\"free\":%.0f,\"mount\":\"%s\"}", $2 * 1024, $4 * 1024, $NF }')
  [[ -n "$disk" ]] || disk=null
  # The acts other parts of Takumi set up as right-click scripts (lib/share.sh share_script): Files offers each
  # one that is there, in its own menu, running the same command.
  local sends="" s
  for s in "Send to…" "Send to phone" "Make smaller to send" "Write to a USB stick"; do
    [[ -x "$HOME/.local/share/nautilus/scripts/$s" ]] && sends+="$s"$'\n'
  done
  sends=$(printf '%s' "$sends" | jq -Rcs 'split("\n") | map(select(. != ""))')
  printf '%s' "$out" | jq -cs --argjson trash "$trash" --argjson drives "$drives" --argjson disk "$disk" --argjson sends "$sends" \
    '{places: ., trash: $trash, drives: $drives, disk: $disk, sends: $sends}'
}

# files_open_app <path…>: each opens in the app chosen for its kind (gio, else xdg-open). A folder opens in
# Files itself, whichever app is the file manager, so it never sends you round in a circle.
files_open_app() {
  local p mime app refused=0
  for p in "$@"; do
    if [[ -d "$p" ]]; then takumi files "$p" >/dev/null; continue; fi
    # A blank document may have no association at all. Only inspect
    # zero-byte regular files so opening a batch stays cheap.
    if [[ -f "$p" && ! -s "$p" ]] && command -v gio >/dev/null; then
      p=$(files_abs "$p") || return 4
      mime=$(files_mime "$p")
      case "$mime" in
        inode/x-empty|application/x-empty)
          app=$(files_default "$mime")
          if [[ -n "$app" ]]; then files_open_with "$app" "$p"; continue; fi ;;
      esac
    fi
    # A name that says one thing and contents that are another (lib/files/what.py): the app for what it is, not for
    # what it is called. A program that hides behind an innocent name is not opened at all, unless with an app you name.
    files_judged "$p"
    if [[ $files_risky == yes ]]; then
      printf '%s. ' "$files_said" >&2; words "It was not opened; Open with still opens it" >&2; refused=5; continue
    elif [[ -n "$files_true" ]] && command -v gio >/dev/null; then
      p=$(files_abs "$p") || return 4
      app=$(files_default "$files_true")
      if [[ -n "$app" ]] && apps_path "$app" >/dev/null; then files_open_with "$app" "$p"; continue; fi
    fi
    if command -v gio >/dev/null; then files_detach gio open "$p"
    elif command -v xdg-open >/dev/null; then files_detach xdg-open "$p"
    else echo "Nothing can open files here (xdg-open is missing)" >&2; return 1; fi
  done
  return "$refused"
}

# files_uri_path <path>: a path as a URI's path: each part escaped, the slashes kept.
files_uri_path() { jq -rn --arg p "$1" '$p | split("/") | map(@uri) | join("/")'; }
# files_unuri <text>: %XX made back into the bytes it stands for.
files_unuri() { printf '%b' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')"; }

# files_trash <path>: the path goes into the Trash, never deleted. In the home Trash, as the specification
# says: the record of where it came from first, made so that no two can share a name, then the file itself.
# Prints {"from", "trashed"}: "trashed" is its name in the Trash, for putting it back. A path on another disk
# goes into that disk's own Trash through gio (then "trashed" is null: gio keeps the record); without gio it
# stays where it is and the answer is 5.
# What a run puts in the Trash, for its way back (lib/undo.sh, takumi files trash).
files_trashed=() files_trashed_else=no files_restored=()
files_trash() {
  local p trash name base info now tries=0
  p=$(files_abs "$1") && [[ -e "$p" || -L "$p" ]] || { echo "There is no $1" >&2; return 4; }
  trash=$(files_trash_dir)
  case "$p/" in "$trash"/*) echo "$(basename -- "$p") is in the Trash already" >&2; return 2 ;; esac
  [[ "$p" != "$HOME" ]] || { echo "Your home folder stays where it is" >&2; return 2; }
  mkdir -p "$trash/files" "$trash/info" 2>/dev/null; chmod 700 "$trash" 2>/dev/null || true
  if [[ "$(files_mount "$p")" != "$(files_mount "$trash/files")" ]]; then
    if command -v gio >/dev/null && gio trash -- "$p" 2>/dev/null; then files_trashed_else=yes; files_json_line from="$p" trashed:=null; return 0; fi
    echo "$(basename -- "$p") is on a disk without a Trash, so it stays where it is" >&2; return 5
  fi
  base=$(basename -- "$p"); name=$base
  # Its record's name is longer by ".trashinfo", and no name is over 255 bytes. The record holds the whole of it.
  while (( $(printf '%s' "$name" | wc -c) > 230 )); do name=${name%?}; done
  now=$(date +%Y-%m-%dT%H:%M:%S)
  while :; do
    info="$trash/info/$name.trashinfo"
    # noclobber: the record is made only if no other has that name, so two trashings never share one.
    if ( set -o noclobber; printf '[Trash Info]\nPath=%s\nDeletionDate=%s\n' "$(files_uri_path "$p")" "$now" > "$info" ) 2>/dev/null; then
      [[ -e "$trash/files/$name" || -L "$trash/files/$name" ]] || break
      rm -f "$info"
    fi
    name=$(files_free_name "$trash/files" "$name")
    [[ -e "$trash/info/$name.trashinfo" ]] && name="$name.$$"
    (( (tries += 1) < 1000 )) || { echo "$base could not be moved to the Trash" >&2; return 3; }
  done
  if ! mv -- "$p" "$trash/files/$name" 2>/dev/null; then rm -f "$info"; echo "$base could not be moved to the Trash" >&2; return 3; fi
  files_trashed+=("$name")
  files_json_line from="$p" trashed="$name"
}

# files_way_back: how what files_trash moved in this run goes back.
files_way_back() {
  local where="What went to another disk's Trash is put back from there"
  if (( ${#files_trashed[@]} == 0 )); then [[ $files_trashed_else != yes ]] || undo_hand "$where"; return 0; fi
  if [[ $files_trashed_else == yes ]]; then undo_part "$where" files restore "${files_trashed[@]}"; else undo_note files restore "${files_trashed[@]}"; fi
}

# files_restore <name in the Trash>: puts it back where it was, under a free name if something has taken its
# place since, and makes the folder it lived in if that has gone. Prints {"to"}.
# files_empty: empty the Trash for good: what is in it and the records of where it was. The one act in Files
# that cannot be taken back, so its command asks for --yes and the window for a held press.
files_empty() {
  local trash n bytes
  trash=$(files_trash_dir)
  [[ -d "$trash/files" ]] || { files_json_line emptied:=0 bytes:=0; return 0; }
  n=$(find "$trash/files" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -d ' ')
  bytes=$(du -sk "$trash/files" 2>/dev/null | awk '{ print $1 * 1024 }')
  find "$trash/files" "$trash/info" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + 2>/dev/null || true
  rm -f "$trash/directorysizes" 2>/dev/null || true
  if [[ -n "$(find "$trash/files" -mindepth 1 -maxdepth 1 2>/dev/null | head -1)" ]]; then
    echo "Some of the Trash could not be emptied: it is not yours to remove" >&2; return 3
  fi
  files_json_line emptied:="${n:-0}" bytes:="${bytes:-0}"
}

# files_mime <file>: its type, as the apps that open it name it.
files_mime() {
  local m=""
  command -v xdg-mime >/dev/null && m=$(xdg-mime query filetype "$1" 2>/dev/null || true)
  [[ -n "$m" ]] || { command -v file >/dev/null && m=$(file --mime-type -b -- "$1" 2>/dev/null || true); }
  printf '%s\n' "${m:-application/octet-stream}"
}

# files_default <mime>: respect an installed handler for either way of
# reporting a blank file, then fall back to the person's chosen editor.
files_default() {
  local id
  id=$(xdg-mime query default "$1" 2>/dev/null || true)
  case "$1" in
    inode/x-empty|application/x-empty)
      if [[ -z "$id" || "$id" == takumi-files.desktop ]] || ! apps_path "$id" >/dev/null; then
        id=$(apps_default editor || true)
      fi ;;
  esac
  printf '%s\n' "$id"
}

# files_with <file>: the apps that say they open it, as JSON lines {id, name, default}: the one it opens in now
# first, then by name. Text of any kind is offered the apps for plain text too. Files itself is never offered.
files_with() {
  local p mime def
  p=$(files_abs "$1") || return 4
  [[ -f "$p" ]] || { echo "There is no file $1" >&2; return 4; }
  mime=$(files_mime "$p")
  def=$(files_default "$mime")
  apps_table | MIME="$mime" DEF="$def" awk -F '\t' '
    BEGIN { m = ENVIRON["MIME"]; t = (m ~ /^text\// || m == "inode/x-empty" || m == "application/x-empty") }
    $1 == "takumi-files.desktop" { next }
    index($4, ";" m ";") || (t && index($4, ";text/plain;")) { print ($1 == ENVIRON["DEF"] ? 0 : 1) "\t" $2 "\t" $1 }' |
    sort -t "$(printf '\t')" -k1,1n -k2,2f |
    while IFS=$'\t' read -r first name id; do files_json_line id="$id" name="$name" default:="$([[ $first == 0 ]] && echo true || echo false)"; done
}

# files_open_with <app id> <file…>: open files in one app, the way its entry says to.
files_open_with() {
  local id=$1 f; shift
  f=$(apps_path "$id") || { echo "There is no app $id" >&2; return 4; }
  command -v gio >/dev/null || { echo "Opening in an app needs gio" >&2; return 1; }
  files_detach gio launch "$f" "$@"
}

# files_unpack <archive>: what an archive holds, taken out beside it. One thing at its top comes out as itself;
# more come out in a folder named after the archive. Never over what is there. bsdtar (libarchive, which pacman
# itself needs) reads zip, 7z, rar, tar of every kind and disk images.
files_unpack() {
  local a dir base stem tmp top out n
  a=$(files_abs "$1") || return 4
  [[ -f "$a" ]] || { echo "There is no archive $1" >&2; return 4; }
  command -v bsdtar >/dev/null || { echo "Taking things out of an archive needs bsdtar (libarchive)" >&2; return 1; }
  dir=$(dirname -- "$a"); base=$(basename -- "$a")
  [[ -w "$dir" ]] || { echo "$(basename -- "$dir") is not yours to change" >&2; return 3; }
  stem=$base
  for x in .tar.gz .tar.xz .tar.zst .tar.bz2 .tgz .zip .7z .rar .tar .iso .img .gz .xz .zst .bz2; do
    case "$(printf '%s' "$stem" | tr '[:upper:]' '[:lower:]')" in *"$x") stem=${stem:0:${#stem}-${#x}}; break ;; esac
  done
  [[ -n "$stem" ]] || stem=$base
  tmp=$(mktemp -d "$dir/.takumi-unpack.XXXXXX") || { echo "There is no room to take it out here" >&2; return 3; }
  if ! bsdtar -xf "$a" -C "$tmp" 2>/dev/null; then rm -rf -- "$tmp"; echo "$base could not be read as an archive" >&2; return 5; fi
  n=$(find "$tmp" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')
  if [[ "$n" == 1 ]]; then
    top=$(find "$tmp" -mindepth 1 -maxdepth 1)
    out="$dir/$(files_free_name "$dir" "$(basename -- "$top")")"
    mv -- "$top" "$out" && rmdir -- "$tmp"
  else
    out="$dir/$(files_free_name "$dir" "$stem")"
    mv -- "$tmp" "$out"; chmod 755 "$out"
  fi
  files_went copy "" "$out"
  files_json_line from="$a" into="$out" count:="${n:-0}"
}

# files_zip <file…>: the things given, in one zip beside them, named after the one, or "Archive" for more.
files_zip() {
  local first dir name out p names=()
  command -v bsdtar >/dev/null || { echo "Making a zip needs bsdtar (libarchive)" >&2; return 1; }
  first=$(files_abs "$1") || { echo "There is no $1" >&2; return 4; }
  dir=$(dirname -- "$first")
  [[ -w "$dir" ]] || { echo "$(basename -- "$dir") is not yours to change" >&2; return 3; }
  for p in "$@"; do
    p=$(files_abs "$p") || { echo "There is no such file" >&2; return 4; }
    [[ -e "$p" ]] || { echo "There is no $p" >&2; return 4; }
    [[ "$(dirname -- "$p")" == "$dir" ]] || { echo "Everything in one zip comes from one folder" >&2; return 2; }
    names+=("$(basename -- "$p")")
  done
  if (( ${#names[@]} == 1 )); then name=${names[0]}; [[ -d "$first" ]] || name=${name%.*}; [[ -n "$name" ]] || name=${names[0]}
  else name="Archive"; fi
  out="$dir/$(files_free_name "$dir" "$name.zip")"
  bsdtar -a -cf "$out" -C "$dir" -- "${names[@]}" 2>/dev/null || { rm -f -- "$out"; echo "The zip could not be made" >&2; return 3; }
  files_went copy "" "$out"
  files_json_line made="$out" count:="${#names[@]}"
}

# files_back <where it is> <where it was>…: takes each back to the folder and the name it had, never over what is there
# now (that stays, and it is said). A folder that is gone is made again. Exit 0 all went · 3 some did not.
files_back() {
  local is was rc=0
  while (( $# )); do
    is=$1 was=$2; shift 2
    if [[ -e "$was" || -L "$was" ]]; then echo "$(basename -- "$was") is there again, so the other one stays where it is" >&2; rc=3; continue; fi
    mkdir -p -- "$(dirname -- "$was")" 2>/dev/null || { echo "$(dirname -- "$was") cannot be made again" >&2; rc=3; continue; }
    FILES_AS=$(basename -- "$was") files_transfer move no "$(dirname -- "$was")" "$is" || rc=3
  done
  return "$rc"
}

files_restore() {
  local trash name info from dir to
  trash=$(files_trash_dir); name=$(basename -- "$1")
  info="$trash/info/$name.trashinfo"
  [[ -f "$info" && ( -e "$trash/files/$name" || -L "$trash/files/$name" ) ]] || { echo "$name is not in the Trash" >&2; return 4; }
  from=$(sed -n 's/^Path=//p' "$info" | head -n 1)
  from=$(files_unuri "$from")
  [[ "$from" == /* ]] || from="$HOME/$from"
  dir=$(dirname -- "$from"); mkdir -p "$dir" || { echo "$dir cannot be made again" >&2; return 3; }
  to="$dir/$(files_free_name "$dir" "$(basename -- "$from")")"
  mv -- "$trash/files/$name" "$to" || return 3
  rm -f "$info"
  files_restored+=("$to")
  files_json_line to="$to"
}

# files_rename <path> <new name>: in the same folder, never over another. Prints {"from", "to"}.
files_rename() {
  local p new dir
  p=$(files_abs "$1") || return 4; new=$2
  [[ -e "$p" || -L "$p" ]] || { echo "There is no $1" >&2; return 4; }
  files_name_ok "$new" || { echo "\"$new\" cannot be a name: no slash, not empty" >&2; return 2; }
  dir=$(dirname -- "$p")
  [[ "$(basename -- "$p")" != "$new" ]] || { files_json_line from="$p" to="$p"; return 0; }
  # A change of case alone is the same name on some disks: it goes through a name of its own on the way.
  if [[ -e "$dir/$new" || -L "$dir/$new" ]]; then
    if [[ "$(files_lower "$new")" == "$(files_lower "$(basename -- "$p")")" ]]; then
      local via; via="$dir/.$new.takumi-$$"
      mv -- "$p" "$via" && mv -- "$via" "$dir/$new" || return 3
      undo_note files rename "$dir/$new" "$(basename -- "$p")"
      files_json_line from="$p" to="$dir/$new"; return 0
    fi
    echo "Something called $new is here already" >&2; return 4
  fi
  mv -- "$p" "$dir/$new" || return 3
  undo_note files rename "$dir/$new" "$(basename -- "$p")"
  files_json_line from="$p" to="$dir/$new"
}

# files_new_folder <folder> [name]: a new folder in it, "New folder" or the name given, numbered when taken.
files_new_folder() {
  local dir=$1 name=${2:-New folder}
  [[ -d "$dir" ]] || { echo "There is no folder $dir" >&2; return 4; }
  files_name_ok "$name" || { echo "\"$name\" cannot be a name" >&2; return 2; }
  name=$(files_free_name "$dir" "$name")
  mkdir -- "$dir/$name" || return 3
  files_went copy "" "$(files_abs "$dir/$name")"
  files_json_line path="$(files_abs "$dir/$name")"
}

# files_transfer <copy|move> <json: yes|no> <folder> <path…>: copies or moves into the folder, never over
# anything there ("photo 2.jpg"). Moving on the same disk is a rename and instant; to another disk it is a copy,
# and the original goes only once the copy is whole. With FILES_AS set and one path, it arrives under that name
# (numbered if taken): how a move is taken back to the name it had. With json, says lines the window reads:
#   {"event":"start","verb","items","total","into"}
#   {"event":"progress","done","total","name"}       twice a second while a large item goes
#   {"event":"item","from","to"}                     one an item, once it is there
#   {"event":"failed","from","why","reason"[,"to"]}  reason: gone, move, copy or kept (copied, original not removed)
#   {"event":"done","verb","items","total","into","failed"}
# A path that is not there is that item's failure, not the end of the rest. Without json, says the same in
# words. As each one is there, it notes the way back of all of them so far (lib/undo.sh). Exit 0 all went · 3 some did not · 2 usage, or a folder into itself · 4 no such folder.
files_undo=""   # the line that takes back what files_transfer did in this run
files_went() {  # <copy|move> <from> <to>
  local q
  if [[ $1 == copy ]]; then [[ -n "$files_undo" ]] || files_undo="takumi files trash"; printf -v q ' %q' "$3"
  else [[ -n "$files_undo" ]] || files_undo="takumi files move --back"; printf -v q ' %q %q' "$3" "$2"; fi
  files_undo+=$q; __undo_write "$files_undo"
}
files_transfer() {
  local verb=$1 json=$2 into=$3 p total=0 done=0 n=0 failed=0 to size pid now last=0 src name part pause want=${FILES_AS:-}
  shift 3
  [[ -d "$into" ]] || { echo "There is no folder $into" >&2; return 4; }
  into=$(cd -- "$into" && pwd -P)
  [[ -w "$into" ]] || { echo "$(basename -- "$into") cannot be written to" >&2; return 3; }
  local srcs=()
  for p in "$@"; do
    src=$(files_abs "$p") || src=$p
    if [[ -e "$src" || -L "$src" ]]; then
      case "$into/" in "$src"/*) echo "$(basename -- "$src") cannot go inside itself" >&2; return 2 ;; esac
    fi
    srcs+=("$src")
  done
  (( ${#srcs[@]} )) || { echo "usage: takumi files $verb <file…> <folder>" >&2; return 2; }
  if [[ -n "$want" ]] && ! { (( ${#srcs[@]} == 1 )) && files_name_ok "$want"; }; then
    echo "usage: takumi files $verb --as <name> <file> <folder>" >&2; return 2
  fi
  total=$(files_bytes "${srcs[@]}")
  files_say event=start verb="$verb" items:="${#srcs[@]}" total:="$total" into="$into"
  [[ $json == yes ]] || echo "$( [[ $verb == copy ]] && echo Copying || echo Moving ) ${#srcs[@]} $( (( ${#srcs[@]} == 1 )) && echo item || echo items ) ($(files_human "$total")) to $(basename -- "$into")"
  for src in "${srcs[@]}"; do
    if [[ ! -e "$src" && ! -L "$src" ]]; then
      files_fail "$src" gone "it is no longer there"; continue
    fi
    name=${want:-$(basename -- "$src")}
    if [[ $verb == move && "$(dirname -- "$src")" == "$into" && "$(basename -- "$src")" == "$name" ]]; then
      n=$((n + 1)); files_say event=item from="$src" to="$src"; continue   # already there
    fi
    to="$into/$(files_free_name "$into" "$name")"
    size=$(files_bytes "$src")
    if [[ $verb == move && "$(files_mount "$src")" == "$(files_mount "$into")" ]]; then
      if mv -- "$src" "$to" 2>/dev/null; then n=$((n + 1)); done=$((done + size)); files_went move "$src" "$to"; files_say event=item from="$src" to="$to"
      else files_fail "$src" move "it could not be moved"; fi
      continue
    fi
    # Under a hidden name until it is whole, so half a file never stands under the name of a whole one.
    part="$into/.takumi-copy.$$.$RANDOM"
    rm -rf -- "$part"
    cp -R -p -- "$src" "$part" 2>/dev/null & pid=$!
    trap 'kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; rm -rf -- "$part"; exit 143' TERM HUP INT
    pause=0
    while kill -0 "$pid" 2>/dev/null; do
      # A small file is done at once; one that is not is looked at every half second.
      case $pause in 0) sleep 0.01; pause=1; continue ;; 1) sleep 0.04; pause=2; continue ;; 2) sleep 0.15; pause=3; continue ;; *) sleep 0.5 ;; esac
      now=$(files_bytes "$part")
      if [[ $json == yes ]]; then files_say event=progress done:="$((done + now))" total:="$total" name="$(basename -- "$src")"
      else
        local pc=$(( total > 0 ? 100 * (done + now) / total : 100 ))
        if (( pc >= last + 10 )); then echo "$pc%"; last=$pc; fi
      fi
    done
    if wait "$pid" && to="$into/$(files_free_name "$into" "$name")" && mv -- "$part" "$to" 2>/dev/null; then
      trap - TERM HUP INT
      # The copy is whole: the original goes. If it cannot, the copy stays and that item is said to have failed.
      if [[ $verb == move ]] && ! rm -rf -- "$src" 2>/dev/null; then   # the copy is whole
        done=$((done + size)); files_fail "$src" kept "it was copied, but the original could not be removed" to="$to"
        continue
      fi
      n=$((n + 1)); done=$((done + size)); files_went "$verb" "$src" "$to"; files_say event=item from="$src" to="$to"
    else
      trap - TERM HUP INT
      rm -rf -- "$part" 2>/dev/null || true   # a half copy is not left behind (what can be removed of it); the original is untouched
      files_fail "$src" copy "there was not room, or it could not be read"
    fi
  done
  files_say event=done verb="$verb" items:="$n" total:="$done" into="$into" failed:="$failed"
  if [[ $json != yes ]]; then
    echo "$( [[ $verb == copy ]] && echo Copied || echo Moved ) $n $( (( n == 1 )) && echo item || echo items ) to $into"
    (( failed == 0 )) || echo "$failed could not be $( [[ $verb == copy ]] && echo copied || echo moved )"
  fi
  (( failed == 0 )) || return 3
}

# files_fail <path> <reason> <why> [key=value…]: one item of files_transfer that did not go, counted and said.
files_fail() {
  local from=$1 reason=$2 why=$3; shift 3
  failed=$((failed + 1))
  if [[ ${json:-no} == yes ]]; then files_json_line event=failed from="$from" why="$why" reason="$reason" "$@"
  else echo "$(basename -- "$from"): $why" >&2; fi
}

files_say() { [[ ${json:-no} == yes ]] && files_json_line "$@"; return 0; }   # files_transfer's lines, with json

# files_clip [--cut] <path…>: the files on the clipboard, as a list of their addresses, which every file manager
# and most apps paste from. With --cut they are also kept as cut (files_cut_file): the next paste moves them,
# for as long as the clipboard still holds them. Without, what was cut is no longer.
files_clip() {
  command -v wl-copy >/dev/null || { echo "The clipboard needs wl-clipboard" >&2; return 1; }
  local p list="" cut=no paths=() _
  [[ "${1:-}" == --cut ]] && { cut=yes; shift; }
  for p in "$@"; do p=$(files_abs "$p") || continue; paths+=("$p"); list+="file://$(files_uri_path "$p")"$'\r\n'; done
  [[ -n "$list" ]] || return 2
  rm -f "$(files_cut_file)"
  printf '%s' "$list" | files_detach_in wl-copy --type text/uri-list
  [[ $cut == yes ]] || return 0
  # wl-copy goes on in the background: wait (a second at most) until the clipboard says what was put on it, so
  # the first look at what is cut does not find the clipboard as it was before.
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    [[ "$(files_clipped)" == "$(printf '%s\n' "${paths[@]}")" ]] && break
    sleep 0.1
  done
  mkdir -p "$(files_run)"
  printf '%s\n' "${paths[@]}" > "$(files_cut_file)"
}
files_detach_in() { if command -v setsid >/dev/null; then setsid "$@" >/dev/null 2>&1; else "$@" >/dev/null 2>&1; fi; }
files_cut_file() { printf '%s/cut' "$(files_run)"; }

# files_clipped: the files on the clipboard, a path a line, whether or not each is still there (a paste says
# which are not); nothing when it holds none.
files_clipped() {
  command -v wl-paste >/dev/null || return 0
  grep -qx 'text/uri-list' <<< "$(wl-paste --list-types 2>/dev/null || true)" || return 0
  { wl-paste --no-newline --type text/uri-list 2>/dev/null || true; } | tr -d '\r' | while IFS= read -r u || [[ -n "$u" ]]; do
    case "$u" in file://*) ;; *) continue ;; esac
    u=${u#file://}; u=${u#localhost}
    u=$(files_unuri "$u")
    printf '%s\n' "$u"
  done
  return 0
}

# files_cut_held: what is cut, a path a line, while the clipboard still holds just that; once the clipboard holds
# anything else (a copy here, or in another app), nothing is cut any more and nothing is said.
files_cut_held() {
  local f; f=$(files_cut_file)
  [[ -s "$f" ]] || return 0
  if [[ "$(files_clipped)" == "$(cat "$f")" ]]; then cat "$f"; else rm -f "$f"; fi
}

# files_paste <json: yes|no> <folder>: what is on the clipboard, into the folder. What was cut (and is still
# what the clipboard holds) moves, and then the clipboard is cleared, as it no longer says where anything is;
# anything else is copied. Exit 6 when the clipboard holds no files; else as files_transfer.
files_paste() {
  local json=$1 dir=$2 list=() p rc=0
  while IFS= read -r p; do [[ -n "$p" ]] && list+=("$p"); done < <(files_cut_held)
  if (( ${#list[@]} )); then
    files_transfer move "$json" "$dir" "${list[@]}" || rc=$?
    # A move that never began (no such folder, one not yours, a folder into itself) leaves the cut as it was.
    if [[ -d "$dir" && -w "$dir" ]] && (( rc == 0 || rc == 3 )); then
      rm -f "$(files_cut_file)"
      if command -v wl-copy >/dev/null; then wl-copy --clear >/dev/null 2>&1 || true; fi
    fi
    return "$rc"
  fi
  while IFS= read -r p; do [[ -n "$p" ]] && list+=("$p"); done < <(files_clipped)
  (( ${#list[@]} )) || { echo "The clipboard holds no files" >&2; return 6; }
  files_transfer copy "$json" "$dir" "${list[@]}"
}

# Read the person's choice, not the first installed app advertised for
# directories. Added/Removed Associations are not defaults. Some desktop
# tools write a semicolon-separated list even for a single choice.
files_folder_choice() {
  [[ -r "$1" && -f "$1" ]] || return 0
  awk '
    /^[[:space:]]*\[/ { defaults = ($0 ~ /^[[:space:]]*\[Default Applications\][[:space:]]*$/); next }
    defaults && /^[[:space:]]*inode\/directory[[:space:]]*=/ {
      sub(/^[^=]*=[[:space:]]*/, ""); sub(/;.*/, ""); sub(/[[:space:]]*$/, "")
      if (length) { print; exit }
    }
  ' "$1"
}

# The old manager's hidden entry shipped with Takumi. A visible launcher
# written in its place belongs to the person using it.
files_old_default() {
  local launcher="${XDG_DATA_HOME:-$HOME/.local/share}/applications/org.gnome.Nautilus.desktop"
  [[ "$1" == org.gnome.Nautilus.desktop ]] || return 1
  [[ ! -e "$launcher" ]] && return 0
  grep -qx 'Hidden=true' "$launcher"
}

# Desktop-specific preferences take precedence over the generic file.
# Older homes can still have the preference under applications/.
files_takumi_is_default() {
  local base desktop choice desktops
  desktops=$(files_lower "${XDG_CURRENT_DESKTOP:-takumi:niri}" | tr : '\n')
  for base in "${XDG_CONFIG_HOME:-$HOME/.config}" "${XDG_DATA_HOME:-$HOME/.local/share}/applications"; do
    while IFS= read -r desktop; do
      [[ "$desktop" =~ ^[a-z0-9_.-]+$ ]] || continue
      choice=$(files_folder_choice "$base/$desktop-mimeapps.list")
      [[ -n "$choice" ]] && break 2
    done <<< "$desktops"
    choice=$(files_folder_choice "$base/mimeapps.list")
    [[ -n "$choice" ]] && break
  done
  [[ -z "$choice" || "$choice" == takumi-files.desktop ]] || files_old_default "$choice"
}

# files_keep <folder> [--remove]: the folder kept down the side of Files, or no longer: a line in GTK's bookmarks
# (~/.config/gtk-3.0/bookmarks), the list GTK's file chooser and other file managers read too.
files_keep() {
  local dir=$1 how=${2:-} f u
  f="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/bookmarks"
  if [[ "$how" != --remove ]]; then
    [[ -d "$dir" ]] || { echo "There is no folder $dir" >&2; return 4; }
    dir=$(cd -- "$dir" && pwd -P)
  fi
  u="file://$(files_uri_path "$dir")"
  if awk -v u="$u" '{ split($0, a, " ") } a[1] == u { found = 1 } END { exit !found }' "$f" 2>/dev/null; then
    [[ "$how" != --remove ]] || undo_note files keep "$dir"
  elif [[ "$how" != --remove ]]; then undo_note files keep --remove "$dir"; fi
  mkdir -p "$(dirname -- "$f")"; touch "$f"
  if [[ "$how" == --remove ]]; then
    awk -v u="$u" '{ split($0, a, " ") } a[1] != u' "$f" > "$f.takumi" && mv -f "$f.takumi" "$f"
  else
    awk -v u="$u" '{ split($0, a, " ") } a[1] == u { found = 1 } END { exit !found }' "$f" || printf '%s\n' "$u" >> "$f"
  fi
  files_json_line path="$dir" kept:="$( [[ "$how" == --remove ]] && echo false || echo true )"
}
