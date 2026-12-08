#!/usr/bin/env bash
# Migration: Chromium, Chrome and Brave play and record video with the graphics chip (VA-API), from their next
# start: the features go into each one's flags file, beside anything already there (lib/apps.sh, apps_video;
# docs/apps.md). `takumi app video off` takes them out again.
set -euo pipefail
for l in "$(dirname "$(readlink -f "$0")")/../lib" /usr/share/takumi/lib; do [[ -f "$l/apps.sh" ]] && { . "$l/apps.sh"; break; }; done
declare -F apps_video >/dev/null || exit 0
apps_video on
