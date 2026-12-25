#!/usr/bin/env bash
# Hands (docs/hands.md): the assistant working the computer with you, live. Its settings, where it keeps what it
# needs, whether it is on, and the bridge its engine (lib/hands/engine.py) calls for what the assistant already
# does in bash: the key (lib/intent.sh's keyring or file), Takumi's commands as tools, a call checked against the
# manifest, a call run with the line that puts it back (lib/undo.sh), and Takumi's own words. Sourced by
# commands/hands/* and, through `hands_bridge`, by the engine; runs on bash 3.2.

__hands_lib=${BASH_SOURCE[0]%/*}; [[ "$__hands_lib" == "${BASH_SOURCE[0]}" ]] && __hands_lib=.
declare -F intent_get >/dev/null || . "$__hands_lib/intent.sh"
declare -F undo_resolve >/dev/null || . "$__hands_lib/undo.sh"
declare -F words >/dev/null || . "$__hands_lib/words.sh"

hands_conf="$HOME/.config/takumi/hands.toml"
hands_state="$HOME/.local/state/takumi/hands"                  # the transcripts and acts, the last thirty sessions
hands_run="${XDG_RUNTIME_DIR:-$hands_state/run}/takumi/hands"  # pid, state.json, draw.json, inbox, ask.json, answer, touched, own
hands_engine_py="$__hands_lib/hands/engine.py"
# Read by commands/hands/always.
# shellcheck disable=SC2034
hands_always="$HOME/.config/takumi/hands.md"                   # what you want of Hands every time, in your words

# --- Settings: ~/.config/takumi/hands.toml, the same one-line form as intent.toml (engine, model, speed, pace, listen, confirm, sees, words) ---

hands_get() {  # <key>: its value, or the default
  local intent_conf=$hands_conf v
  v=$(intent_get "$1")
  if [[ -z "$v" ]]; then case "$1" in speed) v=normal ;; words) v=ink ;; pace) v=default ;; listen) v=held ;; sees) v=screen ;; esac; fi
  if [[ $1 == confirm && $v != countdown ]]; then v=always; fi   # it goes on without a yes only where the person chose that, spelled right
  if [[ $1 == sees ]]; then case "$v" in window|names) ;; *) v=screen ;; esac; fi
  printf '%s' "$v"
}
hands_set() {  # <key> <value>
  local intent_conf=$hands_conf
  [[ -f "$hands_conf" ]] || { mkdir -p "${hands_conf%/*}"; echo "# Hands (docs/hands.md): takumi hands speed, confirm and setup write this." > "$hands_conf"; }
  intent_set "$1" "$2"
}

# Use an explicit choice first. Never jump to a different account because a key or login is missing.
hands_engine() {
  local e; e=$(hands_get engine)
  [[ -n "$e" ]] || e=$(intent_engine)
  case "$e" in claude|codex|anthropic|openai) printf '%s' "$e" ;; esac
}

# The model. At the default pace: hands.toml's, else the assistant's when it uses the same service, else the
# service's best model for computer use. At the fastest pace: the service's quickest model that has a computer-use
# tool (Claude Haiku 5.5 takes the computer use toolset; OpenAI calls GPT-6.1 Terra its fast one for computer use).
hands_model() {  # <engine>
  local m
  # Account models vary. Let each signed-in client choose its own default.
  case "$1" in claude|codex) return 0 ;; esac
  if [[ "$(hands_get pace)" == fastest ]]; then
    case "$1" in anthropic) echo claude-haiku-5-5 ;; openai) echo gpt-6.1-terra ;; esac
    return 0
  fi
  m=$(hands_get model)
  if [[ -z "$m" && "$(intent_engine)" == "$1" ]]; then m=$(intent_get model); fi
  case "$1" in
    anthropic) [[ "$m" == claude-* ]] || m=claude-opus-5-6 ;;
    openai) [[ -n "$m" && "$m" != claude-* ]] || m=gpt-6.2-sol ;;
  esac
  printf '%s' "$m"
}
hands_effort() { if [[ "$(hands_get pace)" == fastest ]]; then echo low; else echo medium; fi; }   # how long the model thinks

hands_provider() {
  case "$1" in claude) echo "Claude Code" ;; codex) echo Codex ;; openai) echo OpenAI ;; anthropic) echo Anthropic ;; esac
}

hands_agent_bin() {
  local b
  b=$(type -P "$1" || true)
  [[ -n "$b" ]] || b="$HOME/.local/bin/$1"
  [[ -x "$b" && -f "$b" ]] || return 1
  case "$b" in /*) printf '%s\n' "$b" ;; *) printf '%s/%s\n' "$PWD" "$b" ;; esac
}

# Both clients return zero on a signed-in account. Keep identity and diagnostics private.
# Run outside the current project, without feeding a conversation's answers to a client.
hands_agent_ready() {
  local bin who login
  who=$(hands_provider "$1")
  if ! bin=$(hands_agent_bin "$1"); then
    hands_why=$(words "Open {provider} to install it and sign in. Run takumi agent open {engine}." provider="$who" engine="$1")
    return 3
  fi
  case "$1" in claude) login="claude auth login"; set -- "$bin" auth status ;; codex) login="codex login"; set -- "$bin" login status ;; esac
  if ( cd / && unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN OPENAI_API_KEY CODEX_API_KEY CLAUDECODE \
        CLAUDE_CODE_USE_BEDROCK CLAUDE_CODE_USE_VERTEX CLAUDE_CODE_USE_FOUNDRY && {
    if command -v timeout >/dev/null; then timeout -k 1 8 "$@"; else "$@"; fi
  } ) </dev/null >/dev/null 2>&1; then return 0; fi
  hands_why=$(words "Could not verify the {provider} sign-in. Run {login} and try again." provider="$who" login="$login")
  return 3
}

# hands_ready: true when Hands can start; else hands_why says what it needs, in words, and the status is 3.
hands_why=""
hands_ready() {
  local e=${1:-}; [[ -n "$e" ]] || e=$(hands_engine)
  if [[ -z "$e" ]]; then
    hands_why=$(words "Choose Claude Code, Codex or an API key. Run takumi hands setup.")
    return 3
  fi
  case "$e" in claude|codex) hands_agent_ready "$e"; return ;; esac
  intent_key "$e" >/dev/null 2>&1 && return 0
  hands_why=$(words "Hands has no {provider} key yet. Run takumi hands setup {engine}." provider="$(hands_provider "$e")" engine="$e")
  return 3
}

# --- Running ---

hands_pid() {  # the engine's process, when it runs
  local p
  [[ -f "$hands_run/pid" ]] || return 1
  p=$(head -n 1 "$hands_run/pid" 2>/dev/null); [[ "$p" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$p" 2>/dev/null || return 1
  printf '%s' "$p"
}
hands_on() { hands_pid >/dev/null; }

hands_write() {  # <file> <text>: the whole file at once (a temp file, then a rename)
  printf '%s\n' "$2" > "$1.$$" && mv "$1.$$" "$1"
}

# hands_binds on|off: niri's binds while Hands is on, in the file defaults.kdl includes (optional=true). On: Escape
# runs takumi hands escape (twice quickly stops Hands, once gives the Esc back to the app). Off: the file stays,
# holding a comment only, so niri's watch on it stays simple. Off in a home where Hands never ran writes nothing.
hands_kdl="$HOME/.config/niri/takumi/hands.kdl"
hands_binds() {
  local body='// Hands is off'
  if [[ "$1" == on ]]; then
    body='// Hands is on: Esc twice, quickly, stops it (takumi hands escape). takumi hands stop empties this file.
binds {
    Escape repeat=false { spawn "takumi" "hands" "escape"; }
}'
    # What niri up to 26.04 does with the Esc given back: it goes past its binds (commands/hands/escape).
    if [[ "$(niri --version 2>/dev/null || true)" =~ ^niri\ (2[0-5]\.|26\.0[1-4]([^0-9]|$)) ]]; then : > "$hands_run/escape-direct"
    else rm -f "$hands_run/escape-direct"; fi
  else
    [[ -e "$hands_kdl" ]] || return 0
    [[ "$(cat "$hands_kdl" 2>/dev/null)" == "$body" ]] && return 0
  fi
  mkdir -p "${hands_kdl%/*}" && hands_write "$hands_kdl" "$body"
}

# --- Talking freely: hands.toml listen = "free" ---
# While Hands is on, a loop beside the engine runs takumi voice listen --until-quiet over and over (commands/voice/
# listen: the recording stays in memory, written down on this computer) and puts each thing heard in the inbox as
# voice-free; the engine and its model leave alone what is plainly said to someone else. Nothing heard (exit 4)
# listens again; dictation not set up (exit 3) ends the loop, said once. It does not listen while Takumi speaks
# (takumi voice say: pw-play's "Takumi speaking") or while the Core's own talk key listens, and drops what it heard
# if the talk key was held meanwhile: that comes in as voice-held. The microphone is in use the whole time, and the
# Core's privacy mark says so. Its pid in $hands_run/listen.pid; hands_clear ends it.
hands_listen_pid() {
  local p; p=$(cat "$hands_run/listen.pid" 2>/dev/null || true)
  [[ "$p" =~ ^[0-9]+$ ]] && kill -0 "$p" 2>/dev/null && printf '%s' "$p"
}
hands_speaking() { pgrep -f 'Takumi speaking|commands/voice/say' >/dev/null 2>&1; }
hands_held_talk() {  # a takumi voice listen that is not the loop's own: the Core's talk key held
  # The listener's own meter and transcription subshells can all match its command line.
  # Each actual recording has one owner, named by commands/voice/listen on its WAV.
  local wav p
  for wav in "${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"/takumi-talk-*.wav; do
    [[ -f "$wav" ]] || continue
    p=${wav##*/takumi-talk-}; p=${p%.wav}
    [[ "$p" =~ ^[1-9][0-9]*$ && "$p" != "${1:-}" ]] && kill -0 "$p" 2>/dev/null && return 0
  done
  return 1
}
hands_listen_loop() {
  local child="" out="$hands_run/heard.$$" rc held line n=0 session
  session=$(hands_pid) || return 1
  trap '[[ -z "$child" ]] || kill -TERM "$child" 2>/dev/null; rm -f "$out"; exit 0' TERM INT HUP
  trap 'rm -f "$out"' EXIT
  while [[ "$(hands_pid)" == "$session" ]]; do
    if hands_speaking || hands_held_talk; then sleep 0.3; continue; fi
    takumi voice listen --until-quiet </dev/null >"$out" 2>/dev/null &
    child=$!
    held=no
    rc=0
    while kill -0 "$child" 2>/dev/null; do
      hands_held_talk "$child" && held=yes
      sleep 0.2
    done
    wait "$child" || rc=$?
    child=""
    case "$rc" in
      0) n=0; line=$(sed -n 's/^heard //p' "$out" | tail -n 1)
         if [[ -n "$line" && $held == no ]]; then hands_tell "$line" voice-free "$session" || break; fi ;;
      3) takumi notice mic "$(words "Hands cannot listen freely until dictation is set up: takumi voice setup")" >/dev/null 2>&1 || true
         printf '%s
