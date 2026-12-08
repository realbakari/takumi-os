#!/usr/bin/env bash
# Takumi's own words in the person's language. Sourced by commands (lib/core.sh sources it); runs on bash 3.2.
# See docs/languages.md, "Takumi's own words".
#
#   words "Connected to {name}" name="$ssid"          prints the sentence, in the language, with a newline
#   words -v line "Connected to {name}" name="$ssid"  the same into $line, without starting a process
#   words_n 3 "{n} update waits" "{n} updates wait"   one or the other by the number; {n} is the number
#   words_n -v line 3 "{n} update waits" "{n} updates wait" name=…
#
# The English sentence is the key. A catalogue is default/words/<code>.json: each English sentence to its
# translation, or for a sentence with a number, to {"one": …, "other": …} under the English "other" form.
# A sentence a catalogue lacks, or a language with no catalogue, stays English. {name} in the sentence is
# filled from name=value after it; the same braces are used by the shell (shell/Look/Words.js).
#
# The language: TAKUMI_LANGUAGE when set (the setup screen, the tests), else LANGUAGE, LC_ALL, LC_MESSAGES
# and LANG, the order gettext reads them in. The first catalogue that fits wins: pt_BR.json for pt_BR, then
# pt.json; none, English. A catalogue is read once per process, from a copy compiled for bash and kept in
# ~/.cache/takumi/words/ until the catalogue changes, so a lookup costs no process at all.

# The catalogue's code, "" for English; worked out at the first lookup, and kept when this file is read again.
[[ -n "${__words_lang+set}" ]] || { __words_lang="unset"; __words_file=""; }

# The person's language, as a catalogue's code ("de", "pt_BR"), or nothing for English.
words_language() {
  [[ "$__words_lang" == unset ]] && __words_load
  printf '%s\n' "$__words_lang"
}

