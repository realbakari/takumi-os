#!/usr/bin/env bash
# Migration: re-render the current theme and refresh the login screen's copy so existing homes pick up
# the updated libadwaita :root tokens, niri borders, GtkSourceView variant, Obsidian snippet and sky link.
set -euo pipefail
if command -v takumi >/dev/null && [[ -f "$HOME/.config/takumi/theme" ]]; then
  theme=$(head -n 1 "$HOME/.config/takumi/theme" 2>/dev/null || echo ion)
  phase=$(takumi phase current 2>/dev/null || echo day)
  takumi theme render "$theme" "$phase" >/dev/null 2>&1 || true
  takumi theme apply >/dev/null 2>&1 || true
fi