' "$(words "Hands cannot listen freely until dictation is set up: takumi voice setup")" >> "$hands_state/engine.log"
         break ;;
      4) n=0 ;;
      *) n=$((n + 1))
         if (( n >= 5 )); then
           takumi notice micOff "$(words "Hands stopped listening. Check your microphone in Sound.")" >/dev/null 2>&1 || true
           break
         fi
         sleep 1 ;;
    esac
    : > "$out"
  done
  rm -f "$out"
  [[ "$(cat "$hands_run/listen.pid" 2>/dev/null)" != "$$" ]] || rm -f "$hands_run/listen.pid"
}
hands_listen_start() {
  [[ "$(hands_get listen)" == free ]] || return 0
  hands_listen_pid >/dev/null && return 0
  local run=(bash -c '. "$0"; hands_listen_loop' "$__hands_lib/hands.sh")
  if command -v setsid >/dev/null; then setsid "${run[@]}" </dev/null >/dev/null 2>>"$hands_state/engine.log" &
  else nohup "${run[@]}" </dev/null >/dev/null 2>>"$hands_state/engine.log" & fi
  printf '%s\n' "$!" > "$hands_run/listen.pid"
}
hands_listen_stop() {
  local p; p=$(hands_listen_pid) || { rm -f "$hands_run/listen.pid"; return 0; }
  kill -TERM "$p" 2>/dev/null || true
  rm -f "$hands_run/listen.pid"
}

