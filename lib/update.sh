#!/usr/bin/env bash
# Takumi updates: why one failed, in words, and the packages Takumi's lists name. Sourced, never run; runs on
# bash 3.2. See docs/updates.md.

TAKUMI_UPDATE_LIB=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# update_why [file...]: why an update failed, read from pacman's own words in its output (the files, or stdin).
# Prints one line, kind<TAB>sentence<TAB>next step, or nothing and returns 1 when the cause is not one Takumi
# knows. The kinds: boot, lock, space, keyring, damaged, stuck, files, deps, mirror, network. The strings are
# pacman's (libalpm's error strings and pacman's callbacks, as printed in English: commands that call this run
# pacman with LC_ALL=C or read a log that did), libcurl's, and Takumi's own lines starting "takumi:" from
# update_pacman below and takumi room stage.
update_why() {
  local text line detail
  text=$(cat "$@" 2>/dev/null) || true
  [[ -n "$text" ]] || return 1
  if line=$(grep -m 1 -E '^takumi: (room [0-9-]+ cannot start|updates cannot be prepared here): ' <<< "$text"); then
    detail=$(sed -E -e 's/^takumi: [^:]*: //' -e 's/\. .*$//' -e 's/\.$//' <<< "$line")
    printf 'boot\t%s\t%s\n' "The new system could not be made ready to start: $detail." "Try again later"
  elif grep -qE 'unable to lock database|could not lock database' <<< "$text"; then
    printf 'lock\t%s\t%s\n' "Another program is installing software right now." "Wait for it to finish, then update again"
  elif grep -qE 'not enough free disk space|too full: [0-9]+ blocks needed|No space left on device|Disk quota exceeded|GiB free on /, need' <<< "$text"; then
    printf 'space\t%s\t%s\n' "There is not enough space on the disk for the update." "Free up space, then update again"
  elif grep -qE 'is unknown trust|is marginal trust|signature from .* is invalid|\(PGP signature\)|required key missing from keyring|could not be looked up remotely|key ".*" is unknown|key ".*" is disabled|unknown public key|public key not found' <<< "$text" \
       && ! grep -qE 'invalid or corrupted database \(PGP signature\)' <<< "$text"; then
    printf 'keyring\t%s\t%s\n' "The keys that check the downloads are out of date." "Try again: the keys are renewed first"
  elif grep -qE 'invalid or corrupted (package|database)' <<< "$text"; then
    printf 'damaged\t%s\t%s\n' "A download arrived damaged and was thrown away." "Try again"
  elif line=$(grep -m 1 -E '^takumi: could not move .* aside: ' <<< "$text"); then
    detail=$(sed -E 's/^takumi: could not move (.*) aside: (.*)$/\1, and it could not be moved aside: \2/' <<< "$line")
    printf 'stuck\t%s\t%s\n' "The update would overwrite $detail." "Try again in a day or two, when the packages are fixed"
  elif grep -qE 'exists in filesystem|exists in both' <<< "$text"; then
    line=$(grep -m 1 -E 'exists in filesystem|exists in both' <<< "$text")
    detail=$(sed -E -e 's/^[^:]*: //' -e 's/ exists in (filesystem|both).*//' <<< "$line")
    printf 'files\t%s\t%s\n' "The update would overwrite ${detail:-a file}, which is already on the disk." "Try again in a day or two: Arch usually fixes this quickly"
  elif grep -qE 'breaks dependency|unable to satisfy dependency|could not satisfy dependencies|are in conflict|conflicting dependencies' <<< "$text"; then
    line=$(grep -m 1 -E 'breaks dependency|unable to satisfy dependency|are in conflict' <<< "$text" || true)
    detail=$(sed -E -e 's/^:: //' -e 's/^error: //' <<< "$line")
    printf 'deps\t%s\t%s\n' "Some packages in the update do not fit together yet${detail:+ ($detail)}." "Try again in a day or two: Arch usually fixes this quickly"
  elif grep -qE 'The requested URL returned error: 404' <<< "$text"; then
    printf 'mirror\t%s\t%s\n' "A download server does not have part of the update yet." "Try again: the package lists are fetched afresh"
  elif grep -qE 'failed retrieving file|Could not resolve host|failed to retrieve some files|failed to synchronize all databases|Failed to connect to|Connection timed out|Operation too slow|Resolving timed out' <<< "$text"; then
    printf 'network\t%s\t%s\n' "The download servers did not answer." "Check the internet connection, then try again"
  else
    return 1
  fi
}

