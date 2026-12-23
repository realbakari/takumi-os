#!/usr/bin/env bash
# Grid (docs/grid.md): tables that work themselves out, kept as plain files that are yours. Sourced by commands/grid/*
# and commands/palette/grid, never run; needs lib/words.sh and jq. Runs on bash 3.2.
#
#   ~/Documents/Tables/<name>.grid   a table: one file of JSON, a cell a line, as it was typed. Files, a backup, a sync
#                                    folder and git see it. The folder is made when the first table is kept.
#   ~/.config/takumi/grid.toml       folder = "~/Sync/Tables" names another folder. Not there unless you write it.
#   ~/.local/state/takumi/grid/      the lock, and what the last commands changed (steps/), so each can go back.
#
# The work is lib/grid/engine.py's, one engine for the window, the commands and the agents: formula.py reads and works
# out formulas, table.py is a table and what is done to it, ods.py writes one for other programs. It opens no other file
# than the ones named to it, runs nothing but gio trash, and never goes to the network.

grid_config="$HOME/.config/takumi/grid.toml"
grid_here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# grid_folder: where tables live, without a slash at its end: the folder grid.toml names (from the home folder when it
# starts with ~/ or with no slash at all), else Tables in Documents, wherever Documents is here.
grid_folder() {
  local f="" d=""
  if [[ -f "$grid_config" ]]; then
    f=$(sed -nE 's/^[[:space:]]*folder[[:space:]]*=[[:space:]]*"([^"]*)".*$/\1/p' "$grid_config" 2>/dev/null | head -n 1)
  fi
  case "$f" in
    "")
      if command -v xdg-user-dir >/dev/null; then d=$(xdg-user-dir DOCUMENTS 2>/dev/null || true); fi
      d=${d%/}
      # xdg-user-dir answers the home folder itself when no Documents is set.
      [[ "$d" == /* && "$d" != "${HOME%/}" ]] || d="${HOME%/}/Documents"
      f="$d/Tables" ;;
    "~") f=${HOME%/} ;;
    \~/*) f="${HOME%/}/${f#\~/}" ;;
    /*) ;;
    *) f="${HOME%/}/$f" ;;
  esac
  while [[ "$f" == */ && "$f" != / ]]; do f=${f%/}; done
  printf '%s' "$f"
}

# grid_engine <verb> [argument…]: the engine, told how numbers and days are written here.
grid_engine() {
  local folder day
  folder=$(grid_folder)
  words_marks; __words_names
  words -v day "{day} {month} {year}" day="{day}" month="{month}" year="{year}"
  TAKUMI_GRID_FOLDER=$folder TAKUMI_GRID_POINT=$words_point TAKUMI_GRID_COMMA=$words_comma TAKUMI_GRID_DAY=$day TAKUMI_GRID_PLACE=$__words_place \
    exec_or_run python3 -I -B "$grid_here/grid/engine.py" "$@"
}
exec_or_run() { if [[ -n "${grid_exec:-}" ]]; then exec "$@"; else "$@"; fi; }

# grid_how <how=number, [places]>: the same, each word in the person's language, a word that can be left out in its brackets.
grid_how() {
  local left=${1#how=} w bare out=""
  while [[ -n "$left" ]]; do
    w=${left%%, *}
    if [[ "$left" == *", "* ]]; then left=${left#*, }; else left=""; fi
    bare=${w#[}; bare=${bare%]}
    [[ "$bare" == … ]] || words_as_is bare "$bare"
    [[ "$w" != \[* ]] || bare="[$bare]"
    out+="${out:+, }$bare"
  done
  printf 'how=%s' "$out"
}

# grid_say <the engine's JSON>: its sentence in the person's language, or nothing.
grid_say() {
  local say one n line args=()
  { IFS= read -r say; IFS= read -r one; IFS= read -r n; while IFS= read -r line; do [[ "$line" != how=* ]] || line=$(grid_how "$line"); args+=("$line"); done; } \
    < <(jq -r '(.say // ""), (.one // ""), (.count // "" | tostring), ((.with // {}) | to_entries[] | .key + "=" + (.value | tostring | gsub("\n"; " ")))' <<< "$1")
  [[ -n "$say" ]] || return 0
  if [[ -n "$one" ]]; then words_n "$n" "$one" "$say" ${args[@]+"${args[@]}"}; else words "$say" ${args[@]+"${args[@]}"}; fi
}

# grid_run <verb> [argument…]: runs it for a command. What it prints, then what it says; a failure on stderr, with the
# engine's exit status. With --json first, the engine's own answer.
grid_run() {
  local json=no out rc=0
  [[ "${1:-}" != --json ]] || { json=yes; shift; }
  command -v python3 >/dev/null && command -v jq >/dev/null || { echo "Grid needs python3 and jq" >&2; return 1; }
  out=$(grid_engine "$@") || rc=$?
  if (( rc != 0 )); then
    if [[ "$(jq -r '.say // ""' <<< "$out" 2>/dev/null)" == usage ]]; then echo "usage: takumi grid $1 $grid_usage" >&2
    elif [[ -n "$out" ]]; then grid_say "$out" >&2; fi
    return "$rc"
  fi
  if [[ $json == yes ]]; then jq -c '.json // {}' <<< "$out"; return 0; fi
  grid_say "$out"
  jq -r '.out // "" | select(. != "")' <<< "$out"
}
