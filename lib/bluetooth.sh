#!/usr/bin/env bash
# Bluetooth through BlueZ's bluetoothctl, for commands/bluetooth/* and the Palette's Bluetooth rows.
# Sourced, not run. Runs on bash 3.2 (the tests use a fake bluetoothctl on macOS). See docs/bluetooth.md.

declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"

# bluetoothctl waits for the Bluetooth service forever when it is not running (a computer without an
# adapter never starts it), so every call has a time limit.
bt_ctl() { if command -v timeout >/dev/null; then timeout "${TAKUMI_BT_WAIT:-4}" bluetoothctl "$@"; else bluetoothctl "$@"; fi; }
# True when an adapter is here and the Bluetooth service answers. Under systemd a stopped service is
# answer enough, without asking bluetoothctl at all.
bt_present() {
  command -v bluetoothctl >/dev/null || return 1
  if [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null; then systemctl is-active --quiet bluetooth 2>/dev/null || return 1; fi
  [[ -n "$(bt_ctl list 2>/dev/null)" ]]
}
bt_on() { [[ "$(bt_ctl show 2>/dev/null)" == *"Powered: yes"* ]]; }
bt_valid() { [[ "${1:-}" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; }

# Devices, one per line: address <tab> name. $1: empty for every one BlueZ knows, Paired or Connected.
bt_devices() {
  local line
  # shellcheck disable=SC2086 # no filter is no argument
  bt_ctl devices ${1:-} 2>/dev/null | while IFS= read -r line; do
    case "$line" in Device\ ??:??:??:??:??:??\ *) printf '%s\t%s\n' "${line:7:17}" "${line:25}" ;; esac
  done
}
# bt_field <address> <key>: one line of `bluetoothctl info`, without its key ("Icon" gives audio-headset).
bt_field() {
  bt_ctl info "$1" 2>/dev/null | while IFS= read -r line; do
    line=${line#"${line%%[![:space:]]*}"}
    case "$line" in "$2: "*) printf '%s\n' "${line#"$2: "}"; break ;; esac
  done
}
# The battery a device reports, 0-100, or nothing ("Battery Percentage: 0x50 (80)").
bt_battery() {
  local v; v=$(bt_field "$1" "Battery Percentage"); v=${v##*(}; v=${v%)}
  [[ "$v" =~ ^[0-9]+$ ]] && printf '%s\n' "$v"
  return 0
}
# What a device is, in one word for its icon and its words: headphones, keyboard, mouse, phone, device.
bt_kind() {
  case "$(bt_field "$1" Icon)" in
    audio-head*|audio-card) echo headphones ;; input-keyboard) echo keyboard ;;
    input-mouse|input-tablet|input-gaming) echo mouse ;; phone) echo phone ;; *) echo device ;;
  esac
}
# A name worth showing: unnamed devices come as their address with dashes, which means nothing to anyone.
bt_named() { [[ -n "$2" && ! "$2" =~ ^([0-9A-Fa-f]{2}[-:]){5}[0-9A-Fa-f]{2}$ ]]; }
# Look for nearby devices in the background for $1 seconds, one search at a time.
bt_scan() {
  local f="${XDG_RUNTIME_DIR:-/tmp}/takumi-bt-scan" pid
  if [[ -r "$f" ]] && read -r pid < "$f" && kill -0 "$pid" 2>/dev/null; then return 0; fi
  bluetoothctl --timeout "${1:-12}" scan on >/dev/null 2>&1 &
  echo $! > "$f"
}

# bt_with_privacy: BlueZ's main.conf from stdin, with "Privacy = device" under [General] when it sets no Privacy of
# its own; status 1, and nothing printed, when there is nothing to change (a Privacy line, even "off", is a choice
# and stays). Some controllers (Xbox controllers on Bluetooth LE firmware) keep a pairing only when the computer
# sends its identity key, which BlueZ sends only with privacy on; without it they forget the pairing at once and
# every reconnect fails. https://github.com/bluez/bluez/blob/master/src/main.conf (Privacy)
bt_with_privacy() {
  local conf
  conf=$(cat)
  grep -qE '^[[:space:]]*Privacy[[:space:]]*=' <<< "$conf" && return 1
  if grep -qE '^\[General\]' <<< "$conf"; then
    awk '{ print } /^\[General\]/ && !done { print "# Takumi: Bluetooth controllers that need it keep their pairing (docs/bluetooth.md)."; print "Privacy = device"; done = 1 }' <<< "$conf"
  else
    printf '%s\n%s\n%s\n' "[General]" "# Takumi: Bluetooth controllers that need it keep their pairing (docs/bluetooth.md)." "Privacy = device"
    [[ -z "$conf" ]] || printf '%s\n' "$conf"
  fi
}
