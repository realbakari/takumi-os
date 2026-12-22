#!/usr/bin/env bash
# An update as it is drawn in a terminal (takumi update, takumi update watch): its steps on a rail, the one it is on
# with its clock, and the packages as one line that fills. Drawn in place once a second, in the theme's colours;
# pacman's own lines go to the log. Sourced after lib/words.sh and lib/update.sh. See docs/updates.md.
#
# It costs one awk a second: a slow computer needs its processor for the update. Nothing here measures text: what
# stands at the right is put there by column (CHA), so Japanese and Chinese line up too, and lines are cut, never
# wrapped, while it is redrawn. https://invisible-island.net/xterm/ctlseqs/ctlseqs.html

# view_can: a person at a terminal that takes cursor movement.
view_can() { [[ -t 0 && -t 1 && "${TERM:-dumb}" != dumb ]] && ! core_in_core; }

# view_inks: the look's palette as this terminal's inks (docs/look.md); none with NO_COLOR, and plain ones without a look.
view_inks() {
  local f="${TAKUMI_LOOK:-$HOME/.local/state/takumi/look}/palette.toml" k v fg="" mu="" bg="" ac="" re="" ye=""
  v_b=$'\e[1m'; v_o=$'\e[0m'; v_fg=""; v_dim=$'\e[2m'; v_faint=$'\e[2m'; v_accent=""; v_half=""; v_bad=""; v_wait=""
  [[ -z "${NO_COLOR:-}" && -r "$f" ]] || return 0
  while read -r k _ v; do
    v=${v#\"}; v=${v%%\"*}
    case "$k" in foreground) fg=$v ;; muted) mu=$v ;; background) bg=$v ;; accent) ac=$v ;; red) re=$v ;; yellow) ye=$v ;; esac
  done < "$f"
  _hex() { [[ "$1" =~ ^#[0-9a-fA-F]{6}$ ]]; }
  # _ink <a> [<b> <share of a, of 100>]: a colour, or two as one: a terminal cannot blend them itself.
  _ink() {
    local a=${1#\#} b=${2:-$1} t=${3:-100} i out=""; b=${b#\#}
    for i in 0 2 4; do out+=";$(( (16#${a:i:2} * t + 16#${b:i:2} * (100 - t)) / 100 ))"; done
    printf '\e[38;2%sm' "$out"
  }
  _hex "$fg" && _hex "$bg" && _hex "$mu" && { v_fg=$(_ink "$fg"); v_dim=$(_ink "$fg" "$bg" 66); v_faint=$(_ink "$fg" "$bg" 34); }
  _hex "$ac" && _hex "$bg" && { v_accent=$(_ink "$ac"); v_half=$(_ink "$ac" "$bg" 45); }
  ! _hex "$re" || v_bad=$(_ink "$re")
  ! _hex "$ye" || v_wait=$(_ink "$ye")
  return 0
}
view_now() { local __n; if (( BASH_VERSINFO[0] >= 5 )); then __n=$EPOCHSECONDS; else __n=$(date +%s); fi; printf -v "$1" '%s' "$__n"; }
# view_clock <variable> <seconds>: 0:07, 12:40, 1:02:09.
view_clock() {
  local s=$2; (( s >= 0 )) || s=0
  if (( s >= 3600 )); then printf -v "$1" '%d:%02d:%02d' $(( s / 3600 )) $(( s % 3600 / 60 )) $(( s % 60 )); else printf -v "$1" '%d:%02d' $(( s / 60 )) $(( s % 60 )); fi
}
view_size() { local r c; read -r r c < <(stty size 2>/dev/null </dev/tty) || true; view_rows=${r:-24}; view_cols=${c:-80}; [[ "$view_cols" -gt 0 ]] || view_cols=80; [[ "$view_rows" -gt 0 ]] || view_rows=24; view_w=$(( view_cols - 4 )); (( view_w <= 72 )) || view_w=72; }

# view_wrap <columns> <text>: the text in lines of whole words, in view_lines. Chinese and Japanese break between any
# two characters, each two columns wide, but a line never begins with their closing punctuation.
view_wrap() {
  local max=$1 text=$2 i ch code line="" w=0 word="" ww=0 gap=""
  view_lines=()
  _flush() {
    [[ -n "$word" ]] || return 0
    if [[ -n "$line" ]] && (( w + ${#gap} + ww > max )); then view_lines+=("$line"); line=$word; w=$ww
    else line+=$gap$word; w=$(( w + ${#gap} + ww )); fi
    word=""; ww=0; gap=""
  }
  for (( i = 0; i < ${#text}; i++ )); do
    ch=${text:i:1}
    if [[ "$ch" == " " ]]; then _flush; gap=" "; continue; fi
    printf -v code '%d' "'$ch" 2>/dev/null || code=0
    if (( code >= 11904 )); then
      case "$ch" in 、 | 。 | ， | ？ | ！ | ： | ） | 」) word+=$ch; ww=$((ww + 2)); continue ;; esac
      _flush; word=$ch; ww=2
    else word+=$ch; ww=$((ww + 1)); fi
  done
  _flush; [[ -z "$line" ]] || view_lines+=("$line")
}
# view_say <ink> <text>: a sentence, two columns in, wrapped to the width the picture has.
view_say() { local l; view_size; view_wrap "$view_w" "$2"; for l in ${view_lines[@]+"${view_lines[@]}"}; do printf '  %s%s%s\n' "$1" "$l" "$v_o"; done; }

# view_words: every word of the frame, once: a translation is looked up in a file.
view_words() {
  words -v vw_room "Preparing a new system"; words -v vw_place "Updating this system"
  words -v vw_kept "Yours is not touched until you restart"; words -v vw_now "In place, on the system you are using"
  words -v vw_ready "Ready to restart"; words -v vw_done "Up to date"; words -v vw_failed "The update did not finish"
  words -v vw_space "Room on the disk"; words -v vw_takumi "Takumi itself"; words -v vw_snapshot "A new system beside yours"
  words -v vw_upgrade "Downloading and installing"; words -v vw_install "Takumi’s new version"
  words -v vw_stage "Ready to start"; words -v vw_migrate "Your settings"
  words -v vw_got "{n} of {total} downloaded"; words -v vw_in "{n} of {total} installed"
}

# view_frame: reads where the update is and makes the frame: v_out, and how many lines it is, v_n.
# Each line is cleared before it is written: what stood at the right of a wider window goes too.
view_line() { v_out+=$'\e[2K'"  $1"$'\n'; v_n=$((v_n + 1)); }
view_frame() {
  local dir j="" step="" end="" why="" room="" started=0 now s t c mark label ink at=-1 i past
  local steps seen="" since next tally total=0 dl=0 inst=0 doing="" size=- full half bar k
  dir=$(update_progress_file); dir=${dir%/*}; v_out=""; v_n=0
  IFS= read -r j < "$dir/update.json" 2>/dev/null || true
  [[ "$j" =~ \"step\":\"([a-z]*)\" ]] && step=${BASH_REMATCH[1]}
  [[ "$j" =~ \"end\":\"([a-z]*)\" ]] && end=${BASH_REMATCH[1]}
  [[ "$j" =~ \"started\":([0-9]+) ]] && started=${BASH_REMATCH[1]}
  [[ "$j" =~ \"since\":([0-9]+) ]] && since=${BASH_REMATCH[1]} || since=$started
  [[ "$j" =~ \"room\":\"([^\"]*)\" ]] && room=${BASH_REMATCH[1]}
  steps="space takumi snapshot upgrade install stage migrate"; [[ "$room" != "in place" ]] || steps="space takumi upgrade install migrate"
  seen=$'\n'$(cat "$dir/update-steps" 2>/dev/null || true)$'\n'
  view_now now; [[ -z "$end" ]] || now=$since
  i=0; for s in $steps; do [[ "$s" != "$step" ]] || at=$i; i=$((i + 1)); done
  case "$end" in ready | "done") at=99 ;; esac

  # What it is, and how long it has been at it.
  view_clock c $(( now - started ))
  case "$end" in ready) label=$vw_ready ;; "done") label=$vw_done ;; failed) label=$vw_failed ;; *) label=$vw_room; [[ "$room" != "in place" ]] || label=$vw_place ;; esac
  view_line ""
  view_line "$v_b$v_fg$label$v_o"$'\e['"$(( view_w + 3 - ${#c} ))G$v_dim$c$v_o"
  if [[ -z "$end" ]]; then label=$vw_kept; [[ "$room" != "in place" ]] || label=$vw_now; view_wrap "$view_w" "$label"; for t in "${view_lines[@]}"; do view_line "$v_dim$t$v_o"; done; fi
  view_line ""

  if [[ "$step" == upgrade && -z "$end" ]]; then
    tally=$(update_tally "$HOME/.local/state/takumi/update.log" 0)
    IFS=$'\t' read -r total dl inst size doing <<< "$tally" || true
  fi
  i=0
  for s in $steps; do
    label="vw_$s"; label=${!label}; t=""
    past=""; [[ "$seen" =~ $'\n'$s\ ([0-9]+)$'\n' ]] && past=${BASH_REMATCH[1]}
    if (( i < at )); then
      mark="${v_dim}✓"; ink=$v_fg
      # It took until the next step that was taken; a step there was no need for is not ticked.
      if [[ -n "$past" ]]; then
        next=${seen#*$'\n'"$s $past"$'\n'}; next=${next%%$'\n'*}; next=${next##* }
        [[ "$next" =~ ^[0-9]+$ ]] || next=$now
        (( next - past < 1 )) || view_clock t $(( next - past ))
      else mark="${v_faint}·"; ink=$v_faint; fi
    elif (( i == at )); then
      if [[ "$end" == failed ]]; then mark="${v_bad}✕"; ink="$v_b$v_fg"; else mark="${v_accent}◉"; ink="$v_b$v_fg"; view_clock t $(( now - since )); fi
    else mark="${v_faint}○"; ink=$v_faint; fi
    if (( view_rows >= 18 || i == at )) || [[ -n "$end" ]]; then
      view_line "$mark$v_o  $ink$label$v_o${t:+$'\e['$(( view_w + 3 - ${#t} ))G$v_dim$t$v_o}"
    fi
    if (( i == at )) && [[ "$s" == upgrade && -z "$end" ]]; then
      if (( total > 0 )); then
        # One line for all of it: half ink once downloaded, full ink once installed.
        full=$(( inst * (view_w - 3) / total )); half=$(( dl * (view_w - 3) / total )); bar=$v_accent
        (( half >= full )) || half=$full
        for (( k = 0; k < view_w - 3; k++ )); do (( k != full )) || bar+=$v_half; (( k != half )) || bar+=$v_faint; if (( k < half )); then bar+="━"; else bar+="─"; fi; done
        view_line "   $bar$v_o"
        if (( inst > 0 )); then t=${vw_in/"{n}"/$inst}; else t=${vw_got/"{n}"/$dl}; [[ "$size" == - ]] || t+=" · $size"; fi
        t=${t/"{total}"/$total}
        view_line "   $v_fg$t$v_o"
      fi
      # The count above says whether it downloads or installs: here, only what.
      case "$doing" in downloading\ * | installing\ * | upgrading\ * | reinstalling\ *) doing=${doing#* } ;; esac
      doing=${doing%-x86_64}; doing=${doing%-aarch64}; doing=${doing%-any}
      [[ -z "$doing" ]] || view_line "   $v_dim${doing:0:$(( view_w - 3 ))}$v_o"
    fi
    i=$((i + 1))
  done
  view_line ""
}

# view_loop <pid>: draws until it is told to stop or that process is gone. How many lines it drew is in update.lines.
view_loop() {
  local owner=$1 lines="" stop=0 v_out v_n drawn=0 f
  f=$(update_progress_file); f=${f%/*}/update.lines
  trap 'stop=1' TERM; trap '' INT; trap view_size WINCH
  while (( ! stop )) && kill -0 "$owner" 2>/dev/null; do
    view_frame
    lines=""; (( ! drawn )) || lines=$'\e['"${drawn}A"
    # One whole frame at a time (synchronized output, mode 2026), no line wrapped.
    printf '\e[?2026h\e[?25l\e[?7l%s%s\e[J\e[?7h\e[?2026l' "$lines" "$v_out"
    drawn=$v_n; echo "$drawn" > "$f"
    (( ! stop )) || break
    sleep 1 & wait $! 2>/dev/null || true
  done
  # The update was killed outright: nobody else gives the terminal back.
  if ! kill -0 "$owner" 2>/dev/null; then [[ -z "$view_tty" ]] || stty "$view_tty" 2>/dev/null </dev/tty || true; printf '\e[?25h'; fi
}
view_pid=""; view_tty=""
view_start() {
  [[ -z "$view_pid" ]] || return 0
  [[ -n "${v_o:-}" ]] || { view_inks; view_words; }
  view_size; view_tty=$(stty -g 2>/dev/null </dev/tty || true)
  stty -echo 2>/dev/null </dev/tty || true     # keys pressed meanwhile would break the frame
  view_loop "$$" 9>&- & view_pid=$!
}
# view_stop [keep]: the frame goes, and what is written next stands in its place; keep leaves it.
view_stop() {
  local n=0 f
  [[ -n "$view_pid" ]] || return 0
  kill -TERM "$view_pid" 2>/dev/null || true; wait "$view_pid" 2>/dev/null || true; view_pid=""
  f=$(update_progress_file); f=${f%/*}/update.lines
  read -r n < "$f" 2>/dev/null || n=0; rm -f "$f"
  while IFS= read -r -t 0.01 -n 1 _ 2>/dev/null; do :; done     # keys pressed meanwhile answer nothing
  [[ -z "$view_tty" ]] || stty "$view_tty" 2>/dev/null </dev/tty || true
  if [[ "${1:-}" != keep ]] && (( n > 0 )); then printf '\e[%dA\e[J' "$n"; fi
  printf '\e[?25h'
}
# view_last: the frame as it ended, left on the screen.
view_last() { local v_out v_n; view_stop; [[ -n "${v_o:-}" ]] || { view_inks; view_words; }; view_size; view_frame; printf '%s' "$v_out"; }
