# shellcheck shell=bash
# Where the guide's pages are and what reads them (lib/guide.py, docs/writing-the-guide.md). Sourced.
# guide_reads <folder of the command>: sets guide_py and guide_dir, the checkout's first, then the installed ones.
guide_reads() {
  local c
  guide_py="" guide_dir=""
  for c in "$1/../../lib/guide.py" /usr/share/takumi/lib/guide.py; do [[ -f "$c" ]] && { guide_py=$c; break; }; done
  for c in "$1/../../guide" /usr/share/takumi/guide; do [[ -f "$c/README.md" ]] && { guide_dir=$c; break; }; done
  [[ -n "$guide_py" && -n "$guide_dir" ]] || { echo "takumi: the guide is not installed" >&2; return 1; }
  command -v python3 >/dev/null || { echo "takumi: the guide needs python3" >&2; return 1; }
}
