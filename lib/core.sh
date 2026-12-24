#!/usr/bin/env bash
# How a command talks to the person using it. Sourced by commands; runs on bash 3.2.
#
# Run by the Core (TAKUMI_CORE=1, stdin and stdout are pipes to it), a command speaks one line at a
# time and the Core draws it (docs/shell.md, "Conversations"):
#   ask <prompt>       the Core asks for a line and writes the answer to our stdin
#   secret <prompt>    the same, typed as dots
#   confirm <prompt>   Enter writes "yes", Esc writes "no"
#   decide <prompt>    the same for a big change: Shift+Enter writes "yes", Enter alone does nothing
#   note <text>        shown under the row while we work
#   wrong <text>       the last answer was wrong: the field shakes and turns red, and we ask again
#   done <text>        we are finished: the Core closes and says the text (then we exit 0)
#   began <kind> <epoch>  said before done: what we started and when it ends (a timer). The Core closes onto its mark at
#                      rest and the done text stands above it, where that can be seen; otherwise done is said as ever.
#   card <json>        we are finished: the Core shows a card in place of the rows (a code to keep)
#   progress <n> <of> <words>   n tries of <of> counted (0 of: not known), and what to do now; the Core draws them
#                      (a fingertip lit ridge by ridge, for takumi security fingerprint). The same n again before
#                      it is complete is a try that did not count: the drawing shakes once.
# Any other line is shown as a note. Exiting non-zero without "done" shows our last line in red.
#
# At a terminal (stdin is a tty) the same calls prompt there, on stderr, and hide secrets. Fed by a
# pipe (a script, a test) they read answers one line at a time and return 1 when the lines run out.
#
# Every prompt and line is said in the person's language when lib/words.sh has the sentence whole: a fixed
# sentence needs nothing more. One with a name or a number in it is written with words, so the catalogue
# holds it with its placeholder: core_done "$(words "Connected to {name}" name="$ssid")".