# The catalogues' folder: TAKUMI_WORDS (the tests), beside this lib in a checkout, or installed.
__words_dir() {
  local here=${BASH_SOURCE[0]%/*}
  [[ "$here" == "${BASH_SOURCE[0]}" ]] && here=.
  if [[ -n "${TAKUMI_WORDS:-}" ]]; then printf '%s' "$TAKUMI_WORDS"
  elif [[ -d "$here/../default/words" ]]; then printf '%s' "$here/../default/words"
  else printf '%s' /usr/share/takumi/default/words; fi
}

__words_load() {
  __words_lang=""
  local want=${TAKUMI_LANGUAGE:-}
  if [[ -z "$want" ]]; then
    want=${LANGUAGE:-}; want=${want%%:*}
    [[ -n "$want" ]] || want=${LC_ALL:-}
    [[ -n "$want" ]] || want=${LC_MESSAGES:-}
    [[ -n "$want" ]] || want=${LANG:-}
  fi
  want=${want%%.*}; want=${want%%@*}; want=${want//-/_}
  case "$want" in ""|C|POSIX|en|en_*) return 0 ;; esac
  local dir code
  dir=$(__words_dir)
  for code in "$want" "${want%%_*}"; do
    [[ -f "$dir/$code.json" ]] && { __words_lang=$code; __words_file=$dir/$code.json; break; }
  done
  [[ -n "$__words_lang" ]] || return 0
  # The compiled copy: a function whose case finds a sentence and sets __w_s, or __w_one and __w_other.
  local cache=${XDG_CACHE_HOME:-${HOME:-/nonexistent}/.cache}/takumi/words/$__words_lang.sh
  if [[ -f "$cache" && ! "$__words_file" -nt "$cache" ]] && . "$cache" 2>/dev/null && declare -F __words_find >/dev/null; then return 0; fi
  local compiled
  compiled=$(__words_compile "$__words_file") || { __words_lang=""; return 0; }
  eval "$compiled" || { __words_lang=""; return 0; }
  if mkdir -p "${cache%/*}" 2>/dev/null; then
    printf '%s\n' "$compiled" > "$cache.$$" 2>/dev/null && mv -f "$cache.$$" "$cache" 2>/dev/null || rm -f "$cache.$$" 2>/dev/null || true
  fi
  return 0
}

__words_compile() {
  command -v jq >/dev/null || return 1
  # shellcheck disable=SC2016 # jq's own program
  jq -r 'to_entries[] | select(.key | startswith("_") | not)
    | "  " + (.key | @sh) + ") "
      + (if (.value | type) == "object"
         then "__w_s=; __w_one=" + ((.value.one // .value.other // "") | @sh) + "; __w_other=" + ((.value.other // "") | @sh) + " ;;"
         else "__w_s=" + (.value | @sh) + " ;;" end)' "$1" | {
    printf '__words_find() {\n  case $1 in\n'
    cat
    printf '  *) return 1 ;;\n  esac\n}\n'
  }
}

# Whether a number takes the language's "one" form (Japanese and Chinese have only "other"; French and
# Portuguese (Brazil) count 0 as one, as CLDR does). The same rule is plural() in shell/Look/Words.js.
__words_one() {
  local n=${1#-}
  case "$__words_lang" in
    ja|ja_*|zh|zh_*) return 1 ;;
    fr|fr_*|pt_BR) [[ "$n" == 0 || "$n" == 1 ]] ;;
    *) [[ "$n" == 1 ]] ;;
  esac
}

# __words_fill <template> <name=value>...: each {name} in the template with its value; sets __w_out.
__words_fill() {
  __w_out=$1; shift
  local pair ph v rest out
  for pair in "$@"; do
    [[ "$pair" == *=* ]] || continue
    ph="{${pair%%=*}}"; v=${pair#*=}
    [[ "$__w_out" == *"$ph"* ]] || continue
    out=""; rest=$__w_out
    while [[ "$rest" == *"$ph"* ]]; do out+=${rest%%"$ph"*}$v; rest=${rest#*"$ph"}; done
    __w_out=$out$rest
  done
}

words() {
  local __var=""
  if [[ "${1:-}" == -v ]]; then __var=$2; shift 2; fi
  local __text=${1-}; shift || true
  [[ "$__words_lang" == unset ]] && __words_load
  if [[ -n "$__words_lang" ]] && __words_find "$__text"; then
    [[ -n "$__w_s" ]] && __text=$__w_s || __text=$__w_other
  fi
  __words_fill "$__text" "$@"
  if [[ -n "$__var" ]]; then printf -v "$__var" '%s' "$__w_out"; else printf '%s\n' "$__w_out"; fi
}

words_n() {
  local __var=""
  if [[ "${1:-}" == -v ]]; then __var=$2; shift 2; fi
  local __n=$1 __one=$2 __other=$3 __text; shift 3
  [[ "$__words_lang" == unset ]] && __words_load
  if [[ -n "$__words_lang" ]] && __words_find "$__other" && [[ -z "$__w_s" ]]; then
    if __words_one "$__n"; then __text=$__w_one; else __text=$__w_other; fi
  elif [[ "${__n#-}" == 1 ]]; then __text=$__one
  else __text=$__other; fi
  __words_fill "$__text" "n=$__n" "$@"
  if [[ -n "$__var" ]]; then printf -v "$__var" '%s' "$__w_out"; else printf '%s\n' "$__w_out"; fi
}

# A sentence already filled in (a line someone else wrote, an ABOUT block's summary): translated when the
# catalogue has it whole, else as it is. Sets the named variable.
words_as_is() {
  local __var=$1 __text=$2
  [[ "$__words_lang" == unset ]] && __words_load
  if [[ -n "$__words_lang" ]] && __words_find "$__text"; then
    [[ -n "$__w_s" ]] && __text=$__w_s || __text=$__w_other
  fi
  printf -v "$__var" '%s' "$__text"
}

# words_spoken <locale>: true when Takumi has its own words in that language (English always), so a command can
# say whether Takumi follows a language or stays English.
words_spoken() {
  local l=${1%%.*}; l=${l%%@*}; l=${l//-/_}
  case "$l" in ""|C|POSIX|en|en_*) return 0 ;; esac
  local dir; dir=$(__words_dir)
  [[ -f "$dir/$l.json" || -f "$dir/${l%%_*}.json" ]]
}

# English needs no catalogue: with none loaded, a lookup finds nothing.
declare -F __words_find >/dev/null || __words_find() { return 1; }
