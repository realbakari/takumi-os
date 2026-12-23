#!/usr/bin/env bash
# The day's changes, for one Undo over the whole desktop (docs/undo.md). Sourced by the router when a command that
# changes something runs, and by takumi undo, Earlier and the Palette; bash 3.2.
#
# ~/.local/state/takumi/changes.jsonl holds a line a change, whoever made it, on this computer only, 14 days:
#   id      the moment it began, in seconds with a fraction: its name
#   t       the same, whole seconds
#   who     you, routine, ask, hands or an agent's name (TAKUMI_WHO)
#   kept    elsewhere: Ask, Hands and the agents keep and list their own changes; their lines here only say how things
#           stood after
#   ran     the takumi line. For a change Undo cannot put back it is the command alone, without what was typed to it.
#   undo    what puts it back: a takumi line, hand or never (lib/undo.sh), and stays with it
#   after   the takumi line for how things stood once it was made: what a command that puts it back would itself name
#           as its own way back. While that is still so, nobody has changed it since. "" when it cannot be told.
#   of, how the change this one put back (how: back) or made again (how: again), by its id, or whose it was

for __l in "${BASH_SOURCE[0]%/*}" /usr/share/takumi/lib; do [[ -f "$__l/undo.sh" ]] && { . "$__l/undo.sh"; declare -F words >/dev/null || . "$__l/words.sh"; break; }; done
changes_file="$HOME/.local/state/takumi/changes.jsonl"
changes_days=14
changes_most=800          # lines, before the oldest are let go

# Undo sorts by this number. A process ID can wrap during the same second,
# or stay the same across several changes. Bash 3.2 can use jq's clock.
changes_time() {
  if [[ -n "${EPOCHREALTIME:-}" ]]; then printf '%s\n' "${EPOCHREALTIME/,/.}"
  elif command -v jq >/dev/null; then jq -nr 'now | tostring | if contains(".") then . else . + ".0" end'
  else date +%s.0   # without jq the command still runs, but changes_keep saves no record
  fi
}

# changes_who: whose change this is. Ask, Hands and the agents say so (TAKUMI_WHO) and wait for the way back in a file;
# with that file gone, it is only what a window they opened inherited, and you are the one in it.
changes_who() {  # <the outer way-back file, or "">
  if [[ -n "$1" ]]; then printf '%s\n' "${TAKUMI_WHO:-ask}"
  elif [[ "${TAKUMI_ROUTINE:-}" =~ ^[0-9]+$ ]] && kill -0 "$TAKUMI_ROUTINE" 2>/dev/null; then echo routine
  elif [[ -n "${TAKUMI_AGENT:-}" ]]; then printf '%s\n' "$TAKUMI_AGENT"   # an agent in its own terminal
  else echo you; fi
}

# changes_run <file> <group> <name> [argument…]: the router's way to run a command whose change is kept. The command
# runs as it would alone: on the same terminal and pipes, stopped by what stops us, its exit status ours. What it said
# of its way back goes to whoever ran it as well (TAKUMI_UNDO_FILE). Writing it down happens after, on its own.
changes_run() {
  local file=$1 group=$2 name=$3 outer=${TAKUMI_UNDO_FILE:-} said id rc=0 pid of=${TAKUMI_UNDO_OF:-} how=${TAKUMI_UNDO_HOW:-} who clean=()
  shift 3
  [[ -f "$outer" ]] || outer=""
  who=$(changes_who "$outer")
  id=$(changes_time)
  said=$(mktemp "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/takumi-undo.XXXXXX" 2>/dev/null) || exec "$file" "$@"
  unset TAKUMI_UNDO_OF TAKUMI_UNDO_HOW
  export TAKUMI_CHANGE=$$ TAKUMI_UNDO_FILE=$said
  # A child in the background of a script is deaf to Ctrl+C; env gives it its ears back.
  [[ "$OSTYPE" != linux* ]] || clean=(env "--default-signal=INT,QUIT")
  trap 'kill -TERM "$pid" 2>/dev/null || true' TERM HUP
  trap : INT QUIT
  ${clean[@]+"${clean[@]}"} "$file" "$@" <&0 & pid=$!
  while :; do rc=0; wait "$pid" || rc=$?; kill -0 "$pid" 2>/dev/null || break; done
  trap - TERM HUP INT QUIT
  [[ -z "$outer" || ! -s "$said" ]] || cat "$said" > "$outer" 2>/dev/null || true
  if (( rc == 0 )); then
    unset TAKUMI_UNDO_FILE
    if [[ "${TAKUMI_CHANGES_WAIT:-}" == 1 ]]; then changes_keep "$id" "$who${outer:+ elsewhere}" "$of" "$how" "$said" "$file" "$group" "$name" "$@" </dev/null >/dev/null 2>&1 || true; rm -f "$said"
    else ( changes_keep "$id" "$who${outer:+ elsewhere}" "$of" "$how" "$said" "$file" "$group" "$name" "$@" || true; rm -f "$said" ) </dev/null >/dev/null 2>&1 & fi
  else rm -f "$said"; fi
  exit "$rc"
}