# update_retryable <kind>: a failure that trying again can get past.
update_retryable() { case "$1" in keyring|damaged|mirror|network) return 0 ;; *) return 1 ;; esac; }

# update_aside [file...]: when files were in pacman's way and update_pacman moved them aside and the update went
# on, that in one sentence; else nothing and 1.
update_aside() {
  local dir
  dir=$(cat "$@" 2>/dev/null | sed -n 's/^takumi: some files were in the way; they were moved to \(.*\) and the update went on$/\1/p' | tail -n 1) || true
  [[ -n "$dir" ]] || return 1
  printf 'Some files were in the way; they were moved to %s and the update went on.\n' "$dir"
}

# ---- Running pacman during an update

# update_in_chroot: this runs inside a chroot (the setup disc's installer, a room being built), where nothing that
# acts on a running system may run: the system it would reach is not the one in the chroot. TAKUMI_IN_CHROOT=1
# or 0 says so outright (the installer's steps set it). systemd-detect-virt reads /proc/1/root, which needs
# root; a user is never answered yes.
update_in_chroot() {
  case "${TAKUMI_IN_CHROOT:-}" in 1) return 0 ;; 0) return 1 ;; esac
  [[ $EUID -eq 0 ]] || return 1
  if command -v systemd-detect-virt >/dev/null 2>&1; then systemd-detect-virt --chroot --quiet; return; fi
  [[ "$(stat -Lc %d:%i /proc/1/root/ 2>/dev/null)" != "$(stat -Lc %d:%i / 2>/dev/null)" ]]
}

# update_live <command...>: a command that acts on the running system (udevadm control --reload, udevadm
# trigger, systemctl daemon-reload or restart). In a chroot it is left out, and said on stderr.
update_live() {
  if update_in_chroot; then echo "in a chroot, not run: $*" >&2; return 0; fi
  "$@"
}

# update_systemd: systemd runs this computer and can start a scope here: systemd-run is installed, systemd is
# PID 1 (only then does /run/systemd/system exist), and this is not a chroot.
TAKUMI_SYSTEMD_RUNTIME=${TAKUMI_SYSTEMD_RUNTIME:-/run/systemd/system}
update_systemd() { command -v systemd-run >/dev/null 2>&1 && [[ -d "$TAKUMI_SYSTEMD_RUNTIME" ]] && ! update_in_chroot; }

# update_scoped <command...>: as root, the command in a transient scope of its own (takumi-pacman-<pid>-<n>.scope).
# An upgrade of systemd itself makes it re-execute, and the unit pacman was started from (a session, the build
# service) can go with it, taking pacman down halfway; a scope is pacman's own. Without systemd as PID 1 (the
# setup disc's installer, a container) the command runs as it is.
# https://www.freedesktop.org/software/systemd/man/latest/systemd-run.html
update_scoped() {
  if update_systemd; then systemd-run --scope --quiet --collect --unit="takumi-pacman-$$-$RANDOM" -- "$@"
  else "$@"; fi
}
# update_stop_scopes: pacman's scopes stopped, for a build that is being stopped (unplugged, cancelled): a scope
# is not part of the unit that started it, so stopping that unit alone would leave pacman running.
update_stop_scopes() { if update_systemd; then systemctl stop 'takumi-pacman-*.scope' >/dev/null 2>&1 || true; fi; }

