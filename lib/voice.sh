#!/usr/bin/env bash
# Dictation on this computer: the microphone through pw-record, the words through whisper.cpp's whisper-cli, typed
# where you were with wtype. Nothing leaves the computer. Sourced by commands/voice/*, not run; runs on bash 3.2
# (the tests use fake tools on macOS). See docs/dictation.md.
#
# While it listens, $XDG_RUNTIME_DIR/takumi-voice holds "<recorder pid> <meter pid> <started> <recording>"; the
# recording lies beside it, in memory, and is deleted as soon as it has been written down. The speech models live
# in ~/.local/share/takumi/voice/; ~/.config/takumi/voice.toml names the one in use and the language spoken.

voice_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
voice_marker="$voice_run/takumi-voice"
voice_dir="$HOME/.local/share/takumi/voice"
# Prefer the distribution's CLI. The verified local build is private to
# dictation so its directory never has to be added to the user's PATH.
voice_engine() {
  command -v whisper-cli && return 0
  [[ -x "$voice_dir/bin/whisper-cli" ]] || return 1
  printf '%s\n' "$voice_dir/bin/whisper-cli"
}
voice_config="$HOME/.config/takumi/voice.toml"
voice_url="${TAKUMI_VOICE_URL:-https://huggingface.co/ggerganov/whisper.cpp/resolve/main}"
voice_hint="Super+H again to stop"
if [[ ${TAKUMI_SESSION_MOD:-} == Alt || -f "${TAKUMI_VM_MARK:-/etc/takumi/vm}" ]]; then voice_hint=${voice_hint//Super+H/Alt+H}; fi
voice_limit=300   # seconds: a dictation left running stops by itself and is typed
voice_talk_limit=60   # seconds: talking to Takumi stops by itself and is sent
voice_patience=${TAKUMI_VOICE_PATIENCE:-80}   # tenths of a second with nothing said before "Talk to Takumi" gives up
voice_quiet=20    # the loudest moment under this level (about -46 dB) was no speech
voice_pid=""

# The models dictation can use, smallest first: name, size on disk in MiB, SHA-1, as whisper.cpp lists them
# (models/README.md in its repository). The tests give their own with TAKUMI_VOICE_MODELS.
voice_models() {
  if [[ -n "${TAKUMI_VOICE_MODELS:-}" ]]; then cat "$TAKUMI_VOICE_MODELS"; return 0; fi
  printf 'base\t142\t465707469ff3a37a2b9b8d8f89f2f99de7299dac\n'
  printf 'small\t466\t55356645c2b361a969dfd0ef2c5a50d530afd8d5\n'
  printf 'large-v3-turbo-q5_0\t547\te050f7970618a659205450ad97eb95a18d69c9ee\n'
}
# voice_field <model> <column>: 1 its name, 2 its MiB, 3 its SHA-1; nothing for a model not in the list.
voice_field() { voice_models | awk -F '\t' -v n="$1" -v c="$2" '$1 == n { print $c; exit }'; }
# voice_mb <model>: its size as a file manager shows it, in MB.
voice_mb() { local mib; mib=$(voice_field "$1" 2); echo $(( (${mib:-0} * 1048576 + 500000) / 1000000 )); }

# The model for this computer, by its memory: the largest under 6 GiB of memory is base, under 12 GiB small,
# else large-v3-turbo (quantised: as accurate as the large model at a fraction of its size and time).
voice_pick() {
  local kb
  kb=$(awk '/^MemTotal:/ { print $2; exit }' "${TAKUMI_MEMINFO:-/proc/meminfo}" 2>/dev/null || true)
  kb=${kb:-0}
  if (( kb >= 12 * 1048576 )); then echo large-v3-turbo-q5_0
  elif (( kb >= 6 * 1048576 )); then echo small
  else echo base; fi
}

# voice_get <key> <default>: from voice.toml.
voice_get() {
  local v=""
  [[ -f "$voice_config" ]] && v=$(sed -n "s/^$1 *= *\"\([A-Za-z0-9._-]*\)\".*/\1/p" "$voice_config" | head -n 1)
  printf '%s\n' "${v:-$2}"
}
# voice_put <key> <value>: that line of voice.toml written, the others kept as they are.
voice_put() {
  local tmp="$voice_config.$$"
  mkdir -p "${voice_config%/*}"
  {
    if [[ -f "$voice_config" ]]; then grep -v "^$1 *=" "$voice_config" || true
    else printf '# Voice: the speech model, the language you speak, and spoken replies. See docs/dictation.md and docs/voice.md.\n'; fi
    printf '%s = "%s"\n' "$1" "$2"
  } > "$tmp" && mv "$tmp" "$voice_config"
}
# voice_save <model>: the model in use, keeping the language (auto until you choose one).
voice_save() {
  voice_put model "$1"
  [[ -n "$(voice_get language "")" ]] || voice_put language auto
}

# The model file in use: the one voice.toml names, else the largest here; nothing before setup.
voice_model() {
  local want name file=""
  want=$(voice_get model "")
  if [[ -n "$want" && -s "$voice_dir/ggml-$want.bin" ]]; then printf '%s\n' "$voice_dir/ggml-$want.bin"; return 0; fi
  while IFS="$(printf '\t')" read -r name _; do
    if [[ -n "$name" && -s "$voice_dir/ggml-$name.bin" ]]; then file="$voice_dir/ggml-$name.bin"; fi
  done <<< "$(voice_models)"
  [[ -z "$file" ]] || printf '%s\n' "$file"
}
voice_language() { voice_get language auto; }
voice_threads() {
  local n
  n=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)
  if (( n > 8 )); then n=8; elif (( n < 1 )); then n=1; fi
  echo "$n"
}

