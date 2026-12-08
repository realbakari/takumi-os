# Takumi: a terminal's title says what runs in it, so the window switcher, the Strip and the Core tell terminals
# apart: "nvim notes.md" while it runs, the folder ("~/Work/site") at the prompt. Read by ~/.bashrc (one line a
# migration adds, docs/the-strip.md). The title is xterm's OSC 2, which foot and every terminal here understand.
# Bash runs PS0 as a command starts: the command is the newest line of the history when it was written there
# (a line starting with a space, with HISTCONTROL=ignorespace, is not, and the title then says only "…").
[[ $- == *i* ]] || return 0
__takumi_title() { printf '\033]2;%s\007' "${1//[$'\001'-$'\037']/}"; }
__takumi_title_prompt() {
  local n d=$PWD
  [[ "$d" == "$HOME" || "$d" == "$HOME"/* ]] && d="~${d#"$HOME"}"
  __takumi_title "$d"
  n=$(HISTTIMEFORMAT='' builtin history 1); n=${n#"${n%%[0-9]*}"}; __takumi_title_seen=${n%%[!0-9]*}
  # Another start file may set PS0 after this one (starship does): Takumi's part is put back at each prompt.
  [[ "$PS0" == *'$(__takumi_title_run)'* ]] || PS0+='$(__takumi_title_run)'
}
__takumi_title_run() {
  local line n
  line=$(HISTTIMEFORMAT='' builtin history 1); line=${line#"${line%%[0-9]*}"}; n=${line%%[!0-9]*}
  line=${line#"$n"}; line=${line#"${line%%[![:space:]]*}"}
  if [[ -n "$n" && "$n" != "${__takumi_title_seen:-}" && -n "$line" ]]; then __takumi_title "${line:0:80}"; else __takumi_title "…"; fi
}
if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then PROMPT_COMMAND+=(__takumi_title_prompt)
else PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }__takumi_title_prompt"; fi
