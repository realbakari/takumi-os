#!/usr/bin/env bash
# Takumi's own code (docs/updates.md, "Takumi itself"): the copy in your home that installs and updates the
# system, where it comes from, and which of its versions the system in use was installed from. Sourced by
# commands/update/*; runs on bash 3.2.
#
#   source_dir         the copy: ~/.local/share/takumi, or TAKUMI_SOURCE when set (the tests)
#   source_repo        where it comes from: the copy's own origin, else TAKUMI_REPO, else GitHub
#   source_ref         the branch followed: TAKUMI_REF, else main
#   source_installed   the commit the system in use was installed from (/usr/share/takumi/commit), or nothing
#   source_head        the commit the copy is at, or nothing when it is not a git checkout
#   source_remote      the newest commit of the branch, asked of the repository (no change anywhere), or fails

source_dir() { printf '%s\n' "${TAKUMI_SOURCE:-$HOME/.local/share/takumi}"; }
source_ref() { printf '%s\n' "${TAKUMI_REF:-main}"; }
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
  sha=$(GIT_TERMINAL_PROMPT=0 ${limit[@]+"${limit[@]}"} git ls-remote "$(source_repo)" "refs/heads/$(source_ref)" 2>/dev/null | cut -f 1)
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || return 1
  printf '%s\n' "$sha"
}

# Ask the process drawing the Core. A checkout or install marker cannot
# tell us which version a running session actually started.
source_desktop() {
  local live
  command -v qs >/dev/null && command -v timeout >/dev/null || return 1
  live=$(timeout 3 qs -c takumi ipc --any-display call core desktopRevision 2>/dev/null) || return 1
  [[ "$live" =~ ^[0-9a-f]{40}$ ]] || return 1
  printf '%s\n' "$live"
}