# hands_engine_run: the engine in the foreground, and what it leaves set right however it ends (asked, idle, the
# lock, a crash): niri's Esc bind emptied, the state off, nothing drawn. A newer engine already on is left alone.
# One that ended without being asked to says so: a row that is simply gone leaves you guessing.
hands_engine_run() {
  local rc=0 why=""
  trap 'hands_on || hands_clear' EXIT
  python3 "$hands_engine_py" </dev/null >/dev/null || rc=$?
  hands_on && return "$rc"
  why=$(cat "$hands_run/ended" 2>/dev/null || true)
  if (( rc == 0 )); then
    [[ "$why" != idle ]] || takumi notice pointer "Hands went to rest" "nothing was asked of it for ten minutes" -1 6 >/dev/null 2>&1 || true
  elif (( rc != 3 )) && [[ "$why" != asked ]]; then
    takumi notice warn "Hands closed unexpectedly" "press Super+Alt+Space to start it again" -1 10 >/dev/null 2>&1 || true
  fi
  return "$rc"
}

# hands_start: the engine in the background, its own session, its errors in $hands_state/engine.log (never a key,
# never a picture). Waits for it to say it is on.
hands_published() {
  local pid
  pid=$(hands_pid) || return 1
  jq -e --arg pid "$pid" '.on and (.session | tostring) == $pid' "$hands_run/state.json" >/dev/null 2>&1
}