__core_lib=${BASH_SOURCE[0]%/*}; [[ "$__core_lib" == "${BASH_SOURCE[0]}" ]] && __core_lib=.
[[ -f "$__core_lib/words.sh" ]] && . "$__core_lib/words.sh"
[[ -f "$__core_lib/undo.sh" ]] && . "$__core_lib/undo.sh"   # how what a command changes goes back
declare -F words_as_is >/dev/null || words_as_is() { printf -v "$1" '%s' "$2"; }
declare -F words >/dev/null || words() {
  local __var=""; if [[ "${1:-}" == -v ]]; then __var=$2; shift 2; fi
  local __t=$1 __p; shift
  for __p in "$@"; do __t=${__t//"{${__p%%=*}}"/${__p#*=}}; done
  if [[ -n "$__var" ]]; then printf -v "$__var" '%s' "$__t"; else printf '%s\n' "$__t"; fi
}

core_in_core() { [[ "${TAKUMI_CORE:-}" == 1 ]]; }
core_at_tty() { [[ -t 0 ]]; }

# core_ask <variable> <prompt>: a line of text. Returns 1 when no answer comes, as when a change is being put back
# (undo_run, lib/undo.sh): there only a yes or no is answered, once.
core_ask() {
  [[ "${TAKUMI_UNDOING:-}" != 1 ]] || return 1
  local __var=$1 __prompt __answer; words_as_is __prompt "$2"
  if core_in_core; then printf 'ask %s\n' "$__prompt"; IFS= read -r __answer || return 1
  elif core_at_tty; then IFS= read -r -p "$__prompt: " __answer || return 1
  else IFS= read -r __answer || return 1; fi
  printf -v "$__var" '%s' "$__answer"
}

# core_secret <variable> <prompt>: a password. Never echoed at a terminal.
core_secret() {
  [[ "${TAKUMI_UNDOING:-}" != 1 ]] || return 1
  local __var=$1 __prompt __answer; words_as_is __prompt "$2"
  if core_in_core; then printf 'secret %s\n' "$__prompt"; IFS= read -r __answer || return 1
  elif core_at_tty; then IFS= read -rs -p "$__prompt: " __answer || { echo; return 1; }; echo
  else IFS= read -r __answer || return 1; fi
  printf -v "$__var" '%s' "$__answer"
}

# core_confirm <prompt>: true for yes.
core_confirm() {
  local __answer __q; words_as_is __q "$1"
  if core_in_core; then printf 'confirm %s\n' "$__q"; IFS= read -r __answer || return 1
  elif core_at_tty; then IFS= read -r -p "$__q [Y/n] " __answer || return 1; [[ -z "$__answer" ]] && __answer=yes
  else IFS= read -r __answer || return 1; fi
  case "$__answer" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

# core_decide <prompt>: true for yes, for a big change (a drive formatted, settings erased). It has no default: in the
# Core, Enter alone does nothing (Shift+Enter goes ahead, Esc keeps things as they are); at a terminal an
# empty answer is no. Big commands ask only the question that
# destroys or replaces something this way ("Erase …?", "Go back to …?"); their other questions use core_confirm.
# Putting a change back never answers one (undo_run, lib/undo.sh).
core_decide() {
  [[ "${TAKUMI_UNDOING:-}" != 1 ]] || return 1
  local __answer __q; words_as_is __q "$1"
  if core_in_core; then printf 'decide %s\n' "$__q"; IFS= read -r __answer || return 1
  elif core_at_tty; then IFS= read -r -p "$__q [y/N] " __answer || return 1
  else IFS= read -r __answer || return 1; fi
  case "$__answer" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

core_note()  { local __t; words_as_is __t "$*"; if core_in_core; then printf 'note %s\n' "$__t"; else printf '%s\n' "$__t"; fi; }
core_wrong() { local __t; words_as_is __t "$*"; if core_in_core; then printf 'wrong %s\n' "$__t"; else printf '%s\n' "$__t"; fi; }
# core_done <text>: the last word. The caller exits 0 after it.
core_done()  { local __t; words_as_is __t "$*"; if core_in_core; then printf 'done %s\n' "$__t"; else printf '%s\n' "$__t"; fi; }
# core_began <kind> <epoch>: what was started and when it ends, for the Core alone; nothing at a terminal or for a model.
core_began() { if core_in_core && ! core_overread; then printf 'began %s %s\n' "$1" "$2"; fi; }
# core_card <json>: the last word is a card, {kicker, title, detail, secretLabel, secret, qr}: the Core
# shows it (the secret only when asked); at a terminal, its title, detail and secret. Where a model reads what is
# printed (core_overread), the secret is left out, and the words say that you see it in the Core.
core_card()  {
  if core_in_core; then printf 'card %s\n' "$1"
  elif core_overread && [[ -n "$(jq -r '.secret // ""' <<< "$1")" ]]; then
    jq -r '.title, .detail' <<< "$1"; core_note "The secret part is not shown here: only you see it, in the Core"
  else jq -r '.title, .detail, .secret' <<< "$1"; fi
}
core_overread() { [[ "${TAKUMI_READER:-}" == model ]]; }   # set by lib/intent.sh and lib/hands.sh
# core_progress <n> <of> <words>: how far along something taken in several tries is. At a terminal, the words and
# the try you are on: "Touch the sensor · 3 of 8".
core_progress() {
  local __n=$1 __of=$2 __at __w; shift 2; words_as_is __w "$*"; set -- "$__w"
  if core_in_core; then printf 'progress %s %s %s\n' "$__n" "$__of" "$*"; return 0; fi
  if (( __of > 0 )); then __at=$(( __n + 1 )); (( __at <= __of )) || __at=$__of; printf '%s · %s of %s\n' "$*" "$__at" "$__of"
  else printf '%s\n' "$*"; fi
}
# core_fail <code> <text>: say why, in words, and exit.
core_fail()  { local __code=$1 __t; shift; words_as_is __t "$*"; printf '%s\n' "$__t"; exit "$__code"; }

# core_confirm_within <seconds> <prompt>: like core_confirm, but silence is an answer. Returns 0 for
# yes, 1 for no, 2 when the time ran out (a changed screen goes back by itself). Whole seconds only:
# bash 3.2 rejects fractions. The Core draws the countdown and stops taking the answer at the deadline.
core_confirm_within() {
  local __answer __q; words_as_is __q "$2"
  if core_in_core; then printf 'confirm %s %s\n' "$1" "$__q"; IFS= read -r -t "$1" __answer || return 2
  elif core_at_tty; then IFS= read -r -t "$1" -p "$__q $(words "It goes back in {n} seconds." n="$1") [Y/n] " __answer || { echo; return 2; }; [[ -z "$__answer" ]] && __answer=yes
  else IFS= read -r __answer || return 2; fi
  case "$__answer" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

# core_sudo <why> <command...>: sudo that asks for the password where the person is looking. In the Core it
# runs `sudo -A`, and takumi approve askpass shows <why> ("Updating Takumi needs your password") with one field;
# at a terminal it is plain sudo. An undo pressed in a window (undo_run, lib/undo.sh) asks in the Core too.
core_sudo() {
  local __why; words_as_is __why "$1"; shift
  if core_in_core || [[ "${TAKUMI_UNDOING:-}" == 1 ]]; then TAKUMI_SUDO_WHY=$__why SUDO_ASKPASS=${SUDO_ASKPASS:-/usr/lib/takumi/commands/approve/askpass} sudo -A "$@"
  else sudo "$@"; fi
}
