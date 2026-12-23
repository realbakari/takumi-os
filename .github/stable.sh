#!/usr/bin/env bash
# Move the branch stable to a commit of main on which every test has passed: what takumi update brings by default
# (docs/updates.md, "Takumi itself"). The last job of .github/workflows/test.yml runs it; test/selfupdate tries it
# against a local repository. Only ever forward: a run that ends after a newer one's leaves stable where it is, and a
# stable that is not on main any more is not touched.
#   usage: .github/stable.sh <commit>      in a checkout whose origin is the repository
# Exit status: 0 moved, or already there or past it · 1 not moved, and why.
set -euo pipefail
sha=${1:-}
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "usage: .github/stable.sh <commit>" >&2; exit 2; }
git fetch -q origin "+refs/heads/main:refs/remotes/origin/main"
git merge-base --is-ancestor "$sha" origin/main 2>/dev/null || { echo "$sha is not on main: stable stays" >&2; exit 1; }
was=$(git ls-remote origin refs/heads/stable); was=${was%%[[:space:]]*}
if [[ -n "$was" ]]; then
  git fetch -q origin "+refs/heads/stable:refs/remotes/origin/stable"
  if git merge-base --is-ancestor "$sha" "$was"; then echo "stable is at ${was:0:7}, which has ${sha:0:7} already"; exit 0; fi
  git merge-base --is-ancestor "$was" "$sha" || { echo "stable is at ${was:0:7}, which is not on main: move it by hand" >&2; exit 1; }
fi
# Not forced: if stable moved forward meanwhile, the repository refuses, and that run's commit stands.
if ! git push -q origin "$sha:refs/heads/stable"; then
  echo "The repository refused to move stable to $sha. GitHub's own token may not be let past a commit that changes a workflow. If so, once, by hand:" >&2
  echo "  git push origin $sha:refs/heads/stable" >&2
  exit 1
fi
echo "stable: ${was:+${was:0:7} to }${sha:0:7}"