changes_label() { sed -n '/^ABOUT$/q; s/^undo: //p' "$1"; }   # <command file>
changes_call() {  # <label> [argument…]: what undo_read wants
  local l=$1; shift; jq -Rsc '{undo: ., args: $ARGS.positional}' --args -- "$@" <<< "$l"
}
# changes_same <takumi line>: the line quoted one way, so that two that mean the same are the same.
changes_same() {
  local w=() x
  while IFS= read -r -d '' x; do w+=("$x"); done < <(undo_words "${1#takumi }" || true)
  (( ${#w[@]} )) || return 0
  if [[ "${w[1]:-}" == main ]]; then unset "w[1]"; w=("${w[@]}"); fi   # takumi dns main and takumi dns are one
  __undo_line "${w[@]}"
}

# changes_keep <id> <who> <of> <how> <said file> <file> <group> <name> [argument…]: one change, written down.
changes_keep() {
  local id=$1 who=$2 of=$3 how=$4 said=$5 file=$6 ran undo after=""
  shift 6
  command -v jq >/dev/null || return 0
  undo_read "$(changes_call "$(changes_label "$file")" "${@:3}")" "$said"
  case "$undo_is" in
    "" | nothing) return 0 ;;
    hand | never) ran="takumi $1 $2" undo=$undo_is ;;
    *)
      ran=$(changes_same "$(__undo_line "$@")"); undo=$(changes_same "$undo_is"); [[ -n "$undo" ]] || return 0
      after=$(changes_stands "$undo" "$ran") || after="" ;;
  esac
  mkdir -p "${changes_file%/*}"
  ( umask 077
    jq -cn --arg id "$id" --arg who "${who% elsewhere}" --arg kept "$([[ "$who" != *" elsewhere" ]] || echo elsewhere)" --arg ran "$ran" --arg undo "$undo" --arg stays "$undo_stays" --arg after "$after" --arg of "$of" --arg how "$how" \
      '{id: $id, t: ($id | split(".")[0] | tonumber), who: $who, ran: $ran, undo: $undo, stays: $stays, after: $after} + (if $kept == "" then {} else {kept: $kept} end) + (if $of == "" then {} else {of: $of, how: $how} end)' >> "$changes_file" )
  changes_trim
}
# changes_stood <change> <back|again> <line> <how it stood before>: that line had nothing left to do: written down as done.
changes_stood() {
  ( umask 077
    jq -cn --arg id "$(changes_time)" --arg of "$1" --arg how "$2" --arg ran "$3" --arg undo "$4" \
      '{id: $id, t: ($id | split(".")[0] | tonumber), who: "you", ran: $ran, undo: $undo, stays: "", after: $ran, of: $of, how: $how}' >> "$changes_file" )
}
changes_trim() {  # what is older than the days it is kept goes, and the oldest of too many
  local lines first re='"t":([0-9]+)' cut=$(( $(date +%s) - changes_days * 86400 ))
  lines=$(wc -l < "$changes_file" | tr -d ' '); IFS= read -r first < "$changes_file" || true
  if (( lines <= changes_most )) && [[ "$first" =~ $re ]] && (( BASH_REMATCH[1] >= cut )); then return 0; fi
  (( lines <= changes_most )) || lines=$(( changes_most * 3 / 4 ))
  ( umask 077
    tail -n "$lines" "$changes_file" | jq -cR --argjson c "$cut" 'fromjson? // empty | select(type == "object" and (.t // 0) >= $c)' > "$changes_file.new" && mv -f "$changes_file.new" "$changes_file" )
}

