#!/usr/bin/env bash
# Coding agents Takumi opened, and what each is doing (docs/development.md, "Agents report back").
#
# Each session is a file, $XDG_RUNTIME_DIR/takumi/agents/<session>.json: {session, agent, name, pid, dir,
# since, state, changed, window}. state is working, waiting (it asked you something) or idle (it finished
# its turn and waits for the next). takumi agent run writes it as the agent starts; the agent's own hooks
# call takumi agent report as it goes. agents.json beside them is every live session, newest first, written
# whole after each change: the Core at rest watches it (shell/Core/Rest.qml). A session whose process has
# ended is dropped the next time anything is written. Nothing here leaves the computer.
# A session also carries, while it lives and only here: plan, the agent's own list of steps as its hook hands them
# over ([{id, text, now, state}], state is pending, in_progress or completed); did, the last commands and files of
# this turn, as the ledger words them; and files, how many files its last finished turn changed (Core/Work.qml).

agents_dir="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi/agents"
agents_summary="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi/agents.json"

agents_now() { printf '%s' "${TAKUMI_NOW:-$(date +%s)}"; }
# agents_locked <function> [arguments]: one writer of a session at a time. Claude Code runs a hook for each of
# several tools at once, and each reads the session, changes it and writes it. The kernel holds the lock and lets go
# of it when its writer ends, however it ends: a slow writer is waited for, and one that was killed holds nobody up.
# After ten seconds the change is made all the same, so no agent is held up. What it runs does not inherit the lock.
agents_locked() {
  local rc=0
  mkdir -p "$agents_dir"
  { __agents_wait || true; "$@" 8>&- || rc=$?; } 8> "$agents_dir/.writer"
  return "$rc"
}
# The lock belongs to the open file, not to who asked for it, so it stays with this shell once these have ended. A Mac
# (the tests) has no flock, and asks its kernel for the same lock through Perl.
__agents_wait() {
  if command -v flock >/dev/null; then flock -w 10 8
  else perl -e '$SIG{ALRM} = sub { exit 1 }; alarm 10; open(F, ">&=", 8) && flock(F, 2) or exit 1'; fi
}
agents_alive() { [[ -n "$1" && "$1" != 0 ]] && kill -0 "$1" 2>/dev/null; }

# agents_label <agent>: its name as a person says it.
agents_label() { case "$1" in claude) echo "Claude Code" ;; codex) echo "Codex" ;; opencode) echo "OpenCode" ;; gemini) echo "Gemini CLI" ;; takumi) echo "Takumi" ;; *) echo "$1" ;; esac; }

# agents_write <session> <json>: one session's file, whole, then the summary.
agents_write() {
  mkdir -p "$agents_dir"
  agents_put "$agents_dir/$1.json" "$2"
  agents_sum
}
# agents_put <file> <what>: the file whole, through a name of this writer's own: a turn's count is written in the
# background while you may ask for the list.
agents_put() {
  local new
  new=$(mktemp "$1.XXXXXX") || return 1
  printf '%s\n' "$2" > "$new" && mv -f "$new" "$1" || { rm -f "$new"; return 1; }
}