# update_pacman <root> <pacman arguments...>: as root, pacman on / or inside a room (arch-chroot <root>), in its
# own scope, in English, everything it says on stdout. When it stops because files no package owns are in the
# way ("<package>: <path> exists in filesystem"), they are moved into $TAKUMI_CONFLICTS/<when>/ under their own
# paths and pacman runs once more; afterwards each one no package then owns goes back where it was. A file a
# package owns, or a folder, is never moved: then nothing is, and a line says which ("takumi: could not move
# <path> aside: <why>"). What stays aside is said: "takumi: some files were in the way; they were moved to
# <folder> and the update went on".
#
# On the system in use Arch's weekly refresh of pacman's keys is held still first (update_hold_keys), so none
# can start while the key folder is put right (update_keys_repair) or while pacman runs. It is released again
# afterwards (update_release_keys), and also when this shell is stopped halfway (Ctrl-C at pacman's question,
# the sudo bash killed): the release then runs once pacman has ended, and the shell exits 130, 143 or 129. The
# traps are this function's only while it runs; a room's pacman sets none (its caller has its own).
TAKUMI_CONFLICTS=${TAKUMI_CONFLICTS:-/var/lib/takumi/conflicts}
update_pacman() {
  local root=$1 rc=0 traps=""
  update_held=""
  if [[ "$root" == / ]]; then
    traps=$(trap -p EXIT INT TERM HUP)
    trap 'update_release_keys' EXIT
    trap 'update_release_keys; exit 130' INT
    trap 'update_release_keys; exit 143' TERM
    trap 'update_release_keys; exit 129' HUP
  fi
  update_hold_keys "$root"
  update_keys_repair "$root"
  update_pacman_once "$@" || rc=$?
  update_release_keys
  if [[ "$root" == / ]]; then trap - EXIT INT TERM HUP; eval "$traps"; fi
  return "$rc"
}

# Arch's keyring package refreshes pacman's keys from the web once a week (archlinux-keyring-wkd-sync.timer,
# Persistent=true, so a laptop that was closed at that hour does it as soon as it wakes). A refresh that runs
# while pacman checks packages can leave the keys unreadable for that pacman: every package is then "unknown
# trust", on every try. So while pacman runs on the system in use the timer is stopped, a refresh already
# running is waited for (never killed: GnuPG replaces its key file in two steps), and the timer is started again
# afterwards when it ran before. A room is a copy in a chroot, where the timer never fires.
# The service is Type=oneshot: while a refresh runs its state is "activating", which systemctl is-active does
# not count as active, so the wait reads ActiveState itself.
# https://man.archlinux.org/man/pacman-key.8
# https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
update_wkd=archlinux-keyring-wkd-sync
update_held=""
# update_hold_keys <root>: the timer stopped when it was running, and update_held set to "on" as soon as it is;
# then a refresh already running is waited for, up to 120 seconds. Runs in the caller's shell, not $(...), so a
# stop during the wait still knows to release.
update_hold_keys() {
  local i
  [[ "$1" == / ]] && update_systemd || return 0
  systemctl is-active --quiet "$update_wkd.timer" >/dev/null 2>&1 || return 0
  systemctl stop "$update_wkd.timer" >/dev/null 2>&1 || return 0
  update_held=on
  for (( i = 0; i < 120; i++ )); do
    case "$(systemctl show -p ActiveState --value "$update_wkd.service" 2>/dev/null)" in
      activating|deactivating|reloading) sleep 1 ;;
      *) break ;;
    esac
  done
}
# update_release_keys: the timer started again when update_hold_keys stopped it; once, however often called.
update_release_keys() {
  if [[ "${update_held:-}" == on ]]; then update_held=""; systemctl start "$update_wkd.timer" >/dev/null 2>&1 || true; fi
  return 0
}

# update_keys_renew <root>: the keys that check downloads, made whole from what is on this disk: pacman's own key
# (--init makes one only when there is none: /etc/pacman.d/gnupg missing or never begun), then every key of the
# keyring packages, trusted as they say. A gpg that only looked into an empty folder leaves a pubring.kbx of a few
# bytes, which would be read instead of the keys made here, so it is moved aside first, never deleted. Nothing is
# fetched, so it works when the keyring package itself is what pacman refuses to trust. https://man.archlinux.org/man/pacman-key.8
update_keys_renew() {
  local root=$1 g dir run=()
  [[ "$root" == / ]] || run=(arch-chroot "$root")
  g=$(update_at "$root" /etc/pacman.d/gnupg)
  update_hold_keys "$root"
  update_keys_repair "$root"
  if [[ ! -s "$g/pubring.gpg" && -f "$g/pubring.kbx" ]] && (( $(wc -c < "$g/pubring.kbx") < 20000 )); then
    dir="$TAKUMI_CONFLICTS/$(date -u +%Y%m%d-%H%M%S)/etc/pacman.d/gnupg"
    mkdir -p "$dir" && mv "$g/pubring.kbx" "$dir/pubring.kbx" || true
  fi
  ${run[@]+"${run[@]}"} pacman-key --init || true
  ${run[@]+"${run[@]}"} pacman-key --populate || true
  update_release_keys
}

