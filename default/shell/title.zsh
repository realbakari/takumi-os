# Takumi: a terminal's title says what runs in it ("nvim notes.md"), and the folder at the prompt ("~/Work/site"),
# so the window switcher tells terminals apart. Read by ~/.zshrc (docs/the-strip.md); xterm's OSC 2. It marks
# each command too (docs/terminal.md): OSC 133 A, B, C and D with how it ended, and OSC 7, the folder.
[[ -o interactive ]] || return 0
autoload -Uz add-zsh-hook
__takumi_title() { print -rn -- $'\e]2;'"${1//[[:cntrl:]]/}"$'\a'; }
__takumi_title_prompt() {
  local rc=$?
  print -rn -- $'\e]133;D;'"$rc"$'\a\e]7;file://'"${HOST:-localhost}${${PWD//\%/%25}// /%20}"$'\a\e]133;A\a'
  __takumi_title "${(%):-%~}"
  [[ "$PS1" == *'133;B'* ]] || PS1+=$'%{\e]133;B\a%}'
}
__takumi_title_run() { __takumi_title "${1[1,80]}"; print -rn -- $'\e]133;C\a'; }
# First among precmd's hooks, so $? is still the command's.
precmd_functions=(__takumi_title_prompt ${precmd_functions:#__takumi_title_prompt})
add-zsh-hook preexec __takumi_title_run
