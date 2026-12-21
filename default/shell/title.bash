# Takumi: a terminal's title says what runs in it, so the window switcher, the Strip and the Core tell terminals
# apart: "nvim notes.md" while it runs, the folder ("~/Work/site") at the prompt. Read by ~/.bashrc (one line a
# migration adds, docs/the-strip.md). The title is xterm's OSC 2, which foot and every terminal here understand.
# It also marks each command for the terminal (docs/terminal.md): OSC 133 A where the prompt starts, B where it
# ends, C as the command starts, D with how it ended; and OSC 7, the folder. A terminal that does not know them
# leaves them out, as it should.
# Bash runs PS0 as a command starts: the command is the newest line of the history when it was written there
# (a line starting with a space, with HISTCONTROL=ignorespace, is not, and the title then says only "…").
[[ $- == *i* ]] || return 0
__takumi_title() { printf '\033]2;%s\007' "${1//[$'\001'-$'\037']/}"; }
# First of the prompt's commands, so $? is still the command's: how it ended, then the folder, then the prompt.
__takumi_mark_prompt() {
  local rc=$? host=${HOSTNAME:-localhost} d=$PWD c out="" LC_ALL=C   # C: a character is a byte, so UTF-8 is written byte by byte
  printf '\033]133;D;%s\007' "$rc"
  # The folder as a file address, its bytes outside the safe ones written %XX.
  while [[ -n "$d" ]]; do c=${d:0:1}; d=${d:1}
    case "$c" in [A-Za-z0-9/._~-]) out+=$c ;; *) printf -v c '%d' "'$c"; printf -v c '%%%02X' $(( c & 255 )); out+=$c ;; esac
  done
  printf '\033]7;file://%s%s\007\033]133;A\007' "$host" "$out"
  return "$rc"
}
__takumi_title_prompt() {
  local n d=$PWD
  [[ "$d" == "$HOME" || "$d" == "$HOME"/* ]] && d="~${d#"$HOME"}"
  __takumi_title "$d"
  n=$(HISTTIMEFORMAT='' builtin history 1); n=${n#"${n%%[0-9]*}"}; __takumi_title_seen=${n%%[!0-9]*}
  # Another start file may set PS0 after this one (starship does): Takumi's part is put back at each prompt.
  [[ "$PS0" == *'$(__takumi_title_run)'* ]] || PS0+='$(__takumi_title_run)'
  # B, where the prompt ends, is added here, last of the prompt's commands: a prompt that builds PS1 afresh each
  # time (starship, liquidprompt) has done so by now.
  [[ "$PS1" == *'133;B'* ]] || PS1+='\[\033]133;B\007\]'
}
__takumi_title_run() {
  local line n
  line=$(HISTTIMEFORMAT='' builtin history 1); line=${line#"${line%%[0-9]*}"}; n=${line%%[!0-9]*}
  line=${line#"$n"}; line=${line#"${line%%[![:space:]]*}"}
  if [[ -n "$n" && "$n" != "${__takumi_title_seen:-}" && -n "$line" ]]; then __takumi_title "${line:0:80}"; else __takumi_title "…"; fi
  printf '\033]133;C\007'
}
if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then PROMPT_COMMAND=(__takumi_mark_prompt "${PROMPT_COMMAND[@]}" __takumi_title_prompt)
else PROMPT_COMMAND="__takumi_mark_prompt${PROMPT_COMMAND:+; $PROMPT_COMMAND}; __takumi_title_prompt"; fi