# update_keys_repair <root>: pacman's key folder put right after a refresh was cut off halfway. GnuPG replaces
# pubring.gpg by renaming it to pubring.gpg~ and moving the new one in; a gpg that starts between the two finds
# no pubring.gpg, makes an empty pubring.kbx, and from then on reads that one instead of pacman's keys. So:
# pubring.gpg missing with pubring.gpg~ beside it comes back, and a pubring.kbx much smaller than pubring.gpg
# (a few keys beside Arch's thousands) is moved aside into $TAKUMI_CONFLICTS, never deleted. A key folder
# that only ever had pubring.kbx is left alone.
update_keys_repair() {
  local g dir gpg kbx
  g=$(update_at "$1" /etc/pacman.d/gnupg)
  [[ -d "$g" ]] || return 0
  if [[ ! -e "$g/pubring.gpg" && -s "$g/pubring.gpg~" ]]; then
    cp -p "$g/pubring.gpg~" "$g/pubring.gpg" && echo "takumi: pacman's keys were put back from pubring.gpg~"
  fi
  [[ -f "$g/pubring.kbx" && -s "$g/pubring.gpg" ]] || return 0
  gpg=$(wc -c < "$g/pubring.gpg" | tr -d ' '); kbx=$(wc -c < "$g/pubring.kbx" | tr -d ' ')
  (( gpg > 10 * kbx )) || return 0
  dir="$TAKUMI_CONFLICTS/$(date -u +%Y%m%d-%H%M%S)/etc/pacman.d/gnupg"
  if mkdir -p "$dir" && mv "$g/pubring.kbx" "$dir/pubring.kbx"; then
    echo "takumi: a stray key file hid pacman's keys; it was moved to $dir/pubring.kbx"
  fi
}

# update_pacman_once <root> <pacman arguments...>: update_pacman without the keys.
update_pacman_once() {
  local root=$1 out rc=0 paths p stuck="" dir left=0; shift
  out=$(mktemp)
  { update_pm "$root" "$@" 2>&1 | tee "$out"; rc=${PIPESTATUS[0]}; } || true   # pacman's status, pipefail or not
  if (( rc == 0 )) || ! grep -q ' exists in filesystem' "$out"; then rm -f "$out"; return "$rc"; fi
  paths=$(awk '/ exists in filesystem$/ { sub(/^[^:]*: /, ""); sub(/ exists in filesystem$/, ""); print }' "$out" | sort -u)
  stuck=$(awk '/ exists in filesystem \(owned by / { sub(/^[^:]*: /, ""); sub(/ exists in filesystem.*/, ""); print; exit }' "$out")
  rm -f "$out"
  if [[ -n "$stuck" ]]; then echo "takumi: could not move $stuck aside: a package owns it"; return "$rc"; fi
  [[ -n "$paths" ]] || return "$rc"
  while IFS= read -r p; do
    if [[ -d "$(update_at "$root" "$p")" && ! -L "$(update_at "$root" "$p")" ]]; then echo "takumi: could not move $p aside: it is a folder"; return "$rc"; fi
    if update_owner "$root" "$p" >/dev/null; then echo "takumi: could not move $p aside: a package owns it"; return "$rc"; fi
  done <<< "$paths"
  dir="$TAKUMI_CONFLICTS/$(date -u +%Y%m%d-%H%M%S)"
  while IFS= read -r p; do
    [[ -e "$(update_at "$root" "$p")" || -L "$(update_at "$root" "$p")" ]] || continue
    if mkdir -p "$dir$(dirname "$p")" && mv "$(update_at "$root" "$p")" "$dir$p"; then
      printf '%s\n' "$p" >> "$dir.moved"
    else
      echo "takumi: could not move $p aside: it could not be moved"
      update_put_back "$root" "$dir"
      return "$rc"
    fi
  done <<< "$paths"
  echo "in the way, moved to $dir: $(printf '%s\n' "$paths" | tr '\n' ' ')"
  rc=0
  update_pm "$root" "$@" 2>&1 || rc=$?
  update_put_back "$root" "$dir"
  [[ -f "$dir.moved" ]] && left=$(grep -c . "$dir.moved" || true)
  if (( rc == 0 && left > 0 )); then echo "takumi: some files were in the way; they were moved to $dir and the update went on"; fi
  return "$rc"
}
update_at() { if [[ "$1" == / ]]; then printf '%s' "$2"; else printf '%s%s' "$1" "$2"; fi; }
update_pm() {
  local root=$1; shift
  if [[ "$root" == / ]]; then update_scoped env LC_ALL=C pacman "$@"; else update_scoped env LC_ALL=C arch-chroot "$root" pacman "$@"; fi
}
# update_owner <root> <path>: the package that owns a path, and 0; 1 when none does.
update_owner() { if [[ "$1" == / ]]; then pacman -Qqo "$2" 2>/dev/null; else arch-chroot "$1" pacman -Qqo "$2" 2>/dev/null; fi; }
# update_put_back <root> <folder>: each file moved aside into the folder that no package owns and whose place is
# free goes back; the folder keeps the rest, and goes when nothing is left in it.
update_put_back() {
  local root=$1 dir=$2 p kept=""
  [[ -f "$dir.moved" ]] || return 0
  while IFS= read -r p; do
    [[ -n "$p" ]] || continue
    if [[ ! -e "$(update_at "$root" "$p")" && ! -L "$(update_at "$root" "$p")" ]] && ! update_owner "$root" "$p" >/dev/null \
       && mkdir -p "$(dirname "$(update_at "$root" "$p")")" && mv "$dir$p" "$(update_at "$root" "$p")"; then
      echo "put back $p: no package took its place"
    else
      kept+="$p"$'\n'
    fi
  done < "$dir.moved"
  if [[ -n "$kept" ]]; then printf '%s' "$kept" > "$dir.moved"; find "$dir" -depth -mindepth 1 -type d -empty -delete 2>/dev/null || true
  else rm -rf "${dir:?}" "$dir.moved"; fi
}

