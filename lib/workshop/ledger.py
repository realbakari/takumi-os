#!/usr/bin/env python3
"""takumi agent ledger: what every agent on this computer did, read from what each keeps itself (docs/development.md, "The
ledger"): the coding agents (agents/ledger.tsv), Ask and your routines (intent/transcript.jsonl) and Hands (hands/*.jsonl);
and who is at work now, also one that tells Takumi nothing. It only reads, and nothing it reads leaves this computer.

At a terminal the work is in groups, one for each stretch an agent worked in a place; in a pipe it is a line a thing."""
import argparse, json, os, re, shutil, sys, time, unicodedata
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import HOME, NAMES, RUN, events, plain, read, stat

STATE = HOME / ".local/state/takumi"
CALLED = {**NAMES, "ask": "Ask", "hands": "Hands", "routine": "Routines", "takumi": "Takumi", "mcp": "Another agent"}
REST = 1800            # seconds without a thing done: what comes after is another stretch of work
SHOWN, GROUPS = 6, 8   # of a stretch, and stretches, before --full
WIDE = 110             # no line is wider, on however wide a terminal
FILES = {"write": "wrote", "edit": "changed", "multiedit": "changed", "notebookedit": "changed", "delete": "removed"}

# --- Words, in your language: the English sentence is the key (lib/words.sh) ---
BOOK = read(os.environ["TAKUMI_CATALOGUE"]) if os.environ.get("TAKUMI_CATALOGUE") else None
FEW = os.environ.get("TAKUMI_LANGUAGE_NOW", "")[:2]
def say(sentence, **kw):
    got = (BOOK or {}).get(sentence)
    return re.sub(r"\{(\w+)\}", lambda m: str(kw.get(m[1], m[0])), got if isinstance(got, str) and got else sentence)
def count(n, one, other):
    got = (BOOK or {}).get(other)
    if isinstance(got, dict): return str(got.get("one" if (n < 2 if FEW == "fr" else n == 1) else "other") or got.get("other") or other).replace("{n}", str(n))
    if isinstance(got, str) and got: return got.replace("{n}", str(n))
    return (one if n == 1 else other).replace("{n}", str(n))

# --- What was done, each thing alike: {time, agent, dir, kind, what, outcome, undo, stays, back, run, bad} ---
def thing(t, agent, kind, what, outcome="", undo="", stays="", dir="", back="", run="", bad=False):
    return {"time": t, "agent": agent, "dir": dir, "kind": kind, "what": plain(what, 400), "outcome": plain(outcome),
            "undo": undo, "stays": plain(stays), "back": back, "run": run, "bad": bad}
