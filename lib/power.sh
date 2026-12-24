#!/usr/bin/env bash
# Power: profiles, the battery, staying awake, when the screen locks and the computer sleeps, the lid, hibernation
# and the charge limit. Sourced by commands/power/* and the Palette's power rows; runs on bash 3.2. See
# docs/power.md.
#
# What a person chose is in ~/.config/takumi/power.toml, written whole: a profile and idle times for
# battery and for power. A laptop changes profile and idle times by itself when it is plugged in or
# unplugged (takumi power battery, every two minutes, and at once when asked). The lid, what sleep means,
# hibernation and the charge limit are the computer's, kept in system files (below).

declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
power_config="$HOME/.config/takumi/power.toml"
power_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
power_supply="${TAKUMI_POWER_SUPPLY:-/sys/class/power_supply}"

# power_pack <supply>: read one present system battery. The name alone misses
# CMB0 on some laptops and includes peripheral batteries on others.
power_pack() {
  local b=$1
  [[ -r "$b/capacity" ]] || return 1
  [[ ! -r "$b/scope" || "$(< "$b/scope")" != Device ]] || return 1
  [[ ! -r "$b/present" || "$(< "$b/present")" != 0 ]] || return 1
  if [[ -r "$b/type" ]]; then
    [[ "$(< "$b/type")" == Battery ]] || return 1
  else
    case "${b##*/}" in BAT*|CMB*) ;; *) return 1 ;; esac
  fi
  power_capacity=$(< "$b/capacity") || return 1
  [[ "$power_capacity" =~ ^[0-9]{1,3}$ ]] && (( 10#$power_capacity <= 100 ))
}

# power_battery: "<percent> <charging|discharging|full|unknown> <minutes left or -1>" for the computer's
# batteries taken together, or nothing on a computer without one. Some laptops have two (an inside one and a
# removable one, used one after the other): the percent is what is left of all of them, by energy when every
# battery reports it, else the batteries' percents averaged. One battery discharging means the computer is; else
# one charging means it is charging. Minutes come from the energy left and the power drawn, all batteries summed.
# A removable battery taken out (present 0) does not count.
power_battery() {
  local b n=0 capsum=0 now=0 full=0 drawn=0 every=1 st="" one e f p cap m=-1
  for b in "$power_supply"/*; do
    power_pack "$b" || continue
    n=$(( n + 1 )); capsum=$(( capsum + 10#$power_capacity ))
    one=$(tr '[:upper:]' '[:lower:]' < "$b/status" 2>/dev/null || echo unknown)
    case "$one" in "not charging") one=full ;; esac
    case "$one:$st" in
      discharging:*) st=discharging ;;
      charging:discharging) ;;
      charging:*) st=charging ;;
      full:discharging | full:charging) ;;
      full:*) st=full ;;
      *:) st=$one ;;
    esac
    # Energy (µWh) when the battery gives it, else charge (µAh): a computer's batteries report the same kind.
    e=$(cat "$b/energy_now" 2>/dev/null || cat "$b/charge_now" 2>/dev/null || echo "")
    f=$(cat "$b/energy_full" 2>/dev/null || cat "$b/charge_full" 2>/dev/null || echo "")
    p=$(cat "$b/power_now" 2>/dev/null || cat "$b/current_now" 2>/dev/null || echo 0)
    [[ "$p" =~ ^[0-9]+$ ]] || p=0
    if [[ "$e" =~ ^[0-9]+$ ]]; then now=$(( now + e )); else every=0; fi
    if [[ "$f" =~ ^[0-9]+$ ]] && (( f > 0 )); then full=$(( full + f )); else every=0; fi
    drawn=$(( drawn + p ))
  done
  (( n > 0 )) || return 0
  if (( n > 1 && every == 1 && full > 0 )); then cap=$(( (now * 100 + full / 2) / full )); else cap=$(( (capsum + n / 2) / n )); fi
  (( cap <= 100 )) || cap=100
  if [[ "$st" == discharging ]] && (( drawn > 0 )); then m=$(( now * 60 / drawn )); fi
  printf '%s %s %s\n' "$cap" "$st" "$m"
}

# Respect an explicitly offline input even when battery telemetry is missing.
power_source() {
  # A barrel adapter and several USB-C ports can coexist. An offline
  # connector says nothing about the other connectors. Ignore peripherals.
  local a type scope online offline=0 battery
  for a in "$power_supply"/*; do
    [[ -r "$a/online" ]] || continue
    scope=$(cat "$a/scope" 2>/dev/null || true)
    [[ "$scope" != Device ]] || continue
    type=$(cat "$a/type" 2>/dev/null || true)
    case "$type" in
      Mains|USB*|Wireless) ;;
      ""|Unknown) case "${a##*/}" in AC*|ADP*|*AC*|ucsi-source-*|usb*) ;; *) continue ;; esac ;;
      *) continue ;;
    esac
    online=$(cat "$a/online" 2>/dev/null || true)
    case "$online" in
      1|2) echo power; return ;; # fixed or programmable supply
      0) offline=1 ;;
    esac
  done
  battery=$(power_battery)
  case "$battery" in
    *" charging "*) echo power ;;
    *" discharging "*) echo battery ;;
    *) if (( offline )); then echo battery; else echo power; fi ;;
  esac
}

# power_duration <minutes>: "2 h 10 min", "45 min", in your language.
power_duration() {
  local h=$(( $1 / 60 )) m=$(( $1 % 60 ))
  if (( h == 0 )); then words "{n} min" n="$m"; elif (( m == 0 )); then words "{h} h" h="$h"; else words "{h} h {m} min" h="$h" m="$m"; fi
}

# power_setting <table> <key> <default>: from power.toml.
power_setting() {
  local v=""
  [[ -f "$power_config" ]] && v=$(sed -n "/^\[$1\]/,/^\[/s/^$2 *= *\"\{0,1\}\([A-Za-z0-9.-]*\).*/\1/p" "$power_config" | head -n 1)
  printf '%s' "${v:-$3}"
}
power_profile_for() { if [[ "$1" == battery ]]; then power_setting profile battery power-saver; else power_setting profile power balanced; fi; }
power_lock_after()  { if [[ "$1" == battery ]]; then power_setting battery lock 10; else power_setting power lock 20; fi; }
power_sleep_after() { if [[ "$1" == battery ]]; then power_setting battery sleep 30; else power_setting power sleep 0; fi; }