# update_listed: every package Takumi's lists name, one a line. The installer puts the lists in
# /usr/share/takumi/packages; a checkout keeps them in install/packages.
update_listed() {
  local d
  for d in "$TAKUMI_UPDATE_LIB/../install/packages" /usr/share/takumi/packages; do
    [[ -f "$d/base.txt" ]] || continue
    sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$d"/base.txt "$d"/desktop.txt 2>/dev/null | awk '{print $1}' | sort -u
    return 0
  done
  return 1
}

# update_unlisted: the package names on stdin that Takumi's lists do not name. Packages nothing needs any more
# (pacman -Qdtq) pass through it before they are removed: a listed package first installed as another's
# dependency stays a dependency, and must never go.
update_unlisted() {
  local listed names
  names=$(cat)
  [[ -n "$names" ]] || return 0
  listed=$(update_listed || true)
  if [[ -n "$listed" ]]; then grep -vxF -- "$listed" <<< "$names" || true; else printf '%s\n' "$names"; fi
}

# update_human <KiB>: "4.2 GB", "310 MB", "under 1 MB".
update_human() {
  declare -F words_size >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
  if (( ${1:-0} < 1024 )); then words "under 1 MB"; return 0; fi
  words_size "$(awk -v k="${1:-0}" 'BEGIN { if (k >= 1048576) printf "%.1f GB\n", k / 1048576; else printf "%d MB\n", k / 1024 }')"
}

# update_tally <log> [1]: pacman's own lines counted: packages in all, downloaded, installed, how much to download
# ("612 MB", or -) and what it does now, with a tab between them; with 1, then the log's last eight lines.
update_tally() {
  local src=$1; [[ -f "$src" ]] || src=/dev/null
  LC_ALL=C awk -v more="${2:-0}" '
  function said(s) { gsub(/[[:cntrl:]]/, "", s); return s }
  length($0) > 0 { nl++; last[nl % 8] = said($0) }
  # Each try starts over (a retry after a mirror or the keyring appends to the same log): the lists synced
  # again clear the counts, and only downloads after ":: Retrieving packages" are packages, not the lists.
  /^:: Synchronizing package databases/ { total = 0; dl = 0; installed = 0; plain = 0; hooks = 0; fetching = 0; next }
  /^Total Download Size:/ { size = sprintf("%d %s", $4 + 0.5, $5); gsub(/iB$/, "B", size); next }
  /^:: Retrieving packages/ { fetching = 1; next }
  /^Packages \([0-9]+\)/ { t = $2; gsub(/[()]/, "", t); total = t + 0 }
  /^\([0-9]+\/[0-9]+\) (installing|upgrading|reinstalling|downgrading|removing) / {
    split(substr($1, 2, length($1) - 2), n, "/"); if (!hooks) { installed = n[1] + 0; if (n[2] + 0 > total) total = n[2] + 0 }
    doing = $2 " " $3; next }
  /^(installing|upgrading|reinstalling|downgrading|removing) [^ ]+\.\.\.$/ { plain++; installed = plain; doing = substr($0, 1, length($0) - 3); next }
  / downloading\.\.\.$/ { if (fetching) dl++; doing = "downloading " $1; next }
  /^downloading [^ ]+\.\.\.$/ { if (fetching) dl++; doing = substr($0, 1, length($0) - 3); next }
  /^:: Running post-transaction hooks/ { hooks = 1; doing = "finishing"; next }
  /^:: Processing package changes/ { doing = "installing"; next }
  /^(checking keyring|checking package integrity|loading package files|checking for file conflicts|checking available disk space)/ { doing = $0; sub(/\.\.\.$/, "", doing); next }
  hooks && /^\([0-9]+\/[0-9]+\) / { doing = said(substr($0, index($0, " ") + 1)); sub(/\.\.\.$/, "", doing); next }
  END {
    if (dl > total) total = dl
    printf "%d\t%d\t%d\t%s\t%s\n", total, dl, installed, (size == "" ? "-" : size), doing
    if (more) for (i = (nl > 8 ? nl - 7 : 1); i <= nl; i++) print last[i % 8]
  }' "$src"
}