# agents_sum: agents.json from the live sessions; the files of ended ones go. Each carries the grants it holds
# now (agents_grant): [{command, until, from}], until "task" for the rest of its turn or a time in seconds, from
# when you said so (0 for a grant from before that was kept), for the ring that shows the time left.
agents_sum() {
  local f pid out="" one changed grants='[]' stopped=false
  mkdir -p "$agents_dir"
  [[ ! -e "${agents_stopped:-}" ]] || stopped=true
  if [[ -s "${agents_grants:-}" ]]; then
    grants=$(jq -Rsc 'split("\n") | map(select(length > 0) | split("\t")
      | {agent: .[0], command: (.[1] // ""), until: (.[2] // ""), from: ((.[3] // "0") | tonumber? // 0)})' "$agents_grants" 2>/dev/null || echo '[]')
  fi
  for f in "$agents_dir"/*.json; do
    [[ -f "$f" ]] || continue
    pid=$(jq -r '.pid // 0' "$f" 2>/dev/null || echo 0)
    # In the Pen the agent's own process is in another pid space: the Core outside drops ended ones.
    if [[ -n "${TAKUMI_PEN:-}" ]] || agents_alive "$pid"; then
      changed=$(cat "${f%.json}.changed" 2>/dev/null || true); [[ "$changed" =~ ^[0-9]+$ ]] || changed=0
      one=$(jq -c --argjson g "$grants" --argjson now "$(agents_now)" --argjson files "$changed" --argjson stopped "$stopped" '. as $s
        | . + {grants: [$g[] | select(.agent == $s.agent)
            | if .until == ("turn:" + ($s.session | tostring)) then {command, until: "task", from}
              elif (.until | test("^[0-9]+$")) and (.until | tonumber) > $now then {command, until: (.until | tonumber), from}
              else empty end], files: $files} + (if $stopped then {stopped: true} else {} end)' "$f" 2>/dev/null) && out+="$one"$'\n'
    else agents_over_now "$f"; fi
  done
  agents_put "$agents_summary" "$(printf '%s' "$out" | jq -sc 'sort_by(-.since)')"
}

# agents_own <session>: the temporary folder takumi agent run gives an agent, so what it leaves there is surely its own.
# Beside the others, also when an agent opens another.
agents_own() { local up=${TMPDIR:-/tmp}; up=${up%/}; printf '%s/takumi-agent-%s' "${up%/takumi-agent-*}" "$1"; }
# agents_own_gone <session>: that folder, once its agent ended: taken away when nothing is in it, and nothing the agent
# left running still writes there. With something in it, it stays for you to see and clear in the Workshop.
agents_own_gone() {
  local own; own=$(agents_own "$1")
  [[ -d "$own" && -O "$own" && ! -L "$own" ]] || return 0
  [[ -z "$(grep -lsxz -F "TMPDIR=$own" "$agents_proc"/[0-9]*/environ 2>/dev/null | grep -vx "$agents_proc/$$/environ" || true)" ]] || return 0
  rmdir "$own" 2>/dev/null || true
}
# agents_over_now <session file>: a session whose agent ended. The Workshop still shows what it did, so its record and its
# card go to past/ (in memory, gone when you sign out); the last forty are kept.
agents_over_now() {
  local f=$1 s=${1%.json} n old
  if [[ -s "$s.events" ]]; then
    n="$agents_dir/past/$(basename "$s")-$(agents_now)"; mkdir -p "$agents_dir/past"
    mv -f "$s.events" "$n.events" 2>/dev/null && mv -f "$f" "$n.json" 2>/dev/null || true
    # shellcheck disable=SC2012  # names Takumi gave: no spaces, no line breaks
    { ls -1t "$agents_dir/past"/*.json 2>/dev/null || true; } | tail -n +41 | while IFS= read -r old; do rm -f "$old" "${old%.json}.events"; done
  fi
  rm -f "$f" "$s.changed" "$s.events"
  agents_own_gone "$(basename "$s")"
}

# agents_stepped <session json> <what the tool hook sent> <what it did, as the ledger words it, or nothing>: the
# session after a tool ran. A tool that ran means the agent is working again, whatever it had asked. Its list of steps
# comes from Claude Code's own (TaskCreate and TaskUpdate, or TodoWrite in older versions:
# https://code.claude.com/docs/en/agent-sdk/todo-tracking); twelve at most, a line each.
agents_stepped() {
  jq -c --argjson i "$2" --arg did "$3" --argjson now "$(agents_now)" '
    def line: tostring | gsub("[[:cntrl:]]+"; " ") | .[0:120];
    ($i.tool_name // "") as $t | ($i.tool_input // {}) as $in | (.plan // []) as $plan
    | (if .state == "waiting" then .state = "working" | .changed = $now else . end)
    | (if $did == "" then . else .did = (((.did // []) + [$did])[-4:]) end)
    | if $t == "TodoWrite" then
        .plan = [($in.todos // [])[:12] | to_entries[] | {id: (.key + 1 | tostring), text: (.value.content // "" | line),
          now: (.value.activeForm // "" | line), state: (.value.status // "pending")}]
      elif $t == "TaskCreate" then
        (($i.tool_response | objects | .task.id) // ([$plan[].id | tonumber? // 0] | (max // 0) + 1) | tostring) as $id
        | .plan = ([$plan[] | select(.id != $id)] + [{id: $id, text: ($in.subject // "" | line), now: ($in.activeForm // "" | line), state: "pending"}]
                   | sort_by(.id | tonumber? // 0) | .[-12:])
      elif $t == "TaskUpdate" then
        ($in.taskId // $in.task_id // $in.id // "" | tostring) as $id
        | .plan = [$plan[] | if .id != $id then . elif $in.status == "deleted" then empty
            else .state = ($in.status // .state) | .text = (if $in.subject then ($in.subject | line) else .text end)
              | .now = (if $in.activeForm then ($in.activeForm | line) else .now end) end]
      else . end
    | (if .plan then .plan |= map(select(.text != "")) else . end)' <<< "$1"
}

# agents_hooks <agent>: the settings that make it say what it does (takumi agent hook), as JSON; and for Claude Code opened
# in this folder, a status line that keeps what is left of its limits, when you have none of your own.
agents_hooks() {
  python3 -I -c 'import json, sys; sys.path.insert(0, sys.argv[1]); from connect import opened; print(json.dumps(opened(sys.argv[2], sys.argv[3])))' "$(dirname "${BASH_SOURCE[0]}")/workshop" "$1" "$PWD"
}
agents_sum_if_live() { if [[ -d "$agents_dir" ]]; then agents_sum 2>/dev/null || true; fi; return 0; }   # after a grant changes

# agents_terminal <pid> <where|show|waits> [value]: Takumi's terminal asked for the pane that process runs in
# (shell/apps/terminal.qml), as one process holds all its windows and tabs. where prints "<window> <1 when its pane is in
# front>", show brings the pane to the front of its window and prints the window, waits 1 or 0 marks its tab.
# Status 2 when the process is not in that terminal, 1 when it did not answer.
agents_terminal() {
  local p=$1 do=$2 pids="" n=0 qml=""; shift 2
  while [[ "$p" =~ ^[0-9]+$ ]] && (( p > 1 && n < 20 )); do
    qml=$({ tr '\0' '\n' < "/proc/$p/cmdline"; } 2>/dev/null | grep -m 1 '/apps/terminal\.qml$' || true)
    [[ -z "$qml" ]] || break
    pids+="$p "
    p=$({ sed 's/.*) //' "/proc/$p/stat"; } 2>/dev/null | cut -d ' ' -f 2 || true); n=$((n + 1))
  done
  [[ -n "$qml" ]] || return 2
  declare -F shell_call >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/call.sh"
  shell_call -p "$qml" terminal "$do" "${pids% }" "$@"
}

# agents_window <pid>: the niri window whose process is this one or one it came from (the terminal the agent
# runs in), by walking up the parents. Prints nothing when none is found.
agents_window() {
  local p=$1 wins id n=0 at rc=0
  # In Takumi's own terminal, which alone knows which of its windows: no answer is better than another agent's window.
  at=$(agents_terminal "$p" where) || rc=$?
  if (( rc != 2 )); then printf '%s' "${at%% *}"; return 0; fi
  command -v niri >/dev/null || return 0
  wins=$(niri msg --json windows 2>/dev/null) || return 0
  while [[ -n "$p" && "$p" != 0 && "$p" != 1 && $n -lt 12 ]]; do
    id=$(jq -r --argjson p "$p" '[.[] | select(.pid == $p) | .id] | first // empty' <<< "$wins" 2>/dev/null || true)
    [[ -z "$id" ]] || { printf '%s' "$id"; return 0; }
    p=$(awk '{ print $4 }' "/proc/$p/stat" 2>/dev/null || true); n=$((n + 1))
  done
}

# agents_focused <window>: true when that window is the one in use.
agents_focused() {
  [[ -n "$1" ]] && command -v niri >/dev/null || return 1
  [[ "$(niri msg --json focused-window 2>/dev/null | jq -r '.id // empty' 2>/dev/null)" == "$1" ]]
}

# agents_in_view <pid> <window>: true when you are looking at it: its window is in use and, in Takumi's terminal, its tab
# and pane are the ones in front.
agents_in_view() {
  local at
  at=$(agents_terminal "$1" where 2>/dev/null) || at=""
  [[ -z "$at" || "${at#* }" == 1 ]] && agents_focused "${2:-${at%% *}}"
}

# agents_since <seconds>: how long, in a person's words.
agents_since() {
  local s=$1
  if (( s < 60 )); then words "under a minute"; elif (( s < 3600 )); then words "{n} min" n=$(( s / 60 ))
  else words "{h} h {m} min" h=$(( s / 3600 )) m=$(( s % 3600 / 60 )); fi
}

# agents_where <dir>: the folder as a person reads it, ~ for home.
agents_where() { local d=$1; [[ "$d" == "$HOME"* ]] && d="~${d#"$HOME"}"; printf '%s' "$d"; }

# --- What agents did, what you allowed, and turning back (docs/development.md, "Agents, watched") -------------
# Kept in your home, never sent anywhere:
#   ~/.local/state/takumi/agents/ledger.tsv   one line an event: time, agent, folder, kind, what, outcome, undo, stays
#   ~/.local/state/takumi/agents/turns/       one private git store a folder, its snapshots on refs/heads/turns
#   ~/.config/takumi/agent-grants             agent <TAB> Takumi command (group name) <TAB> until <TAB> from:
#                                             what you let it run without asking, when that ends ("turn:<session>",
#                                             the end of that agent's turn, or a time in seconds: tonight), and
#                                             when you said so, which the agent's ring in the Core counts down
#                                             from. Nothing is allowed for ever.
agents_state=${TAKUMI_AGENT_STATE:-$HOME/.local/state/takumi/agents}
agents_ledger="$agents_state/ledger.tsv"
agents_grants=${TAKUMI_AGENT_GRANTS:-$HOME/.config/takumi/agent-grants}
agents_turn_limit=${TAKUMI_AGENT_TURN_LIMIT:-20000}   # files: a folder with more is not snapshotted

# agents_clean <text>: one line, no control characters, at most 200 characters.
agents_clean() { printf '%s' "$1" | tr '\n\t\r' '   ' | tr -d '\000-\037\177' | cut -c1-"${2:-200}"; }

# agents_note <agent> <folder> <kind> <what> <outcome> [undo] [stays]: one line in the ledger. kind is tool (the agent's
# own tool: a shell command, a file written), takumi (one of Takumi's commands through takumi mcp serve), turn (a
# snapshot), back (the folder turned back) or undone (a takumi line put back). undo is the takumi line that puts
# a takumi command back, kept whole (half a line would name another file), or "hand", "never" or "nothing", and stays
# what does not come back (lib/undo.sh). Never fails.
agents_note() {
  mkdir -p "$agents_state" 2>/dev/null || return 0
  if [[ -n "${6:-}" ]] && (( ${#6} > 20000 )); then set -- "$1" "$2" "$3" "$4" "$5" hand "Too many files for one line of the record: move them back in Files"; fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(agents_now)" "$(agents_clean "$1")" "$(agents_clean "$2")" "$3" "$(agents_clean "$4")" "$(agents_clean "$5")" "$(agents_clean "${6:-}" 20001)" "$(agents_clean "${7:-}")" >> "$agents_ledger" 2>/dev/null || true
}

# agents_tonight: when "Until tonight" ends, in seconds: tonight's night on the Sky's clock (phase.toml's
# schedule, 20:30 without one); once night has come, the next dawn (05:30 without one), and the button says
# "Until morning".
agents_phase_clock() {   # <dawn|night> <default>
  local v=""
  [[ -f "$HOME/.config/takumi/phase.toml" ]] && v=$(sed -n "/^\[schedule\]/,/^\[/s/^$1 *= *\"\([0-9][0-9]:[0-9][0-9]\)\".*/\1/p" "$HOME/.config/takumi/phase.toml" | head -n 1)
  printf '%s' "${v:-$2}"
}
agents_at() {   # <HH:MM> <days ahead>: that clock time today, or that many days later, in seconds
  local now d t; now=$(agents_now)
  d=$(date -d "@$now" +%F 2>/dev/null || date -r "$now" +%F)
  t=$(date -d "$d $1" +%s 2>/dev/null || date -j -f '%Y-%m-%d %H:%M:%S' "$d $1:00" +%s 2>/dev/null || echo 0)
  printf '%s' $(( t + $2 * 86400 ))
}
agents_tonight() {
  local night dawn now; now=$(agents_now)
  night=$(agents_at "$(agents_phase_clock night 20:30)" 0)
  dawn=$(agents_at "$(agents_phase_clock dawn 05:30)" 0)
  if (( now < dawn )); then printf '%s' "$dawn"
  elif (( now < night )); then printf '%s' "$night"
  else agents_at "$(agents_phase_clock dawn 05:30)" 1; fi
}
# agents_granted <agent> <command>: true while you let that agent run that command without asking: a grant
# for this session's turn (TAKUMI_AGENT_SESSION), or one whose time has not come. A line with no end (from
# before grants ended) allows nothing.
agents_granted() {
  [[ -f "$agents_grants" ]] || return 1
  awk -F '\t' -v a="$1" -v c="$2" -v s="turn:${TAKUMI_AGENT_SESSION:-}" -v now="$(agents_now)" '
    $1 == a && $2 == c && (($3 == s && s != "turn:") || ($3 ~ /^[0-9]+$/ && $3 + 0 > now + 0)) { found = 1 }
    END { exit found ? 0 : 1 }' "$agents_grants"
}
# agents_grant <agent> <command> <until> · agents_ungrant <agent|all> [command] · agents_ungrant_turn <session>
agents_grant() {
  [[ -n "${3:-}" ]] || return 1
  mkdir -p "${agents_grants%/*}"
  { [[ -f "$agents_grants" ]] && awk -F '\t' -v a="$1" -v c="$2" -v u="$3" '!($1 == a && $2 == c && $3 == u)' "$agents_grants"
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$(agents_now)"; } > "$agents_grants.tmp"
  mv -f "$agents_grants.tmp" "$agents_grants"
  agents_sum_if_live
}
# A turn's grants end with it (takumi agent report idle), and every grant whose time has passed goes too.
agents_ungrant_turn() {
  [[ -f "$agents_grants" ]] || return 0
  awk -F '\t' -v s="turn:$1" -v now="$(agents_now)" '$3 != s && !($3 ~ /^[0-9]+$/ && $3 + 0 <= now + 0) && $3 != ""' "$agents_grants" > "$agents_grants.tmp" || true
  mv -f "$agents_grants.tmp" "$agents_grants"
  [[ -s "$agents_grants" ]] || rm -f "$agents_grants"
}
agents_ungrant() {
  [[ -f "$agents_grants" ]] || return 0
  if [[ "$1" == all ]]; then rm -f "$agents_grants"; agents_sum_if_live; return 0; fi
  awk -F '\t' -v a="$1" -v c="${2:-}" '!($1 == a && (c == "" || $2 == c))' "$agents_grants" > "$agents_grants.tmp" || true
  mv -f "$agents_grants.tmp" "$agents_grants"
  [[ -s "$agents_grants" ]] || rm -f "$agents_grants"
  agents_sum_if_live
}

# agents_ungrant_since <agent> <time>: what you let it do without asking from then on ends. 1 when there was nothing.
agents_ungrant_since() {
  [[ -f "$agents_grants" ]] && awk -F '\t' -v a="$1" -v t="$2" '$1 == a && $4 + 0 >= t + 0 { f = 1 } END { exit !f }' "$agents_grants" || return 1
  awk -F '\t' -v a="$1" -v t="$2" '!($1 == a && $4 + 0 >= t + 0)' "$agents_grants" > "$agents_grants.tmp" || true
  mv -f "$agents_grants.tmp" "$agents_grants"
  [[ -s "$agents_grants" ]] || rm -f "$agents_grants"
  agents_sum_if_live
}

# --- Turns: snapshots of the folder an agent works in -------------------------------------------------------
# Each folder gets a private git store under agents_state/turns, its work tree the folder itself, so your own
# repository, its index and its branches are never touched, and a folder that is no repository is kept too. A
# snapshot is every file git would see (your .gitignore is honoured; .git itself never is), as a commit on
# refs/heads/turns. A snapshot the same as the last is not made. Home itself and / are never snapshotted.

# agents_turns_git <folder>: the folder's store.
agents_turns_git() { printf '%s/turns/%s.git' "$agents_state" "$(printf '%s' "$1" | cksum | awk '{ print $1 }')"; }
# agents_tg <folder> <git arguments>: git on the folder's store, with its own index.
agents_tg() {
  local d=$1 g; g=$(agents_turns_git "$d"); shift
  GIT_INDEX_FILE="$g/${agents_index:-takumi-index}" git --git-dir="$g" --work-tree="$d" -c core.autocrlf=false -c core.quotepath=false \
    -c user.name=Takumi -c user.email=takumi@localhost -c advice.addEmbeddedRepo=false "$@"
}
# agents_turns_ok <folder>: true for a folder that may be snapshotted.
agents_turns_ok() {
  local d=$1
  [[ -n "$d" && -d "$d" && "$d" != / && "$d" != "$HOME" && "$d" != "$HOME/" ]] && command -v git >/dev/null
}

# agents_snapshot <folder> <agent> <label>: a snapshot; prints its id when one was made. Never fails.
agents_snapshot() {
  local d=$1 g tree parent ptree c n
  agents_turns_ok "$d" || return 0
  g=$(agents_turns_git "$d")
  if [[ ! -d "$g" ]]; then
    mkdir -p "${g%/*}" && git init -q --bare "$g" 2>/dev/null || return 0
    printf '%s\n' "$d" > "$g/takumi-folder"
  fi
  n=$(cd "$d" && { git -c core.quotepath=false ls-files --others --cached --exclude-standard 2>/dev/null || find . -type f; } | head -n $(( agents_turn_limit + 1 )) | wc -l | tr -d ' ')
  (( n <= agents_turn_limit )) || return 0
  agents_tg "$d" add -A . >/dev/null 2>&1 || return 0
  tree=$(agents_tg "$d" write-tree 2>/dev/null) || return 0
  parent=$(agents_tg "$d" rev-parse -q --verify refs/heads/turns 2>/dev/null || true)
  if [[ -n "$parent" ]]; then ptree=$(agents_tg "$d" rev-parse "$parent^{tree}" 2>/dev/null || true); [[ "$ptree" != "$tree" ]] || return 0; fi
  c=$(printf '%s\t%s\n' "$2" "$3" | agents_tg "$d" commit-tree "$tree" ${parent:+-p "$parent"} 2>/dev/null) || return 0
  agents_tg "$d" update-ref refs/heads/turns "$c" 2>/dev/null || return 0
  printf '%s' "$c"
}

# agents_step <folder> <agent> <time>: a snapshot after one change, for going back to a moment in the middle of a turn
# (takumi agent back --at). On refs/heads/steps with an index of its own, so that the turns keep their numbers and a
# turn's own snapshot never waits for one of these. Several changes at once wait for each other. Never fails.
agents_step() {
  local d=$1 g tree parent c i agents_index=takumi-steps
  agents_turns_ok "$d" || return 0
  g=$(agents_turns_git "$d"); [[ -d "$g" ]] || return 0        # a folder too large to keep has no store
  [[ -f "$g/$agents_index" ]] || cp "$g/takumi-index" "$g/$agents_index" 2>/dev/null || true
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    agents_tg "$d" add -A . >/dev/null 2>&1 && break
    [[ -e "$g/$agents_index.lock" && $i -lt 20 ]] || return 0
    sleep 0.25
  done
  tree=$(agents_tg "$d" write-tree 2>/dev/null) || return 0
  parent=$(agents_tg "$d" rev-parse -q --verify refs/heads/steps 2>/dev/null || true)
  [[ -z "$parent" || "$(agents_tg "$d" rev-parse "$parent^{tree}" 2>/dev/null)" != "$tree" ]] || return 0
  c=$(printf '%s\t%s\n' "$2" "changed" | GIT_COMMITTER_DATE="$3 +0000" agents_tg "$d" commit-tree "$tree" ${parent:+-p "$parent"} 2>/dev/null) || return 0
  agents_tg "$d" update-ref refs/heads/steps "$c" 2>/dev/null || true
}
# agents_kept_by <folder> <time>: the newest snapshot of either kind made by then.
agents_kept_by() {
  { agents_tg "$1" log --format='%ct %H' refs/heads/turns || true; agents_tg "$1" log --format='%ct %H' refs/heads/steps || true; } 2>/dev/null \
    | awk -v at="$2" '$1 <= at && $1 > best { best = $1; id = $2 } END { if (id) print id }'
}

# agents_turns <folder>: the snapshots, newest first: number <TAB> time <TAB> agent <TAB> label <TAB> files changed.
agents_turns() {
  local d=$1 i=0 c t s a l n
  [[ -d "$(agents_turns_git "$d")" ]] || return 0
  agents_tg "$d" rev-parse -q --verify refs/heads/turns >/dev/null 2>&1 || return 0
  while IFS=$'\t' read -r c t a l; do
    i=$((i + 1))
    n=$(agents_tg "$d" diff-tree --no-commit-id -r --root --name-only "$c" 2>/dev/null | wc -l | tr -d ' ')
    printf '%s\t%s\t%s\t%s\t%s\n' "$i" "$t" "$a" "$l" "$n"
  done < <(agents_tg "$d" log --format='%H%x09%ct%x09%s' refs/heads/turns 2>/dev/null)
}

# agents_turn_id <folder> <number>: the snapshot with that number (1, the newest).
agents_turn_id() { agents_tg "$1" log --format=%H refs/heads/turns 2>/dev/null | sed -n "$2p"; }

# agents_back <folder> <snapshot>: the folder as it was then. What is there now is snapshotted first, so going
# back can itself be undone; files made since go, files changed or removed since come back as they were.
agents_back() {
  local d=$1 target=$2 now f
  now=$(agents_snapshot "$d" takumi "before turning back")
  [[ -n "$now" ]] || now=$(agents_tg "$d" rev-parse -q --verify refs/heads/turns)
  while IFS= read -r f; do [[ -n "$f" ]] && rm -f "$d/$f"; done < <(agents_tg "$d" diff --name-only --no-renames --diff-filter=A "$target" "$now" 2>/dev/null)
  agents_tg "$d" read-tree "$target" && agents_tg "$d" checkout-index -a -f
}

# --- The Pen: an agent shut in with its folder (bubblewrap, https://github.com/containers/bubblewrap) -------
# The system is there to read and run (/ read-only); your home is an empty one, with only the folder it works in
# to write, the agent's own settings and sign-in, Takumi's record of it, and what it builds with (git's name,
# mise's languages) to read. Your keys (~/.ssh, ~/.gnupg, the keyring), browsers, documents, other projects and
# the session's sockets (the screen, the clipboard, the SSH agent) are not there. No new privileges: sudo cannot
# work in it. The network stays, because the agent talks to its model over it; pushing needs credentials it
# does not have. Takumi's own tools are left out (TAKUMI_AGENT_TOOLS=off): they act on the desktop it cannot see.

# agents_pen_args <agent> <folder>: bwrap's arguments, one a line, up to the -- before the program.
agents_pen_args() {
  local a=$1 d=$2 h=$HOME r=${XDG_RUNTIME_DIR:-/run/user/$(id -u)} p
  printf '%s\n' --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --tmpfs "$r" --tmpfs "$h" \
    --unshare-pid --unshare-ipc --die-with-parent --unsetenv SSH_AUTH_SOCK --unsetenv DBUS_SESSION_BUS_ADDRESS \
    --unsetenv WAYLAND_DISPLAY --unsetenv DISPLAY --setenv TAKUMI_PEN 1 --setenv TAKUMI_AGENT_TOOLS off \
    --setenv HOME "$h" --setenv XDG_RUNTIME_DIR "$r"
  # What it builds with, to read.
  for p in .gitconfig .config/git .local/bin .local/share/mise .config/mise .local/share/claude .opencode; do
    printf '%s\n' --ro-bind-try "$h/$p" "$h/$p"
  done
  # Its own settings and sign-in, to write.
  case "$a" in
    claude) for p in .claude .claude.json .config/claude; do printf '%s\n' --bind-try "$h/$p" "$h/$p"; done ;;
    codex) printf '%s\n' --bind-try "$h/.codex" "$h/.codex" ;;
    opencode) for p in .config/opencode .local/share/opencode .local/state/opencode; do printf '%s\n' --bind-try "$h/$p" "$h/$p"; done ;;
  esac
  # Takumi's record of it (the Core's rings, the ledger, the turns), and the folder it works in.
  mkdir -p "$agents_dir" "$agents_state"
  printf '%s\n' --bind "$agents_dir" "$agents_dir" --bind "$agents_state" "$agents_state" --bind "$d" "$d" --chdir "$d"
}

# agents_pen_why <folder>: why an agent cannot be shut in there, or nothing when it can.
agents_pen_why() {
  local d=$1
  command -v bwrap >/dev/null || { echo "The Pen needs bubblewrap, which is not installed"; return; }
  case "$d" in "$HOME" | "$HOME/" | / ) echo "The Pen needs a project folder, not your whole home"; return ;; esac
  [[ "$d" == "$HOME"/* ]] || echo "The Pen works in a folder in your home"
}

# --- One stop for every agent (takumi agent stop, go, end; docs/development.md, "Stopping every agent") ------
# Every agent runs in one slice of yours, app-agents.slice inside app.slice, a scope each, with whatever it started.
# The kernel stops a slice whole: 1 in its cgroup.freeze and nothing in it runs until it is 0 again, 1 in its
# cgroup.kill and all of it ends (https://docs.kernel.org/admin-guide/cgroup-v2.html). No agent, model or network is
# asked. An agent you started yourself (claude, typed at a terminal) is found by name and moved in as you stop. What it
# started and let go (a server left running, whose parent is no longer the agent) is found by what the agent puts in the
# environment of every command it runs. An app with a window that an agent opened for you, such as your browser, is yours
# and goes on. One that systemd will not move (a login outside your desktop's session) is stopped by a signal (SIGSTOP)
# instead.
#   $XDG_RUNTIME_DIR/takumi/agents-stopped   there while they are stopped; a line for each one held by a signal: its
#                                            pid and when it started, so a number used again is never touched
agents_slice=${TAKUMI_AGENT_SLICE:-app-agents.slice}
agents_cgroups=${TAKUMI_CGROUPS:-/sys/fs/cgroup}
agents_stopped="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi/agents-stopped"
agents_names=${TAKUMI_AGENT_NAMES:-claude codex opencode gemini}
agents_proc=${TAKUMI_PROC:-/proc}

agents_are_stopped() { [[ -e "$agents_stopped" ]]; }
# agents_group: the slice's folder in the kernel's tree of groups, or fails when it has none.
agents_group() {
  local g
  g=$(systemctl --user show "$agents_slice" -p ControlGroup --value 2>/dev/null) || return 1
  [[ -n "$g" && -d "$agents_cgroups$g" ]] && printf '%s' "$agents_cgroups$g"
}
# agents_busy <group>: true while something runs in the slice.
agents_busy() { grep -qx 'populated 1' "$1/cgroup.events" 2>/dev/null; }
agents_started() { sed 's/^.*) //' "/proc/$1/stat" 2>/dev/null | cut -d ' ' -f 20; }   # when a process started, in ticks

# agents_over <pid>: true for one that has ended: gone, or kept by the kernel until its parent asks (a parent held still
# never does).
agents_over() {
  local s
  s=$(sed 's/^.*) //' "/proc/$1/stat" 2>/dev/null) || return 0
  [[ "$s" == [ZX]* ]]
}

# agents_scope <slice> <name> <what it is> <pid>…: moves processes into a scope of their own in that slice.
agents_scope() {
  local slice=$1 unit="takumi-$2-$$-$RANDOM.scope" what=$3; shift 3
  command -v busctl >/dev/null || return 1
  busctl --user --quiet call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager \
    StartTransientUnit 'ssa(sv)a(sa(sv))' "$unit" fail 4 Description s "$what" \
    Slice s "$slice" CollectMode s inactive-or-failed PIDs au "$#" "$@" 0 >/dev/null 2>&1
}
# agents_adopt <name> <pid>…: moves processes into the agents' slice. Waits until they are there.
agents_adopt() {
  local name=$1 i; shift
  agents_scope "$agents_slice" "agent-$name" "Takumi: a coding agent and what it started" "$@" || return 1
  for (( i = 0; i < 60; i++ )); do
    [[ "$(ps -o cgroup= -p "$1" 2>/dev/null)" != *"$agents_slice"* ]] || return 0
    ! agents_over "$1" || return 1
    sleep 0.01
  done
  return 1
}
# agents_spare: an app with a window that an agent in the slice opened moves out of it, with what that app started, so
# it goes on. After the freeze: held still, it starts nothing while it is moved. One that cannot be moved stays held.
agents_spare() {
  local rows root pids p
  rows=$(agents_strays | awk -F '\t' '$4 == "app"')
  while IFS= read -r root; do
    [[ -n "$root" ]] || continue
    pids=(); while IFS= read -r p; do pids+=("$p"); done < <(awk -F '\t' -v r="$root" '$1 == r { print $3 }' <<< "$rows")
    agents_scope app.slice app "An app a coding agent opened" "${pids[@]}" && continue
    for p in "${pids[@]}"; do agents_scope app.slice app "An app a coding agent opened" "$p" || true; done   # one had ended
  done < <(cut -f 1 <<< "$rows" | awk '!seen[$0]++')
}

# agents_windows: the processes that have a window, on one line.
agents_windows() {
  command -v niri >/dev/null || return 0
  niri msg --json windows 2>/dev/null | jq -r '[.[].pid // empty] | join(" ")' 2>/dev/null || true
}
# agents_marked: <pid>=<agent> for each process that a coding agent's command started, whoever its parent is now, from
# its environment. Claude Code sets CLAUDE_CODE_CHILD_SESSION for the commands it runs (not CLAUDECODE, which an editor's
# own terminal has too, where you type: https://code.claude.com/docs/en/env-vars), Codex CODEX_THREAD_ID, and takumi
# agent run TAKUMI_AGENT_SESSION. OpenCode's is not known here.
agents_marked() {
  { grep -Haoz -E '^(CLAUDE_CODE_CHILD_SESSION=1|CODEX_THREAD_ID=|TAKUMI_AGENT_SESSION=[a-z]+)' "$agents_proc"/[0-9]*/environ 2>/dev/null || true; } |
    tr '\0' '\n' | sed -n -e 's#^.*/\([0-9]*\)/environ:CLAUDE_CODE_.*#\1=claude#p' -e 's#^.*/\([0-9]*\)/environ:CODEX_.*#\1=codex#p' \
      -e 's#^.*/\([0-9]*\)/environ:TAKUMI_AGENT_SESSION=\([a-z]*\)$#\1=\2#p'
}
# agents_strays [all]: agents of yours that run outside the slice, with all they started: root <TAB> agent <TAB> pid
# <TAB> kind, a line for each process. An agent is known by its program's name, or its script's under node, bun or deno.
# kind is agent, left for what an agent started and let go, or app for an app with a window that is still in the slice
# (agents_spare). The desktop itself never counts as left: an agent working on Takumi may have started it.
# An app is a process with a window, or a Flatpak's own scope, and what it started, up to an agent inside it. A terminal
# is none: what an agent runs in one is still the agent's. all: apps count as the agent's too.
agents_strays() {
  local windows=""; [[ "${1:-}" == all ]] || windows=$(agents_windows)
  ps -ww -u "$(id -u)" -o pid=,ppid=,stat=,cgroup:512=,comm=,args= 2>/dev/null | awk -v names="$agents_names" -v slice="$agents_slice" \
    -v marks="$(agents_marked | tr '\n' ' ')" -v windows="$windows" -v all="${1:-}" '
    function base(s) { sub(/^.*\//, "", s); return s }
    BEGIN { n = split(names, l, " "); for (i = 1; i <= n; i++) known[l[i]] = 1
            n = split(windows, l, " "); for (i = 1; i <= n; i++) window[l[i]] = 1
            n = split(marks, l, " "); for (i = 1; i <= n; i++) { split(l[i], kv, "="); mark[kv[1]] = kv[2] } }
    $3 ~ /^[ZX]/ { next }                                   # ended already
    { up[$1] = $2; order[++c] = $1; inside[$1] = index($4, slice) > 0
      a = base($6); s = a ~ /^(node|bun|deno)$/ ? base($7) : ""
      if ($5 in known) is[$1] = $5; else if (a in known) is[$1] = a; else if (s in known) is[$1] = s
      if ($5 ~ /^(qs|quickshell|niri|niri-session|systemd)$/) desktop[$1] = 1
      terminal = $5 ~ /^(kitty|foot|footclient|alacritty|ghostty|wezterm|wezterm-gui|konsole|xterm|ptyxis|gnome-terminal.*|kgx)$/ || $0 ~ /\/terminal[.]qml/
      if (all == "" && !terminal && ($1 in window || $4 ~ /\/app-flatpak-/)) app[$1] = 1 }
    END { for (i = 1; i <= c; i++) { p = order[i]; root = ""; q = p; hops = 0
            if (inside[p]) {
              while (q in up && inside[q] && !(q in is) && hops++ < 64) { if (q in app) { printf "%s\tapp\t%s\tapp\n", q, p; break }; q = up[q] }
              continue }
            while (q in up && hops++ < 64) { if (q in is) root = q; if (q in app) break; q = up[q] }
            if (root != "") { printf "%s\t%s\t%s\tagent\n", root, is[root], p; continue }
            if (q in app) continue
            q = p; hops = 0
            while (q in up && hops++ < 64) { if (q in desktop) { root = ""; break }; if (q in mark) root = q; q = up[q]; if (!(q in mark)) break }
            if (root != "") printf "%s\t%s\t%s\tleft\n", root, mark[root], p } }'
}
# agents_above: true when an agent is among this process's parents, so stopping the agents would stop it too. An app
# between them makes no difference here: what it runs may still have been asked for by the agent.
agents_above() {
  grep -q "$agents_slice" /proc/self/cgroup 2>/dev/null || agents_strays all | awk -F '\t' -v me="$$" '$3 == me { f = 1 } END { exit !f }'
}

# agents_gather: each stray moved into the slice, or held by a signal. Looks again until a look finds none, since one
# may start something as it is moved. Prints nothing; 1 when some still run after five looks.
agents_gather() {
  local look rows root name kind pids p left
  for look in 1 2 3 4 5; do
    rows=$(agents_strays); left=""
    while IFS=$'\t' read -r root name p kind; do
      [[ -n "$p" && "$kind" != app ]] || continue
      grep -qx "$p $(agents_started "$p")" "$agents_stopped" 2>/dev/null || left+="$root"$'\t'"$name"$'\t'"$p"$'\t'"$kind"$'\n'
    done <<< "$rows"
    [[ -n "$left" ]] || return 0
    while IFS=$'\t' read -r root name kind; do
      pids=(); while IFS= read -r p; do pids+=("$p"); done < <(awk -F '\t' -v r="$root" '$1 == r { print $3 }' <<< "$left")
      # A ring in the Core for an agent; what one left running has none of its own.
      [[ "$kind" != agent ]] || agents_known "$root" || agents_put "$agents_dir/found-$root.json" "$(jq -cn --arg s "found-$root" --arg a "$name" --arg n "$(agents_label "$name")" \
        --arg d "$(readlink "/proc/$root/cwd" 2>/dev/null || true)" --arg w "$(agents_window "$root")" --argjson p "$root" --argjson t "$(agents_now)" \
        '{session: $s, agent: $a, name: $n, pid: $p, dir: $d, since: $t, state: "working", changed: $t, window: ($w | tonumber? // null), found: true}')"
      agents_adopt "$name" "${pids[@]}" && continue
      # systemd refuses them all when one has just ended, as a short command does: then one at a time, parents first,
      # so that each is held before it starts another.
      for p in "${pids[@]}"; do
        [[ "$(ps -o cgroup= -p "$p" 2>/dev/null)" != *"$agents_slice"* ]] || continue
        agents_adopt "$name" "$p" && continue
        ! agents_over "$p" || continue
        kill -STOP "$p" 2>/dev/null && printf '%s %s\n' "$p" "$(agents_started "$p")" >> "$agents_stopped"
      done
    done < <(cut -f 1,2,4 <<< "$left" | awk 'NF && !seen[$0]++')
  done
  return 1
}
# agents_known <pid>: true when that process is a session already written.
agents_known() {
  local f
  for f in "$agents_dir"/*.json; do [[ -f "$f" ]] && [[ "$(jq -r '.pid // 0' "$f" 2>/dev/null)" == "$1" ]] && return 0; done
  return 1
}
# agents_held <signal>: that signal to each process held by one, when it is still the same process.
agents_held() {
  local p at
  while read -r p at; do
    [[ -n "$at" && "$(agents_started "$p")" == "$at" ]] && kill "-$1" "$p" 2>/dev/null || true
  done < "$agents_stopped"
}
# agents_refuse: a no to each question an agent waits on (takumi agent ask, and sudo's password: an empty line), so
# nothing said yes to later was asked before the stop. The Core stops asking.
agents_refuse() {
  local f pid
  for f in "${XDG_RUNTIME_DIR:-/tmp}"/takumi-agent-ask.* "${XDG_RUNTIME_DIR:-/tmp}"/takumi-askpass.*; do
    [[ -p "$f" ]] || continue
    pid=${f##*.}
    [[ "$f" == */takumi-agent-ask.* || "$(ps -o cgroup= -p "$pid" 2>/dev/null)" == *"$agents_slice"* ]] || continue
    ( exec 4<>"$f"; if [[ "$f" == */takumi-agent-ask.* ]]; then echo no >&4; else echo >&4; fi; sleep 0.2 ) 2>/dev/null &
    shell_call -c takumi approvals gone "$f" >/dev/null 2>&1 || true
  done
}

# agents_halt: stops every agent. 0 all stopped · 3 none runs · 1 some may still run.
agents_halt() {
  local g i rc=0
  mkdir -p "$agents_dir"; : >> "$agents_stopped"        # from here takumi agent run starts none
  systemctl --user start "$agents_slice" >/dev/null 2>&1 || true
  g=$(agents_group) || g=""
  [[ -z "$g" ]] || echo 1 > "$g/cgroup.freeze" 2>/dev/null || true      # the ones in the slice, at once
  agents_spare
  agents_gather || rc=1
  if [[ -n "$g" ]] && agents_busy "$g"; then
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      ! grep -qx 'frozen 1' "$g/cgroup.events" 2>/dev/null || break
      sleep 0.05
    done
    grep -qx 'frozen 1' "$g/cgroup.events" 2>/dev/null || rc=1
  elif [[ ! -s "$agents_stopped" && $rc == 0 ]]; then
    agents_release; return 3
  fi
  agents_refuse; agents_ungrant all; agents_sum
  return "$rc"
}
# agents_release: lets them go on. The ones found by name keep their place in the slice, and their ring in the Core.
agents_release() {
  local g
  [[ ! -e "$agents_stopped" ]] || agents_held CONT
  if g=$(agents_group); then echo 0 > "$g/cgroup.freeze" || return 1; fi
  rm -f "$agents_stopped"
  agents_sum
}
# agents_finish: ends them all, stopped as they are: none of them runs again first.
agents_finish() {
  local g i
  agents_held KILL
  if g=$(agents_group); then
    echo 1 > "$g/cgroup.kill" || return 1
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do agents_busy "$g" || break; sleep 0.05; done
    ! agents_busy "$g" || return 1
  fi
  agents_release
}
