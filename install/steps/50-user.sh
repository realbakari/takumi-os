#!/usr/bin/env bash
set -euo pipefail
# The installing user's home is set up the way every home is: by its migrations, the first of which copies
# the settings Takumi ships (docs/migrations.md). Other accounts get the same at their first login.
takumi migrate

# The guide (guide/*.md and its pictures), as written: its window, the Palette and the assistant read the pages
# themselves (lib/guide.py). An older Takumi put web pages here; --delete takes them away.
sudo install -d /usr/share/takumi/guide
sudo rsync -a --delete --chmod=D755,F644 "$TAKUMI_PATH/guide/" /usr/share/takumi/guide/   # /usr/share/takumi/guide/*.md