# The update being prepared, for the Updates window (docs/updates.md, "Watching an update"): one JSON object in
# $XDG_RUNTIME_DIR/takumi/update.json, rewritten at every step by takumi update. It holds the step (space,
# takumi, snapshot, upgrade, install, stage, migrate), when the update and the step began, the process (so a
# reader knows a file left by one that was killed), the room being made or "in place", and at the end how it
# ended (ready, done, failed) and in a sentence why. The window reads pacman's own lines from update.log for
# the packages themselves.
update_progress_file() { printf '%s\n' "${XDG_RUNTIME_DIR:-/tmp}/takumi/update.json"; }
update_started=""; update_room=""; update_ended=""; update_cur=""
# update_step <step> [end] [why]: an empty step with an end keeps the step it was on when it failed, so the window
# marks that one red; ready, done and cancelled need none. end: ready · done · failed · cancelled (a No: calm).
update_step() {
  local f now step=$1; f=$(update_progress_file); now=$(date +%s)
  if [[ -n "$step" ]]; then update_cur=$step; elif [[ "${2:-}" == failed ]]; then step=$update_cur; fi
  command -v jq >/dev/null 2>&1 || return 0
  mkdir -p "$(dirname "$f")" 2>/dev/null || return 0
  # When each step began, one a line, for the terminal's picture of it (lib/update-view.sh).
  if [[ -z "$update_started" ]]; then update_started=$now; : > "${f%/*}/update-steps" 2>/dev/null || true; fi
  if [[ -n "$step" && -z "${2:-}" ]]; then printf '%s %s\n' "$step" "$now" >> "${f%/*}/update-steps" 2>/dev/null || true; fi
  [[ -z "${2:-}" ]] || update_ended=$2
  jq -cn --arg step "$step" --arg end "${2:-}" --arg why "${3:-}" --arg room "$update_room" --argjson pid "$$" \
    --argjson started "$update_started" --argjson since "$now" \
    '{step: $step, since: $since, started: $started, pid: $pid, room: $room, end: $end, why: $why}' > "$f.tmp" 2>/dev/null &&
    mv "$f.tmp" "$f" 2>/dev/null || true
}
# update_step_close <exit status>: from an EXIT trap: an update that ended without saying how stopped. What it says
# follows the step it reached: in place, packages may already be in; with a room, the system in use was never touched.
update_step_close() {
  [[ -n "$update_started" && -z "$update_ended" ]] || return 0
  if [[ "$1" == 0 ]]; then update_step "" "done"; return 0; fi
  case "$update_room:$update_cur" in
    "in place:upgrade" | "in place:install" | "in place:migrate")
      update_step "" failed "The update stopped partway. Some packages may be updated already: run takumi update again to finish." ;;
    ?*:snapshot | ?*:upgrade | ?*:install | ?*:stage | ?*:migrate)
      update_step "" failed "The update stopped before the new system was ready. The one you use is as it was." ;;
    *) update_step "" failed "The update stopped. Nothing changed; your system is as it was." ;;
  esac
}