# power_save <key> <value>: change one value, writing the file whole so it always reads the same.
# Keys: profile.battery profile.power battery.lock battery.sleep power.lock power.sleep.
power_save() {
  local pb pp bl bs pl ps
  pb=$(power_profile_for battery); pp=$(power_profile_for power)
  bl=$(power_lock_after battery); bs=$(power_sleep_after battery); pl=$(power_lock_after power); ps=$(power_sleep_after power)
  case "$1" in
    profile.battery) pb=$2 ;; profile.power) pp=$2 ;;
    battery.lock) bl=$2 ;; battery.sleep) bs=$2 ;; power.lock) pl=$2 ;; power.sleep) ps=$2 ;;
    *) return 1 ;;
  esac
  mkdir -p "$(dirname "$power_config")"
  {
    printf '# Power, as set from the Core. See docs/power.md. Minutes; 0 means never.\n\n'
    printf '[profile]\nbattery = "%s"   # power-saver | balanced | performance\npower = "%s"\n\n' "$pb" "$pp"
    printf '[battery]\nlock = %s\nsleep = %s\n\n' "$bl" "$bs"
    printf '[power]\nlock = %s\nsleep = %s\n' "$pl" "$ps"
  } > "$power_config.tmp"
  mv "$power_config.tmp" "$power_config"
}

# The power profiles, asked of the daemon itself: powerprofilesctl starts Python for each question, half a second and
# more on a small computer, and a panel asks at every read. It stays the way in where busctl or the name is missing.
# https://upower.pages.freedesktop.org/power-profiles-daemon/gdbus-org.freedesktop.UPower.PowerProfiles.html
power_bus() {   # <get-property|set-property> <what...>
  local verb=$1; shift
  command -v busctl >/dev/null || return 1
  busctl --system --timeout=5 "$verb" org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles \
    org.freedesktop.UPower.PowerProfiles "$@" 2>/dev/null
}
# power_profiles: the profiles this computer offers, one per line, the one in use marked with "*".
power_profiles() {
  local said now word was=""
  if said=$(power_bus get-property ActiveProfile Profiles) && [[ "$said" == 's "'*$'\n'* ]]; then
    now=${said#s \"}; now=${now%%\"*}
    for word in ${said#*$'\n'}; do   # … "Profile" s "balanced" …
      if [[ "$was" == '"Profile" s' ]]; then
        word=${word//\"/}
        if [[ "$word" == "$now" ]]; then printf '*%s\n' "$word"; else printf '%s\n' "$word"; fi
      fi
      if [[ "$word" == s && "$was" == '"Profile"' ]]; then was='"Profile" s'; else was=$word; fi
    done
    return 0
  fi
  powerprofilesctl list 2>/dev/null | sed -n 's/^\(\*\{0,1\}\) *\([a-z-]*\):$/\1\2/p'
}
power_profile_now() {
  local said
  if said=$(power_bus get-property ActiveProfile) && [[ "$said" == 's "'*'"' ]]; then said=${said#s \"}; printf '%s\n' "${said%\"}"; return 0; fi
  powerprofilesctl get 2>/dev/null || true
}
power_profile_set() { power_bus set-property ActiveProfile s "$1" >/dev/null || powerprofilesctl set "$1"; }
power_profile_name() {
  case "$1" in power-saver) words "Power saver" ;; balanced) words "Balanced" ;; performance) words "Performance" ;; *) echo "$1" ;; esac
}

# Staying awake: one background job holds the sleep inhibitor and keeps the idle watcher stopped; its
# marker holds "<pid> <until, epoch seconds>".
power_awake_marker="$power_run/takumi-awake"
power_awake_until() {
  local pid until
  [[ -r "$power_awake_marker" ]] && read -r pid until < "$power_awake_marker" || return 1
  kill -0 "$pid" 2>/dev/null || { rm -f "$power_awake_marker"; return 1; }
  printf '%s' "$until"
}
power_clock() { clock_hm "$1"; }   # lib/clock.sh, which what says a time here loads too

# --- Kept awake by an app ---------------------------------------------------------------------------------------
# Apps that play video or give a presentation ask the session not to blank the screen through
# org.freedesktop.ScreenSaver's Inhibit and UnInhibit (https://specifications.freedesktop.org/idle-inhibition-spec/latest/).
# takumi-screensaver.service owns that name (takumi power screensaver, below) and keeps who holds the screen awake
# in $XDG_RUNTIME_DIR/takumi-held, one line each: "<cookie><TAB><app><TAB><why>". A hold ends when the app lets go
# or leaves the bus. While anything holds it, the idle watcher keeps no timeouts, so the screen neither locks nor
# sleeps after no use, but it still locks before sleep and when logind asks (the lid). Apps that use the Wayland
# idle-inhibit protocol instead (Firefox, mpv) are honoured by niri and swayidle directly.
power_held_file="$power_run/takumi-held"

# power_held: "<app><TAB><why>" for each app holding the screen awake now, once per app and reason.
power_held() {
  [[ -s "$power_held_file" ]] || return 0
  awk -F '\t' 'NF >= 2 && $2 != "" && !seen[$2 FS $3]++ { print $2 "\t" $3 }' "$power_held_file"
}

