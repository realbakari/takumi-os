#!/usr/bin/env bash
# Undo for what an agent or the assistant ran (docs/commands.md, "undo"). Sourced by commands and by takumi mcp
# serve; runs on bash 3.2. A command declares its inverse in its ABOUT block:
#   undo: firewall deny {1}   the inverse, its arguments taken from the call ({1}..{9}, {*} for all, quoted)
#   undo: said                the command says its own inverse as it runs, with undo_note (an old value)
#   undo: never               it cannot be taken back (a message sent, a key replaced); the record says so
# A command without the line has no undo, and the record says nothing about one.

# undo_note <group> <name> [argument…]: the inverse of what this run is about to change, for whoever ran it
# (TAKUMI_UNDO_FILE). Says it before changing, so a run that fails halfway still leaves its way back. Never fails.
undo_note() {
  [[ -n "${TAKUMI_UNDO_FILE:-}" ]] || return 0
  { printf 'takumi'; printf ' %q' "$@"; printf '\n'; } > "$TAKUMI_UNDO_FILE" 2>/dev/null || true
}

# undo_resolve <call JSON> [said file]: the inverse of a call (intent_call's JSON, with .undo and .args): a takumi
# line, "never", or nothing.
undo_resolve() {
  local how said=""
  how=$(jq -r '.undo // ""' <<< "$1")
  [[ -n "${2:-}" && -s "$2" ]] && said=$(head -n 1 "$2")
  case "$how" in
    "") return 0 ;;
    never) echo never ;;
    said) [[ "$said" == "takumi "* ]] && printf '%s\n' "$said" ;;
    *) jq -r '(.args // []) as $a
        | def q: if test("^[A-Za-z0-9_./:@%+=,-]+$") then . else "\u0027" + gsub("\u0027"; "\u0027\\\u0027\u0027") + "\u0027" end;
        .undo | reduce range(1; 10) as $i (.; gsub("\\{\($i)\\}"; ($a[$i - 1] // "" | q)))
        | gsub("\\{\\*\\}"; ($a | map(q) | join(" ")))
        | "takumi " + .' <<< "$1" ;;
  esac
  return 0
}

# undo_words <takumi line>: its words, each ended by a NUL, read the way a shell reads '…', "…" and \x, without
# running anything (no $, no `, no globs). Returns 1 for a line left open (a quote not closed).
undo_words() {
  local s=$1 i=0 c q="" w="" have=0 n=${#1} out=()
  while (( i < n )); do
    c=${s:i:1}; i=$((i + 1))
    if [[ "$q" == "'" ]]; then [[ "$c" == "'" ]] && q="" || w+=$c; continue; fi
    if [[ "$q" == '"' ]]; then
      if [[ "$c" == '"' ]]; then q=""
      elif [[ "$c" == '\' && $i -lt $n ]]; then w+=${s:i:1}; i=$((i + 1))
      else w+=$c; fi
      continue
    fi
    case "$c" in
      "'" | '"') q=$c; have=1 ;;
      '\') (( i < n )) && { w+=${s:i:1}; i=$((i + 1)); }; have=1 ;;
      ' ') (( have )) && { out+=("$w"); w=""; have=0; } ;;
      *) w+=$c; have=1 ;;
    esac
  done
  [[ -z "$q" ]] || return 1   # nothing printed: half a line is never run
  (( have )) && out+=("$w")
  (( ${#out[@]} )) && printf '%s\0' "${out[@]}"
  return 0
}