# changes_answers <takumi line>: its command can be asked: its block has says: first, and for these words, said. Leaves
# the command in file and its words in args, for changes_ask.
changes_answers() {
  local words=() w
  while IFS= read -r -d '' w; do words+=("$w"); done < <(undo_words "${1#takumi }" || true)
  (( ${#words[@]} )) || return 1
  file=$(changes_find "${words[0]}" "${words[1]:-}"); args=()
  if [[ -n "$file" ]]; then (( ${#words[@]} < 3 )) || args=("${words[@]:2}")
  else file=$(changes_find "${words[0]}" main); (( ${#words[@]} < 2 )) || args=("${words[@]:1}"); fi
  [[ -n "$file" ]] && sed '/^ABOUT$/q' "$file" | awk '$0 == "says: first" { f = 1 } END { exit !f }' || return 1
  w=$(changes_call "$(changes_label "$file")" ${args[@]+"${args[@]}"} | jq -r "$undo_jq"'undo_says | .line') || return 1
  [[ "$w" == said ]]
}
# changes_ask <takumi line>: the line that would put it back, were it run now, without running it: a command says that
# before it changes anything, and is stopped there with all it started (TAKUMI_UNDO_ASK, lib/undo.sh). Prints the line.
# Status: 0 it is printed · 1 the line would change nothing: things stand so already · 2 it cannot be told.
# Only for a command whose ABOUT block says it does (says: first; goes_back in test/goes-back.sh proves it): any other
# would really run. It has no password to give, and where bubblewrap is there it sees the disk read-only and its home
# as a copy that is thrown away; the runtime folder, with its sockets, is the real one.
changes_ask() {
  local file args=() f rc=0 is="" shut=() x
  changes_answers "$1" || return 2
  f=$(mktemp "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/takumi-undo.XXXXXX") || return 2
  # TAKUMI_UNDO_BARE: without that, for the proof that a command needs none of it (test/goes-back.sh).
  if [[ -z "${TAKUMI_UNDO_BARE:-}" ]] && command -v bwrap >/dev/null; then
    # With the copy of home first: what it writes there goes with it, so that it runs to its end.
    for x in home ""; do
      shut=(bwrap --ro-bind / /); [[ -z "$x" ]] || shut+=(--overlay-src "$HOME" --tmp-overlay "$HOME")
      if "${shut[@]}" true 2>/dev/null; then shut+=(--dev-bind /dev /dev --tmpfs /var/tmp --setenv TMPDIR /var/tmp); [[ ! -d "${XDG_RUNTIME_DIR:-}" ]] || shut+=(--bind "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR"); shut+=(--bind "$f" "$f"); break; fi
      shut=()
    done
  fi
  # In a group of its own, so that stopping it stops everything it started and nothing else.
  ( set -m
    # shellcheck disable=SC2016
    TAKUMI_UNDOING=1 TAKUMI_CORE="" TAKUMI_UNDO_FILE=$f SUDO_ASKPASS=/bin/false bash -c 'export TAKUMI_UNDO_ASK=$$; exec "$@"' ask ${shut[@]+"${shut[@]}"} "$file" ${args[@]+"${args[@]}"} <<< yes >/dev/null 2>&1 &
    p=$!
    ( command -p sleep 10; kill -KILL -- "-$p" ) >/dev/null 2>&1 & w=$!
    s=0; wait "$p" || s=$?
    kill -KILL -- "-$w" 2>/dev/null || true
    exit "$s" ) >/dev/null 2>&1 || rc=$?
  { IFS= read -r is < "$f"; } 2>/dev/null || true
  rm -f "$f"
  case "$is" in
    "takumi "*) changes_same "$is" ;;
    nothing) return 1 ;;
    "") if (( rc == 0 )); then return 1; else return 2; fi ;;
    *) return 2 ;;
  esac
}
changes_find() {  # <group> <name>: the command's file, as the router finds it
  local d dirs=${TAKUMI_COMMANDS:-}
  [[ "$1$2" =~ ^[a-z0-9][a-z0-9-]*$ && -n "$2" ]] || return 0
  if [[ -z "$dirs" ]]; then for d in "${BASH_SOURCE[0]%/*}/../commands" /usr/lib/takumi/commands; do [[ -d "$d" ]] && { dirs=$d; break; }; done; fi
  while IFS= read -r d; do [[ -f "$d/$1/$2" && -x "$d/$1/$2" ]] && { printf '%s\n' "$d/$1/$2"; return 0; }; done <<< "${dirs//:/$'\n'}"
  return 0
}
# changes_stands <what puts it back> <what ran>: how things stand after a change. When the command that puts it back
# cannot be asked, what ran says it: enough to see the two are each other's opposite.
changes_stands() {
  local now rc=0 file args
  now=$(changes_ask "$1") || rc=$?
  case $rc in 0) printf '%s\n' "$now" ;; 1) return 1 ;; *) if changes_answers "$1"; then return 1; else printf '%s\n' "$2"; fi ;; esac
}

# changes_since <what puts it back> <how things stood after>: whether it may go back. 0 yes · 1 somebody has changed it
# since · 2 it stands so already, there is nothing to put back.
changes_since() {
  local now rc=0
  [[ -n "$2" ]] || return 0
  now=$(changes_ask "$1") || rc=$?
  case $rc in
    0) [[ "$now" == "$2" ]] ;;
    1) return 2 ;;
    *) return 0 ;;     # it cannot be told: the command itself refuses what it cannot do
  esac
}
# changes_after <what puts it back> <time>: how things stood after the change made then, from any record.
changes_after() {
  [[ -s "$changes_file" ]] && command -v jq >/dev/null || return 0
  jq -nrR --arg u "$(changes_same "$1")" --argjson t "${2%%.*}" '
    [inputs | fromjson? // empty | select(type == "object" and .undo == $u and ((.t - $t) | fabs) <= 180)]
    | sort_by((.t - $t) | fabs) | first | .after // empty' "$changes_file" 2>/dev/null || true
}

# The changes as a person thinks of them: one array, oldest first, of yours and your routines', each with
#   id t last ran undo stays after   as above; last is when it was last touched
#   state   left (Undo can put it back), undone, hand, never, or later (changed again since by another line that
#           still stands: that one goes back first)
#   of      whose change it put back, when that is in another record
#   again   for one that is undone, the takumi line that makes it so again
# A row of changes to one thing within ten minutes is one change (a size tried three times), and a change made and
# made back is one that was put back. What ties two lines is that the second's way back is how the first left things.
# Older Workshop launches recorded a read-only status check as an agent connection.
# shellcheck disable=SC2016
changes_jq='
  def num: test("^[+-]?[0-9]+([.][0-9]+)?%?$");
  def stem: (split(" ")) as $w | if ($w | length) > 3 and ($w[-1] | num) then ($w[:-1] | join(" ")) else null end;
  map(select(type == "object" and .ran != "takumi agent connect --list" and ((.id // "") != "") and ((.t | type) == "number"))) | sort_by(.id | tonumber? // 0)
  | . as $raw | reduce .[] as $e ([];
      . as $all
      | if ($e.of // "") != "" and any($all[]; .ids | index($e.of)) then
          map(if (.ids | index($e.of)) then
                .ids += [$e.id] | .last = $e.t | .after = $e.after
                | (if $e.how == "again" then .state = "left" | .again = "" else .state = "undone" | .again = ($e.undo | if startswith("takumi ") then . else "" end) end)
              else . end)
        elif $e.undo == "hand" or $e.undo == "never" then . + [$e + {ids: [$e.id], last: $e.t, state: $e.undo, again: ""}]
        else
          ([range(0; length) | select($all[.] as $c | $c.who == $e.who and ($c.state == "left" or $c.state == "undone")
              and ( ($e.ran == $c.undo and $c.state == "left") or ($e.ran == $c.again and $c.state == "undone")
                 or ($c.after != "" and $c.after == $e.undo and (($e.t - $c.last) <= 600 or $e.after == $c.undo))
                 or ($c.after == "" and $e.undo != "" and ($e.t - $c.last) <= 60 and ($c.undo | stem) != null and ($c.undo | stem) == ($e.undo | stem)) ))] | last) as $i
          | if $i == null then . + [$e + {ids: [$e.id], last: $e.t, state: "left", again: ""}]
            else .[$i] |= (.ids += [$e.id] | .last = $e.t | .after = $e.after
                | if (.state == "left" and $e.ran == .undo) or ($e.after != "" and $e.after == .undo) then .state = "undone" | .again = $e.undo
                  else .state = "left" | .again = "" | .ran = $e.ran end) end
        end)
  | (reduce range(0; $raw | length) as $i ({}; .[$raw[$i].undo] = $i)) as $from
  | (reduce range(0; $raw | length) as $i ({}; .[$raw[$i].after // ""] = $i)) as $to
  | map(if .state == "left" and .after != "" and (($from[.after] // -1) > ($to[.after] // -1)) then .state = "later" else . end)
  | map(select(.kept != "elsewhere") | del(.how, .ids))
'
# changes_list [from] [to]: the array, those begun in that time.
changes_list() {
  [[ -s "$changes_file" ]] && command -v jq >/dev/null || { echo '[]'; return 0; }
  jq -cR 'fromjson? // empty' "$changes_file" 2>/dev/null |
    jq -sc --argjson a "${1:-0}" --argjson b "${2:-99999999999}" --argjson old "$(( $(date +%s) - changes_days * 86400 ))" \
      "map(select(.t >= \$old)) | $changes_jq | map(select(.t >= \$a and .t < \$b))" 2>/dev/null || echo '[]'
}

# --- One list for the day (Earlier, takumi undo, the Palette) ---

changes_you() { case "$1" in you) words "You" ;; routine) words "A routine" ;; ask) words "Ask" ;; hands) words "Hands" ;; claude) echo "Claude Code" ;; codex) echo "Codex" ;; opencode) echo "OpenCode" ;; *) echo "$1" ;; esac; }

# changes_things <changes, an array>: {"switch dnd": "Do not disturb", …}: what each command changes, from its ABOUT block
# (thing:, else its title, else its summary up to a pause), in the person's language.
changes_things() {
  local line file n
  jq -r '[.[].ran | split(" ")[1:3] | join(" ")] | unique[]' <<< "$1" | while IFS= read -r line; do
    file=$(changes_find "${line%% *}" "${line#* }"); [[ -n "$file" ]] || file=$(changes_find "${line%% *}" main)
    [[ -n "$file" ]] || continue
    n=$(sed '/^ABOUT$/q' "$file" | awk '/^thing: / { t = substr($0, 8) } /^title: / { i = substr($0, 8) } /^summary: / { s = substr($0, 10); sub(/[:;,(].*/, "", s) }
      END { print (t != "" ? t : i != "" ? i : s) }')
    words_as_is n "$n"
    printf '%s\t%s\n' "$line" "$n"
  done | jq -Rsc 'split("\n") | map(select(. != "") | split("\t") | {key: .[0], value: .[1]}) | from_entries'
}

# changes_moments <from> <to>: your changes begun then, a line of JSON each, as Earlier shows a moment (lib/earlier.sh):
# {t, id, kind: "you", glyph, title, detail, state, actions}. The title is what was changed and what it is now; the
# detail, who did it and how it goes back.
changes_moments() {
  local list whose="{}" w; list=$(changes_list "$1" "$2")
  [[ "$list" != "[]" ]] || return 0
  while IFS= read -r w; do whose=$(jq -c --arg k "$w" --arg v "$(changes_you "$w")" '.[$k] = $v' <<< "$whose"); done < <(jq -r '[.[] | .who, (.of // empty)] | unique[]' <<< "$list")
  jq -c --argjson things "$(changes_things "$list")" --argjson whose "$whose" --slurpfile said "$(words_file)" \
    --arg can "$(words "Can be put back")" --arg to "$(words "Goes back to {what}")" --arg gone "$(words "Put back")" --arg part "$(words "Goes back in part")" --arg never "$(words "Cannot be taken back")" \
    --arg hand "$(words "Undo cannot put it back")" --arg later "$(words "Changed again since; that goes back first")" --arg of "$(words "puts back what {name} changed")" \
    --arg undo "$(words "Undo")" --arg again "$(words "Do it again")" --arg more "$(words "{n} more")" "$changes_jq_shown"'
    .[] | . as $c | said_of(if .state == "undone" and .again != "" then .again elif .after != "" and cmd(.after) == cmd(.ran) then .after else .ran end) as $value
    | (.stays | own) as $stays
    | {t, id, kind: "you", glyph: "history", state,
       title: ([($things[cmd(.ran)] // (.ran | ltrimstr("takumi "))), $value] | map(select(. != "")) | join(" · ")),
       detail: ([$whose[.who], (if (.of // "") | IN("", null) or ($whose[.of] // "") == "" or (.of | test("^[0-9.]+$")) then empty else ($of | gsub("\\{name\\}"; $whose[$c.of])) end),
                 (if .state == "undone" then $gone elif .state == "never" then $never elif .state == "hand" then $hand elif .state == "later" then $later elif $stays != "" then $part
                  else was as $w | if $w == "" then $can else ($to | split("{what}") | join($w)) end end),
                 (if $stays == "" or .state == "undone" or .state == "later" then empty else $stays end)] | join(" · ")),
       actions: (if .state == "left" then [{label: $undo, run: ["takumi", "undo", "--json", .id]}]
                 elif .state == "undone" and .again != "" then [{label: $again, run: ["takumi", "undo", "--json", "--again", .id]}] else [] end)}' <<< "$list"
}
# jq: own, a sentence in the person's language; cmd, a line's command; said_of, what was given to it, for reading: files by
# their names, no options, three at most; was, what it goes back to, when that is all that differs.
# shellcheck disable=SC2016
changes_jq_shown='
  def own: . as $t | ($said[0][$t] // $t) | if type == "object" then (.other // $t) else . end;
  def cmd($l): $l | split(" ")[1:3] | join(" ");
  def plain: if startswith("$\u0027") then ltrimstr("$\u0027") | rtrimstr("\u0027") else gsub("\\\\(?<c>.)"; .c) end;
  def said_of($l): [$l | scan("(?:\\\\.|[^ \\\\])+") | plain] | .[3:] | map(select(startswith("-") | not) | if test("^(/|~/).") then (rtrimstr("/") | split("/") | last) else own end | .[0:48]) | ((length - 2) | tostring) as $many
    | if length > 3 then .[0:2] + [($more | gsub("\\{n\\}"; $many))] else . end
    | join(if cmd($l) == "files rename" and $many == "0" then " → " else ", " end);
  def was: (.ran | split(" ")) as $r | (.undo | split(" ")) as $u
    | if ($r | length) > 3 and $r[:-1] == $u[:-1] and ($u[-1] | startswith("-") | not) then said_of(.undo) else "" end;
'