# power_held_words: who keeps the screen awake, in words: "Firefox", "Firefox and Steam", "Firefox and 2 more";
# nothing when no app does.
power_held_words() {
  local apps=() app
  while IFS= read -r app; do apps+=("$app"); done < <(power_held | awk -F '\t' '!seen[$1]++ { print $1 }')
  case ${#apps[@]} in
    0) ;;
    1) printf '%s\n' "${apps[0]}" ;;
    2) words "{app} and {other}" app="${apps[0]}" other="${apps[1]}" ;;
    *) words "{app} and {n} more" app="${apps[0]}" n=$(( ${#apps[@]} - 1 )) ;;
  esac
}

# The service itself: bash cannot hold a D-Bus name, so python3 with GObject does (as lib/security.sh does for the
# keyring). Argument: the file to keep the holds in. Each change of "held or not" restarts the idle watcher (which
# reads the file) and asks the shell to read its marks again. Exit 3: another program owns the name.
read -r -d '' power_screensaver_py <<'PY' || true
import os, signal, subprocess, sys
from gi.repository import Gio, GLib
try:   # GLib 2.80 moved it; older PyGObject has only the first
    from gi.repository import GLibUnix
    signal_add = GLibUnix.signal_add
except ImportError:
    signal_add = GLib.unix_signal_add
path = sys.argv[1]
XML = """<node><interface name="org.freedesktop.ScreenSaver">
 <method name="Inhibit"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="u" direction="out"/></method>
 <method name="UnInhibit"><arg type="u" direction="in"/></method>
 <method name="GetActive"><arg type="b" direction="out"/></method>
 <method name="GetActiveTime"><arg type="u" direction="out"/></method>
 <method name="GetSessionIdleTime"><arg type="u" direction="out"/></method>
 <method name="SimulateUserActivity"/>
 <signal name="ActiveChanged"><arg type="b"/></signal>
</interface></node>"""
SHELL_CONFIG = "takumi"   # the Quickshell config the Core runs as
held = {}
last = [0]
def clean(s, fallback):
    s = " ".join(str(s).replace("\t", " ").split())[:80]
    return s or fallback
def told():
    tmp = path + ".new"
    with open(tmp, "w") as f:
        for c in sorted(held):
            f.write("%d\t%s\t%s\n" % (c, held[c][1], held[c][2]))
    os.replace(tmp, path)
def run(argv):
    try:
        subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass
def changed(before):
    told()
    if bool(held) != before:
        run(["systemctl", "--user", "restart", "--no-block", "takumi-idle.service"])
    run(["qs", "-c", SHELL_CONFIG, "ipc", "--any-display", "call", "poll", "refresh"])
def call(conn, sender, obj, iface, method, params, inv):
    before = bool(held)
    if method == "Inhibit":
        app, why = params.unpack()
        last[0] += 1
        held[last[0]] = (sender, clean(app, "An app"), clean(why, ""))
        changed(before)
        inv.return_value(GLib.Variant("(u)", (last[0],)))
    elif method == "UnInhibit":
        (c,) = params.unpack()
        if c in held and held[c][0] == sender:
            del held[c]
            changed(before)
        inv.return_value(None)
    elif method == "GetActive":
        inv.return_value(GLib.Variant("(b)", (False,)))
    elif method in ("GetActiveTime", "GetSessionIdleTime"):
        inv.return_value(GLib.Variant("(u)", (0,)))
    else:
        inv.return_value(None)
def gone(conn, sender, obj, iface, sig, params):
    name, old, new = params.unpack()
    if new or not name.startswith(":"):
        return
    before = bool(held)
    for c in [c for c in held if held[c][0] == name]:
        del held[c]
    if bool(held) != before:
        changed(before)
bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
info = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]
for p in ("/org/freedesktop/ScreenSaver", "/ScreenSaver"):
    try:
        bus.register_object_with_closures(p, info, call, None, None)
    except (AttributeError, TypeError):
        bus.register_object(p, info, call, None, None)
bus.signal_subscribe("org.freedesktop.DBus", "org.freedesktop.DBus", "NameOwnerChanged", "/org/freedesktop/DBus",
                     None, Gio.DBusSignalFlags.NONE, gone)
told()
# niri answers for the screen saver itself, and lets another take the name (AllowReplacement): Takumi takes it
# (replace existing, never queue), so who holds the screen awake shows in the Core and pauses the idle watcher.
got = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
                    GLib.Variant("(su)", ("org.freedesktop.ScreenSaver", 6)), GLib.VariantType("(u)"),
                    Gio.DBusCallFlags.NONE, 5000, None).unpack()[0]
if got not in (1, 4):
    # Name it, so a debug report says who: the program that owns the name, from its process.
    who = "another program"
    try:
        owner = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetNameOwner",
                              GLib.Variant("(s)", ("org.freedesktop.ScreenSaver",)), GLib.VariantType("(s)"),
                              Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
        pid = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                            "GetConnectionUnixProcessID", GLib.Variant("(s)", (owner,)), GLib.VariantType("(u)"),
                            Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
        with open("/proc/%d/cmdline" % pid, "rb") as f:
            who = f.read().replace(b"\0", b" ").decode("utf-8", "replace").strip()[:120] + " (pid %d)" % pid
    except (GLib.Error, OSError):
        pass
    sys.stderr.write("%s already answers for the screen saver\n" % who)
    sys.exit(3)
loop = GLib.MainLoop()
for s in (signal.SIGTERM, signal.SIGINT):
    signal_add(GLib.PRIORITY_DEFAULT, s, loop.quit)
loop.run()
was = bool(held)
held.clear()
try:
    os.remove(path)
except OSError:
    pass
if was:
    run(["systemctl", "--user", "restart", "--no-block", "takumi-idle.service"])
PY


# --- What used the battery ------------------------------------------------------------------------------------
# takumi power battery, every two minutes while the computer is awake, writes one line to the history:
#   <epoch seconds> <percent> <charging|discharging|full|unknown> <screen on|off|-> <watts drawn or ->
# tab-separated, in ~/.local/state/takumi/battery-history.tsv, kept for seven days. A gap longer than five
# minutes between two lines is the computer asleep or off. Which apps drew the power is not written: the
# battery measures the whole computer, and nothing in the kernel measures one app's share of it.
power_history_file="$HOME/.local/state/takumi/battery-history.tsv"
power_history_keep=$(( 7 * 86400 ))
power_history_gap=300

