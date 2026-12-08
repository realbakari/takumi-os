# Takumi: a terminal's title says what runs in it ("nvim notes.md"), and the folder at the prompt ("~/Work/site"),
# so the window switcher tells terminals apart. Read by ~/.zshrc (docs/the-strip.md); xterm's OSC 2.
[[ -o interactive ]] || return 0
autoload -Uz add-zsh-hook
__takumi_title() { print -rn -- $'\e]2;'"${1//[[:cntrl:]]/}"$'\a'; }
__takumi_title_prompt() { __takumi_title "${(%):-%~}"; }
__takumi_title_run() { __takumi_title "${1[1,80]}"; }
add-zsh-hook precmd __takumi_title_prompt
add-zsh-hook preexec __takumi_title_run
