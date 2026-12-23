#!/usr/bin/env bash
# Takumi's own code (docs/updates.md, "Takumi itself"): the copy in your home that installs and updates the
# system, where it comes from, and which of its versions the system in use was installed from. Sourced by
# commands/update/*; runs on bash 3.2.
#
#   source_dir         the copy: ~/.local/share/takumi, or TAKUMI_SOURCE when set (the tests)
#   source_repo        where it comes from: the copy's own origin, else TAKUMI_REPO, else GitHub
#   source_follow      which versions you take: "tested" (the ones that passed every test), or "newest"
#   source_ref         the branch followed: TAKUMI_REF, else stable for tested and main for newest. GitHub moves stable
#                      to a commit of main once every test has passed on it (.github/workflows/test.yml)
#   source_installed   the commit the system in use was installed from (/usr/share/takumi/commit), or nothing
#   source_head        the commit the copy is at, or nothing when it is not a git checkout
#   source_remote      the newest commit of the branch, asked of the repository (no change anywhere). Fails with 1
#                      when it does not answer, 2 when it has no such branch: nothing has passed its tests yet
#   source_has <commit> <in>  true when the second commit already contains the first, as the copy knows them

source_dir() { printf '%s\n' "${TAKUMI_SOURCE:-$HOME/.local/share/takumi}"; }
source_follow() { [[ "$(head -n 1 "$HOME/.config/takumi/updates" 2>/dev/null || true)" == newest ]] && echo newest || echo tested; }
source_ref() {
  if [[ -n "${TAKUMI_REF:-}" ]]; then printf '%s\n' "$TAKUMI_REF"
  elif [[ "$(source_follow)" == newest ]]; then echo main
  else echo stable; fi
}
source_repo() {
  local r=""
  [[ -d "$(source_dir)/.git" ]] && r=$(git -C "$(source_dir)" remote get-url origin 2>/dev/null || true)
  printf '%s\n' "${r:-${TAKUMI_REPO:-https://github.com/realbakari/takumi-os.git}}"
}
source_installed() { cat "${TAKUMI_COMMIT_FILE:-/usr/share/takumi/commit}" 2>/dev/null | head -n 1 || true; }
source_head() { [[ -d "$(source_dir)/.git" ]] && git -C "$(source_dir)" rev-parse HEAD 2>/dev/null || true; }
source_remote() {
  local limit=() sha
  command -v timeout >/dev/null && limit=(timeout 30)
  sha=$(GIT_TERMINAL_PROMPT=0 ${limit[@]+"${limit[@]}"} git ls-remote "$(source_repo)" "refs/heads/$(source_ref)" 2>/dev/null) || return 1
  [[ -n "$sha" ]] || return 2
  sha=${sha%%[[:space:]]*}
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || return 1
  printf '%s\n' "$sha"
}
# The copy holds every commit up to the one it is at, so one it does not know is not in it. It is not sent for either:
# a copy without its blobs would ask the network for what it lacks.
source_has() {
  [[ "$1" =~ ^[0-9a-f]{40}$ && "$2" =~ ^[0-9a-f]{40}$ ]] || return 1
  [[ "$1" != "$2" ]] || return 0
  GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 git -C "$(source_dir)" merge-base --is-ancestor "$1" "$2" 2>/dev/null
}

# Ask the process drawing the Core. A checkout or install marker cannot
# tell us which version a running session actually started.
source_desktop() {
  local live
  command -v qs >/dev/null && command -v timeout >/dev/null || return 1
  live=$(LC_ALL=C.UTF-8 timeout 3 qs -c takumi ipc --any-display call core desktopRevision 2>/dev/null) || return 1
  [[ "$live" =~ ^[0-9a-f]{40}$ ]] || return 1
  printf '%s\n' "$live"
}