# power_watts: what the batteries draw (or take in) now, in watts with one decimal: power_now (µW), else
# current_now (µA) times voltage_now (µV). Nothing when they do not say.
power_watts() {
  local b uw=0 seen=0 p c v
  for b in "$power_supply"/*; do
    power_pack "$b" || continue
    p=$(cat "$b/power_now" 2>/dev/null || echo "")
    if [[ "$p" =~ ^[0-9]+$ ]]; then uw=$(( uw + p )); seen=1; continue; fi
    c=$(cat "$b/current_now" 2>/dev/null || echo ""); v=$(cat "$b/voltage_now" 2>/dev/null || echo "")
    if [[ "$c" =~ ^[0-9]+$ && "$v" =~ ^[0-9]+$ ]]; then uw=$(( uw + c / 1000 * (v / 1000) )); seen=1; fi
  done
  if (( seen )); then awk -v u="$uw" 'BEGIN { printf "%.1f", u / 1000000 }'; fi
}

# power_screen: on when any connected screen is lit, off when every one is dark (turned off a minute after the
# lock, or the lid closed), - when the kernel does not say: the connectors' enabled and dpms in /sys/class/drm.
power_screen() {
  local c said=-
  for c in "${TAKUMI_DRM:-/sys/class/drm}"/card*-*; do
    [[ -r "$c/status" && "$(cat "$c/status")" == connected ]] || continue
    said=off
    if [[ "$(cat "$c/enabled" 2>/dev/null || true)" == enabled && "$(cat "$c/dpms" 2>/dev/null || true)" == On ]]; then said=on; break; fi
  done
  printf '%s' "$said"
}

# power_history_add <percent> <state> <screen> <watts>: one line. Once the oldest line is an hour past seven
# days, the file is cut back to seven days: rewritten about once an hour, not every two minutes.
power_history_add() {
  local now first f=$power_history_file
  now=${TAKUMI_NOW:-$(date +%s)}
  mkdir -p "$(dirname "$f")"
  printf '%s\t%s\t%s\t%s\t%s\n' "$now" "$1" "$2" "${3:--}" "${4:--}" >> "$f"
  first=$(head -n 1 "$f" | cut -f1)
  if [[ "$first" =~ ^[0-9]+$ ]] && (( now - first > power_history_keep + 3600 )); then
    awk -F '\t' -v from=$(( now - power_history_keep )) '$1 >= from' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
  fi
}

# power_cell_json: the batteries themselves, one JSON object, or null on a computer without one:
#   health   what they hold now full, in percent of what they held new (energy_full over energy_full_design, or
#            charge_full over charge_full_design, summed over the batteries), or -1 when they do not say
#   wh       what they hold now full, in watt-hours with one decimal, and design, what they held new; -1 when the
#            batteries count in charge and give no voltage to turn it into energy
#   cycles   charge cycles (the first battery's cycle_count), or -1 when not reported (many report 0: also -1)
#   limit    where charging stops now (80 for a battery kept at 80%, 100 for full), or -1 when it cannot be held
#   kept     the limit kept for every start (80), or 100 when none is; once, true while it is lifted to charge to
#            full once (limit is then 100 until the charger is unplugged)
power_cell_json() {
  local b n=0 full=0 design=0 kind="" f d v cycles=-1 c limit=-1 health=-1 wh=-1 new=-1 uv=0 once
  for b in "$power_supply"/*; do
    power_pack "$b" || continue
    n=$(( n + 1 ))
    if [[ -r "$b/energy_full" ]]; then kind=energy; f=$(cat "$b/energy_full"); d=$(cat "$b/energy_full_design" 2>/dev/null || echo "")
    else kind=charge; f=$(cat "$b/charge_full" 2>/dev/null || echo ""); d=$(cat "$b/charge_full_design" 2>/dev/null || echo "")
      v=$(cat "$b/voltage_min_design" 2>/dev/null || echo ""); [[ "$v" =~ ^[0-9]+$ ]] && uv=$v
    fi
    if [[ "$f" =~ ^[0-9]+$ && "$d" =~ ^[0-9]+$ ]] && (( d > 0 )); then full=$(( full + f )); design=$(( design + d )); fi
    if (( n == 1 )); then
      c=$(cat "$b/cycle_count" 2>/dev/null || echo "")
      if [[ "$c" =~ ^[0-9]{1,10}$ ]] && (( 10#$c > 0 )); then cycles=$(( 10#$c )); fi
    fi
  done
  (( n > 0 )) || { echo null; return 0; }
  if (( design > 0 )); then
    health=$(( (full * 100 + design / 2) / design )); (( health <= 100 )) || health=100
    if [[ "$kind" == energy ]]; then wh=$(awk -v u="$full" 'BEGIN { printf "%.1f", u / 1000000 }'); new=$(awk -v u="$design" 'BEGIN { printf "%.1f", u / 1000000 }')
    elif (( uv > 0 )); then wh=$(awk -v u="$full" -v v="$uv" 'BEGIN { printf "%.1f", u / 1000000 * v / 1000000 }'); new=$(awk -v u="$design" -v v="$uv" 'BEGIN { printf "%.1f", u / 1000000 * v / 1000000 }'); fi
  fi
  c=$(power_charge_limit_now); [[ "$c" =~ ^[0-9]+$ ]] && limit=$c
  c=$(power_charge_kept); [[ "$c" =~ ^[0-9]+$ ]] || c=100
  once=false; [[ -z "$(power_charge_once)" ]] || once=true
  printf '{"health":%s,"wh":%s,"design":%s,"cycles":%s,"limit":%s,"kept":%s,"once":%s}\n' "$health" "$wh" "$new" "$cycles" "$limit" "$c" "$once"
}

# power_capacity_sample: once a day, what the batteries hold full, for the line of months in Computer Health
# (docs/health.md): one line in ~/.local/state/takumi/battery-health.tsv,
#   <epoch seconds> <TAB> <Wh full now, or -1> <TAB> <Wh when new, or -1> <TAB> <health %> <TAB> <cycles, or -1>
# from power_cell_json. Nothing when the battery does not say its health, or a line was written within 20 hours.
# Two years are kept: once the oldest line is a month past that, the file is cut back.
power_capacity_file="$HOME/.local/state/takumi/battery-health.tsv"
power_capacity_keep=$(( 730 * 86400 ))
power_capacity_sample() {
  local now last="" cell line f=$power_capacity_file first
  now=${TAKUMI_NOW:-$(date +%s)}
  [[ -s "$f" ]] && last=$(tail -n 1 "$f" | cut -f1)
  if [[ "$last" =~ ^[0-9]+$ ]] && (( now - last < 72000 && now >= last )); then return 0; fi
  cell=$(power_cell_json) || return 0
  [[ "$cell" == null || -z "$cell" ]] && return 0
  [[ "$cell" =~ \"health\":([0-9]+),\"wh\":([-0-9.]+),\"design\":([-0-9.]+),\"cycles\":(-?[0-9]+) ]] || return 0
  line="${BASH_REMATCH[2]}"$'\t'"${BASH_REMATCH[3]}"$'\t'"${BASH_REMATCH[1]}"$'\t'"${BASH_REMATCH[4]}"
  mkdir -p "$(dirname "$f")"
  printf '%s\t%s\n' "$now" "$line" >> "$f"
  first=$(head -n 1 "$f" | cut -f1)
  if [[ "$first" =~ ^[0-9]+$ ]] && (( now - first > power_capacity_keep + 30 * 86400 )); then
    awk -F '\t' -v from=$(( now - power_capacity_keep )) '$1 >= from' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
  fi
}

# power_history_json: the history read for the Core, one JSON object:
#   points   the last 24 hours, oldest first: [minutes ago, percent, 1 when charging or full, 1 after a gap]
#   stretch  the time on battery now (current true), else the last one if it ended within the day, else null:
#            since and until (epoch seconds), battery (minutes since unplugged, asleep included), awake and
#            screen (minutes awake, and with a screen lit), used (percent), watts (average drawn, or -1)
#   slept    the last time the computer slept (or was off) that ended within the day, else null: from and until
#            (epoch seconds), minutes, and used, the percent it lost meanwhile, or -1 when it was on the charger
#            at either end (then the battery's own loss is not known)
#   cell     power_cell_json: health, capacity, cycles and the charge limit
# The time between two lines counts as the first line says; a gap longer than five minutes counts as asleep.
power_history_json() {
  local now cell; now=${TAKUMI_NOW:-$(date +%s)}; cell=$(power_cell_json)
  if [[ ! -r "$power_history_file" ]]; then printf '{"now":%s,"points":[],"stretch":null,"slept":null,"cell":%s}\n' "$now" "$cell"; return 0; fi
  awk -F '\t' -v now="$now" -v gap="$power_history_gap" -v cell="$cell" '
    function count(t,   dt) {
      if (!n || pst != "discharging") return
      dt = t - pt; if (dt <= 0 || dt > gap) return
      awake += dt; if (psc == "on") screen += dt
    }
    $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $1 > now { next }
    {
      t = $1; pct = $2 + 0; st = $3
      count(t)
      if (n && t - pt > gap) {
        sfrom = pt; still = t
        sused = (pst == "discharging" && st == "discharging") ? (ppct > pct ? ppct - pct : 0) : -1
      }
      if (st == "discharging") {
        if (!on) { on = 1; since = t; from = pct; awake = 0; screen = 0; wsum = 0; wn = 0 }
        till = t; left = pct
        if ($5 ~ /^[0-9.]+$/ && $5 + 0 > 0) { wsum += $5; wn++ }
      } else on = 0
      if (t >= now - 86400)
        pts = pts (pts == "" ? "" : ",") sprintf("[%d,%d,%d,%d]", int((now - t) / 60), pct,
                                                 (st == "charging" || st == "full") ? 1 : 0, (n && t - pt > gap) ? 1 : 0)
      pt = t; pst = st; psc = $4; ppct = pct; n++
    }
    END {
      if (on) { count(now); till = now }
      out = "null"
      if (since && (on || till >= now - 86400))
        out = sprintf("{\"current\":%s,\"since\":%d,\"until\":%d,\"battery\":%d,\"awake\":%d,\"screen\":%d,\"used\":%d,\"watts\":%s}",
                      on ? "true" : "false", since, till, int((till - since) / 60), int(awake / 60), int(screen / 60),
                      from > left ? from - left : 0, wn ? sprintf("%.1f", wsum / wn) : "-1")
      slept = "null"
      if (still && still >= now - 86400)
        slept = sprintf("{\"from\":%d,\"until\":%d,\"minutes\":%d,\"used\":%d}", sfrom, still, int((still - sfrom) / 60), sused)
      printf "{\"now\":%d,\"points\":[%s],\"stretch\":%s,\"slept\":%s,\"cell\":%s}\n", now, pts, out, slept, cell
    }' "$power_history_file"
}

# --- The lid and what sleep means ----------------------------------------------------------------------------
# These belong to the computer, not to one person, so they are system files changed with the password. Where the
# system's files are: / on a computer, a folder that pretends to be one in the tests.
power_root=${TAKUMI_POWER_ROOT:-}
power_lid_conf="$power_root/etc/systemd/logind.conf.d/takumi-lid.conf"
power_sleep_conf="$power_root/etc/systemd/sleep.conf.d/takumi.conf"
power_swapfile="$power_root/swap/swapfile"
power_charge_file="$power_root/var/lib/takumi/charge-limit"

# What closing the lid does is Takumi's logind drop-in, takumi-lid.conf: HandleLidSwitch for battery, and
# HandleLidSwitchExternalPower when plugged in has a choice of its own. "Sleep" is logind's sleep action, which
# does what SleepOperation= says: suspend, or suspend-then-hibernate when the computer hibernates after some hours
# asleep (HibernateDelaySec in Takumi's sleep.conf drop-in), falling back to suspend when it cannot hibernate.
# "Nothing" keeps the computer running and locks the screen.

# power_has_lid: true when an input device reports a lid switch (SW_LID, the lowest bit of its switch events).
power_has_lid() {
  awk '/^B: SW=/ { n = split(substr($0, 7), w, " "); if (index("13579bdfBDF", substr(w[n], length(w[n]), 1)) > 0) f = 1 }
       END { exit !f }' "$power_root/proc/bus/input/devices" 2>/dev/null
}

power_logind_get() { [[ -r "$power_lid_conf" ]] || return 0; sed -n "s/^$1=//p" "$power_lid_conf" | tail -n 1; }

# power_lid_choice <battery|power>: sleep, hibernate or nothing. Plugged in follows battery unless it has its own.
power_lid_choice() {
  local a c
  a=$(power_logind_get HandleLidSwitch)
  if [[ "$1" == power ]]; then c=$(power_logind_get HandleLidSwitchExternalPower); [[ -z "$c" ]] || a=$c; fi
  case "$a" in hibernate) echo hibernate ;; lock | ignore) echo nothing ;; *) echo sleep ;; esac
}
power_lid_own_charger() { [[ -n "$(power_logind_get HandleLidSwitchExternalPower)" ]]; }

# power_hibernate_after: the hours asleep before the computer hibernates, or nothing when sleep stays sleep.
power_hibernate_after() { [[ -r "$power_sleep_conf" ]] || return 0; sed -n 's/^HibernateDelaySec=\([0-9][0-9]*\)h$/\1/p' "$power_sleep_conf" | tail -n 1; }

# power_logind_sleeps: true when logind has its sleep action and SleepOperation= (systemd 256 and later).
power_logind_sleeps() {
  local v; v=$(systemctl --version 2>/dev/null | awk 'NR == 1 { print $2 + 0 }' || true)
  [[ "$v" =~ ^[0-9]+$ ]] && (( v >= 256 ))
}

# power_lid_action <sleep|hibernate|nothing> <logind's word for sleep>: logind's word for it.
power_lid_action() { case "$1" in hibernate) echo hibernate ;; nothing) echo lock ;; *) echo "$2" ;; esac; }

# power_logind_conf <on battery> <plugged in, or empty to follow battery> <hours asleep before hibernating, or
# empty>: takumi-lid.conf, whole. An older systemd gets the plain actions, without the fallback.
power_logind_conf() {
  local s=sleep new=yes
  if ! power_logind_sleeps; then new=no; if [[ -n "$3" ]]; then s=suspend-then-hibernate; else s=suspend; fi; fi
  printf '%s\n' "# Takumi: what closing the lid does, and what sleep means (docs/power.md). Written whole by takumi power" \
    "# lid, hibernate and hibernate-after; a setting of your own goes in a file of your own in this folder." \
    "[Login]" "HandleLidSwitch=$(power_lid_action "$1" "$s")"
  if [[ -n "$2" && "$2" != "$1" ]]; then printf 'HandleLidSwitchExternalPower=%s\n' "$(power_lid_action "$2" "$s")"; fi
  if [[ $new == no ]]; then return 0; fi
  if [[ -n "$3" ]]; then echo "SleepOperation=suspend-then-hibernate suspend"; else echo "SleepOperation=suspend"; fi
}

# power_sleep_text <hours>: Takumi's sleep.conf drop-in, whole.
power_sleep_text() {
  printf '%s\n' "# Takumi: how long the computer sleeps before it hibernates (takumi power hibernate-after, docs/power.md)." \
    "[Sleep]" "HibernateDelaySec=${1}h"
}

# power_sleep_verb: what systemctl is asked for to sleep. Once takumi-lid.conf says what sleep means, logind's own
# sleep (the same one the lid uses); on an older systemd, suspend-then-hibernate when sleep turns into
# hibernation; otherwise plain suspend.
power_sleep_verb() {
  if grep -qs '^SleepOperation=' "$power_lid_conf"; then echo sleep
  elif [[ -n "$(power_hibernate_after)" ]] && power_hibernate_ready; then echo suspend-then-hibernate
  else echo suspend; fi
}

# --- Hibernation ------------------------------------------------------------------------------------------------
# A swapfile the size of the memory in a Btrfs subvolume of its own, @swap, beside the rooms (a subvolume that
# holds a swapfile in use cannot be snapshotted), mounted at /swap; resume= and resume_offset= in
# /etc/kernel/cmdline, which every room's boot entry copies. The systemd initramfs wakes from it by itself, after
# the disk is unlocked when it is encrypted.

# power_swap_active: true when the hibernation swapfile is in use.
power_swap_active() { awk '$1 ~ /\/swap\/swapfile$/ { f = 1 } END { exit !f }' "$power_root/proc/swaps" 2>/dev/null; }

# power_hibernate_ready: true when the computer can hibernate now: the swapfile is in use and the kernel options
# say where to wake from.
power_hibernate_ready() {
  power_swap_active || return 1
  [[ " $(cat "$power_root/etc/kernel/cmdline" 2>/dev/null || true) " == *" resume="* ]]
}

# power_initramfs_systemd: true when the initramfs is the systemd one, which wakes from hibernation by itself.
power_initramfs_systemd() {
  (
    set +eu
    HOOKS=()
    # shellcheck source=/dev/null
    . "$power_root/etc/mkinitcpio.conf" >/dev/null 2>&1
    for f in "$power_root"/etc/mkinitcpio.conf.d/*.conf; do
      # shellcheck source=/dev/null
      if [[ -f "$f" ]]; then . "$f" >/dev/null 2>&1; fi
    done
    [[ " ${HOOKS[*]} " == *" systemd "* ]]
  )
}

# power_hibernate_unable: why hibernation cannot be set up on this computer, in words; nothing when it can.
power_hibernate_unable() {
  local lockdown
  if [[ "$(findmnt -no FSTYPE / 2>/dev/null || true)" != btrfs ]] || ! takumi room enabled >/dev/null 2>&1; then
    words "Hibernation needs the disk layout a Takumi install has, and this computer does not have it"
  elif [[ "$(cat "$power_root/sys/power/state" 2>/dev/null || true)" != *disk* ]]; then
    lockdown=$(cat "$power_root/sys/kernel/security/lockdown" 2>/dev/null || true)
    if [[ "$lockdown" == *"[integrity]"* || "$lockdown" == *"[confidentiality]"* ]]; then
      words "Secure Boot has locked this computer's system, and a locked system cannot hibernate"
    elif [[ " $(cat "$power_root/proc/cmdline" 2>/dev/null || true) " == *" nohibernate "* ]]; then
      words "Hibernation is turned off in this computer's start options"
    else
      words "This computer's system cannot hibernate"
    fi
  elif [[ -f "$power_root/etc/mkinitcpio.conf" ]] && ! power_initramfs_systemd; then
    words "This computer starts in an older way that cannot wake from hibernation"
  fi
  return 0
}

# power_memory_gib: the memory in whole GiB, rounded up: the size of the swapfile hibernation needs.
power_memory_gib() {
  local g; g=$(awk '/^MemTotal:/ { print int(($2 + 1048575) / 1048576); exit }' "$power_root/proc/meminfo" 2>/dev/null || true)
  echo "${g:-0}"
}
# power_swapfile_gib: the swapfile's size in whole GiB; 0 when there is none. Read without opening it (it is root's).
power_swapfile_gib() {
  local s; s=$(ls -ln "$power_swapfile" 2>/dev/null | awk '{ print $5 }' || true)
  [[ "$s" =~ ^[0-9]+$ ]] || s=0
  echo $(( s / 1073741824 ))
}
# power_disk_free_gib: free space on the system disk, in whole GiB.
power_disk_free_gib() {
  local f; f=$(df -Pk "$power_root/" 2>/dev/null | awk 'NR == 2 { print int($4 / 1048576) }' || true)
  echo "${f:-0}"
}

# power_without_resume: kernel options on stdin, less the ones that say where to wake from hibernation.
power_without_resume() {
  awk '{ s = ""; for (i = 1; i <= NF; i++) if ($i !~ /^resume(_offset)?=/ && $i != "noresume") s = s (s == "" ? "" : " ") $i; print s }'
}

# --- The charge limit ---------------------------------------------------------------------------------------------
# The kernel holds a battery below full through charge_control_end_threshold where the laptop offers it. The
# choice is kept in /var/lib/takumi/charge-limit, which every room shares, and takumi-charge-limit.service sets it
# again at each start and after waking, because some laptops forget it.

# power_charge_batteries: the batteries whose charge can be held below full, one folder per line.
power_charge_batteries() {
  local b
  for b in "$power_supply"/*; do
    [[ -r "$b/charge_control_end_threshold" ]] || continue
    [[ "$(cat "$b/type" 2>/dev/null || echo Battery)" == Battery && "$(cat "$b/scope" 2>/dev/null || echo System)" != Device ]] || continue
    printf '%s\n' "$b"
  done
  return 0
}
# Some drivers retain unused thresholds in other modes. Only interpret
# charge_type when the driver explicitly offers Custom (sysfs-class-power).
power_charge_mode() {
  local b=$1 modes active
  [[ -r "$b/charge_types" ]] || return 0
  modes=$(cat "$b/charge_types" 2>/dev/null) || return 0
  [[ " $modes " == *" Custom "* || " $modes " == *" [Custom] "* ]] || return 0
  if [[ -r "$b/charge_type" ]] && active=$(cat "$b/charge_type" 2>/dev/null) && [[ -n "$active" ]]; then
    printf '%s\n' "${active// /_}"
  elif [[ "$modes" == *"["*"]"* ]]; then
    active=${modes#*[}; printf '%s\n' "${active%%]*}"
  fi
}

# power_charge_limit_now: where the first such battery stops charging (100 is full), or nothing without one.
power_charge_limit_now() {
  local b mode
  if [[ -n "${1:-}" ]]; then b=$1; else b=$(power_charge_batteries); b=${b%%$'\n'*}; fi
  [[ -n "$b" ]] || return 0
  mode=$(power_charge_mode "$b")
  if [[ -n "$mode" && "$mode" != Custom ]]; then echo 100
  else cat "$b/charge_control_end_threshold"; fi
}
# power_charge_kept: the limit kept in the file (80), or nothing when none is kept.
power_charge_kept() {
  [[ -r "$power_charge_file" ]] || return 0
  sed -n 's/^limit=\([0-9][0-9]*\)$/\1/p' "$power_charge_file" | tail -n 1
}
# power_charge_once: while the kept limit is lifted to charge to full once (takumi power charge-limit once), how far
# along: "waiting" for the charger (it was lifted on battery) or "plugged" (the next unplug puts it back); else nothing.
power_charge_once() {
  [[ -r "$power_charge_file" ]] || return 0
  sed -nE 's/^once=(waiting|plugged)$/\1/p' "$power_charge_file" | tail -n 1
}

# power_close_apps: before shutting down, restarting or logging out, ask every open window to close, as its own
# close button does, and wait for them to go (TAKUMI_CLOSE_WAIT seconds, 8 by default). An app with unsaved
# work answers with a question in its own window ("Save changes?"); that window stays open and so does the
# computer. Returns 0 when nothing is open any more (or niri is not there to ask); otherwise prints the names
# of the apps still open, one per line, brings the first one to the front, and returns 1.
power_close_apps() {
  command -v niri >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 0
  local all id left wait=${TAKUMI_CLOSE_WAIT:-8} tick=0 first
  all=$(niri msg --json windows 2>/dev/null) || return 0
  [[ -n "$all" && "$all" != "[]" ]] || return 0
  while IFS= read -r id; do
    [[ -n "$id" ]] && niri msg action close-window --id "$id" >/dev/null 2>&1 || true
  done < <(jq -r '.[].id' <<< "$all")
  while (( tick < wait * 4 )); do
    left=$(niri msg --json windows 2>/dev/null || echo "[]")
    [[ "$(jq 'length' <<< "$left" 2>/dev/null || echo 0)" == 0 ]] && return 0
    sleep 0.25; tick=$((tick + 1))
  done
  first=$(jq -r '.[0].id' <<< "$left")
  niri msg action focus-window --id "$first" >/dev/null 2>&1 || true
  jq -r '.[] | [(.app_id // ""), (.title // "")] | @tsv' <<< "$left" | while IFS=$'\t' read -r app title; do
    power_app_name "$app" "$title"
  done | awk '!seen[$0]++'
  return 1
}

# power_app_name <app_id> <title>: what a person calls the app: its .desktop Name, else the window's title.
power_app_name() {
  local d f name=""
  for d in "$HOME/.local/share/applications" /usr/share/applications /var/lib/flatpak/exports/share/applications; do
    f="$d/$1.desktop"
    [[ -n "$1" && -r "$f" ]] || continue
    name=$(sed -n 's/^Name=//p' "$f" | head -n 1); break
  done
  printf '%s\n' "${name:-${2:-$(words "An app")}}"
}

# power_once <what in words>: one leaving at a time. A second Shut down, Restart or Log out while one is under way
# (asking the apps to close, the goodbye) joins it and ends at once, instead of asking every app twice and showing
# the goodbye again. The first holds $power_run/takumi/leaving with its number until it exits; a leaving that died
# without letting go is noticed (the number gone, or used again by another program) and taken over.
power_once() {
  local f="$power_run/takumi/leaving" pid
  mkdir -p "${f%/*}"
  if ! ( set -o noclobber; echo "$$" > "$f" ) 2>/dev/null; then
    pid=$(cat "$f" 2>/dev/null || true)
    if [[ "$pid" =~ ^[0-9]+$ ]] && [[ "$(ps -p "$pid" -o args= 2>/dev/null || true)" == *power* ]]; then
      echo "takumi: already leaving; this $1 joins it" >&2
      exit 0
    fi
    rm -f "$f"
    ( set -o noclobber; echo "$$" > "$f" ) 2>/dev/null || exit 0
  fi
  # shellcheck disable=SC2064  # the path now, not when the trap runs
  trap "rm -f '$f'" EXIT
}

# power_leave <what to do in words, "shut down"> : close the apps first; when one stays, say so in the Core and
# stop (exit 3), leaving the computer as it is.
power_leave() {
  local left n name said how
  power_once "$1"
  left=$(power_close_apps) && return 0
  n=$(grep -c . <<< "$left" || true); name=$(head -n 1 <<< "$left")
  if (( n > 1 )); then words_n -v said $((n - 1)) "{name} and {n} more still open" "{name} and {n} more still open" name="$name"
  else words -v said "{name} still open" name="$name"; fi
  case "$1" in
    "log out") words -v how "Save or close it, then log out again" ;;
    restart) words -v how "Save or close it, then restart again" ;;
    *) words -v how "Save or close it, then shut down again" ;;
  esac
  takumi notice power "$said" "$how" >/dev/null 2>&1 || true
  echo "$said. $how" >&2
  exit 3
}

# power_go <could-not words> <command...>: the goodbye, then the act. Once the apps are closed, the running shell
# fades the splash's picture over every screen (qs ipc call core farewell <restart|off|logout>, shell/Core/Farewell.qml) and it holds a
# moment (TAKUMI_FAREWELL_HOLD seconds, 1.1 by default: the fade and the beat); then the command runs. When logind
# refuses, the picture lifts and the Core says the words, with the refusal's own last line under them. Without a
# shell that answers (a terminal on a console, a shell that is not running) it acts at once. Exits the command's
# status with the words on stderr when it fails.
power_go() {
  local said out rc=0 farewell=no how=logout
  words_as_is said "$1"; shift
  case "$*" in *reboot*) how=restart ;; *poweroff*) how=off ;; esac
  if command -v qs >/dev/null 2>&1 && qs -c takumi ipc --any-display call core farewell "$how" >/dev/null 2>&1; then
    farewell=yes; sleep "${TAKUMI_FAREWELL_HOLD:-1.1}"
  fi
  out=$("$@" 2>&1) || rc=$?
  (( rc != 0 )) || return 0
  out=$(printf '%s\n' "$out" | grep . | tail -n 1 || true)
  if [[ $farewell == yes ]]; then qs -c takumi ipc --any-display call core stay "$said" "$out" >/dev/null 2>&1 || true; fi
  echo "$said${out:+: $out}" >&2
  exit "$rc"
}

# power_firmware_setup: 0 when this computer can restart into its firmware's settings (UEFI setup), the way
# `systemctl reboot --firmware-setup` asks it to. logind says so when it is asked (CanRebootToFirmwareSetup,
# https://www.freedesktop.org/software/systemd/man/latest/org.freedesktop.login1.html); without an answer,
# the firmware's own OsIndicationsSupported variable: 4 bytes of attributes, then the bits, bit 0 being "boot
# to firmware UI" (UEFI spec, 8.5.4). TAKUMI_EFIVARS stands in for /sys/firmware/efi/efivars in tests.
power_firmware_setup() {
  local can f b
  can=$(busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanRebootToFirmwareSetup 2>/dev/null || true)
  case "$can" in 's "yes"' | 's "challenge"') return 0 ;; 's "no"' | 's "na"') return 1 ;; esac
  f="${TAKUMI_EFIVARS:-/sys/firmware/efi/efivars}/OsIndicationsSupported-8be4df61-93ca-11d2-aa0d-00e098032b8c"
  [[ -r "$f" ]] || return 1
  b=$(od -An -tu1 -j4 -N1 "$f" 2>/dev/null | tr -d ' ') || return 1
  [[ -n "$b" ]] && (( b & 1 ))
}

# power_hold_awake <why>: while the calling script runs, the computer does not go to sleep by itself: a logind
# inhibitor lock (the same as takumi power awake's) held by a watcher that ends with the script, however the
# script ends. Closing the lid still sleeps it (logind's LidSwitchIgnoreInhibited): that is a decision. Never asks
# for a password: over ssh logind wants one, and its question, from the background, took the next answer you typed.
power_hold_awake() {
  command -v systemd-inhibit >/dev/null 2>&1 || return 0
  systemd-inhibit --no-ask-password --what=sleep:idle --who=Takumi --why="$1" --mode=block tail --pid=$$ -f /dev/null </dev/null >/dev/null 2>&1 &
}
