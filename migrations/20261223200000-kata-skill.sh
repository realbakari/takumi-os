#!/usr/bin/env bash
# Migration: Claude Code gets Kata's skill beside Takumi's (docs/kata.md), where Takumi's is linked already. A folder of that
# name that is yours is left alone, and a home without Takumi's skill gets neither.
set -euo pipefail
dest="$HOME/.claude/skills/takumi-kata"
[[ -L "$HOME/.claude/skills/takumi" ]] || exit 0
[[ ! -e "$dest" || -L "$dest" ]] || exit 0
for src in /usr/share/takumi/coding-agents/takumi-kata "$(dirname "$(readlink -f "$0")")/../default/coding-agents/takumi-kata"; do
  [[ -f "$src/SKILL.md" ]] || continue
  ln -sfn "$src" "$dest"
  break
done
