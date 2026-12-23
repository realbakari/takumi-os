#!/usr/bin/env bash
# Undo for what an agent, Hands or the assistant ran (docs/undo.md). Sourced by commands and by takumi mcp serve;
# runs on bash 3.2. Every command that changes something (risk 1 or 2) says in its ABOUT block how it goes back:
#   undo: firewall deny {1}        this takumi line puts it back, its arguments the call's ({1}..{9}, {*} for all, quoted)
#   undo: said                     the command says the line as it runs (undo_note: an old value)
#   undo: part said · <what stays> it goes back in part: a line, or said, and what does not come back
#   undo: hand · <what you do>     you can put it back; Undo cannot
#   undo: never · <what is gone>   it cannot be taken back (a message sent, a key replaced)
#   undo: nothing                  there is nothing to put back: it looks, opens a window, or saves a copy
# When the answer depends on the arguments, a line can be for some of them only, the word it is for first:
# "undo: off|remove: never · …"; "-" is no arguments at all. The first such line that fits wins, then the plain one.
# As it runs, the command knows better than its block, and what it says is what the record keeps: undo_note,
# undo_part, undo_hand, undo_never. A `said` command that says nothing changed nothing.

# The one a run notes first is its own: a command it runs in turn (which would write over it) no longer sees the file.
__undo_write() {  # <takumi line, hand or never> [what stays, what you do or what is gone]
  [[ -n "${TAKUMI_UNDO_FILE:-}" ]] || return 0
  { printf '%s\n%s\n' "$1" "${2:-}" > "$TAKUMI_UNDO_FILE"; } 2>/dev/null || true
  # Only asked how it would go back (changes_ask, lib/changes.sh): stopped here, before it changes anything, with
  # everything it started. A shell inside a shell included, so nothing after this line runs.
  if [[ -n "${TAKUMI_UNDO_ASK:-}" ]]; then kill -KILL -- "-$TAKUMI_UNDO_ASK" 2>/dev/null || kill -KILL "$TAKUMI_UNDO_ASK" "$$" 2>/dev/null; exit 137; fi
  export -n TAKUMI_UNDO_FILE
}
__undo_line() { printf 'takumi'; printf ' %q' "$@"; }

# undo_note <group> <name> [argument…]: the inverse of what this run is about to change, for whoever ran it
# (TAKUMI_UNDO_FILE). Says it before changing, so a run that fails halfway still leaves its way back. Never fails.
undo_note() { [[ -z "${TAKUMI_UNDO_FILE:-}" ]] || __undo_write "$(__undo_line "$@")"; }
# undo_part <what stays> <group> <name> [argument…]: the same, when something does not come back.
undo_part() { local __s=$1; shift; [[ -z "${TAKUMI_UNDO_FILE:-}" ]] || __undo_write "$(__undo_line "$@")" "$__s"; }
undo_hand() { __undo_write hand "$1"; }    # <what the person does>
undo_never() { __undo_write never "$1"; }  # <what is gone>
undo_nothing() { __undo_write nothing; }   # it was so already, for a command whose block says hand or never
# What stays, what you do and what is gone are English sentences without a name in them: whoever shows one says it in
# the person's language (lib/words.sh, shell/Look/Undo.js).

