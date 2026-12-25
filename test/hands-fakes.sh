# shellcheck shell=bash
# The stand-ins behind test/hands, hands-told and hands-checks: a scripted model (TAKUMI_HANDS_FAKE_MODEL), the eyes
# and hands' own fakes (TAKUMI_HANDS_FAKE_SEE, TAKUMI_HANDS_FAKE_ACT) and a small world of fake takumi commands, in a
# folder of its own ($t). Sourced from the repository's root; sets $status, for `exit $status`. Nothing reaches a
# network.
# shellcheck disable=SC2034  # what it sets is read by the suite that sources it

repo=$PWD; status=0
t=$(mktemp -d "${TMPDIR:-/tmp}/takumi-hands.XXXXXX")
export DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent   # never the keyring of the person running this
t=$(cd "$t" && pwd -P)
cleanup() {
  [[ -f "$t/run/takumi/hands/pid" ]] && kill -KILL "$(cat "$t/run/takumi/hands/pid")" 2>/dev/null
  # A process the engine started may still be writing here for a moment.
  local n; for n in 1 2 3 4 5; do rm -rf "${t:?}" 2>/dev/null && return 0; sleep 0.3; done
  rm -rf "${t:?}"
}
trap cleanup EXIT
export FAKE=$t/fake HOME=$t/home XDG_RUNTIME_DIR=$t/run REPO=$repo PYTHONDONTWRITEBYTECODE=1
mkdir -p "$t/bin" "$FAKE" "$HOME" "$XDG_RUNTIME_DIR" "$t/commands" "$t/see"
jqdir=$(dirname "$(command -v jq)"); pydir=$(dirname "$(command -v python3)")
export PATH="$t/bin:$repo/bin:/usr/bin:/bin:$jqdir:$pydir"
export TAKUMI_COMMANDS="$t/commands"
export TAKUMI_HANDS_FAKE_MODEL=$t/model.jsonl TAKUMI_HANDS_FAKE_SEE=$t/see TAKUMI_HANDS_FAKE_ACT=$t/acts.jsonl
export TAKUMI_HANDS_SHOWN=0.02   # an act is shown a moment before it happens; where that is what is checked, longer
unset TAKUMI_CORE TAKUMI_HANDS_IDLE XDG_SESSION_ID
run=$XDG_RUNTIME_DIR/takumi/hands
kept=$HOME/.local/state/takumi/hands
check() { if eval "$2"; then :; else echo "hands: $1"; status=1; fi; }
# wait_for <seconds> <condition>
wait_for() { local n=$(( $1 * 10 )); while (( n > 0 )); do eval "$2" && return 0; sleep 0.1; n=$((n - 1)); done; return 1; }

# --- A world of fake commands, and fake programs: the lock (loginctl, pgrep), curl for setup.
ln -s "$repo/commands/hands" "$t/commands/hands"
fake_command() {  # <group/name> <about lines> <body>
  mkdir -p "$t/commands/${1%/*}"
  printf '#!/usr/bin/env bash\n: <<'"'"'ABOUT'"'"'\n%s\nABOUT\n%s\n' "$2" "$3" > "$t/commands/$1"
  chmod +x "$t/commands/$1"
}
fake_command theme/set $'summary: Switch to a theme by name\nusage: <name>\nrisk: 0\nundo: said' \
  '. "$REPO/lib/undo.sh"; undo_note theme set dawn; echo "theme set $*" >> "$FAKE/ran"; echo "Theme is $1"'
fake_command install/main $'summary: Install optional software by name\nusage: <name>\nrisk: 1' \
  'echo "install $*" >> "$FAKE/ran"; echo "Installed $1."'
# takumi voice listen, for talking freely: two things heard, then nothing heard, then dictation not set up; with
# $FAKE/listen-long it listens until stopped. takumi notice, for what Hands says once.
fake_command voice/listen $'summary: The ear\nusage: [--until-quiet]\nrisk: 0\nhidden: yes' '
n=$(( $(cat "$FAKE/listen.n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKE/listen.n"
if [[ -f "$FAKE/listen-long" ]]; then echo $$ > "$FAKE/listen.pid"; sleep 30; exit 4; fi
sleep 0.3
case $n in 1) echo "level 40"; echo "heard make the title bigger" ;; 2) echo "heard and not so bright" ;; 3) echo "Nothing heard"; exit 4 ;;
  *) echo "Dictation is not set up yet: takumi voice setup"; exit 3 ;; esac'
fake_command notice/main $'summary: A notice\nusage: <glyph> <words…>\nrisk: 0\nhidden: yes' 'printf "%s\n" "$*" >> "$FAKE/notices"'
# wtype, for the Esc given back; with $FAKE/wtype-echo it sends the Esc back through takumi hands escape, as a niri
# that routes virtual keys through its binds would (at most three deep, so a loop shows as a count, not a hang).
cat > "$t/bin/wtype" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >> "$FAKE/wtype"
if [[ -f "$FAKE/wtype-echo" ]] && (( ${ECHO_DEPTH:-0} < 3 )); then ECHO_DEPTH=$(( ${ECHO_DEPTH:-0} + 1 )) takumi hands escape >/dev/null; fi
FAKE
# niri as it is today: it sends wtype's keys past its binds, so no Esc given back comes back (escape-direct).
cat > "$t/bin/niri" <<'FAKE'
#!/usr/bin/env bash
[[ "${1:-}" == --version ]] && echo "niri 26.04 (8ed0da4)" || exit 1
FAKE
cat > "$t/bin/loginctl" <<'FAKE'
#!/usr/bin/env bash
[[ -f "$FAKE/locked" ]] && echo yes || echo no
FAKE
cat > "$t/bin/pgrep" <<'FAKE'
#!/usr/bin/env bash
exit 1
FAKE
cat > "$t/bin/curl" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" | jq -Rsc 'split("\n")[:-1]' >> "$FAKE/curl.args"
out=""; write=""; config=no
while (( $# )); do
  case "$1" in -o) out=$2; shift ;; -w) write=$2; shift ;; -K) [[ $2 == - ]] && config=yes; shift ;; -X|-H|--max-time|--data-binary) shift ;; esac
  shift
