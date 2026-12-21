# Takumi: a terminal's title says what runs in it ("nvim notes.md"), and the folder at the prompt ("~/Work/site"),
# so the window switcher tells terminals apart. Read by ~/.zshrc (docs/the-strip.md); xterm's OSC 2. It marks
# each command too (docs/terminal.md): OSC 133 A, B, C and D with how it ended, and OSC 7, the folder.
[[ -o interactive ]] || return 0
autoload -Uz add-zsh-hook
__takumi_title() { print -rn -- $'\e]2;'"${1//[[:cntrl:]]/}"$'\a'; }
__takumi_title_prompt() {
  local rc=$? d=$PWD out="" c i
  # The folder as a file address, byte by byte, everything outside the safe characters written %XX (a # or ? in a
  # name would otherwise cut the address short, and a control byte end it).
  setopt localoptions nomultibyte
  for (( i = 1; i <= ${#d}; i++ )); do
    c=${d[i]}
    case $c in ([A-Za-z0-9/._~-]) out+=$c ;; (*) printf -v c '%%%02X' $(( #c & 255 )); out+=$c ;; esac
  done
  print -rn -- $'\e]133;D;'"$rc"$'\a\e]7;file://'"${HOST:-localhost}${out}"$'\a\e]133;A\a'
  __takumi_title "${(%):-%~}"
}
# B, where the prompt ends: written as the line editor starts, which is after any prompt (powerlevel10k, starship)
# has built and drawn PS1, so no prompt that rebuilds it each time can drop it.
__takumi_mark_input() { print -rn -- $'\e]133;B\a' > "${TTY:-/dev/tty}"; }
autoload -Uz add-zle-hook-widget 2>/dev/null && add-zle-hook-widget line-init __takumi_mark_input
__takumi_title_run() { __takumi_title "${1[1,80]}"; print -rn -- $'\e]133;C\a'; }
# First among precmd's hooks, so $? is still the command's.
precmd_functions=(__takumi_title_prompt ${precmd_functions:#__takumi_title_prompt})
add-zsh-hook preexec __takumi_title_run
