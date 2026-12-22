# shellcheck shell=bash
# The proof behind every "goes back" (docs/undo.md), for the suites: a command is run in the suite's own computer of
# stand-ins, undone the way an Undo button undoes it (undo_run, lib/undo.sh), and every file of that computer is
# compared before and after. Sourced where a suite's stand-ins are ready; it needs its folder in $t and sets $status.
# test/undo refuses a command that promises a way back and is proved nowhere.
#
#   goes_back [--settle] [--part <words>] [--but <paths>] [--with <answers>] <group> <name> [argument…]
#     --settle  a setting never chosen comes back as its usual value, written down: once there and back first
#     --part    it goes back in part, and says so with these words
#     --but     an expression for the paths that may differ after: what a part leaves, or a time of its own
#     --with    what is typed to it, a line for each \n; "yes" three times otherwise
# goes_state, when a suite has one, prints what else is to be the same (a stand-in's answer).

for __l in "$PWD/lib" "${repo:-$PWD}/lib"; do [[ -f "$__l/undo.sh" ]] && { . "$__l/undo.sh"; break; }; done
goes_skip='/(calls|stdin|notices|urls|args|commands|bin|tsbin|goes)(/|$| )|\.log$|\.calls$|/\.cache/'
__goes_look() {  # <file>: a line for every file and link of the computer, with what it holds
  local f
  { while IFS= read -r f; do   # a pretend swap file of gigabytes is there or not; its nothing is not read through
      if [[ -L "$f" ]]; then printf '%s -> %s\n' "${f#"$t"}" "$(readlink "$f")"; elif [[ -n "$(/usr/bin/find "$f" -size +20000 2>/dev/null)" ]]; then printf '%s a large file\n' "${f#"$t"}"
      else printf '%s %s\n' "${f#"$t"}" "$({ cksum < "$f"; } 2>/dev/null)"; fi
    done < <(/usr/bin/find "$t" \( -type f -o -type l \) 2>/dev/null | grep -Ev "$goes_skip" | LC_ALL=C sort)
    if declare -F goes_state >/dev/null; then goes_state; fi
  } > "$1"
}
goes_say=""   # what the last one said, for a check of the suite's own
goes_back() {
  local settle=no part="" but="" with='yes\nyes\nyes\n' what why="" d=$t/goes rc
  while [[ "${1:-}" == --* ]]; do
    case "$1" in --settle) settle=yes; shift ;; --part) part=$2; shift 2 ;; --but) but=$2; shift 2 ;; --with) with=$2; shift 2 ;; *) echo "goes_back: $1?" >&2; status=1; return 0 ;; esac
  done
  what="takumi $*"; mkdir -p "$d"
  __goes_once() {
    rm -f "${d:?}"/{before,during,after,way,out}; __goes_look "$d/before"
    rc=0; printf "$with" | TAKUMI_UNDO_FILE=$d/way takumi "$@" > "$d/out" 2>&1 || rc=$?
    goes_say=$(cat "$d/out")
    (( rc == 0 )) || { why="it did not run (exit $rc): $(tail -n 2 "$d/out")"; return 0; }
    __goes_look "$d/during"
    ! cmp -s "$d/before" "$d/during" || { why="it changed nothing here, so nothing is proved: $(tail -n 1 "$d/out")"; return 0; }
    undo_read "$(sed -n '1,/^ABOUT$/s/^undo: //p' "${repo:-$PWD}/commands/$1/$2" | jq -Rsc '{undo: ., args: $ARGS.positional}' --args -- "${@:3}")" "$d/way"
    [[ "$undo_is" == "takumi "* ]] || { why="it says no way back: ${undo_is:-nothing said}"; return 0; }
    [[ "$undo_stays" == "$part" ]] || { why="what stays is \"$undo_stays\", not \"$part\""; return 0; }
    rc=0; undo_run "$undo_is" > "$d/out" 2>&1 || rc=$?
    (( rc == 0 )) || { why="$undo_is did not run (exit $rc): $(tail -n 2 "$d/out")"; return 0; }
    __goes_look "$d/after"
  }
  __goes_once "$@"
  if [[ $settle == yes && -z "$why" ]]; then __goes_once "$@"; fi
  if [[ -z "$why" ]]; then
    rc=$(diff "$d/before" "$d/after" | grep '^[<>]' | { [[ -n "$but" ]] && grep -Ev "$but" || { [[ -z "$but" ]] && cat; }; } || true)
    [[ -z "$rc" ]] || why="after $undo_is this is not as it was:
$(head -n 6 <<< "$rc")"
  fi
  if [[ -n "$why" ]]; then printf '   does not go back: %s: %s\n' "$what" "$why"; status=1; fi
  return 0
}
