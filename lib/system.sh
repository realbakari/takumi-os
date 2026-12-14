#!/usr/bin/env bash
# The system beneath the desktop, for `takumi system` (docs/system.md): the kernel, its settings and modules,
# systemd's services (the system's and yours) and the journal. Sourced by commands; runs on bash 3.2 with jq.
# Reading never needs a password. A change goes through systemctl or sysctl, for the system's own through sudo,
# and says what puts it back (lib/undo.sh, undo_note) before it changes anything.

system_proc() { printf '%s' "${TAKUMI_PROC:-/proc}"; }

# system_unit <word>: the service a word names, with .service added when it has no kind: bluetooth →
# bluetooth.service, foo@bar → foo@bar.service, tlp.timer as it is. Returns 2 for a word that is not a unit's name.
system_unit() {
  local u=${1:-}
  [[ "$u" =~ ^[A-Za-z0-9][A-Za-z0-9@._:\\-]*$ && ${#u} -le 200 ]] || return 2
  case "$u" in
    *.service | *.timer | *.socket | *.path | *.mount | *.target | *.slice | *.scope | *.automount | *.swap) ;;
    *) u=$u.service ;;
  esac
  printf '%s\n' "$u"
}

# system_ctl <scope> <systemctl arguments…>: systemctl for the system's services (scope "system") or yours ("user").
system_ctl() {
  local scope=$1; shift
  if [[ "$scope" == user ]]; then systemctl --user "$@"; else systemctl "$@"; fi
}

# system_scope <unit> [user|system|""]: which systemd knows the unit, "system" or "user", the system's first.
# Returns 1 when neither does.
system_scope() {
  local s
  for s in ${2:-system user}; do
    case "$(system_ctl "$s" show -p LoadState --value -- "$1" 2>/dev/null)" in
      loaded | masked) printf '%s\n' "$s"; return 0 ;;
    esac
  done
  return 1
}

# system_show <scope> <unit>: what systemd says of one unit, as JSON (property names as systemctl show gives them).
system_show() {
  system_ctl "$1" show --no-pager -p Id,Description,LoadState,ActiveState,SubState,UnitFileState,MainPID,MemoryCurrent,ActiveEnterTimestamp,InactiveEnterTimestamp,Result,FragmentPath,NRestarts -- "$2" 2>/dev/null \
    | jq -Rn '[inputs | index("=") as $i | select($i != null and $i > 0) | {key: .[:$i], value: .[$i + 1:]}] | from_entries'
}

# system_kept <unit> <scope>: 0 when stopping, restarting or turning off the unit would end the session or the
# computer's own bookkeeping: the bus, the login manager, the journal, the login screen, your systemd, the desktop.
system_kept() {
  case "$2:$1" in
    system:dbus.service | system:dbus-broker.service | system:systemd-logind.service | system:systemd-journald.service \
    | system:greetd.service | system:polkit.service | system:user@*.service | system:systemd-udevd.service \
    | system:*.target | system:*.slice | system:*.scope \
    | user:dbus.service | user:dbus-broker.service | user:takumi-shell.service | user:takumi-portal.service \
    | user:*.target | user:*.slice | user:*.scope) return 0 ;;
  esac
  return 1
}

# system_redact: lines from the journal, each with a password, a token, a key, an Authorization header or a
# Wi-Fi passphrase in it replaced whole (the same rule as takumi debug).
system_redact() {
  awk '{ l = tolower($0)
         if (l ~ /(password|passwd|passphrase|secret|token|key|psk)[ \t]*[=:]/ || l ~ /authorization:/) print "(a line with a password, token or key was left out)"
         else print }'
}