hands_start() {
  local i
  command -v python3 >/dev/null || return 1
  ( umask 077; mkdir -p "$hands_run" "$hands_state" )
  rm -f "$hands_run/answer" "$hands_run/ask.json" "$hands_run/pid" "$hands_run/ended"
  # Replace the file. An old writer with its descriptor open cannot reach the next session.
  : > "$hands_run/inbox.$$"; mv "$hands_run/inbox.$$" "$hands_run/inbox"
  local run=(bash -c '. "$0"; hands_engine_run' "$__hands_lib/hands.sh")
  if command -v setsid >/dev/null; then
    setsid "${run[@]}" </dev/null >/dev/null 2>"$hands_state/engine.log" &
  else
    nohup "${run[@]}" </dev/null >/dev/null 2>"$hands_state/engine.log" &
  fi
  # The engine claims its PID before it publishes state. The panel needs both. A busy or a small computer takes a few
  # seconds over what a fast one does at once: it is waited for as long as it lives, forty seconds at most (reading the
  # key alone may take thirty, while the keyring is being unlocked). One that is not on by then is not left to come later.
  for (( i = 0; i < 400; i++ )); do
    hands_published && { hands_binds on; hands_listen_start; return 0; }
    kill -0 $! 2>/dev/null || return 1
    sleep 0.1
  done
  kill -TERM "$(hands_pid || echo $!)" 2>/dev/null || true
  return 1
}

# hands_a11y_on: turns on the AT-SPI bus's IsEnabled when it is off (see.py's accessibility()), and leaves it on:
# Chromium and Electron name their parts only when it was on as they started. Prints "turned" when it turned it
# on; nothing when it was on already or cannot be read (no session bus, no python-gobject, the fakes in the tests).
hands_a11y_on() {
  [[ -n "${TAKUMI_HANDS_FAKE_SEE:-}" ]] && return 0
  python3 - "$__hands_lib/hands" 2>/dev/null <<'PY' || true
import sys
sys.path.insert(0, sys.argv[1])
import see
if not see.accessibility():
    see.accessibility(True)
    print("turned")
PY
}

# hands_stop: asks the engine to stop (it clears what it drew and what it asked), and makes sure it has.
hands_stop() {
  local p i
  p=$(hands_pid) || { hands_clear; return 0; }
  kill -TERM "$p" 2>/dev/null || true
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30; do
    kill -0 "$p" 2>/dev/null || { hands_clear; return 0; }
    sleep 0.1
  done
  hands_write "$hands_run/ended" asked
  kill -KILL "$p" 2>/dev/null || true
  hands_clear
}
hands_clear() {  # what an engine that is gone leaves: off, nothing drawn, nothing asked, Esc the app's own again
  hands_binds off
  [[ -d "$hands_run" ]] || return 0
  hands_listen_stop
  rm -f "$hands_run/pid" "$hands_run/ask.json"
  if [[ -f "$hands_run/state.json" ]] && jq -e '.on' "$hands_run/state.json" >/dev/null 2>&1; then
    hands_write "$hands_run/state.json" "$(jq -c '. + {on: false, mode: "stopping", rev: ((.rev // 0) + 1)}' "$hands_run/state.json")"
  fi
  if [[ -f "$hands_run/draw.json" ]]; then
    hands_write "$hands_run/draw.json" "$(jq -c '{rev: ((.rev // 0) + 1), items: []}' "$hands_run/draw.json" 2>/dev/null || echo '{"rev":1,"items":[]}')"
  fi
}

