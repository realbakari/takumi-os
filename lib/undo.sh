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

# What Ask changed (takumi intent undo, Earlier): jq over the transcript's lines (lib/intent.sh, intent_log), as one
# array. One object a conversation that changed something, newest first: {id, t, request, changes, left, never}.
# A change is a run that worked and was approved, or one whose command declared an inverse; each carries its state:
# left (it can be put back), undone (it was), never (it cannot be), none (its command says nothing). left is what
# is still to put back, newest first, the order it goes back in. An agent's calls (ids mcp-…) are takumi agent undo's.
# Two conversations begun in the same second keep the transcript's order: the one written later is newer.
# shellcheck disable=SC2016
undo_jq_asked='
  map(select(type == "object")) | to_entries | map(.value + {_n: .key})
  | map(select( ((.id // "") | tostring) != "" and ((.id | tostring) | startswith("mcp-") | not)))
  | group_by(.id)
  | map(. as $all
      | ([$all[] | select(.ran != null and .status == 0 and (.approved == true or (.undo // "") != ""))]) as $c
      | select(($c | length) > 0)
      | ([$all[] | select(.undone != null and .status == 0) | .undone]) as $gone
      | ($c | map({ran, undo: (.undo // ""), at: (.at | fromdateiso8601? // 0)}
          | . + {state: (if .undo == "never" then "never" elif .undo == "" then "none"
                         elif (.ran as $r | $gone | index($r)) != null then "undone" else "left" end)})) as $ch
      | {id: ($all[0].id | tostring), t: $ch[0].at, _n: ($all | map(._n) | max),
         request: ([$all[] | select(.request != null) | .request | tostring][0] // ""),
         changes: $ch, left: ($ch | map(select(.state == "left")) | reverse),
         never: ($ch | map(select(.state == "never")) | length)})
  | sort_by(-.t, -._n) | map(del(._n))'