# jq: undo_says, on a call (intent_call's JSON, with .undo and .args): {how, line, stays}, the label that fits it. how
# is back, part, hand, never or nothing, or "" for a command without a label. shell/Look/Undo.js reads them the same way.
# shellcheck disable=SC2016
undo_jq='
def undo_says: (.args // []) as $a
  | [((.undo // "") | split("\n"))[] | select(. != "")
      | (capture("^(?<on>[A-Za-z0-9-]+([|][A-Za-z0-9-]+)*): (?<say>.*)$") // {on: "", say: .})]
  | (first(.[] | select(.on != "") | select(any(.on | split("|")[]; if . == "-" then ($a | length) == 0 else . as $w | any($a[]; . == $w) end)))
     // first(.[] | select(.on == "")) // {on: "", say: ""}).say
  | split(" · ") as $p | ($p[1:] | join(" · ")) as $stays | ($p[0] // "")
  | if . == "" then {how: "", line: "", stays: ""}
    elif . == "never" or . == "hand" or . == "nothing" then {how: ., line: "", stays: $stays}
    elif startswith("part ") then {how: "part", line: .[5:], stays: $stays}
    else {how: "back", line: ., stays: ""} end;
'

# undo_read <call JSON> [said file]: how a run goes back. Sets undo_is to a takumi line, "hand", "never", "nothing", or
# "" (its command has no label), and undo_stays to what does not come back, what the person does, or what is gone.
undo_read() {
  local how line label
  undo_is="" undo_stays=""
  label=$(jq -r "$undo_jq"'undo_says | .how, .line, .stays' <<< "$1") || return 0
  { IFS= read -r how; IFS= read -r line; IFS= read -r undo_stays; } <<< "$label" || true
  if [[ -n "$how" && -n "${2:-}" && -s "$2" ]]; then
    { IFS= read -r undo_is; IFS= read -r undo_stays; } < "$2" || true   # a command's own say, whatever its block says
    case "$undo_is" in "takumi "* | hand | never | nothing) return 0 ;; esac
    undo_is="" undo_stays=""
  fi
  case "$how:$line" in
    :*) undo_stays="" ;;
    back:said | part:said) undo_is=nothing undo_stays="" ;;   # it says one whenever it changes something
    back:* | part:*)
      undo_is=$(jq -r --arg u "$line" '(.args // []) as $a
        | def q: if test("^[A-Za-z0-9_./:@%+=,-]+$") then . else "\u0027" + gsub("\u0027"; "\u0027\\\u0027\u0027") + "\u0027" end;
        $u | reduce range(1; 10) as $i (.; gsub("\\{\($i)\\}"; ($a[$i - 1] // "" | q)))
        | gsub("\\{\\*\\}"; ($a | map(q) | join(" ")))
        | "takumi " + .' <<< "$1") ;;
    *) undo_is=$how ;;
  esac
  return 0
}
# undo_resolve <call JSON> [said file]: undo_is, printed.
undo_resolve() { undo_read "$@"; [[ -z "$undo_is" ]] || printf '%s\n' "$undo_is"; }

# undo_run <takumi line> [time|how it stood after]: puts a change back. The words are read by undo_words, so nothing in the line is run by a
# shell. At a terminal, or in the Core, the command asks what it asks. Anywhere else (Undo pressed in a window) nobody
# can type an answer: the press is the yes to its one yes or no, a second gets none, a line to type or a question that
# destroys something is refused (lib/core.sh), and a password is asked by the Core, on its card.
# With the time of the change, it goes back only while nobody has changed it since (lib/changes.sh): 5 when somebody has.
undo_run() {
  local __words=() __w __rc=0
  if [[ -n "${2:-}" ]] && { declare -F changes_since >/dev/null || . "${BASH_SOURCE[0]%/*}/changes.sh"; }; then
    changes_since "$1" "$(if [[ "$2" == takumi\ * ]]; then printf '%s' "$2"; else changes_after "$1" "$2"; fi)" || __rc=$?
    case $__rc in
      1) __undo_tell "It was changed again since, so it is left as it is" >&2; return 5 ;;
      2) __undo_tell "It stands that way already"; return 0 ;;
    esac
  fi
  while IFS= read -r -d '' __w; do __words+=("$__w"); done < <(undo_words "${1#takumi }" || true)
  (( ${#__words[@]} )) || { echo "its way back could not be read" >&2; return 1; }
  # Written down before we answer, so what lists the changes next has it (changes_run, lib/changes.sh).
  if [[ "${TAKUMI_CORE:-}" == 1 || -t 0 ]]; then TAKUMI_CHANGES_WAIT=1 takumi "${__words[@]}"; return; fi
  TAKUMI_CHANGES_WAIT=1 TAKUMI_UNDOING=1 SUDO_ASKPASS=${SUDO_ASKPASS:-/usr/lib/takumi/commands/approve/askpass} takumi "${__words[@]}" <<< yes
}

__undo_tell() { if declare -F words >/dev/null; then words "$1"; else printf '%s\n' "$1"; fi; }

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
# array. One object a conversation that changed something, newest first: {id, t, request, changes, left, never, hand}.
# A change is a run that worked and was approved, or one whose command said how it goes back, unless there is nothing to
# put back; each carries its state: left (it can be put back), undone (it was), hand (you can, Undo cannot), never (it
# cannot be), none (an older run, whose command said nothing), and stays, what does not come back or what you do. left
# is what is still to put back, newest first, the order it goes back in. An agent's calls (ids mcp-…) are takumi agent undo's.
# Two conversations begun in the same second keep the transcript's order: the one written later is newer.
# shellcheck disable=SC2016
undo_jq_asked='
  map(select(type == "object")) | to_entries | map(.value + {_n: .key})
  | map(select( ((.id // "") | tostring) != "" and ((.id | tostring) | startswith("mcp-") | not)))
  | group_by(.id)
  | map(. as $all
      | ([$all[] | select(.ran != null and .status == 0 and (.undo // "") != "nothing" and (.approved == true or (.undo // "") != ""))]) as $c
      | select(($c | length) > 0)
      | ([$all[] | select(.undone != null and .status == 0) | .undone]) as $gone
      | ($c | map({ran, undo: (.undo // ""), stays: (.stays // ""), at: (.at | fromdateiso8601? // 0)}
          | . + {state: (if .undo == "never" or .undo == "hand" then .undo elif .undo == "" then "none"
                         elif (.ran as $r | $gone | index($r)) != null then "undone" else "left" end)})) as $ch
      | {id: ($all[0].id | tostring), t: $ch[0].at, _n: ($all | map(._n) | max),
         request: ([$all[] | select(.request != null) | .request | tostring][0] // ""),
         changes: $ch, left: ($ch | map(select(.state == "left")) | reverse),
         never: ($ch | map(select(.state == "never")) | length), hand: ($ch | map(select(.state == "hand")) | length)})
  | sort_by(-.t, -._n) | map(del(._n))'
