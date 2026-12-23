#!/usr/bin/env bash
# Used by both the installer and room updates. Preserve engine directories
# because Grid and Hands each have an engine.py with local imports.
set -euo pipefail
for library in "$TAKUMI_PATH"/lib/*.sh "$TAKUMI_PATH"/lib/*/*.py; do
  sudo install -Dm644 "$library" "/usr/share/takumi/lib/${library#"$TAKUMI_PATH"/lib/}"
done