done
[[ $config == no ]] || { cat; echo; } >> "$FAKE/curl.stdin"
printf '%s' '{"data": [{"id": "gpt-5.2"}]}' > "$out"
printf '%s' "$(cat "$FAKE/curl.status" 2>/dev/null || echo 200)"
FAKE
chmod +x "$t/bin/"*
# The assistant's key, kept as takumi intent setup keeps it with no keyring (lib/intent.sh).
mkdir -p "$HOME/.config/takumi" "$HOME/.local/state/takumi/intent/keys"
printf 'engine = "anthropic"\n' > "$HOME/.config/takumi/intent.toml"
( umask 077; printf 'sk-ant-test-key-0123456789\n' > "$HOME/.local/state/takumi/intent/keys/anthropic" )

# --- What the eyes see: Mail with a Send button, a Bold toggle, a Subject field and a password field, the screenshot
# at half the logical size (scale 0.5), so Send's centre (1845, 40) is (922, 20) in the picture, (1844, 40) back.
python3 - "$t/see/look.png" <<'PY'
import struct, sys, zlib
def chunk(k, d): return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 2, 2, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"\x00" + b"\x10" * 6 + b"\x00" + b"\x10" * 6)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY
look() {  # <the focused part's id>
  jq -n --arg f "$1" '{output: "eDP-1", width: 1920, height: 1200, scale: 0.5,
    windows: [{id: 1, app_id: "org.gnome.Geary", title: "New message", focused: true, output: "eDP-1", x: 0, y: 0, w: 1920, h: 1200}],
    focused: {app_id: "org.gnome.Geary", title: "New message", pid: 42},
    parts: ([{id: "p1", role: "push button", name: "Send", x: 1800, y: 20, w: 90, h: 40, states: ["enabled"]},
             {id: "p2", role: "toggle button", name: "Bold", x: 100, y: 100, w: 40, h: 40, states: ["enabled"]},
             {id: "p3", role: "entry", name: "Subject", x: 100, y: 200, w: 800, h: 40, states: ["enabled", "editable"]},
             {id: "p4", role: "password text", name: "Password", x: 100, y: 300, w: 400, h: 40, states: ["enabled"]}]
            | map(if .id == $f then .states += ["focused"] else . end)),
    taken: 0}' > "$t/see/look.json"
}
look p3

# --- Running a session: the model's turns, then takumi hands start and an instruction.
session() { ls -t "$kept"/*.jsonl 2>/dev/null | head -n 1; }
acts() { [[ -f "$t/acts.jsonl" ]] && jq -c 'select(.kind != "move")' "$t/acts.jsonl" || true; }
begin() {  # <model turns, one JSON object a line>
  rm -f "$t/acts.jsonl" "$t/model.jsonl.sent" "$run/answer"
  printf '%s\n' "$1" | jq -c . > "$t/model.jsonl"   # one turn a line
  local out; out=$(takumi hands start 2>&1) || { echo "hands: did not start: $out"; tail -n 20 "$kept/engine.log" 2>/dev/null; status=1; return 1; }
  wait_for 5 '[[ -f "$run/state.json" ]] && [[ "$(jq -r .on "$run/state.json")" == true ]]' || { echo "hands: never said it was on"; status=1; }
}
said_done() { wait_for "${1:-10}" '[[ -n "$(session)" ]] && grep -q "\"words\": \"Done.\"" "$(session)"'; }
end() { takumi hands stop >/dev/null 2>&1 || true; wait_for 5 '! [[ -f "$run/pid" ]]' || true; }
answer() { printf '%s %s\n' "$(jq -r .id "$run/ask.json")" "$1" > "$run/answer"; }
sent() { jq -r "$1" "$t/model.jsonl.sent"; }   # what Hands sent the model, through a jq filter
next() { jq -rc ".items[] | select(.kind == \"next\") | $1" "$run/draw.json" 2>/dev/null; }   # the act that is told before it happens
next_is() { [[ "$(next "$1")" == "$2" ]]; }
mode_is() { [[ "$(jq -r .mode "$run/state.json" 2>/dev/null)" == "$1" ]]; }
asked() { wait_for 5 '[[ -f "$run/ask.json" ]]' && jq -rc "$1" "$run/ask.json"; }              # the question, once there is one
nowms() { python3 -c 'import time; print(int(time.time() * 1000))'; }
seat() { printf '%s %s\n' "$(( $(nowms) + ${2:-0} ))" "$1" >> "$run/touched"; }                    # what the shell tells of the seat: 1, 0, - or core
touch_it() { printf '%s %s\n' "$(nowms)" "${1:-pointer}" >> "$run/touched"; }                 # the person, at the pointer or a key