# hands_tell <words> [typed|voice-held|voice-free|control]: one instruction for the engine, on one line, marked with how
# it came: typed (the Palette, a command), said while holding the talk key, or heard while Hands listens freely. A
# control line is a sign from a button or a command, the same in every language: go, wait or clear.
hands_tell() {
  local session=${3:-} line
  [[ -n "$session" ]] || session=$(hands_pid) || return 1
  line=$(printf '%s' "$1" | tr '\n\r\t' '   ')
  # Open first, then check the live session while holding that same file.
  {
    [[ "$(hands_pid)" == "$session" ]] || return 1
    printf '%s\t%s\n' "${2:-typed}" "$line" >&8
  } 8>> "$hands_run/inbox"
}

# --- The bridge: `bash -c '. lib/hands.sh; hands_bridge <verb> …'`, from the engine ---
#   key <engine>          the key on stdout, for the engine's memory only (never an argument, never a file)
#   manifest              Takumi's commands a model may call, Hands' own left out
#   tools <kind>          those commands as tool definitions (anthropic, openai); the manifest file as $2
#   check <tool> <file>   a call (its input JSON on stdin) checked against the manifest file: the command with how it
#                         goes back (goes: {how, stays}, lib/undo.sh), or {why}
#   run <file>            a checked call (on stdin) run where nothing can answer it: {status, out, undo, stays, undo_argv}
#   terminal              a checked call (on stdin) opened in a terminal window, for one that asks or needs a password
#   catalogue             the file Takumi's own words are translated in (default/words/<code>.json), nothing for English
#   engine                {engine, model, why, endpoint, effort, binary}
hands_bridge() {
  local verb=${1:-}; shift || true
  case "$verb" in
    key) intent_key "$1" ;;
    manifest) intent_manifest | jq -c 'map(select(.group != "hands"))' ;;
    tools) intent_tools "$1" "$(cat "$2")" hands ;;
    check) intent_call "$(cat "$2")" "$1" "$(cat)" | jq -c "$undo_jq"'if .why then . else . + {goes: (undo_says | {how, stays})} end' ;;
    run)
      local call rc=0 out argv="[]"
      call=$(cat)
      intent_begin; trap intent_end EXIT
      intent_undo_arm
      out=$(TAKUMI_WHO=${TAKUMI_WHO:-hands} intent_run_quiet "$call") || rc=$?
      intent_undo_read "$call" "$rc"
      if [[ "$intent_undo" == "takumi "* ]]; then
        argv=$(undo_words "$intent_undo" | jq -Rsc 'split("\u0000") | map(select(. != ""))' 2>/dev/null) || argv="[]"
      fi
      printf '%s' "$out" | jq -Rsc --argjson s "$rc" --arg u "$intent_undo" --arg st "$intent_stays" --argjson a "$argv" '{status: $s, out: ., undo: $u, stays: $st, undo_argv: $a}' ;;
    terminal)
      local a words_=() call
      call=$(cat)
      while IFS= read -r a; do words_+=("$a"); done < <(intent_argv "$call")
      # Hands sees the screen, this window too, so what is secret stays out of it.
      intent_terminal env TAKUMI_READER=model takumi "${words_[@]}" ;;
    catalogue) words_language >/dev/null; [[ -z "$__words_lang" ]] || printf '%s\n' "$__words_file" ;;
    engine)
      local e why="" binary=""; e=$(hands_engine)
      # start checked sign-in. Keep client startup out of the engine's short readiness timeout.
      case "$e" in
        claude|codex) binary=$(hands_agent_bin "$e") || why=$(words "Choose Claude Code, Codex or an API key. Run takumi hands setup.") ;;
        *) hands_ready "$e" || why=$hands_why ;;
      esac
      local ep=""; [[ "$e" == openai && "$(intent_engine)" == openai ]] && ep=$(intent_get endpoint)
      jq -cn --arg e "$e" --arg m "$( [[ -n "$e" ]] && hands_model "$e")" --arg w "$why" --arg ep "$ep" \
        --arg effort "$(hands_effort)" --arg binary "$binary" '{engine: $e, model: $m, why: $w, endpoint: $ep, effort: $effort, binary: $binary}' ;;
    *) echo "hands_bridge: no verb $verb" >&2; return 2 ;;
  esac
}
