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
__agents_unlock() { rm -f "$agents_dir/.lock/writer"; rmdir "$agents_dir/.lock" 2>/dev/null || true; }
# agents_locked <function> [arguments]: one writer of a session at a time. Claude Code runs a hook for each of
# several tools at once, and each reads the session, changes it and writes it. The kernel holds the lock and lets go
# of it when its writer ends, however it ends: a slow writer is waited for, and one that was killed holds nobody up.
# After ten seconds the change is made all the same, so no agent is held up. What it runs does not inherit the lock.
agents_locked() {
  local lock="$agents_dir/.lock" tries=0 rc=0
  mkdir -p "$agents_dir"
  if command -v flock >/dev/null; then
    { flock -w 10 8 || true; "$@" 8>&- || rc=$?; } 8> "$agents_dir/.writer"
    return "$rc"
  fi
  # Without flock (the tests on a Mac): a folder with its writer's number in it, taken over once that one has ended,
  # and removed only by the one that made it.
  until mkdir "$lock" 2>/dev/null; do
    tries=$((tries + 1)); (( tries < 200 )) || { "$@" || rc=$?; return "$rc"; }
    if (( tries % 20 == 0 )) && ! kill -0 "$(cat "$lock/writer" 2>/dev/null || echo x)" 2>/dev/null; then __agents_unlock; fi
    sleep 0.05
  done
  sh -c 'echo "$PPID"' > "$lock/writer"   # this process itself, in the background too ($$ is its parent there)
  "$@" || rc=$?
  __agents_unlock
  return "$rc"
}
agents_alive() { [[ -n "$1" && "$1" != 0 ]] && kill -0 "$1" 2>/dev/null; }

# agents_label <agent>: its name as a person says it.
agents_label() { case "$1" in claude) echo "Claude Code" ;; codex) echo "Codex" ;; opencode) echo "OpenCode" ;; takumi) echo "Takumi" ;; *) echo "$1" ;; esac; }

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
  local f pid out="" one changed grants='[]'
  mkdir -p "$agents_dir"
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
      one=$(jq -c --argjson g "$grants" --argjson now "$(agents_now)" --argjson files "$changed" '. as $s
        | . + {grants: [$g[] | select(.agent == $s.agent)
            | if .until == ("turn:" + ($s.session | tostring)) then {command, until: "task", from}
              elif (.until | test("^[0-9]+$")) and (.until | tonumber) > $now then {command, until: (.until | tonumber), from}
              else empty end], files: $files}' "$f" 2>/dev/null) && out+="$one"$'\n'
    else rm -f "$f" "${f%.json}.changed"; fi
  done
  agents_put "$agents_summary" "$(printf '%s' "$out" | jq -sc 'sort_by(-.since)')"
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

agents_sum_if_live() { if [[ -d "$agents_dir" ]]; then agents_sum 2>/dev/null || true; fi; return 0; }   # after a grant changes

# agents_window <pid>: the niri window whose process is this one or one it came from (the terminal the agent
# runs in), by walking up the parents. Prints nothing when none is found.
agents_window() {
  local p=$1 wins id n=0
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
  GIT_INDEX_FILE="$g/takumi-index" git --git-dir="$g" --work-tree="$d" -c core.autocrlf=false -c core.quotepath=false \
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