# system_journal_json: journalctl -o json on standard input, one entry a line, as Takumi's own JSON lines:
# {at (seconds), unit, from, level (0 emergency … 7 debug), message}, the message redacted like system_redact.
system_journal_json() {
  jq -c 'select(type == "object") | {
      at: ((.__REALTIME_TIMESTAMP // "0") | tonumber / 1000000 | floor),
      unit: (._SYSTEMD_USER_UNIT // ._SYSTEMD_UNIT // ""),
      from: (.SYSLOG_IDENTIFIER // ._COMM // ""),
      level: ((.PRIORITY // "6") | tonumber),
      message: (if (.MESSAGE | type) == "string" then .MESSAGE elif .MESSAGE == null then "" else "(not text)" end)
    } | .message |= (if (ascii_downcase | test("(password|passwd|passphrase|secret|token|key|psk)[ \\t]*[=:]|authorization:"))
                     then "(a line with a password, token or key was left out)" else . end)' 2>/dev/null
}

# system_taints <number>: the letters of /proc/sys/kernel/tainted, each with what it means, one a line.
system_taints() {
  local t=${1:-0} i
  local -a why=("P proprietary module" "F module forced in" "S out of specification CPU" "R module forced out"
    "M machine check" "B bad page" "U taint asked for by a person" "D the kernel died once (oops)" "A firmware table replaced"
    "W kernel warning" "C staging driver" "I firmware bug worked around" "O module from outside the kernel tree"
    "E unsigned module" "L soft lockup" "K live patched" "X auxiliary" "T built by an unusual compiler")
  [[ "$t" =~ ^[0-9]+$ ]] || return 0
  for ((i = 0; i < ${#why[@]}; i++)); do (( (t >> i) & 1 )) && printf '%s\n' "${why[$i]}"; done
  return 0
}

# system_sysctl_path <key>: /proc/sys/<key with dots as slashes>, for a key of letters, digits, _ - and dots.
# Returns 2 for anything else (no .., no slashes of its own).
system_sysctl_path() {
  local k=${1:-}
  [[ "$k" =~ ^[a-z0-9_][A-Za-z0-9_.-]*$ && "$k" != *..* && ${#k} -le 200 ]] || return 2
  printf '%s/sys/%s\n' "$(system_proc)" "${k//.//}"
}

# system_sysctl_runs <key>: 0 for a setting that names a program the kernel runs as root (a core dump's handler,
# modprobe, the power-off command, usermode helpers): setting one would be a root shell, which Takumi never hands out.
system_sysctl_runs() {
  case "$1" in
    kernel.core_pattern | kernel.modprobe | kernel.poweroff_cmd | kernel.hotplug | kernel.usermodehelper.* | fs.binfmt_misc.*) return 0 ;;
  esac
  return 1
}

# system_change <start|stop|restart|enable|disable> <argument…>: one service started, stopped, restarted, or set to
# start by itself or not, as a conversation (lib/core.sh). The arguments are the command's: a service's name and
# --user or --system. Says what puts it back first (undo_note), only when something will change: starting a
# service that runs already changes nothing and leaves nothing to put back. Exits: 0 done or nothing to do ·
# 1 refused or systemctl said no · 2 usage · 5 no such service.
system_change() {
  local verb=$1 word="" want="" a unit scope info state starts out flag
  shift
  for a in "$@"; do
    case "$a" in
      --user) want=user ;;
      --system) want=system ;;
      -*) echo "Usage: takumi system $verb <service> [--user|--system]" >&2; exit 2 ;;
      *) [[ -z "$word" ]] || { echo "Usage: takumi system $verb <service> [--user|--system]" >&2; exit 2; }; word=$a ;;
    esac
  done
  unit=$(system_unit "$word") || { echo "Usage: takumi system $verb <service> [--user|--system]" >&2; exit 2; }
  command -v systemctl >/dev/null && command -v jq >/dev/null || core_fail 1 "This computer has no systemd to ask"
  scope=$(system_scope "$unit" "$want") || core_fail 5 "$(words "No service called {name} on this computer" name="$word")"
  flag=--$scope
  case "$verb" in stop | restart | disable)
    system_kept "$unit" "$scope" && core_fail 1 "$(words "{name} keeps your session running, so it stays as it is" name="$unit")" ;;
  esac
  info=$(system_show "$scope" "$unit")
  state=$(jq -r '.ActiveState // ""' <<< "$info"); starts=$(jq -r '.UnitFileState // ""' <<< "$info")
  case "$verb" in
    start)
      [[ "$state" == active ]] && { core_done "$(words "{name} is running already" name="$unit")"; exit 0; }
      undo_note system stop "$unit" "$flag"
      core_note "$(words "Starting {name}…" name="$unit")" ;;
    stop)
      [[ "$state" == inactive || "$state" == failed ]] && { core_done "$(words "{name} is stopped already" name="$unit")"; exit 0; }
      undo_note system start "$unit" "$flag"
      core_note "$(words "Stopping {name}…" name="$unit")" ;;
    restart) core_note "$(words "Restarting {name}…" name="$unit")" ;;
    enable)
      [[ "$starts" == enabled ]] && { core_done "$(words "{name} starts by itself already" name="$unit")"; exit 0; }
      [[ "$starts" == disabled ]] || core_fail 1 "$(words "{name} cannot be set to start by itself ({how})" name="$unit" how="${starts:-unknown}")"
      undo_note system disable "$unit" "$flag" ;;
    disable)
      [[ "$starts" == enabled ]] || { core_done "$(words "{name} does not start by itself already" name="$unit")"; exit 0; }
      undo_note system enable "$unit" "$flag" ;;
  esac
  if [[ "$scope" == user ]]; then
    out=$(systemctl --user "$verb" -- "$unit" 2>&1) || core_fail 1 "$(words "{name}: {why}" name="$unit" why="$(tail -n 1 <<< "$out")")"
  else
    case "$verb" in
      start | stop | restart)
        # sudo: systemctl starts, stops or restarts the system's service $unit (/usr/lib/systemd/system/$unit or /etc/systemd/system/$unit); it writes no file
        out=$(core_sudo "Changing a system service needs your password" systemctl "$verb" -- "$unit" 2>&1) ;;
      enable | disable)
        # sudo: systemctl adds or removes $unit's links in /etc/systemd/system/<target>.wants/ (the targets in its [Install] section)
        out=$(core_sudo "Changing a system service needs your password" systemctl "$verb" -- "$unit" 2>&1) ;;
    esac || core_fail 1 "$(words "{name}: {why}" name="$unit" why="$(sed -e 's/^sudo: //' <<< "$out" | sed '/^[[:space:]]*$/d' | tail -n 1)")"
  fi
  case "$verb" in
    start | restart)
      [[ "$(system_ctl "$scope" is-active -- "$unit" 2>/dev/null || true)" == active ]] \
        || core_fail 1 "$(words "{name} did not stay running (takumi system service {short} says why)" name="$unit" short="${unit%.service}")"
      if [[ "$verb" == start ]]; then core_done "$(words "{name} is running" name="$unit")"; else core_done "$(words "{name} restarted and is running" name="$unit")"; fi ;;
    stop) core_done "$(words "{name} is stopped" name="$unit")" ;;
    enable) core_done "$(words "{name} starts by itself now" name="$unit")" ;;
    disable) core_done "$(words "{name} no longer starts by itself" name="$unit")" ;;
  esac
}
