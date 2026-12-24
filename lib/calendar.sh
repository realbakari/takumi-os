# shellcheck shell=bash
# Calendar: everything of yours that has a date. Your own events (one JSON file only you read), the calendars you
# follow (iCalendar files, brought in once or fetched from an https address), the reminders and timers takumi remind
# holds, and the birthdays People keeps, merged for a stretch of days by `takumi calendar list`. Sourced by
# commands/calendar/* and commands/palette/calendar after lib/clock.sh and lib/core.sh, never run; bash 3.2.
# jq does the small JSON; python3 does what bash cannot: time zones (zoneinfo), repeating events and iCalendar
# (RFC 5545) in and out. See docs/calendar.md.
# Overrides, for the tests: TAKUMI_NOW (the moment, in seconds), TZ (the time zone shown).
# shellcheck disable=SC2034  # read by the commands that source this
calendar_dir="$HOME/.config/takumi/calendar"      # yours, with your other settings; never inside Takumi's own files
calendar_events="$calendar_dir/events.json"       # {"events": [{id, uid, title, allday, start, end, zone, place, note, rule, except, changed, alert}]}
calendar_subs="$calendar_dir/calendars.json"      # {"calendars": [{name, file, colour, address, fetched}]}: the calendars you follow
calendar_brought="$calendar_dir/brought"          # a followed calendar that came from a file: the copy is all there is of it
calendar_cache="$HOME/.cache/takumi/calendar"     # a followed calendar that came from an address: fetched again when asked
calendar_state="$HOME/.local/state/takumi/calendar"
calendar_armed="$calendar_state/armed.tsv"        # the alerts set: event, its day, the moment, the reminder's number, its words
calendar_colours="blue green magenta cyan"        # the theme's own colours a followed calendar is given, in turn
calendar_stale=86400                              # a followed address is fetched again by itself once a day at most