def failed(status): return isinstance(status, int) and status != 0
def lines(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for l in f:
                try: e = json.loads(l)
                except (ValueError, RecursionError): continue
                if isinstance(e, dict): yield e
    except OSError: return

def coding(since):
    out, gone = [], set()
    try: rows = (STATE / "agents/ledger.tsv").read_text(encoding="utf-8", errors="replace").split("\n")
    except OSError: return out
    for r in rows:
        c = r.split("\t")
        if len(c) < 6 or not c[0].isdigit() or int(c[0]) < since: continue
        t, agent, dir, kind, what, outcome, undo, stays = (c + ["", ""])[:8]
        if kind == "undone" and outcome == "put back": gone.add(undo)
        exit_ = re.search(r"exit (\d+)", outcome)
        bad = outcome in ("did not work", "refused by you", "not answered") or bool(exit_ and exit_[1] != "0")
        out.append(thing(int(t), agent, kind, what, outcome, undo, stays, dir, bad=bad))
    for e in out:
        if e["kind"] != "takumi": continue
        if f"{e['time']}|{e['what']}" in gone: e["outcome"] = "put back"
        elif e["undo"].startswith("takumi "): e["back"] = f"takumi agent undo {e['time']}"
    return out

def moment(at):
    try: return time.strptime(str(at), "%Y-%m-%dT%H:%M:%SZ")
    except ValueError: return None
def asked(since):
    """Ask, and the routines you made of it: a run is one id. What it ran for a coding agent is in that one's own lines."""
    import calendar
    runs = {}
    for e in lines(STATE / "intent/transcript.jsonl"):
        at, ident = moment(e.get("at")), str(e.get("id") or "")
        if at and ident and not ident.startswith("mcp-") and e.get("via") != "mcp": runs.setdefault(ident, []).append((calendar.timegm(at), e))
    out = []
    for ident, es in runs.items():
        gone = [e.get("undone") for _, e in es if e.get("undone") and e.get("status") == 0]
        who = "routine" if any(e.get("via") == "routine" for _, e in es) else "ask"
        for t, e in es:
            if t < since: continue
            put = lambda kind, what, outcome="", **kw: out.append(thing(t, who, kind, what, outcome, run=ident, **kw))
            if e.get("request"): put("asked", e["request"])
            elif e.get("routine"): put("asked", e["routine"], "on its own" if e.get("scheduled") else "")
            elif e.get("ran"):
                undo = str(e.get("undo") or "")
                back = e["ran"] in gone
                put("takumi", e["ran"], "put back" if back else "allowed by you" if e.get("approved") and not failed(e.get("status")) else f"exit {e['status']}" if failed(e.get("status")) else "",
                    undo=undo, stays=str(e.get("stays") or ""), bad=failed(e.get("status")),
                    back="" if back or not undo.startswith("takumi ") or failed(e.get("status")) else f"takumi intent undo {ident}")
            elif e.get("undone"): put("undone", e["undone"], "put back" if not failed(e.get("status")) else f"not put back, exit {e.get('status')}", bad=failed(e.get("status")))
            elif e.get("asked") and e.get("approved") is False: put("question", ", ".join(map(str, e["asked"])) if isinstance(e["asked"], list) else e["asked"], "refused by you", bad=True)
            elif e.get("asked") and e.get("waiting"): put("question", ", ".join(map(str, e["asked"])), "waits for you")
            elif e.get("stopped"): put("end", e["stopped"], "stopped", bad=True)
    return out

def hands(since):
    out = []
    for f in sorted((STATE / "hands").glob("*.jsonl")):
        try:
            if f.stat().st_mtime < since: continue
        except OSError: continue
        es = [e for e in lines(f) if type(e.get("t")) in (int, float)]
        gone = {str(e["undone"]) for e in es if "undone" in e}
        for e in es:
            t = e["t"]
            if t < since: continue
            put = lambda kind, what, outcome="", **kw: out.append(thing(t, "hands", kind, what, outcome, run=f.stem, **kw))
            if e.get("said"): put("asked", e["said"])
            elif e.get("act"):
                undo, back, bad = str(e.get("undo") or ""), str(t) in gone, failed(e.get("status"))
                line = e.get("kind") == "command"
                put("takumi" if line else "act", e.get("ran") or e["act"] if line else re.sub(r"^Hands ", "", str(e["act"])), "put back" if back else f"exit {e['status']}" if bad else "",
                    undo=undo, stays=str(e.get("stays") or ""), bad=bad, dir="", back=f"takumi hands undo {t}" if undo.startswith("takumi ") and not back and not bad else "")
            elif e.get("asked"): put("question", e["asked"], {"yes": "allowed by you", "no": "refused by you", "timeout": "not answered"}.get(str(e.get("answer")), str(e.get("answer") or "")), bad=e.get("answer") in ("no", "timeout"))
            elif e.get("refused"): put("question", e["refused"], "refused by Takumi", bad=True)
            elif e.get("fault"): put("end", str(e["fault"]), "something went wrong", bad=True)
    return out

def everything(since): return sorted(coding(since) + asked(since) + hands(since), key=lambda e: e["time"])

# --- Who is at work now ---
def alive():
    """[{agent, dir, state, since, doing}]: each coding agent, whether Takumi opened it or not, and Hands."""
    from watch import Watch
    from discovery import Discovery
    cards = [s for s in Watch().cards() if not s["over"]]
    more, _ = Discovery().sessions(cards)
    out = []
    for s in cards + more:
        doing = ""
        for e in reversed(events(s["session"]) if s in cards else []):
            if e.get("k") in ("ask", "run"): doing = str(e.get("what") or ""); break
            if e.get("k") == "file": doing = os.path.basename(str(e.get("path") or "")); break
            if e.get("k") in ("turn", "idle", "end"): doing = str(e.get("goal") or "") if e["k"] == "turn" else ""; break
        out.append({"agent": s["agent"], "dir": s["dir"], "state": "silent" if s.get("observed") else s["state"], "since": int(s["changed"]), "doing": plain(doing, 160), "pid": s["pid"]})
    h = read(RUN / "hands/state.json")
    try: pid = int((RUN / "hands/pid").read_text())
    except (OSError, ValueError): pid = 0
    if isinstance(h, dict) and h.get("on") and pid and stat(pid):
        mode = str(h.get("mode") or "")
        try: since = int((RUN / "hands/state.json").stat().st_mtime)
        except OSError: since = int(time.time())
        out.append({"agent": "hands", "dir": "", "state": {"asking": "waiting", "paused": "waiting", "listening": "idle", "starting": "idle"}.get(mode, "working"), "since": since,
                    "doing": plain(h.get("words"), 160) if mode not in ("listening", "starting") else "", "pid": pid})
    return sorted(out, key=lambda s: ({"waiting": 0, "working": 1}.get(s["state"], 2), -s["since"]))

# --- How it is shown ---
COLOUR = False
def ink(s, *codes): return f"\x1b[{';'.join(codes)}m{s}\x1b[0m" if COLOUR and s else s
DIM, STRONG, HERE, WAITS, FAILS = ("2",), ("1",), ("34",), ("33",), ("31",)     # the terminal's own colours, so a theme's
def width(s): return sum(0 if unicodedata.combining(c) else 2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)
def fit(s, most):
    if width(s) <= most: return s
    out, w = "", 0
    for c in s:
        w += width(c)
        if w > most - 1: break
        out += c
    return out.rstrip() + "…"
def tell(s, cols, indent=0, *codes):
    """A sentence, over as many lines as it needs."""
    line = ""
    for x in s.split(" "):
        if line and width(line) + 1 + width(x) > cols - indent: print(" " * indent + ink(line, *codes)); line = x
        else: line = f"{line} {x}" if line else x
    print(" " * indent + ink(line, *codes))
def pad(s, to): return s + " " * max(0, to - width(s))
def clock(t):
    d = time.localtime(t)
    return time.strftime("%H:%M", d) if os.environ.get("TAKUMI_CLOCK") != "12h" else f"{d.tm_hour % 12 or 12}:{d.tm_min:02} {'AM' if d.tm_hour < 12 else 'PM'}".rjust(8)
def place(d): return "~" + d[len(str(HOME)):] if d == str(HOME) or d.startswith(str(HOME) + "/") else d
def long(s):
    s = int(max(0, s))
    return f"{s} s" if s < 60 else f"{s // 60} min" if s < 3600 else f"{s // 3600} h {s % 3600 // 60} min" if s < 86400 else count(s // 86400, "{n} day", "{n} days")
def day(t):
    import datetime
    d, today = datetime.date.fromtimestamp(t), datetime.date.today()
    if d == today: return say("Today")
    if d == today - datetime.timedelta(days=1): return say("Yesterday")
    return d.isoformat()

def split(e):
    """(what sort of thing, what it is) of one thing done."""
    k, w = e["kind"], e["what"]
    if k == "tool":
        verb, _, rest = w.partition(": ")
        if verb == "ran": return "ran", rest
        rest = rest or w
        base = e["dir"].rstrip("/") + "/"
        return FILES.get(verb, "changed"), rest[len(base):] if len(base) > 1 and rest.startswith(base) else place(rest)
    if k == "takumi" and e["outcome"] in ("refused by you", "not answered", "needs your approval"): return "wanted", w      # it never ran
    if k == "asked" and e["agent"] == "routine": return "began", w
    return {"takumi": "ran", "turn": "turn", "back": "turned back", "undone": "put back", "asked": "asked", "act": "did", "question": "wanted", "end": "ended"}.get(k, k), w
def verb(v):
    return {"ran": say("ran"), "wrote": say("wrote"), "changed": say("changed"), "removed": say("removed"), "turned back": say("turned back"), "put back": say("put back"),
            "asked": say("you asked"), "began": say("began"), "did": say("did"), "wanted": say("wanted to"), "ended": say("ended")}.get(v, v)
def outcome(o):
    m = re.fullmatch(r"(?:ran, )?exit (\d+)", o)
    if m: return "" if m[1] == "0" else say("did not work ({code})", code=m[1])
    return {"did not work": say("did not work"), "refused by you": say("you said no"), "allowed by you": say("you said yes"), "not answered": say("nobody answered"), "put back": say("put back"),
            "refused by Takumi": say("Takumi said no"), "needs your approval": say("needs your yes"), "waits for you": say("waits for you"), "on its own": say("on its own"),
            "stopped": say("stopped"), "something went wrong": say("something went wrong")}.get(o, o)

def kept(e, a):
    v, w = split(e)
    if a.agent and e["agent"] != a.agent: return False
    if a.folder and not (e["dir"] == a.folder or e["dir"].startswith(a.folder.rstrip("/") + "/")): return False
    if a.find and not all(x in f"{w} {e['dir']} {e['outcome']}".lower() for x in a.find.lower().split()): return False
    return {None: True, "commands": e["kind"] in ("tool", "takumi") and v == "ran", "files": v in ("wrote", "changed", "removed"), "asked": e["kind"] == "asked", "takumi": e["kind"] == "takumi",
            "problems": e["bad"], "undo": bool(e["back"])}[a.only]

def flat(e, colour=True):
    """One thing in one line, for a pipe, --time and --follow."""
    o, u = e["outcome"], e["undo"]
    end = "  · cannot be taken back" if u == "never" else "  · undo cannot put it back" if u == "hand" else f"  · {e['back']} puts it back{' in part' if e['stays'] else ''}" if e["back"] else ""
    if end and e["stays"]: end += ": " + e["stays"]
    v, w = split(e)
    if COLOUR: w = f"{verb(v)}  {w}"
    elif e["kind"] == "tool": w = f"{v}: {w}"
    elif e["kind"] == "asked": w = f"was asked: {w}"
    elif e["kind"] == "question": w = f"wanted to: {w}"
    who = pad(CALLED.get(e["agent"], e["agent"]), 11)
    if not COLOUR: return f"{clock(e['time'])}  {who} {w}{'  · ' + o if o else ''}{end}"
    cols = min(WIDE, max(40, shutil.get_terminal_size().columns)) - 1
    tail = outcome(o)
    room = cols - 14 - width(clock(e["time"])) - (width(tail) + 2 if tail else 0)
    shown = ink("  " + tail, *(FAILS if e["bad"] else DIM)) if tail else ""
    # Too narrow for one line: who, and what came of it, over what it was.
    if room < 24: return f"{ink(clock(e['time']), *DIM)}  {ink(who.rstrip(), *STRONG)}{shown}\n  {fit(w, cols - 2)}"
    return f"{ink(clock(e['time']), *DIM)}  {ink(who, *STRONG)} {fit(w, room)}{shown}"

def stretches(es):
    """What was done, in stretches: one agent in one place, until it rested for half an hour or another day began."""
    out, at = [], {}
    for e in es:
        key = (e["agent"], e["dir"] if e["agent"] in NAMES or e["agent"] == "mcp" else "")
        g = at.get(key)
        if not g or e["time"] - g[-1]["time"] > REST or day(e["time"]) != day(g[-1]["time"]): g = at[key] = []; out.append(g)
        g.append(e)
    return sorted(out, key=lambda g: g[-1]["time"])
def tally(es):
    v = [split(e) for e in es]
    ran, files = sum(x == "ran" for x, _ in v), len({w for x, w in v if x in ("wrote", "changed", "removed")})
    did, asks, bad = sum(x == "did" for x, _ in v), sum(x == "asked" for x, _ in v), sum(e["bad"] for e in es)
    return ([count(asks, "{n} request", "{n} requests")] if asks else []) + ([count(ran, "{n} command", "{n} commands")] if ran else []) \
        + ([count(files, "{n} file", "{n} files")] if files else []) + ([count(did, "{n} act", "{n} acts")] if did else []), \
        count(bad, "{n} did not go through", "{n} did not go through") if bad else ""

def show(g, full, cols):
    first, last = g[0], g[-1]
    parts, bad = tally(g)
    name, where = CALLED.get(first["agent"], first["agent"]), place(first["dir"]) if first["agent"] in NAMES or first["agent"] == "mcp" else ""
    when = clock(first["time"]).strip() + ("–" + clock(last["time"]).strip() if clock(first["time"]) != clock(last["time"]) else "")
    where = fit(where, max(8, cols - width(name) - width(when) - 6))
    gap = max(2, cols - width(name) - width(where) - (2 if where else 0) - width(when))
    print(ink(name, *STRONG) + (("  " + ink(where, *DIM)) if where else "") + " " * gap + ink(when, *DIM))
    if parts and bad and width(" · ".join(parts + [bad])) > cols - 2: tell(" · ".join(parts), cols, 2, *DIM); tell(bad, cols, 2, *FAILS)
    elif parts or bad: print("  " + ink(" · ".join(parts), *DIM) + ((ink(" · ", *DIM) if parts else "") + ink(bad, *FAILS) if bad else ""))
    # A snapshot of the folder is Takumi's work, not the agent's; the same thing over again is one line.
    rows = []
    for e in g:
        v, w = split(e)
        if v == "turn": continue
        same = next((r for r in reversed(rows[-6:]) if r[1:3] == [v, w] and v in ("wrote", "changed") or r is rows[-1] and r[1:3] == [v, w] and r[3]["outcome"] == e["outcome"]), None)
        if same: same[0], same[3], same[4] = e["time"], e, same[4] + 1
        else: rows.append([e["time"], v, w, e, 1])
    # The last of it, and before that only what went wrong: a fold never hides a failure it counts.
    old = 0 if full or len(rows) <= SHOWN + 1 else len(rows) - SHOWN
    shown = [r for i, r in enumerate(rows) if i >= old or r[3]["bad"]]
    w1, at = max((width(verb(r[1])) for r in shown), default=0), 0
    for r in shown:
        t, v, w, e, n = r
        here = next(i for i, x in enumerate(rows) if x is r)
        if here > at: print("  " + ink("⋮ " + count(here - at, "{n} more", "{n} more"), *DIM))
        at = here + 1
        tail = ("×" + str(n) if n > 1 else "", outcome(e["outcome"]) if e["kind"] != "undone" or e["bad"] else "")
        tail = "  ".join(x for x in tail if x)
        room = cols - width(clock(t)) - w1 - 6 - (width(tail) + 2 if tail else 0)
        # Too narrow for what came of it beside it: that goes under it.
        under = bool(tail) and room < 16
        if under: room += width(tail) + 2
        said = fit(w, max(4, room))
        print(f"  {ink(clock(t), *DIM)}  {ink(pad(verb(v), w1), *DIM)}  {said}" + (ink("  " + tail, *(FAILS if e["bad"] else DIM)) if tail and not under else ""))
        if under: tell(tail, cols, 4, *(FAILS if e["bad"] else DIM))
        if full and (e["back"] or e["undo"] in ("never", "hand")):
            gone = {"never": say("Cannot be taken back"), "hand": say("Undo cannot put it back")}.get(e["undo"]) or say("Put it back: {command}", command=e["back"])
            tell(gone + (f" · {e['stays']}" if e["stays"] else ""), cols, min(width(clock(t)) + w1 + 6, cols // 4), *DIM)

STATES = {"working": ("●", HERE), "waiting": ("◆", WAITS), "idle": ("○", DIM), "silent": ("○", DIM)}
def now(cols):
    live = alive()
    print(ink(say("At work now"), *STRONG))
    if not live: print("  " + ink(say("No agent is running"), *DIM)); return
    w1 = max(width(CALLED.get(s["agent"], s["agent"])) for s in live); most = min(34, max(10, cols - w1 - 28))
    w2 = max(width(fit(place(s["dir"]), most)) for s in live)
    for s in live:
        mark, c = STATES.get(s["state"], STATES["idle"])
        word = {"working": say("working"), "waiting": say("waits for you"), "idle": say("listening") if s["agent"] == "hands" else say("done for now")}.get(s["state"], say("is running"))
        if s["state"] == "silent": more = say("tells Takumi nothing: takumi agent connect {agent}", agent=s["agent"]) if s["agent"] != "opencode" else say("tells Takumi nothing")
        else: more = s["doing"]
        head = f"  {ink(mark, *c)} {pad(CALLED.get(s['agent'], s['agent']), w1)}  " + (ink(pad(fit(place(s["dir"]), most), w2), *DIM) + "  " if w2 else "")
        used = 4 + w1 + 2 + (w2 + 2 if w2 else 0); state = f"{word} {long(time.time() - s['since'])}" if s["state"] != "silent" else word
        room = cols - used - width(state) - 2
        if room < -2: print(head.rstrip()); head = "    "
        print(head + ink(state, *(c if s["state"] == "waiting" else DIM)) + ("  " + fit(more, room) if more and room > 12 else ""))
        if more and room <= 12: print("    " + ink(fit(more, cols - 4), *DIM))

def page(es, a, title):
    cols = min(WIDE, max(40, shutil.get_terminal_size().columns)) - 1
    groups = stretches(es)
    hidden = 0 if a.full or a.time else max(0, len(groups) - GROUPS)
    last = ""
    if hidden: tell("⋮ " + count(hidden, "{n} earlier stretch of work: --full shows it", "{n} earlier stretches of work: --full shows them"), cols, 0, *DIM); print()
    if a.time:
        for e in es:
            if e["kind"] == "turn": continue
            if day(e["time"]) != last and a.many: last = day(e["time"]); print(ink(last, *STRONG))
            print(flat(e))
        print()
    else:
        for g in groups[hidden:]:
            if a.many and day(g[0]["time"]) != last: last = day(g[0]["time"]); print(ink("── " + last + " " + "─" * max(0, cols - width(last) - 4), *DIM) + "\n")
            show(g, a.full, cols); print()
    # What a person looks for first is last, beside the prompt: who is at work, and all of it in a line.
    if not a.narrow: now(cols); print()
    parts, bad = tally(es)
    who = len({e["agent"] for e in es} - {"takumi"})
    line = " · ".join(([count(who, "{n} agent", "{n} agents")] if who else []) + parts)
    line = line or say("nothing done")
    if width(title + line + bad) + 5 <= cols: print(ink(title, *STRONG) + "  " + line + (" · " + ink(bad, *FAILS) if bad else ""))
    else:
        print(ink(title, *STRONG)); tell(line, cols)
        if bad: tell(bad, cols, 0, *FAILS)
    backs = [e for e in es if e["back"]]
    if backs and a.only != "undo": tell(count(len(backs), "{n} change can be put back: takumi agent ledger --only undo --full", "{n} changes can be put back: takumi agent ledger --only undo --full"), cols, 0, *DIM)

def follow(a, since):
    seen = {}
    es = [e for e in everything(since) if e["kind"] != "turn" and kept(e, a)]
    key = lambda e: (e["time"], e["agent"], e["kind"], e["what"])
    for e in es: seen[key(e)] = seen.get(key(e), 0) + 1
    for e in es[-10:]: print(flat(e))
    if COLOUR: print(ink(say("Each new thing shows here as it is done. Ctrl+C ends."), *DIM))
    sys.stdout.flush()
    stamp = lambda: [(f, os.stat(f).st_size) for f in [STATE / "agents/ledger.tsv", STATE / "intent/transcript.jsonl", *(STATE / "hands").glob("*.jsonl")] if f.exists()]
    was = None
    while True:
        try: at = stamp()
        except OSError: at = None
        if at != was:
            was, have = at, {}
            for e in everything(since):
                if e["kind"] == "turn" or not kept(e, a): continue
                k = key(e); have[k] = have.get(k, 0) + 1
                if have[k] > seen.get(k, 0): seen[k] = have[k]; print(flat(e), flush=True)
        time.sleep(1)

class Reads(argparse.ArgumentParser):
    def error(self, _): print(os.environ.get("TAKUMI_USAGE", "usage: takumi agent ledger"), file=sys.stderr); sys.exit(2)
def main():
    global COLOUR
    p = Reads(add_help=False, allow_abbrev=False)
    p.add_argument("when", nargs="?", default=None); p.add_argument("--agent", default=""); p.add_argument("--in", dest="folder", default=""); p.add_argument("--find", default="")
    p.add_argument("--only", choices=["commands", "files", "asked", "problems", "undo", "takumi"])
    for x in ("json", "time", "full", "follow"): p.add_argument("--" + x, action="store_true")
    a = p.parse_args()
    if a.folder: a.folder = os.path.abspath(os.path.expanduser(a.folder))
    a.agent = {v.lower(): k for k, v in CALLED.items()}.get(a.agent.lower(), a.agent.lower())
    today = time.localtime(); dawn = lambda back=0: time.mktime((today.tm_year, today.tm_mon, today.tm_mday - back, 0, 0, 0, 0, 0, -1))
    until, when = float("inf"), a.when or "today"
    if when == "today": since, title = dawn(), say("Today")
    elif when == "yesterday": since, until, title = dawn(1), dawn(), say("Yesterday")
    elif when == "week": since, title = dawn(6), say("The last seven days")
    elif when == "all": since, title = 0, say("All that is kept")
    elif when == "now": since, title = 0, ""
    else:
        try: d = time.strptime(when, "%Y-%m-%d"); since, until, title = time.mktime((*d[:3], 0, 0, 0, 0, 0, -1)), time.mktime((d[0], d[1], d[2] + 1, 0, 0, 0, 0, 0, -1)), when
        except (ValueError, OverflowError): p.error("")
    a.many, a.narrow = when in ("week", "all"), bool(a.agent or a.folder or a.find or a.only or when not in ("today", "week", "all"))
    tty = sys.stdout.isatty()
    COLOUR = tty and not os.environ.get("NO_COLOR") and os.environ.get("TERM") != "dumb"
    if when == "now":
        if a.json: print(json.dumps(alive(), ensure_ascii=False)); return
        now(min(WIDE, max(40, shutil.get_terminal_size().columns)) - 1); return
    if a.follow: follow(a, since); return
    es = [e for e in everything(since) if e["time"] < until and kept(e, a)]
    if a.json: print(json.dumps(es, ensure_ascii=False)); return
    if tty and (es or not a.narrow): page(es, a, title); return
    if not es:
        print(say("Nothing here fits that") if a.agent or a.folder or a.find or a.only else say("No agent has done anything here today") if when == "today" else say("No agent has done anything here yet") if when == "all" else say("No agent did anything here then")); return
    for e in es: print(flat(e))

if __name__ == "__main__":
    try: main(); sys.stdout.flush()
    except KeyboardInterrupt: sys.exit(0)
    except BrokenPipeError: os._exit(0)