# voice_sha1 <file>
voice_sha1() {
  if command -v sha1sum >/dev/null; then sha1sum "$1" | cut -d ' ' -f 1; else shasum -a 1 "$1" | cut -d ' ' -f 1; fi
}

# True while dictation listens.
voice_listening() {
  local pid=""
  [[ -r "$voice_marker" ]] && read -r pid _ < "$voice_marker" && [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

# The microphone in use, by its sound-server name; nothing when there is none (an output's monitor stands in).
voice_mic() {
  local s
  s=$(LC_ALL=C pactl get-default-source 2>/dev/null || true)
  case "$s" in "" | @DEFAULT_SOURCE@ | @DEFAULT_MONITOR@ | *.monitor | auto_null*) return 0 ;; esac
  printf '%s\n' "$s"
}
voice_muted() {
  [[ "$(LC_ALL=C pactl get-source-mute "$1" 2>/dev/null || true)" == "Mute: yes" ]]
}

# A recorder can stay alive with only a WAV header when it cannot link
# to its input. Wait up to two seconds for actual samples.
voice_started() {
  local i
  for (( i=0; i<20; i++ )); do
    kill -0 "$1" 2>/dev/null || return 1
    if [[ -s "$2" ]] && (( $(wc -c < "$2") >= 44 + 320 )); then return 0; fi
    sleep 0.1
  done
  return 1
}

# voice_spawn <command...>: started on its own; its pid in voice_pid.
voice_spawn() {
  # Close the dictation locks on the child itself. Redirecting a shell
  # function can leave backup descriptors open in its background jobs.
  if command -v setsid >/dev/null; then setsid "$@" </dev/null >/dev/null 2>&1 8>&- 9>&- &
  else "$@" </dev/null >/dev/null 2>&1 8>&- 9>&- & fi
  voice_pid=$!
}

# voice_level <recording> [bytes]: how loud its last tenth of a second was, 0 to 100: -55 dB of full scale is 0, -10 dB
# is 100. The recording is 16-bit samples at 16 kHz after a 44-byte header, growing as it records.
voice_level() {
  local size skip
  [[ -f "$1" ]] || { echo 0; return 0; }
  size=${2:-$(wc -c < "$1")}
  (( size > 44 + 3200 )) || { echo 0; return 0; }
  skip=$(( size - 3200 )); skip=$(( skip - (skip - 44) % 2 ))
  od -An -v -t d2 -j "$skip" -N 3200 "$1" 2>/dev/null | awk '
    { for (i = 1; i <= NF; i++) { s += $i * $i; n++ } }
    END {
      if (n == 0 || s == 0) { print 0; exit }
      db = 20 * log(sqrt(s / n) / 32768) / log(10); v = (db + 55) * 100 / 45
      if (v < 0) v = 0; if (v > 100) v = 100; printf "%d\n", v
    }'
}

# voice_meter <recorder pid> <recording> <started>: says "Listening…" with the level three times a second, keeps
# the loudest moment for the end, and stops a dictation left running too long. Run in the background.
voice_meter() {
  local lvl max=-1
  while kill -0 "$1" 2>/dev/null; do
    lvl=$(voice_level "$2")
    if (( lvl > max )); then max=$lvl; printf '%s\n' "$max" > "$voice_marker.loudest"; fi
    takumi notice mic "Listening…" "$voice_hint" "$lvl" >/dev/null 2>&1 || true
    if (( $(date +%s) - $3 >= voice_limit )); then takumi voice stop >/dev/null 2>&1 & return 0; fi
    sleep 0.3
  done
}

# What whisper-cli wrote, on stdin, as one line: without its marks for silence and noise ("[BLANK_AUDIO]").
voice_clean() { tr '\n' ' ' | sed -e 's/\[[^]]*\]//g' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//'; }

# voice_transcribe <recording>: what was said, as one line, from the model on this computer.
voice_transcribe() {
  local model out
  model=$(voice_model)
  [[ -n "$model" ]] || return 1
  local engine
  engine=$(voice_engine) || return 1
  out=$("$engine" -m "$model" -f "$1" -l "$(voice_language)" -t "$(voice_threads)" -nt -np -sns 2>/dev/null) || return 1
  printf '%s\n' "$out" | voice_clean
}

# voice_type <text> <window>: check the destination again after the key
# release delay. A focus request may succeed even if the window has gone.
# Returns 2 for a private copy instead and 1 when neither worked.
voice_type() {
  if [[ -n "$2" && "$(voice_window)" == "$2" ]] && command -v wtype >/dev/null; then
    printf '%s' "$1" | LC_ALL=C.UTF-8 wtype - && return 0
  fi
  printf '%s' "$1" | wl-copy --sensitive >/dev/null 2>&1 && return 2
  return 1
}

# The window in front (niri's id), and putting it back in front: typing goes where you were.
voice_window() { niri msg -j focused-window 2>/dev/null | jq -r '.id // empty' 2>/dev/null || true; }
voice_focus() {
  [[ -n "$1" && "$(voice_window)" != "$1" ]] || return 0
  niri msg action focus-window --id "$1" >/dev/null 2>&1 || true
}

# --- Talking to Takumi (docs/voice.md): the Core listens, Intent acts, and the answer can be spoken ---

# voice_record <recording> <source> [dictation]: pw-record on the microphone in use, at the rate the speech model listens
# at; its pid in voice_pid. The name is what the Core's sound rows show while it listens.
voice_record() {
  local properties='{"application.name":"Takumi","media.name":"Talking to Takumi"}'
  if [[ ${3:-} == dictation ]]; then properties='{"application.name":"Dictation","media.name":"Dictation"}'; fi
  voice_spawn pw-record --rate 16000 --channels 1 --format s16 -P "$properties" --target "$2" "$1"
}
# voice_end <pid>: the recorder finishes its file.
voice_end() {
  kill -INT "$1" 2>/dev/null || true
  for _ in $(seq 1 30); do kill -0 "$1" 2>/dev/null || return 0; sleep 0.1; done
  kill -TERM "$1" 2>/dev/null || true
}
# voice_heard <recording> <loudest>: true when the recording holds speech: half a second at least, louder than
# a quiet room at its loudest.
voice_heard() {
  [[ -s "$1" ]] && (( $(wc -c < "$1") >= 44 + 16000 )) || return 1
  (( ${2:-0} >= voice_quiet )) && return 0
  # Samples can land between meter polls or only when the recorder closes.
  # Check the finished file in 100 ms windows before discarding a quiet take.
  od -An -v -t d2 -j 44 "$1" 2>/dev/null | awk -v quiet="$voice_quiet" '
    BEGIN { threshold = 32768 * 10 ^ ((quiet * .45 - 55) / 20) }
    { for (i = 1; i <= NF; ++i) {
        sum += $i * $i
        if (++n == 1600) {
          if (sum >= n * threshold * threshold) heard = 1
          n = sum = 0
        }
      } }
    END { exit !heard }'
}

# Spoken replies: RHVoice, from Arch's repositories, makes the voice on this computer; pw-play plays it.
# voice.toml: replies = "on" or "off" (off until you turn them on), speaker = the RHVoice voice (slt).
voice_speaker() { voice_get speaker slt; }
voice_replies() { voice_get replies off; }
voice_can_speak() { command -v RHVoice-test >/dev/null; }
voice_speak_packages() { printf 'rhvoice rhvoice-voice-%s\n' "$(voice_speaker)"; }
# voice_synth <text file> <wav>: the words read in Takumi's voice, into a WAV.
voice_synth() { RHVoice-test -p "$(voice_speaker)" -o "$2" < "$1" >/dev/null 2>&1 && [[ -s "$2" ]]; }
# voice_play <wav>: played on the speakers in use.
voice_play() {
  if command -v pw-play >/dev/null; then pw-play -P '{"application.name":"Takumi","media.name":"Takumi speaking"}' "$1"
  elif command -v paplay >/dev/null; then paplay "$1"
  else aplay -q "$1"; fi
}
# voice_envelope <wav>: how loud each twentieth of a second is, 0 to 100, one per line, from the WAV's own rate
# (bytes 24 to 27 of its header), as the Core's wave follows it while it plays.
voice_envelope() {
  local rate
  rate=$(od -An -v -t u4 -j 24 -N 4 "$1" 2>/dev/null | tr -d ' ')
  [[ "${rate:-0}" -gt 0 ]] 2>/dev/null || rate=16000
  od -An -v -t d2 -j 44 "$1" 2>/dev/null | awk -v w=$(( rate / 20 )) '
    function out() { if (n == 0) return; v = 0; if (s > 0) { db = 20 * log(sqrt(s / n) / 32768) / log(10); v = (db + 50) * 100 / 42 }
                     if (v < 0) v = 0; if (v > 100) v = 100; printf "%d\n", v; s = 0; n = 0 }
    { for (i = 1; i <= NF; i++) { s += $i * $i; n++; if (n >= w) out() } }
    END { out() }'
}