calendar_id() { od -An -N4 -tx1 /dev/urandom | tr -d ' \n'; }
calendar_id_ok() { [[ "$1" =~ ^[0-9a-f]{8}$ ]]; }
calendar_date_ok() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; }
# The time zone times are shown in: TZ when it is set, as date(1) reads it, else the computer's.
calendar_zone() { local z=${TZ:-}; z=${z#:}; [[ -n "$z" ]] || z=$(clock_zone); printf '%s' "$z"; }
# What the language says of the week's first day, as glibc keeps it: "first_weekday week-1stday" (the nth day
# counted from a date that is a Sunday or a Monday). Nothing in the C locale, whose answer is no country's:
# the week then starts on Monday.
calendar_week() {
  local l=${LC_ALL:-${LC_TIME:-${LANG:-}}}
  case "${l%%.*}" in ""|C|POSIX) return 0 ;; esac
  locale first_weekday week-1stday 2>/dev/null | tr '\n' ' ' || true
}

# ---- Words to days and times, read by the clock's own parser (lib/clock.sh)

# calendar_only_days <words>: true when every word is a day's ("tomorrow", "on friday", "next monday"), with no
# time of day among them.
calendar_only_days() {
  local w any=no
  for w in $1; do
    any=yes
    case "$w" in today|tomorrow|on|next) ;; *) _clock_weekday "$w" >/dev/null || return 1 ;; esac
  done
  [[ $any == yes ]]
}
# calendar_day <words>: a day said as the clock hears it (today, tomorrow, friday, next monday) as YYYY-MM-DD.
# False for anything else: a date written out is read by the engine below.
calendar_day() {
  local lower r
  lower=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -s ' \t' '  ' | sed 's/^ //; s/ $//')
  calendar_only_days "$lower" || return 1
  if [[ "$lower" == today ]]; then clock_today; return 0; fi
  r=$(clock_when_past=yes clock_when "$lower") || return 1
  clock_date "${r%%$'\t'*}" +%Y-%m-%d
}
# calendar_refusal <sentence>: why the engine below would not keep an event, in the person's language: it says it in
# English, and the form shows it.
calendar_refusal() {
  case "$1" in
    *" is not a day: write it like "*) words "{text} is not a day: write it like 11 December 2026 or 2026-12-11" text="${1% is not a day: *}" ;;
    "Which day? "*) words "Which day? Write it like 11 December 2026 or 2026-12-11" ;;
    "When does it start? "*) words "When does it start? Write a time like 9:00, 15:30 or 3pm" ;;
    "An event needs a title") words "An event needs a title" ;;
    "It ends before it starts") words "It ends before it starts" ;;
    "It cannot stop repeating before it starts") words "It cannot stop repeating before it starts" ;;
    "Calendar has no such event") words "Calendar has no such event" ;;
    *) printf '%s\n' "$1" ;;
  esac
}
# calendar_time <words>: a typed time ("9:00", "15h30", "3pm", "3 pm", "noon") as HH:MM. A bare hour from 1 to 7
# is the afternoon, as it is after a day in takumi remind. False when it is not a time.
calendar_time() {
  local lw=() n lower _t_h=0 _t_m=0 _t_bare=no _t_end=0
  lower=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  read -r -a lw <<< "$lower"; n=${#lw[@]}
  (( n >= 1 && n <= 2 )) || return 1
  _clock_time 0 || return 1
  (( _t_end == n )) || return 1
  if [[ $_t_bare == yes ]] && (( _t_h >= 1 && _t_h <= 7 )); then _t_h=$((_t_h + 12)); fi
  printf '%02d:%02d' "$_t_h" "$_t_m"
}

# ---- What the other apps hold

# calendar_reminders: what takumi remind holds (remind_json in lib/clock.sh), as one JSON array, each with the
# words it goes by: its own, or for a timer without a name its length ("10 min timer").
calendar_reminders() {
  local all names='{}' id secs
  all=$(remind_json | jq -sc . 2>/dev/null) || all='[]'
  while IFS=$'\t' read -r id secs; do
    [[ -n "$id" ]] || continue
    names=$(I=$id N="$(words "{length} timer" length="$(clock_length "$secs")")" jq -c '. + {(env.I): env.N}' <<< "$names")
  done <<< "$(jq -r '.[] | select(.kind == "timer" and .text == "") | "\(.id)\t\(.at - .made)"' <<< "$all")"
  jq -c --argjson names "$names" 'map(. + {title: (if .text != "" then .text else ($names[.id] // "Timer") end)})' <<< "$all"
}
# calendar_people: the people with a birthday, from takumi people list: [{id, name, born: {year, month, day}}].
calendar_people() {
  local got
  got=$(takumi people list 2>/dev/null || true)
  got=$(jq -c '[.people[]? | select(.born != null) | {id, name, born: (.born | {year, month, day})}]' <<< "$got" 2>/dev/null) || got=""
  printf '%s\n' "${got:-[]}"
}
# calendar_armed_ids: the reminders that are an event's own alert, as a JSON array of their numbers.
calendar_armed_ids() {
  [[ -s "$calendar_armed" ]] || { echo '[]'; return 0; }
  cut -f4 "$calendar_armed" | jq -Rsc 'split("\n") | map(select(. != ""))'
}
# calendar_around <people: yes|no>: what the engine is handed beside your events, as one JSON object.
calendar_around() {
  local people='[]'
  [[ "$1" == yes ]] && people=$(calendar_people)
  jq -cn --argjson r "$(calendar_reminders)" --argjson p "$people" --argjson a "$(calendar_armed_ids)" '{reminders: $r, people: $p, alerts: $a}'
}

# ---- The calendars you follow

# calendar_subs_read: them, as JSON. A file that is there and does not read as the list fails (status 1) and is
# never written over.
calendar_subs_read() {
  [[ -s "$calendar_subs" ]] || { echo '{"calendars":[]}'; return 0; }
  jq -ce 'select(type == "object" and (.calendars | type) == "array"
            and all(.calendars[]; type == "object" and (.name | type) == "string" and ((.file // "") | test("^[0-9a-f]{8}\\.ics$"))))
          | {calendars}' "$calendar_subs" 2>/dev/null
}
calendar_subs_write() {  # the list on stdin: written beside the file and moved into place, only you reading it
  local new
  new=$(jq -e 'select(type == "object" and (.calendars | type) == "array")') || return 1
  ( umask 077; mkdir -p "$calendar_dir" && printf '%s\n' "$new" > "$calendar_subs.new" && mv "$calendar_subs.new" "$calendar_subs" )
}
# calendar_sub_path <file> <address>: where a followed calendar's copy is.
calendar_sub_path() { if [[ -n "$2" ]]; then printf '%s/%s' "$calendar_cache" "$1"; else printf '%s/%s' "$calendar_brought" "$1"; fi; }
# calendar_address <text>: an https address as it is fetched; webcal:// is the same address said for calendars.
# False for anything else: a calendar is never fetched in the clear.
calendar_address() {
  local a=$1 re='^https://[^[:space:]"\\]+$'
  case "$a" in webcal://*) a="https://${a#webcal://}" ;; esac
  [[ "$a" =~ $re ]] || return 1
  printf '%s' "$a"
}
# calendar_fetch <address> <to>: one GET over https, redirects over https too, 20 MB at most. The address goes
# to curl on its standard input, never in its arguments: a private calendar's address is its key.
calendar_fetch() {
  command -v curl >/dev/null || return 3
  printf 'url = "%s"\n' "$1" | curl -fsSL --proto '=https' --proto-redir '=https' --max-time 30 --max-filesize 20000000 -o "$2" -K - >/dev/null 2>&1
}

# ---- Alerts
# An event with an alert rings as a reminder of takumi remind's (lib/clock.sh: a line in reminders.tsv and a
# timer in your own systemd), so it rings on waking, comes back at login and offers "Again in 10 min" like any
# other. calendar_arm sets the next alert of each event and writes down what it set; run again it changes
# nothing. An event changed or taken out has its alert cancelled; an alert you cancelled yourself stays cancelled.
# Run after every change, when the window opens, and twice a day by takumi-calendar.timer, which it turns on
# while any event has an alert. Returns 1 when systemd would not keep a timer, 6 when the events cannot be read.

calendar_arm() {
  local lock="$calendar_state/arm.lock" rc=0
  mkdir -p "$calendar_state"
  if ! mkdir "$lock" 2>/dev/null; then
    # Another one is at it. A lock left by one that died is cleared after two minutes.
    [[ -n "$(find "$lock" -maxdepth 0 -mmin +2 2>/dev/null)" ]] || return 0
    rmdir "$lock" 2>/dev/null || true
    mkdir "$lock" 2>/dev/null || return 0
  fi
  calendar_arm_now || rc=$?
  rmdir "$lock" 2>/dev/null || true
  return "$rc"
}
calendar_arm_now() {
  local want have="" kept="" keys="" now id on at rid text key line fails=0 tab
  tab=$(printf '\t')
  now=$(clock_now)
  want=$(calendar_engine alerts </dev/null) || return 6
  [[ -f "$calendar_armed" ]] && have=$(cat "$calendar_armed")
  while IFS=$tab read -r id on at rid text; do
    [[ -n "$id" && "$rid" =~ ^[0-9]+$ ]] || continue
    key="$id$tab$on$tab$at$tab$text"
    if grep -Fxq -- "$key" <<< "$want"; then
      kept+="$id$tab$on$tab$at$tab$rid$tab$text"$'\n'; keys+="$key"$'\n'
    elif (( at > now )); then
      # The event changed or is gone: its reminder goes, when it is still the one set here.
      line=$(remind_get "$rid")
      if [[ "$line" == "$rid${tab}remind$tab$at$tab"*"$tab$text" ]]; then remind_unschedule "$rid" remind; remind_drop "$rid"; fi
    fi
  done <<< "$have"
  while IFS=$tab read -r id on at text; do
    [[ -n "$id" ]] || continue
    key="$id$tab$on$tab$at$tab$text"
    grep -Fxq -- "$key" <<< "$keys" && continue
    if rid=$(remind_add remind "$at" "$text"); then kept+="$id$tab$on$tab$at$tab$rid$tab$text"$'\n'; else fails=$((fails + 1)); fi
  done <<< "$want"
  printf '%s' "$kept" > "$calendar_armed.new" && mv "$calendar_armed.new" "$calendar_armed"
  # The timer that sets the alert after this one, while any event has an alert at all.
  if [[ -n "$want" ]]; then
    systemctl --user is-enabled --quiet takumi-calendar.timer 2>/dev/null || systemctl --user enable --now takumi-calendar.timer >/dev/null 2>&1 || true
  elif systemctl --user is-enabled --quiet takumi-calendar.timer 2>/dev/null; then
    systemctl --user disable --now takumi-calendar.timer >/dev/null 2>&1 || true
  fi
  (( fails == 0 ))
}

# ---- The engine
# calendar_engine <verb> [arguments]: what it is told comes on its standard input (as file 3: its own standard
# input is its program), what it found goes to standard output. A verb that fails says why in one sentence on
# standard output and returns 2 (usage), 4 (no such thing), 5 (not a day, a time, a calendar) or 6 (your events
# cannot be read; nothing is written). Verbs:
#   list [--from D --to D] [--month YYYY-MM|YYYY-MM-DD|today] [--agenda N]   < {reminders, people, alerts}
#   save < {id, title, allday, day, from, to, last, repeat, until, alert, place, note, zone}     prints the id
#   remove <id> [day]      import <file.ics>      export      check <file.ics>      alerts      rows <query>
#   sentence <words>       an event said with a date ("Lunch 24 December 1pm"): the event, or 1 with none in it
calendar_engine() {
  CAL_EVENTS=$calendar_events CAL_SUBS=$calendar_subs CAL_BROUGHT=$calendar_brought CAL_CACHE=$calendar_cache \
  CAL_ZONE=$(calendar_zone) CAL_NOW=$(clock_now) CAL_FORMAT=$(clock_format) CAL_WEEK=$(calendar_week) \
    python3 -I - "$@" 3<&0 <<'PY'
import datetime as D, hashlib, json, os, re, sys
from zoneinfo import ZoneInfo

E = os.environ
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
BY = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
WORKDAYS = ["MO", "TU", "WE", "TH", "FR"]
REPEATS = [("never", "Never", None), ("daily", "Every day", ("daily", 1)), ("weekdays", "Every weekday", ("weekly", 1, WORKDAYS)), ("weekly", "Every week", ("weekly", 1)),
           ("biweekly", "Every 2 weeks", ("weekly", 2)), ("monthly", "Every month", ("monthly", 1)), ("yearly", "Every year", ("yearly", 1))]
ALERTS = [("none", "None"), ("0", "At the time"), ("10", "10 minutes before"), ("60", "1 hour before"), ("1440", "1 day before")]
ALLDAY_RINGS = 540   # an all-day event's alert counts back from 09:00 on its first day
ONE_DAY = D.timedelta(days=1)


def zone(name):
    try:
        return ZoneInfo(name) if name else None
    except Exception:
        return None


HERE = zone(E.get("CAL_ZONE", "")) or ZoneInfo("UTC")
NOW = int(E.get("CAL_NOW") or 0)
TODAY = D.datetime.fromtimestamp(NOW, HERE).date()
H12 = E.get("CAL_FORMAT") == "12h"


class Unreadable(Exception):
    pass


def fail(code, text):
    print(text)
    sys.exit(code)


def told():
    with os.fdopen(3, encoding="utf-8", errors="replace") as f:
        return f.read()


def home(path):
    h = E.get("HOME", "")
    return "~" + path[len(h):] if h and path.startswith(h + "/") else path


# ---- Days and times, written and read

def pdate(s):
    return D.date.fromisoformat(s)


def pdt(s):
    return D.datetime.strptime(s[:16], "%Y-%m-%dT%H:%M")


def sdt(t):
    return "%04d-%02d-%02dT%02d:%02d" % (t.year, t.month, t.day, t.hour, t.minute)


def hm(t):
    if not H12:
        return "%02d:%02d" % (t.hour, t.minute)
    return "%d:%02d %s" % (t.hour % 12 or 12, t.minute, "AM" if t.hour < 12 else "PM")


def d_m(d):
    return "%d %s" % (d.day, MONTHS[d.month - 1])


def d_m_y(d):
    return "%s %d" % (d_m(d), d.year)


def long_day(d):
    return "%s %s" % (DAYS[d.weekday()], d_m_y(d))


def heading(d):
    n = (d - TODAY).days
    if n == 0:
        return "Today"
    if n == 1:
        return "Tomorrow"
    return "%s %s" % (DAYS[d.weekday()], d_m(d) if d.year == TODAY.year else d_m_y(d))


def when(t):
    n = (t.date() - TODAY).days
    day = "Today" if n == 0 else "Tomorrow" if n == 1 else DAYS[t.weekday()] if 1 < n < 7 else d_m(t.date()) if t.year == TODAY.year else d_m_y(t.date())
    return "%s %s" % (day, hm(t))


def typed_day(text):
    """A day as it is typed: 2026-12-11, 11 December 2026, 11 Dec, December 11, 2026. Without a year, the next one."""
    t = " ".join(str(text).replace(",", " ").split())
    m = re.fullmatch(r"(\d{4})-(\d{1,2})-(\d{1,2})", t)
    try:
        if m:
            return D.date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
        m = re.fullmatch(r"(\d{1,2})(?:st|nd|rd|th)? ([A-Za-z]{3,})\.?(?: (\d{4}))?", t)
        if m:
            day, name, year = m.group(1), m.group(2), m.group(3)
        else:
            m = re.fullmatch(r"([A-Za-z]{3,})\.? (\d{1,2})(?:st|nd|rd|th)?(?: (\d{4}))?", t)
            if not m:
                return None
            name, day, year = m.group(1), m.group(2), m.group(3)
        found = [i for i, n in enumerate(MONTHS) if n.lower().startswith(name.lower())]
        if len(found) != 1:
            return None
        if year:
            return D.date(int(year), found[0] + 1, int(day))
        for y in range(TODAY.year, TODAY.year + 9):   # 29 February waits for its year
            try:
                d = D.date(y, found[0] + 1, int(day))
            except ValueError:
                continue
            if d >= TODAY:
                return d
        return None
    except ValueError:
        return None


def one_line(v):
    return " ".join(str(v if v is not None else "").split())[:200]


def some_lines(v):
    return str(v if v is not None else "").replace("\r\n", "\n").replace("\r", "\n").strip()[:4000]


def join_and(words):
    return words[0] if len(words) == 1 else ", ".join(words[:-1]) + " and " + words[-1]


# ---- Your events

def sound(e):
    """An event as it is kept, checked: anything that does not read as one makes the whole file unreadable."""
    if not isinstance(e, dict) or not isinstance(e.get("id"), str) or not re.fullmatch(r"[0-9a-f]{8}", e["id"]):
        raise Unreadable()
    try:
        if e.get("allday") is True:
            s, t = pdate(e["start"]), pdate(e["end"])
        else:
            s, t = pdt(e["start"]), pdt(e["end"])
        if t < s:
            raise ValueError
        for key in e.get("except") or []:
            pdate(key)
        for c in e.get("changed") or []:
            pdate(c["on"])
            (pdate if c.get("allday") is True else pdt)(c["start"])
            (pdate if c.get("allday") is True else pdt)(c["end"])
        r = e.get("rule")
        if r is not None and not (isinstance(r, dict) and (isinstance(r.get("unread"), str) or r.get("freq") in ("daily", "weekly", "monthly", "yearly"))):
            raise ValueError
        if e.get("alert") is not None and not isinstance(e["alert"], int):
            raise ValueError
    except (KeyError, TypeError, ValueError):
        raise Unreadable()
    return e


def load_own():
    path = E["CAL_EVENTS"]
    if not os.path.exists(path):
        return []
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
        if text.strip() == "":
            return []
        got = json.loads(text)
        if not isinstance(got, dict) or not isinstance(got.get("events"), list):
            raise Unreadable()
        return [sound(e) for e in got["events"]]
    except (OSError, ValueError):
        raise Unreadable()


def own_or_fail():
    try:
        return load_own()
    except Unreadable:
        fail(6, unreadable())


def unreadable():
    return "Your events cannot be read: %s is not a list of events. Nothing is written until it is mended or moved away" % home(E["CAL_EVENTS"])


def write_own(events):
    """Whole, into a new file beside it that then takes its place, yours alone from its first byte."""
    path = E["CAL_EVENTS"]
    os.umask(0o077)
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    with open(path + ".new", "w", encoding="utf-8") as f:
        json.dump({"events": events}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    os.replace(path + ".new", path)


def new_id(events):
    taken = {e["id"] for e in events}
    while True:
        i = os.urandom(4).hex()
        if i not in taken:
            return i


# ---- Repeating (RFC 5545, 3.3.10 and 3.8.5, for what is read: see docs/calendar.md)

def starts(s0, rule, allday, skip_to=None):
    """Every start of a series, in order: s0 itself, then what its rule says. Endless unless the rule ends it."""
    d0 = s0 if allday else s0.date()
    if not rule or "unread" in rule:
        yield s0
        return
    freq, step = rule["freq"], max(1, int(rule.get("interval") or 1))
    count, until = rule.get("count"), rule.get("until")
    jump = skip_to is not None and not count and skip_to > d0

    def days():
        if freq == "daily":
            k = (skip_to - d0).days // step if jump else 1
            while True:
                yield d0 + D.timedelta(days=k * step)
                k += 1
        elif freq == "weekly":
            first = BY.index(rule.get("wkst") or "MO")
            wanted = sorted({BY.index(b) for b in rule.get("byday") or []} or {d0.weekday()}, key=lambda w: (w - first) % 7)
            week0 = d0 - D.timedelta(days=(d0.weekday() - first) % 7)
            k = max(0, (skip_to - week0).days // (7 * step)) if jump else 0
            while True:
                for w in wanted:
                    yield week0 + D.timedelta(days=7 * step * k + (w - first) % 7)
                k += 1
        elif freq == "monthly":
            m, k = d0.year * 12 + d0.month - 1, 1
            while True:
                y, mo = divmod(m + k * step, 12)
                k += 1
                if y > 9998:
                    return
                try:
                    yield D.date(y, mo + 1, d0.day)   # a month without that day has none
                except ValueError:
                    continue
        else:
            k = 1
            while True:
                y = d0.year + k * step
                k += 1
                if y > 9998:
                    return
                try:
                    yield D.date(y, d0.month, d0.day)   # 29 February comes in leap years only
                except ValueError:
                    continue

    def within(day):
        if not until:
            return True
        if len(until) == 10 or allday:
            return day <= pdate(until[:10])
        return D.datetime.combine(day, s0.time()) <= pdt(until)

    n = 0
    if not jump:
        if not within(d0):
            return
        n = 1
        yield s0
        if count and n >= count:
            return
    try:
        for day in days():
            if day <= d0:
                continue
            if not within(day):
                return
            n += 1
            yield day if allday else D.datetime.combine(day, s0.time())
            if count and n >= count:
                return
    except OverflowError:
        return


def spread(a, b, allday):
    """The first and last day here that a stretch of time touches. One that ends at midnight does not touch the next."""
    if allday:
        return a, b
    last = (b - D.timedelta(minutes=1)).date() if b > a else a.date()
    return a.date(), max(last, a.date())


def placed(ev, s):
    """A start of ev (in its own zone) and its end, as they fall here: dates when all day, else times here."""
    if ev["allday"]:
        return s, s + (pdate(ev["end"]) - pdate(ev["start"]))
    tz = zone(ev.get("zone") or "") or HERE    # no zone: the time written, wherever the computer is
    a = s.replace(tzinfo=tz).astimezone(HERE)
    b = (s + (pdt(ev["end"]) - pdt(ev["start"]))).replace(tzinfo=tz).astimezone(HERE)
    return a, b


def occurrences(ev, lo, hi):
    """Each time ev comes on the days lo..hi here: (its day's key, start, end, the event or that day's own version)."""
    allday = ev["allday"]
    s0 = pdate(ev["start"]) if allday else pdt(ev["start"])
    length = (pdate(ev["end"]) - s0).days if allday else (pdt(ev["end"]) - s0).days
    out_days = set(ev.get("except") or [])
    own = {c["on"]: c for c in ev.get("changed") or []}
    out, tries = [], 0
    for s in starts(s0, ev.get("rule"), allday, lo - D.timedelta(days=length + 3)):
        d = s if allday else s.date()
        tries += 1
        if d > hi + D.timedelta(days=2) or tries > 200000:
            break
        key = d.isoformat()
        if key in out_days or key in own:
            continue
        a, b = placed(ev, s)
        f, l = spread(a, b, allday)
        if f <= hi and l >= lo:
            out.append((key, a, b, ev))
    for key, c in own.items():
        if key in out_days:
            continue
        one = dict(ev)
        one.update({k: v for k, v in c.items() if k != "on"})
        one["rule"] = ev.get("rule")
        a, b = placed(one, pdate(one["start"]) if one["allday"] else pdt(one["start"]))
        f, l = spread(a, b, one["allday"])
        if f <= hi and l >= lo:
            out.append((key, a, b, one))
    return out


def rule_word(ev):
    r = ev.get("rule")
    if not r:
        return "never"
    if "unread" in r or r.get("count") or r.get("wkst"):
        return "custom"
    s = pdate(ev["start"][:10])
    if r["freq"] == "weekly" and int(r.get("interval") or 1) == 1 and r.get("byday") == WORKDAYS:
        return "weekdays"
    if r.get("byday") and r["byday"] != [BY[s.weekday()]]:
        return "custom"
    for word, _, shape in REPEATS:
        if shape == (r["freq"], int(r.get("interval") or 1)):
            return word
    return "custom"


def rule_label(ev):
    r = ev.get("rule")
    if not r:
        return ""
    if "unread" in r:
        return "Repeats in a way Calendar does not read: only its first time is shown"
    step = int(r.get("interval") or 1)
    unit = {"daily": "day", "weekly": "week", "monthly": "month", "yearly": "year"}[r["freq"]]
    text = "Every %s" % unit if step == 1 else "Every %d %ss" % (step, unit)
    by = r.get("byday") or []
    if r["freq"] == "weekly" and step == 1 and by == WORKDAYS:
        text = "Every weekday"
    elif r["freq"] == "weekly" and by and by != [BY[pdate(ev["start"][:10]).weekday()]]:
        text += " on " + join_and([DAYS[BY.index(b)] for b in by])
    if r.get("count"):
        text += ", %d times" % r["count"]
    if r.get("until"):
        text += ", until " + d_m_y(pdate(r["until"][:10]))
    return text


def alert_label(a):
    if a is None:
        return ""
    for value, label in ALERTS:
        if value == str(a):
            return label
    if a % 1440 == 0:
        return "%d days before" % (a // 1440)
    if a % 60 == 0:
        return "%d hours before" % (a // 60)
    return "%d minutes before" % a


# ---- iCalendar in (RFC 5545)

def unfolded(data):
    """The content lines: a line that starts with a space or a tab continues the one before (3.1), joined by octets."""
    lines = []
    for raw in data.replace(b"\r\n", b"\n").replace(b"\r", b"\n").split(b"\n"):
        if raw[:1] in (b" ", b"\t") and lines:
            lines[-1] += raw[1:]
        elif raw.strip():
            lines.append(raw)
    return [l.decode("utf-8", errors="replace") for l in lines]


def content(line):
    """name *(";" param) ":" value. A parameter's value may be quoted, and then holds ":" and ";" freely (3.2)."""
    quoted, at = False, -1
    for i, ch in enumerate(line):
        if ch == '"':
            quoted = not quoted
        elif ch == ":" and not quoted:
            at = i
            break
    if at < 0:
        return None
    parts, cur, quoted = [], "", False
    for ch in line[:at]:
        if ch == '"':
            quoted = not quoted
        if ch == ";" and not quoted:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    parts.append(cur)
    params = {}
    for p in parts[1:]:
        k, _, v = p.partition("=")
        params[k.strip().upper()] = v.strip().strip('"')
    return parts[0].strip().upper(), params, line[at + 1:]


def untext(v):
    """A text value without its escapes: \\n is a line end, \\, \\; and \\\\ themselves (3.3.11)."""
    return re.sub(r"\\(.)", lambda m: "\n" if m.group(1) in "nN" else m.group(1), v)


def known_zone(tzid):
    """A TZID as a zone this computer has: its own name, or the name at the end of a longer one."""
    parts = tzid.strip().strip("/").split("/")
    for i in range(len(parts)):
        name = "/".join(parts[i:])
        if re.fullmatch(r"[A-Za-z0-9_+\-/]+", name) and zone(name):
            return name
    return ""


def ics_time(params, value, unknown):
    """A DATE or DATE-TIME (3.3.4, 3.3.5): ("date", date, "") or ("time", naive time, zone name; "" is floating)."""
    m = re.fullmatch(r"(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?", value.strip())
    if not m:
        raise ValueError(value)
    day = D.date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
    if m.group(4) is None:
        return "date", day, ""
    t = D.datetime.combine(day, D.time(int(m.group(4)), int(m.group(5))))
    if m.group(7):
        return "time", t, "UTC"
    tzid = params.get("TZID", "")
    if not tzid:
        return "time", t, ""
    name = known_zone(tzid)
    if not name:
        unknown.add(tzid)
    return "time", t, name


def ics_length(v):
    """A DURATION (3.3.6) as a timedelta."""
    m = re.fullmatch(r"([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?", v.strip().upper())
    if not m or not any(m.group(i) for i in range(2, 7)):
        raise ValueError(v)
    n = [int(m.group(i) or 0) for i in range(2, 7)]
    td = D.timedelta(weeks=n[0], days=n[1], hours=n[2], minutes=n[3], seconds=n[4])
    return -td if m.group(1) == "-" else td


def moved(t, frm, to):
    """A naive time in one zone as the naive time it is in another; no zone is here."""
    if frm == to:
        return t
    return t.replace(tzinfo=zone(frm) or HERE).astimezone(zone(to) or HERE).replace(tzinfo=None)


def ics_rule(value, s, allday, zname):
    """An RRULE as it is kept, or {"unread": the rule} when it says anything this does not read."""
    raw = value.strip()
    parts = {}
    for p in raw.split(";"):
        k, _, v = p.partition("=")
        if k.strip():
            parts[k.strip().upper()] = v.strip().upper()
    d0 = s if allday else s.date()
    try:
        freq = parts.pop("FREQ", "").lower()
        if freq not in ("daily", "weekly", "monthly", "yearly"):
            raise ValueError
        rule = {"freq": freq}
        if "INTERVAL" in parts:
            rule["interval"] = int(parts.pop("INTERVAL"))
            if rule["interval"] < 1:
                raise ValueError
        if "COUNT" in parts:
            rule["count"] = int(parts.pop("COUNT"))
            if rule["count"] < 1:
                raise ValueError
        if "UNTIL" in parts:
            kind, u, uz = ics_time({}, parts.pop("UNTIL"), set())
            if kind == "date" or allday:
                rule["until"] = (u if kind == "date" else u.date()).isoformat()
            else:
                rule["until"] = sdt(moved(u, uz, zname) if uz else u)
        if "WKST" in parts:
            w = parts.pop("WKST")
            if w not in BY:
                raise ValueError
            if w != "MO":
                rule["wkst"] = w
        if freq == "weekly" and "BYDAY" in parts:
            days = parts.pop("BYDAY").split(",")
            if not all(d in BY for d in days):
                raise ValueError
            rule["byday"] = sorted(set(days), key=BY.index)
        # A part that only says again what the start says adds nothing: the 15th of the month, each 14 March.
        if freq == "yearly" and "BYMONTH" in parts and int(parts["BYMONTH"]) == d0.month:
            parts.pop("BYMONTH")
            if "BYMONTHDAY" in parts and int(parts["BYMONTHDAY"]) == d0.day:
                parts.pop("BYMONTHDAY")
        if freq == "monthly" and "BYMONTHDAY" in parts and int(parts["BYMONTHDAY"]) == d0.day:
            parts.pop("BYMONTHDAY")
    except ValueError:
        return {"unread": raw}
    return {"unread": raw} if parts else rule


def from_vevent(v, unknown):
    """One VEVENT as an event is kept (without an id), with "recurrence" set when it is one day of a series."""
    first, exdates = {}, []
    for name, params, value in v["props"]:
        if name == "EXDATE":
            exdates.append((params, value))
        elif name not in first:
            first[name] = (params, value)
    kind, s, zname = ics_time(*first["DTSTART"], unknown)
    allday = kind == "date"
    if "DTEND" in first:
        kind2, e, z2 = ics_time(*first["DTEND"], unknown)
        if allday:
            e = e if kind2 == "date" else e.date()
            e = e - ONE_DAY if e > s else s           # DTEND is the day after the last (3.6.1)
        else:
            e = D.datetime.combine(e, D.time(0)) if kind2 == "date" else moved(e, z2, zname)
            e = max(e, s)
    elif "DURATION" in first:
        td = ics_length(first["DURATION"][1])
        e = s + D.timedelta(days=max(1, td.days) - 1) if allday else max(s, s + td)
    else:
        e = s
    ev = {"uid": first["UID"][1].strip() if "UID" in first else "",
          "title": one_line(untext(first["SUMMARY"][1])) if "SUMMARY" in first else "",
          "allday": allday, "start": s.isoformat() if allday else sdt(s), "end": e.isoformat() if allday else sdt(e),
          "zone": "" if allday else zname,
          "place": one_line(untext(first["LOCATION"][1])) if "LOCATION" in first else "",
          "note": some_lines(untext(first["DESCRIPTION"][1])) if "DESCRIPTION" in first else "",
          "rule": ics_rule(first["RRULE"][1], s, allday, zname) if "RRULE" in first else None,
          "except": [], "changed": [], "alert": None}
    if not ev["title"]:
        ev["title"] = "No title"
    if not ev["uid"]:
        ev["uid"] = "sha1:" + hashlib.sha1(("%s|%s|%s" % (ev["title"], ev["start"], ev["zone"])).encode()).hexdigest()

    def key_of(params, one):
        k, t, z = ics_time(params, one, unknown)
        return (t if k == "date" else moved(t, z, zname) if not allday else t).isoformat()[:10]

    for params, value in exdates:
        for one in value.split(","):
            if one.strip():
                ev["except"].append(key_of(params, one))
    ev["except"] = sorted(set(ev["except"]))
    if "RECURRENCE-ID" in first:
        ev["recurrence"] = key_of(*first["RECURRENCE-ID"])
    ev["cancelled"] = "STATUS" in first and first["STATUS"][1].strip().upper() == "CANCELLED"
    alarm = v.get("alarm")
    if alarm and "TRIGGER" in alarm:
        params, value = alarm["TRIGGER"]
        if params.get("VALUE", "").upper() != "DATE-TIME" and params.get("RELATED", "START").upper() == "START":
            try:
                before = -int(ics_length(value).total_seconds() // 60) + (ALLDAY_RINGS if allday else 0)
                ev["alert"] = max(0, min(before, 40320))
            except ValueError:
                pass
    return ev


def read_ics(path):
    """A calendar file as events: (events, how many were left out, its own name, the time zones it names that
    this computer does not know). Raises ValueError when it is not a calendar."""
    with open(path, "rb") as f:
        lines = unfolded(f.read())
    stack, raw, cur, alarm, name, seen = [], [], None, None, "", False
    for line in lines:
        got = content(line)
        if not got:
            continue
        prop, params, value = got
        if prop == "BEGIN":
            what = value.strip().upper()
            stack.append(what)
            seen = seen or what == "VCALENDAR"
            if what == "VEVENT" and cur is None:
                cur = {"props": [], "alarm": None}
            elif what == "VALARM" and cur is not None:
                alarm = {}
        elif prop == "END":
            what = value.strip().upper()
            if what == "VEVENT" and cur is not None:
                raw.append(cur)
                cur = None
            elif what == "VALARM" and cur is not None and alarm is not None:
                cur["alarm"] = cur["alarm"] or alarm
                alarm = None
            if stack:
                stack.pop()
        elif cur is not None and stack and stack[-1] == "VEVENT":
            cur["props"].append((prop, params, value))
        elif alarm is not None and stack and stack[-1] == "VALARM":
            alarm.setdefault(prop, (params, value))
        elif stack == ["VCALENDAR"] and prop == "X-WR-CALNAME":
            name = one_line(untext(value))
    if not seen:
        raise ValueError("not a calendar")
    unknown, left, masters, days, gone = set(), 0, {}, [], set()
    for v in raw:
        try:
            ev = from_vevent(v, unknown)
        except (KeyError, ValueError, OverflowError):
            left += 1
            continue
        if "recurrence" in ev:
            days.append(ev)
        elif ev.pop("cancelled"):
            gone.add(ev["uid"])
        elif ev["uid"] not in masters:
            masters[ev["uid"]] = ev
    for c in days:
        m = masters.get(c["uid"])
        on = c.pop("recurrence")
        if c["uid"] in gone:
            continue
        if m is None:
            if not c.pop("cancelled"):      # a day of a series the file does not hold: an event of its own
                c["uid"] = "%s#%s" % (c["uid"], on)
                c["rule"] = None
                masters[c["uid"]] = c
        elif c.pop("cancelled"):
            m["except"] = sorted(set(m["except"]) | {on})
        elif all(x["on"] != on for x in m["changed"]):
            m["changed"].append({"on": on, "title": c["title"], "allday": c["allday"], "start": c["start"], "end": c["end"],
                                 "zone": c["zone"], "place": c["place"], "note": c["note"]})
    return list(masters.values()), left, name, sorted(unknown)


# ---- iCalendar out (RFC 5545)

def esc(t):
    return t.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace("\r\n", "\n").replace("\n", "\\n")


def folded(line):
    """A line longer than 75 octets continues on the next after a space, never inside a character (3.1)."""
    b, out = line.encode("utf-8"), []
    while len(b) > 75:
        cut = 75
        while cut > 1 and (b[cut] & 0xC0) == 0x80:
            cut -= 1
        out.append(b[:cut])
        b = b" " + b[cut:]
    out.append(b)
    return b"\r\n".join(out)


def ics_at(name, t, allday, zname):
    if allday:
        return "%s;VALUE=DATE:%s" % (name, t.strftime("%Y%m%d"))
    stamp = t.strftime("%Y%m%dT%H%M%S")
    if zname == "UTC":
        return "%s:%sZ" % (name, stamp)
    return "%s;TZID=%s:%s" % (name, zname, stamp) if zname else "%s:%s" % (name, stamp)


def ics_minutes(n):
    """Minutes after the start, as a DURATION."""
    sign, n = ("-" if n < 0 else ""), abs(n)
    d, n = divmod(n, 1440)
    h, m = divmod(n, 60)
    if not (d or h or m):
        return "PT0S"
    clock = "T" + ("%dH" % h if h else "") + ("%dM" % m if m else "") if h or m else ""
    return sign + "P" + ("%dD" % d if d else "") + clock


def rule_out(ev):
    r = ev["rule"]
    if "unread" in r:
        return r["unread"]
    parts = ["FREQ=" + r["freq"].upper()]
    if int(r.get("interval") or 1) > 1:
        parts.append("INTERVAL=%d" % r["interval"])
    if r.get("count"):
        parts.append("COUNT=%d" % r["count"])
    if r.get("until"):
        u = r["until"]
        if ev["allday"]:
            parts.append("UNTIL=" + u[:10].replace("-", ""))
        else:
            # With a start in a zone, UNTIL is said in UTC; a day alone means to the end of that day there.
            t = pdt(u) if len(u) > 10 else D.datetime.combine(pdate(u), D.time(23, 59))
            if ev.get("zone"):
                parts.append("UNTIL=" + moved(t, ev["zone"], "UTC").strftime("%Y%m%dT%H%M%S") + "Z")
            else:
                parts.append("UNTIL=" + t.strftime("%Y%m%dT%H%M%S"))
    if r.get("wkst"):
        parts.append("WKST=" + r["wkst"])
    if r.get("byday"):
        parts.append("BYDAY=" + ",".join(r["byday"]))
    return ";".join(parts)


def vevent(ev, stamp, on=None, master=None):
    allday = ev["allday"]
    s = pdate(ev["start"]) if allday else pdt(ev["start"])
    e = pdate(ev["end"]) + ONE_DAY if allday else pdt(ev["end"])
    z = ev.get("zone") or ""
    out = ["BEGIN:VEVENT", "UID:" + (master or ev)["uid"], "DTSTAMP:" + stamp]
    if on is not None:
        m_all = master["allday"]
        at = pdate(on) if m_all else D.datetime.combine(pdate(on), pdt(master["start"]).time())
        out.append(ics_at("RECURRENCE-ID", at, m_all, master.get("zone") or ""))
    out.append(ics_at("DTSTART", s, allday, z))
    if allday or e > s:
        out.append(ics_at("DTEND", e, allday, z))
    out.append("SUMMARY:" + esc(ev.get("title") or ""))
    if ev.get("place"):
        out.append("LOCATION:" + esc(ev["place"]))
    if ev.get("note"):
        out.append("DESCRIPTION:" + esc(ev["note"]))
    if on is None:
        if ev.get("rule"):
            out.append("RRULE:" + rule_out(ev))
        for key in ev.get("except") or []:
            out.append(ics_at("EXDATE", pdate(key) if allday else D.datetime.combine(pdate(key), s.time()), allday, z))
        if ev.get("alert") is not None:
            out += ["BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:" + esc(ev.get("title") or ""),
                    "TRIGGER:" + ics_minutes((ALLDAY_RINGS if allday else 0) - ev["alert"]), "END:VALARM"]
    out.append("END:VEVENT")
    return out


def do_export():
    events = own_or_fail()
    if not events:
        fail(4, "There are no events of yours to write")
    stamp = D.datetime.fromtimestamp(NOW, D.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Takumi OS//Calendar//EN", "CALSCALE:GREGORIAN"]
    for ev in events:
        lines += vevent(ev, stamp)
        for c in ev.get("changed") or []:
            lines += vevent(dict(ev, **{k: v for k, v in c.items() if k != "on"}), stamp, c["on"], ev)
    lines.append("END:VCALENDAR")
    sys.stdout.buffer.write(b"\r\n".join(folded(l) for l in lines) + b"\r\n")


# ---- The calendars you follow

def load_subs():
    """[(entry, its events or None when its copy is not here)], and whether the list itself could be read."""
    path = E["CAL_SUBS"]
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        return [], True
    try:
        with open(path, encoding="utf-8") as f:
            got = json.load(f)
        entries = got["calendars"]
        if not isinstance(entries, list):
            raise ValueError
        out = []
        for c in entries:
            if not isinstance(c.get("name"), str) or not re.fullmatch(r"[0-9a-f]{8}\.ics", c.get("file") or ""):
                raise ValueError
            src = os.path.join(E["CAL_CACHE"] if c.get("address") else E["CAL_BROUGHT"], c["file"])
            try:
                events = read_ics(src)[0]
            except (OSError, ValueError):
                events = None
            out.append((c, events))
        return out, True
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return [], False


# ---- What is on a stretch of days

def gather(lo, hi, own, subs, around):
    """Everything on the days lo..hi: each thing once (whole), and day by day (by_day: a thing of several days is on each)."""
    whole, by_day = [], {}

    def put(it, a, b, allday):
        f, l = spread(a, b, allday)
        if allday:
            span = "All day" if f == l else "All day, %s – %s" % (d_m(f), d_m(l))
        elif a == b:
            span = hm(a)
        elif f == l:
            span = "%s – %s" % (hm(a), hm(b))
        else:
            span = "%s %s – %s %s" % (d_m(f), hm(a), d_m(l), hm(b))
        it = dict(it, allday=allday, start=a.isoformat() if allday else sdt(a), end=b.isoformat() if allday else sdt(b))
        whole.append(dict(it, day=f.isoformat(), last_day=l.isoformat(), time=span))
        d = max(f, lo)
        while d <= min(l, hi):
            if allday:
                said, order = ("All day" if f == l else "All day, day %d of %d" % ((d - f).days + 1, (l - f).days + 1)), (0, 0)
            elif f == l:
                said, order = span, (1, a.hour * 60 + a.minute)
            elif d == f:
                said, order = "From " + hm(a), (1, a.hour * 60 + a.minute)
            elif d == l:
                said, order = "Until " + hm(b), (1, 0)
            else:
                said, order = "All day", (0, 0)
            by_day.setdefault(d, []).append((order + (it["title"].lower(),), dict(it, day=d.isoformat(), time=said)))
            d += ONE_DAY

    def events(source, calendar, colour, evs):
        for ev in evs:
            for key, a, b, one in occurrences(ev, lo, hi):
                it = {"source": source, "calendar": calendar, "colour": colour, "mark": "dot", "id": ev.get("id") or ev.get("uid") or "",
                      "on": key, "title": one.get("title") or "No title", "place": one.get("place") or "", "note": one.get("note") or "",
                      "repeats": bool(ev.get("rule")), "repeat": rule_label(ev),
                      "alert": alert_label(ev.get("alert")) if source == "event" else ""}
                if source == "event":
                    it["form"] = form_of(ev)
                put(it, a, b, one["allday"])

    events("event", "", "accent", own)
    for c, evs in subs:
        events("calendar", c["name"], c.get("colour") or "blue", evs or [])
    alerts = set(str(a) for a in around.get("alerts") or [])
    for r in around.get("reminders") or []:
        if str(r.get("id")) in alerts:      # an event's own alert: the event is here already
            continue
        t = D.datetime.fromtimestamp(int(r["at"]), HERE)
        timer = r.get("kind") == "timer"
        put({"source": "timer" if timer else "reminder", "calendar": "", "colour": "", "mark": "clock" if timer else "bell",
             "id": str(r["id"]), "on": "", "title": r.get("title") or r.get("text") or "", "place": "", "note": "",
             "repeats": False, "repeat": "", "alert": ""}, t, t, False)
    for p in around.get("people") or []:
        born = p["born"]
        for y in range(lo.year, hi.year + 1):
            leap = y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)
            try:   # People's own rule: born on 29 February, the birthday is 28 February in a year without one
                d = D.date(y, born["month"], 28 if (born["month"], born["day"]) == (2, 29) and not leap else born["day"])
            except ValueError:
                continue
            if lo <= d <= hi:
                turns = y - born["year"] if born.get("year") and y > born["year"] else None
                put({"source": "birthday", "calendar": "", "colour": "", "mark": "person", "id": str(p["id"]), "on": "",
                     "title": "%s’s birthday" % p["name"], "place": "", "note": "Turns %d" % turns if turns else "",
                     "repeats": False, "repeat": "", "alert": ""}, d, d, True)
    whole.sort(key=lambda it: (it["start"][:10], 0 if it["allday"] else 1, it["start"], it["title"].lower()))
    return whole, {d: [it for _, it in sorted(v, key=lambda x: x[0])] for d, v in by_day.items()}


def form_of(ev):
    """An event of yours as the form shows it for changing: every field as it would be typed."""
    allday = ev["allday"]
    s = pdate(ev["start"]) if allday else pdt(ev["start"])
    e = pdate(ev["end"]) if allday else pdt(ev["end"])
    sd, ed = (s, e) if allday else (s.date(), e.date())
    r = ev.get("rule") or {}
    a = ev.get("alert")
    last = ed if ed > sd and (allday or ed > sd + ONE_DAY or e.time() > s.time()) else None
    until = pdate(r["until"][:10]) if r.get("until") else None
    return {"id": ev["id"], "title": ev.get("title") or "", "allday": allday, "day": d_m_y(sd),
            "dates": {"day": sd.isoformat(), "last": last.isoformat() if last else "", "until": until.isoformat() if until else ""},
            "from": "" if allday else hm(s), "to": "" if allday or e == s else hm(e),
            "last": d_m_y(last) if last else "",
            "repeat": rule_word(ev), "repeat_label": rule_label(ev), "until": d_m_y(until) if until else "",
            "alert": "none" if a is None else str(a), "alert_label": alert_label(a),
            "place": ev.get("place") or "", "note": (ev.get("note") or "").replace("\n", " ¶ ")}


def week_start():
    """0 for Monday … 6 for Sunday, as the language says (CAL_WEEK: glibc's first_weekday and week-1stday), else Monday."""
    try:
        nth, base = E.get("CAL_WEEK", "").split()
        return (D.datetime.strptime(base, "%Y%m%d").weekday() + int(nth) - 1) % 7
    except ValueError:
        return 0


def do_list(args):
    opts = {}
    while args:
        k = args.pop(0)
        if k not in ("--from", "--to", "--month", "--agenda") or not args:
            fail(2, "usage: takumi calendar list [--from YYYY-MM-DD --to YYYY-MM-DD] [--month YYYY-MM] [--agenda days]")
        opts[k] = args.pop(0)
    try:
        around = json.loads(told() or "{}")
    except ValueError:
        around = {}
    spans, month, pick = [], None, None
    try:
        if "--from" in opts or "--to" in opts:
            spans.append((pdate(opts["--from"]), pdate(opts["--to"])))
        if "--month" in opts:
            m = opts["--month"]
            pick = TODAY if m == "today" else pdate(m) if len(m) == 10 else None
            y, mo = (pick.year, pick.month) if pick else (int(m[:4]), int(m[5:7]))
            if not pick and not re.fullmatch(r"\d{4}-\d{2}", m):
                raise ValueError
            first = D.date(y, mo, 1)
            last = (D.date(y + mo // 12, mo % 12 + 1, 1)) - ONE_DAY
            if pick is None:
                pick = TODAY if first <= TODAY <= last else first
            wk = week_start()
            g0 = first - D.timedelta(days=(first.weekday() - wk) % 7)
            g1 = last + D.timedelta(days=(wk + 6 - last.weekday()) % 7)
            month = (first, last, g0, g1, wk)
            spans.append((g0, g1))
        if "--agenda" in opts:
            n = int(opts["--agenda"])
            if not 1 <= n <= 366:
                raise ValueError
            spans.append((TODAY, TODAY + D.timedelta(days=n - 1)))
        if not spans or any(a > b for a, b in spans) or any((b - a).days > 3700 for a, b in spans):
            raise ValueError
    except (KeyError, ValueError, OverflowError):
        fail(2, "usage: takumi calendar list [--from YYYY-MM-DD --to YYYY-MM-DD] [--month YYYY-MM] [--agenda days]")
    problem = ""
    try:
        own = load_own()
    except Unreadable:
        own, problem = [], unreadable()
    subs, subs_ok = load_subs()
    if not subs_ok and not problem:
        problem = "The calendars you follow cannot be read: %s is not a list of them. Nothing is written until it is mended or moved away" % home(E["CAL_SUBS"])
    lo, hi = min(a for a, _ in spans), max(b for _, b in spans)
    whole, by_day = gather(lo, hi, own, subs, around)
    out = {"format": "12h" if H12 else "24h", "today": TODAY.isoformat(), "today_long": long_day(TODAY),
           "zone": str(HERE), "problem": problem,
           "calendars": [{"name": c["name"], "colour": c.get("colour") or "blue", "from": "address" if c.get("address") else "file",
                          "here": evs is not None,
                          "fetched": when(D.datetime.fromtimestamp(int(c["fetched"]), HERE)) if c.get("fetched") else ""} for c, evs in subs],
           "choices": {"repeat": [{"value": v, "label": l} for v, l, _ in REPEATS], "alert": [{"value": v, "label": l} for v, l in ALERTS]},
           "reminders": [{"id": str(r["id"]), "kind": r.get("kind") or "remind", "title": r.get("title") or r.get("text") or "",
                          "when": when(D.datetime.fromtimestamp(int(r["at"]), HERE)),
                          "alert": str(r.get("id")) in set(str(a) for a in around.get("alerts") or [])}
                         for r in sorted(around.get("reminders") or [], key=lambda r: int(r["at"]))]}
    if "--from" in opts:
        a, b = spans[0]
        out["items"] = [it for it in whole if it["start"][:10] <= b.isoformat() and it["end"][:10] >= a.isoformat()]
    if month:
        first, last, g0, g1, wk = month
        weeks, d = [], g0
        while d <= g1:
            row, iso = [], None
            for _ in range(7):
                if d.weekday() == 3:   # its Thursday says its ISO 8601 week, whichever day weeks start on
                    iso = d.isocalendar()[1]
                row.append({"date": d.isoformat(), "number": str(d.day), "inside": first <= d <= last, "today": d == TODAY,
                            "long": long_day(d), "typed": d_m_y(d), "items": by_day.get(d, [])})
                d += ONE_DAY
            weeks.append({"days": row, "week": iso})
        nxt, prv = last + ONE_DAY, first - ONE_DAY
        out["month"] = {"key": "%04d-%02d" % (first.year, first.month), "name": MONTHS[first.month - 1], "year": str(first.year),
                        "prev": "%04d-%02d" % (prv.year, prv.month), "next": "%04d-%02d" % (nxt.year, nxt.month),
                        "pick": pick.isoformat(), "pick_long": d_m_y(pick),
                        "weekdays": [{"initial": DAYS[(wk + i) % 7][0], "name": DAYS[(wk + i) % 7]} for i in range(7)], "weeks": weeks}
    if "--agenda" in opts:
        a, b = spans[-1]
        out["agenda"] = [{"date": d.isoformat(), "heading": heading(d), "items": by_day[d]}
                         for d in sorted(by_day) if a <= d <= b and by_day[d]]
    print(json.dumps(out, ensure_ascii=False, separators=(",", ":")))
    sys.exit(6 if problem else 0)


# ---- Keeping, changing, taking out

NOT_A_DAY = "%s is not a day: write it like 11 December 2026 or 2026-12-11"


def do_save():
    try:
        told_ = json.loads(told())
    except ValueError:
        told_ = None
    if not isinstance(told_, dict):
        fail(2, "usage: takumi calendar save < event.json")
    inp = told_
    events = own_or_fail()

    def said(key):
        return str(inp.get(key) if inp.get(key) is not None else "").strip()

    def day_of(key):
        d = typed_day(said(key))
        if d is None:
            fail(5, NOT_A_DAY % said(key))
        return d

    def time_of(key):
        m = re.fullmatch(r"(\d{1,2}):(\d{2})", said(key))
        if not m or int(m.group(1)) > 23 or int(m.group(2)) > 59:
            fail(5, "%s is not a time: write it like 9:00, 15:30 or 3pm" % said(key))
        return D.time(int(m.group(1)), int(m.group(2)))

    eid = said("id")
    if eid:
        ev = next((e for e in events if e["id"] == eid), None)
        if ev is None:
            fail(4, "Calendar has no such event")
        cur = dict(ev)
    else:
        ev = {"id": new_id(events), "uid": "", "title": "", "allday": False, "start": "", "end": "", "zone": "",
              "place": "", "note": "", "rule": None, "except": [], "changed": [], "alert": None}
        ev["uid"] = ev["id"] + "@takumi"
        cur = None
    if "title" in inp or cur is None:
        ev["title"] = one_line(inp.get("title"))
        if not ev["title"]:
            fail(5, "An event needs a title")
    if "place" in inp:
        ev["place"] = one_line(inp["place"])
    if "note" in inp:
        ev["note"] = some_lines(str(inp["note"] if inp["note"] is not None else "").replace(" ¶ ", "\n").replace("¶", "\n"))

    if cur is None or any(k in inp for k in ("allday", "day", "from", "to", "last", "zone")):
        allday = inp["allday"] is True if "allday" in inp else bool(cur and cur["allday"])
        cs = ce = None
        if cur:
            cs, ce = (pdate(cur["start"]), pdate(cur["end"])) if cur["allday"] else (pdt(cur["start"]), pdt(cur["end"]))
        was_timed = cur is not None and not cur["allday"]
        if said("day"):
            day = day_of("day")
        elif cur:
            day = cs if cur["allday"] else cs.date()
        else:
            fail(5, "Which day? Write it like 11 December 2026 or 2026-12-11")
        last = day_of("last") if said("last") else None
        if last is None and "last" not in inp and cur:      # the last day was not spoken of: it keeps its length
            last = day + ((ce if cur["allday"] else ce.date()) - (cs if cur["allday"] else cs.date()))
            if not allday and "to" in inp:
                last = None
        if allday:
            end = last or day
            if end < day:
                fail(5, "It ends before it starts")
            ev.update(allday=True, start=day.isoformat(), end=end.isoformat(), zone="")
        else:
            if said("from"):
                begins = time_of("from")
            elif was_timed:
                begins = cs.time()
            else:
                fail(5, "When does it start? Write a time like 9:00, 15:30 or 3pm")
            start = D.datetime.combine(day, begins)
            if said("to"):
                end = D.datetime.combine(last or day, time_of("to"))
                if end <= start and last is None:
                    end += ONE_DAY                      # 22:00 to 01:00 ends the next day
                if end < start:
                    fail(5, "It ends before it starts")
            elif was_timed and "to" not in inp:
                end = start + (ce - cs)                 # only the start was moved: it lasts as long as it did
            else:
                end = D.datetime.combine(last, begins) + D.timedelta(hours=1) if last and last > day else start + D.timedelta(hours=1)
            z = said("zone") or (cur["zone"] if was_timed else "") or E.get("CAL_ZONE", "")
            if said("zone") and not zone(z):
                fail(5, "%s is not a time zone this computer knows" % z)
            ev.update(allday=False, start=sdt(start), end=sdt(end), zone=z if zone(z) else "")

    first_day = pdate(ev["start"][:10])
    if "repeat" in inp:
        word = said("repeat")
        shapes = {w: shape for w, _, shape in REPEATS}
        if word == "never":
            ev["rule"] = None
        elif word in shapes:
            kept = (ev.get("rule") or {}).get("until")
            ev["rule"] = {"freq": shapes[word][0], "interval": shapes[word][1]}
            if len(shapes[word]) > 2:
                ev["rule"]["byday"] = list(shapes[word][2])
            if kept:
                ev["rule"]["until"] = kept
        elif word != "custom":
            fail(2, "usage: repeat is never, daily, weekdays, weekly, biweekly, monthly or yearly")
    r = ev.get("rule")
    if "until" in inp and r and "unread" not in r:
        if said("until"):
            r["until"] = day_of("until").isoformat()
        else:
            r.pop("until", None)
    if r and r.get("until") and pdate(r["until"][:10]) < first_day:
        fail(5, "It cannot stop repeating before it starts")
    if "alert" in inp:
        a = inp["alert"]
        if a is None or a is False or str(a).strip() in ("", "none"):
            ev["alert"] = None
        else:
            try:
                ev["alert"] = int(str(a).strip())
                if not 0 <= ev["alert"] <= 40320:
                    raise ValueError
            except ValueError:
                fail(5, "An alert is a number of minutes before, four weeks at most")
    if cur is None:
        events.append(ev)
    write_own(events)
    print(ev["id"])


def do_remove(eid, on):
    events = own_or_fail()
    ev = next((e for e in events if e["id"] == eid), None)
    if ev is None:
        fail(4, "Calendar has no such event")
    if on:
        d = pdate(on)
        if not ev.get("rule"):
            fail(4, "%s does not repeat: take it out whole" % ev["title"])
        if not any(key == on for key, _, _, _ in occurrences(ev, d - 2 * ONE_DAY, d + 2 * ONE_DAY)):
            fail(4, "%s does not come on %s" % (ev["title"], d_m_y(d)))
        ev["except"] = sorted(set(ev.get("except") or []) | {on})
        ev["changed"] = [c for c in ev.get("changed") or [] if c["on"] != on]
        write_own(events)
        print("Taken out of %s: %s" % (d_m_y(d), ev["title"]))
    else:
        events.remove(ev)
        write_own(events)
        print("Taken out of Calendar: %s" % ev["title"])


def do_import(path):
    events = own_or_fail()
    try:
        found, left, _, unknown = read_ics(path)
    except (OSError, ValueError):
        fail(5, "%s is not a calendar file: it has no BEGIN:VCALENDAR" % os.path.basename(path))
    have, added, same = {e.get("uid") for e in events}, 0, 0
    for ev in found:
        if ev["uid"] in have:
            same += 1
            continue
        ev = dict({"id": new_id(events)}, **ev)
        events.append(ev)
        have.add(ev["uid"])
        added += 1
    if added:
        write_own(events)
    print(json.dumps({"added": added, "same": same, "left": left, "zones": unknown}))


def do_check(path):
    try:
        found, left, name, unknown = read_ics(path)
    except (OSError, ValueError):
        fail(5, "not a calendar")
    print(json.dumps({"events": len(found), "left": left, "name": name, "zones": unknown}))


def do_alerts():
    """The next alert of each event that has one: event, its day's key, the moment, and what the reminder says."""
    for ev in own_or_fail():
        if ev.get("alert") is None:
            continue
        best = None
        for a, b in ((-2, 62), (62, 430), (430, 3700)):
            for key, s, _, one in occurrences(ev, TODAY + D.timedelta(days=a), TODAY + D.timedelta(days=b)):
                base = D.datetime.combine(s, D.time(ALLDAY_RINGS // 60), HERE) if one["allday"] else s
                at = int((base - D.timedelta(minutes=ev["alert"])).timestamp())
                if at > NOW and (best is None or at < best[0]):
                    best = (at, key, s, one)
            if best:
                break
        if not best:
            continue
        at, key, s, one = best
        day = s if one["allday"] else s.date()
        n = (day - D.datetime.fromtimestamp(at, HERE).date()).days
        said = "today" if n == 0 else "tomorrow" if n == 1 else "on " + d_m(day)
        if not one["allday"]:
            said = "at " + hm(s) if n == 0 else said + " at " + hm(s)
        print("\t".join([ev["id"], key, str(at), "%s %s" % (one_line(one.get("title") or "No title")[:150], said)]))


# ---- The Palette's rows

def do_rows(query):
    q = " ".join(query.lower().split())
    try:
        around = json.loads(told() or "{}")
    except ValueError:
        around = {}
    try:
        own = load_own()
    except Unreadable:
        own = []
    subs, _ = load_subs()
    spans = {"today": (0, 0, "Nothing today"), "tomorrow": (1, 1, "Nothing tomorrow"),
             "this week": (0, (week_start() + 6 - TODAY.weekday()) % 7, "Nothing more this week"),
             "calendar": (0, 6, "Nothing in the next 7 days"), "agenda": (0, 6, "Nothing in the next 7 days"),
             "events": (0, 6, "Nothing in the next 7 days")}

    def row(it, day, i, score):
        glyph = {"bell": "bell", "clock": "clock", "person": "person"}.get(it["mark"], "calendar")
        sub = "%s · %s" % (heading(day), it["time"]) + (" · " + it["place"] if it["place"] else "") + (" · " + it["calendar"] if it["calendar"] else "")
        return {"id": "calendar:%s:%s:%s" % (it["source"], it["id"], it["day"]), "title": it["title"], "subtitle": sub, "glyph": glyph,
                "kind": "Calendar", "keywords": q + " calendar", "run": ["takumi", "calendar", "open", "month", it["day"]],
                "score": round(score - i * 0.01, 3), "steady": True}

    if q in spans:
        a, b, nothing = spans[q]
        lo, hi = TODAY + D.timedelta(days=a), TODAY + D.timedelta(days=b)
        _, by_day = gather(lo, hi, own, subs, around)
        rows = [row(it, d, 0, 0.95) for d in sorted(by_day) for it in by_day[d]][:6]
        for i, r in enumerate(rows):
            r["score"] = round(0.95 - i * 0.01, 3)
        if not rows:
            rows = [{"id": "calendar:open:" + lo.isoformat(), "title": nothing, "subtitle": "Calendar · Enter to open it", "glyph": "calendar",
                     "kind": "Calendar", "keywords": q + " calendar", "run": ["takumi", "calendar", "open", "month", lo.isoformat()],
                     "score": 0.9, "steady": True}]
    else:
        if len(q) < 3:
            return
        words = q.split()

        def found(title):
            t = title.lower()
            return t.startswith(q) or all((" " + t).find(" " + w) >= 0 for w in words)

        whole, _ = gather(TODAY, TODAY + D.timedelta(days=366), own, subs, {})
        seen, rows = set(), []
        for it in whole:      # the next time each one comes
            if (it["source"], it["id"]) in seen or not found(it["title"]):
                continue
            seen.add((it["source"], it["id"]))
            rows.append(row(it, pdate(it["day"]), len(rows), 0.9))
            if len(rows) == 3:
                break
    for r in rows:
        print(json.dumps(r, ensure_ascii=False, separators=(",", ":")))


def do_sentence(text):
    """An event said in a sentence with a date in it: "Lunch 24 December 1pm", "Flight Dec 20 6:15am to 9am",
    "Holiday 2026-12-24", "Team sync every Monday 10am". Prints the event to save, with the words for its day and
    time; returns 1 when no date or repeat is in it, so the clock's words (Friday, tomorrow 9:30) read it."""
    t = " " + " ".join(str(text).split()) + " "
    low = t.lower()
    day = repeat = again = None
    later = 0
    span = []                                   # the parts of the sentence that were the moment

    def cut(m):
        span.append((m.start(), m.end()))

    m = re.search(r" every (day|weekday|week|month|year|(mon|tues|wednes|thurs|fri|satur|sun)day)(?= )", low)
    if m:
        word = m.group(1)
        repeat = {"day": "daily", "weekday": "weekdays", "week": "weekly", "month": "monthly", "year": "yearly"}.get(word, "weekly")
        again = "every " + (word.capitalize() if m.group(2) else word)
        if m.group(2):
            want = [d.lower() for d in DAYS].index(word)
            day = TODAY + D.timedelta(days=(want - TODAY.weekday()) % 7)
        elif word == "weekday":                 # from today, or from Monday when today is in the weekend
            day = TODAY + D.timedelta(days=max(0, 7 - TODAY.weekday()) if TODAY.weekday() > 4 else 0)
        cut(m)
    month = r"[a-z]{3,}\.?"
    for pat in (r" (?:on )?(\d{4}-\d{1,2}-\d{1,2})(?= )",
                r" (?:on )?(\d{1,2}(?:st|nd|rd|th)? " + month + r"(?:,? \d{4})?)(?= )",
                r" (?:on )?(" + month + r" \d{1,2}(?:st|nd|rd|th)?(?:,? \d{4})?)(?= )",
                r" (?:on )?(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?(?= )"):
        if day is not None and repeat is None:
            break
        for m in re.finditer(pat, low):
            if m.lastindex and m.lastindex >= 2:            # 24/12, 24/12/2026: the day first, unless it cannot be
                a, b, y = int(m.group(1)), int(m.group(2)), m.group(3)
                dd, mm = (b, a) if b > 12 else (a, b)
                y = int(y) + (2000 if y and len(y) == 2 else 0) if y else None
                try:
                    found = D.date(y, mm, dd) if y else typed_day("%d %s" % (dd, MONTHS[mm - 1]))
                except (ValueError, IndexError):
                    found = None
            else:
                found = typed_day(m.group(1))
            if found:
                day = found
                cut(m)
                break
        if day is not None:
            break
    # "Dentist today 10am to 10:30", "Review friday 9:00-11:00", "Call 3 to 4pm": a stretch of time on a day said by
    # its word, or on no day at all, is read here too: the clock's words know one moment, never an end.
    hour = r"\d{1,2}(?:[:.h]\d{2})? ?(?:am|pm)?"
    if day is None:
        two = re.search(r" (?:from |at )?(%s) ?(?:-|–|to|until|till) ?(%s)(?= )" % (hour, hour), low)
        if two and re.search(r"\d ?(?:am|pm)|\d[:.h]\d", two.group(0)):
            m = re.search(r" (?:on )?(today|tomorrow|(next )?(mon|tue|tues|wed|weds|wednes|thu|thur|thurs|fri|sat|satur|sun)(?:day)?)(?= )", low)
            if m and m.group(3):
                want = [d[:3].lower() for d in DAYS].index(m.group(3)[:3])
                ahead = (want - TODAY.weekday()) % 7
                day = TODAY + D.timedelta(days=7 if ahead == 0 and m.group(2) else ahead)
            else:
                day = TODAY + D.timedelta(days=1 if m and m.group(1) == "tomorrow" else 0)
            if m:
                cut(m)
            later = 1 if not m else 7 if m.group(3) else 0     # begun already today: tomorrow, or that day next week
    if day is None:
        # A date that is no day ("31 February", "2026-13-01") is said, never read as today's.
        mon = r"(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*"
        m = re.search(r" (\d{4}-\d{1,2}-\d{1,2}|\d{1,2}(?:st|nd|rd|th)? " + mon + r"|" + mon + r" \d{1,2}(?:st|nd|rd|th)?)(?= )", low)
        if m:
            print(t[m.start(1):m.end(1)])
            return 5
        return 1

    def clock(h, mi, ap):
        h, mi = int(h), int(mi or 0)
        if ap == "pm" and h < 12:
            h += 12
        if ap == "am" and h == 12:
            h = 0
        return h, mi

    rest = list(low)
    for a, b in span:
        rest[a:b] = " " * (b - a)
    rest = "".join(rest)
    tm = r"(\d{1,2})(?:[:.h](\d{2}))? ?(am|pm)?"
    frm = to = None
    m = re.search(r" (?:from |at )?" + tm + r" ?(?:-|–|to|until|till) ?" + tm + r"(?= )", rest)
    if m and (m.group(2) or m.group(3) or m.group(5) or m.group(6)):
        ap1, ap2 = m.group(3), m.group(6)
        if not ap1 and ap2 and int(m.group(1)) <= int(m.group(4)) and int(m.group(1)) != 12:
            ap1 = ap2
        frm, to = clock(m.group(1), m.group(2), ap1), clock(m.group(4), m.group(5), ap2)
        cut(m)
    else:
        m = re.search(r" (?:at )?(?:(\d{1,2})[:.h](\d{2}) ?(am|pm)?|(\d{1,2}) ?(am|pm)|(noon|midday|midnight))(?= )", rest)
        if not m:
            m = re.search(r" at (\d{1,2})()()()()()(?= )", rest)
        if m:
            if m.group(6):
                frm = (0, 0) if m.group(6) == "midnight" else (12, 0)
            elif m.group(4):
                frm = clock(m.group(4), 0, m.group(5))
            else:
                h = int(m.group(1))
                frm = clock(h, m.group(2), m.group(3) or ("pm" if 1 <= h <= 7 and not m.group(2) else None))
            cut(m)
    if any(h > 23 or mi > 59 for h, mi in [x for x in (frm, to) if x]):
        return 1
    if later and day == TODAY and frm and D.datetime.combine(day, D.time(*frm)).replace(tzinfo=HERE).timestamp() <= NOW:
        day += D.timedelta(days=later)
    keep = list(t)
    for a, b in span:
        keep[a:b] = " " * (b - a)
    title = " ".join("".join(keep).split())
    title = re.sub(r"^(?:on|at|from)\s+|\s+(?:on|at|from)$", "", title, flags=re.I).strip()
    long = "%s %d %s" % (DAYS[day.weekday()], day.day, MONTHS[day.month - 1]) + ("" if day.year == TODAY.year else " %d" % day.year)
    ev = {"title": title, "day": day.isoformat(), "allday": frm is None, "long": long}
    if frm:
        ev["from"] = "%02d:%02d" % frm
        ev["time"] = hm(D.datetime.combine(day, D.time(*frm)))
    if to:
        ev["to"] = "%02d:%02d" % to
        ev["until"] = hm(D.datetime.combine(day, D.time(*to)))
    if repeat:
        ev["repeat"] = repeat
        ev["again"] = again
    print(json.dumps(ev))
    return 0


def main(argv):
    verb, rest = (argv[0] if argv else ""), argv[1:]
    if verb == "list":
        do_list(rest)
    elif verb == "save":
        do_save()
    elif verb == "remove" and rest:
        do_remove(rest[0], rest[1] if len(rest) > 1 else "")
    elif verb == "import" and rest:
        do_import(rest[0])
    elif verb == "export":
        do_export()
    elif verb == "check" and rest:
        do_check(rest[0])
    elif verb == "alerts":
        do_alerts()
    elif verb == "rows":
        do_rows(rest[0] if rest else "")
    elif verb == "sentence":
        sys.exit(do_sentence(" ".join(rest)))
    else:
        fail(2, "usage: calendar_engine list|save|remove|import|export|check|alerts|rows")


main(sys.argv[1:])
PY
}
