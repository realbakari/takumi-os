#!/usr/bin/env bash
# Sourced by suites, never run (test/run runs suites by name). hide_tools <dir> <tool>...: from now on PATH says
# these tools are not installed, even on a computer that has them (an installed Takumi, the VM, a CI image), so a
# suite that takes its fake away, or never made one, tests the "not installed" path for real. Every PATH folder
# that holds one of them, the suite's own folders under <dir> aside, is replaced by a folder under <dir>: links to
# everything in that folder but the hidden tools. Folders without them stay as they are. Runs on bash 3.2.
hide_tools() {
  local base=$1 out="" d b f name n hit
  local -a dirs
  shift
  IFS=: read -r -a dirs <<< "$PATH"
  for d in "${dirs[@]}"; do
    [[ -n "$d" ]] || continue
    hit=no
    if [[ "$d" == "$base"/sys.* ]]; then            # made here by an earlier call: links, so the tools' own just go
      for b in "$@"; do rm -f "$d/$b"; done
    elif [[ "$d" != "$base"/* ]]; then
      for b in "$@"; do [[ -e "$d/$b" ]] && { hit=yes; break; }; done
    fi
    if [[ $hit == yes ]]; then
      n=$(mktemp -d "$base/sys.XXXXXX")
      for f in "$d"/*; do
        name=${f##*/}
        case " $* " in *" $name "*) continue ;; esac
        ln -s "$f" "$n/$name" 2>/dev/null || true
      done
      out+="${out:+:}$n"
    else
      out+="${out:+:}$d"
    fi
  done
  PATH=$out
  export PATH
}
