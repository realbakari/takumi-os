#!/usr/bin/env python3
"""takumi workshop watch: what every coding agent on this computer is doing, for the window (docs/workshop.md). A line of
JSON each time something is so: "agents" (each one, whole), "ev" (new events of one), "world" (a project's folders),
"out" (what is outside the projects, whole) and "now" (all of it has been said once). It only reads, and ends when the
window that reads it does."""
import fcntl, json, os, select, stat as S, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import AGENTS, HOME, NAMES, RUN, SECRET, read, stat
from changes import change, compare
from discovery import Discovery
import outside

LOOK, FOLDERS, OUTSIDE = .5, 4, 4          # seconds between looks at the records, the projects, the rest
LAND = 11                                  # folders a world is drawn with
HEAVY = {".git", "node_modules", ".venv", "venv", "target", "dist", "build", "__pycache__", ".next", ".cache"}

def say(**what):
    try: print(json.dumps(what, ensure_ascii=False, separators=(",", ":")), flush=True)
    except BrokenPipeError: os._exit(0)
def git(root, *a, raw=False):
    """git on a project, never waiting for a lock and never writing its index."""
    try: got = subprocess.run(["git", "--no-optional-locks", "-C", root, "-c", "core.quotepath=false", "-c", "core.fsmonitor=false", *a], capture_output=True, timeout=20)
    except (OSError, subprocess.SubprocessError): return None
    return (got.stdout if raw else got.stdout.decode("utf-8", "replace")) if got.returncode == 0 else None

def preview(root, rel, entry):
    """Only the small regular file we saw. An edit can replace it between lstat and open."""
    if entry is None or not S.S_ISREG(entry.st_mode) or entry.st_size > 262144 or SECRET.search(rel):
        return None
    # Git can still report tracked children of a folder replaced by a
    # shortcut. Open each component from its parent and never cross a link.
    parts = rel.split("/")
    if any(part in ("", ".", "..") for part in parts): return None
    folder = None
    try:
        flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
        folder = os.open(root, flags | os.O_DIRECTORY)
        for part in parts[:-1]:
            child = os.open(part, flags | os.O_DIRECTORY, dir_fd=folder)
            os.close(folder)
            folder = child
        with os.fdopen(os.open(parts[-1], flags, dir_fd=folder), "rb") as f:
            now = os.fstat(f.fileno())
            if not S.S_ISREG(now.st_mode) or not os.path.samestat(entry, now): return None
            data = f.read(262145)
            if len(data) <= 262144: return data.decode("utf-8")
    except (OSError, UnicodeDecodeError): pass
    finally:
        if folder is not None: os.close(folder)
    return None

class Project:
    def __init__(self, root):
        self.root, self.name = root, os.path.basename(root) or root
        self.git = os.path.exists(os.path.join(root, ".git"))
        self.seen, self.texts, self.next, self.land = {}, {}, 0, []
    def files(self):
        if self.git:
            got = git(self.root, "ls-files", "-z", "--cached", "--others", "--exclude-standard")
            return [f for f in (got or "").split("\0") if f]
        out = []
        for d, dirs, names in os.walk(self.root):
            dirs[:] = [x for x in dirs if x not in HEAVY and not x.startswith(".")]
            out += [os.path.relpath(os.path.join(d, n), self.root) for n in names]
            if len(out) > 5000: break
        return out
    def map(self):
        """Its folders as land: the largest is opened into its own until there are enough. [[path, files]]; "" is what lies
        at the top. A folder with under a fiftieth of the files stays part of the one it is in."""
        files = self.files(); least = max(2, len(files) / 50)
        groups = {"": files}
        shut = set()
        while len(groups) < LAND:
            top = max((g for g in groups if g not in shut), key=lambda g: len(groups[g]), default=None)
            if top is None or len(groups[top]) < 3: break
            inside = {}
            for f in groups[top]:
                rest = f[len(top) + 1:] if top else f
                inside.setdefault((top + "/" if top else "") + rest.split("/")[0] if "/" in rest else top, []).append(f)
            parts = sorted((k for k in inside if k != top and len(inside[k]) >= least), key=lambda k: -len(inside[k]))[:LAND - len(groups) + 1]
            shut.add(top)
            if not parts: continue
            left = [f for k, v in inside.items() if k not in parts for f in v]
            del groups[top]
            if left: groups[top] = left
            for k in parts: groups[k] = inside[k]
        return sorted(([k, len(v)] for k, v in groups.items()), key=lambda g: (-g[1], g[0]))
    def was(self, rel):
        """The file as it last was, to say what changed in it: as Takumi last read it, else as last committed."""
        if rel in self.texts: return self.texts[rel]
        got = git(self.root, "show", f"HEAD:{rel}", raw=True) if self.git else None
        if got is None: return None
        try: return got.decode("utf-8") if len(got) <= 262144 else None
        except UnicodeDecodeError: return None
    def look(self, since, heard):
        """Files changed that no agent said a word about: [event]. heard: {path: when an agent said so}."""
        begun = time.time(); out = []
        if self.git:
            got = git(self.root, "status", "--porcelain=v1", "-z", "-uall", "--no-renames")
            names = [r[3:] for r in (got or "").split("\0") if len(r) > 3]
        else: names = self.files()
        first = not self.seen
        for rel in names[:3000]:
            path = os.path.join(self.root, rel)
            try: st = os.lstat(path); t = st.st_mtime
            except OSError: st = t = None                                      # it is gone
            if self.seen.get(rel, 0) == t: continue
            self.seen[rel] = t
            when = t if t is not None else begun
            text = preview(self.root, rel, st)
            if when >= since and not (first and t is None) and abs(heard.get(path, 0) - when) > 6 and not any(when - 6 < h < when + 6 for h in (heard.get(path, 0),)):
                old = self.was(rel) if (t is None or text is not None) and not SECRET.search(path) else None
                if t is None: out.append({"t": round(when, 2), **change(path, "gone", 0, len((old or "").splitlines()), [])})
                elif text is None: out.append({"t": round(when, 2), **change(path, "seen", None, None, [])})
                elif old is None: out.append({"t": round(when, 2), **change(path, "new", len(text.splitlines()), 0, ["+" + l for l in text.splitlines()[:14]])})
                else:
                    a, d, rows = compare(old, text)
                    if a or d: out.append({"t": round(when, 2), **change(path, "edit", a, d, rows)})
            if text is not None and len(self.texts) < 400: self.texts[rel] = text
        self.next = time.time() + max(FOLDERS, 30 * (time.time() - begun))     # a huge project is looked at less often
        return out

def timestamp(t):
    return type(t) in (float, int) and 0 <= t < 1e12

def valid_event(e):
    if not isinstance(e, dict) or not timestamp(e.get("t")) or not isinstance(e.get("id", ""), str):
        return False
    kind = e.get("k")
    if kind == "file":
        path = e.get("path")
        return isinstance(path, str) and path.startswith("/") and "\0" not in path
    if kind == "turn": return isinstance(e.get("goal"), str)
    if kind in ("ask", "run"): return isinstance(e.get("what"), str)
    return kind in ("idle", "end")

class Watch:
    def __init__(self):
        self.discovery = Discovery()
        self.at, self.evs, self.projects, self.roots, self.told = {}, {}, {}, {}, {}
        self.temp, self.next_out, self.agents, self.wins, self.won = outside.Temporary(), 0, [], {}, 0
        self.placed, self.asked = {}, set()
    def root(self, path):
        """The project a path is in: the folder with .git above it, inside your home or beside it; "" for none."""
        d = path if os.path.isdir(path) else os.path.dirname(path)
        if d in self.roots: return self.roots[d]
        p, got = d, ""
        while p not in ("/", "//", str(HOME), ""):
            if os.path.exists(os.path.join(p, ".git")): got = p; break
            p = os.path.dirname(p)
        self.roots[d] = got
        return got
    def tell(self, key, **what):
        if self.told.get(key) != what: self.told[key] = what; say(**what)
    def cards(self):
        out = []
        for past, folder in ((False, AGENTS), (True, AGENTS / "past")):
            for f in sorted(folder.glob("*.json")) if folder.is_dir() else []:
                s = read(f)
                if not isinstance(s, dict) or type(s.get("pid")) is not int or s["pid"] <= 0: continue
                if not all(isinstance(s.get(k), str) for k in ("session", "agent", "dir", "state")): continue
                if not timestamp(s.get("since")) or not timestamp(s.get("changed")) or "\0" in s["dir"]: continue
                proc = None if past else stat(s["pid"])
                s["over"] = proc is None or ("start" in s and s["start"] != proc[2])
                s["own"] = s["session"]
                if past: s["session"] = f.stem
                s["file"] = f.with_suffix(".events")
                # When it ended: nothing after that is its doing, whatever command it never said the end of.
                s["until"] = max(s["changed"], self.mtime(s["file"])) if s["over"] else None
                out.append(s)
        now = time.time()
        out = [s for s in out if not s["over"] or now - s["until"] < 86400]
        # Keep every live session, and fill the remaining slots with recent history.
        out.sort(key=lambda s: (s["since"], s["session"]))
        live = [s for s in out if not s["over"]]
        if len(live) >= 24: return live
        return live + [s for s in out if s["over"]][len(live) - 24:]
    @staticmethod
    def mtime(f):
        try: return f.stat().st_mtime
        except OSError: return 0
    def tail(self, s):
        """What was added to one agent's record since the last look."""
        name, f = s["session"], s["file"]
        # A hook reuses the session name when a process number comes round
        # again. The new file can already be as long as the previous one.
        owner = (s["pid"], s.get("start"), s["since"])
        previous, at, prefix = self.at.get(name, (None, 0, b""))
        if previous and previous[0] != owner:
            self.evs[name] = []; say(k="again", s=name)
            del self.at[name]
            previous, at, prefix = None, 0, b""
        try:
            with open(f, "rb") as g:
                fcntl.flock(g, fcntl.LOCK_SH | fcntl.LOCK_NB)
                st = os.fstat(g.fileno())
                identity = (owner, st.st_dev, st.st_ino)
                # note() drops the older half in place. After a burst it
                # can grow past the old offset before the next poll. Check
                # the start of the committed lines before resuming there.
                if previous and (previous != identity or st.st_size < at or os.pread(g.fileno(), len(prefix), 0) != prefix):
                    at, prefix = 0, b""
                    self.evs[name] = []; say(k="again", s=name)
                if previous == identity and at and st.st_size == at: return []
                g.seek(at); raw = g.read()
        except OSError: return []  # moved to past/ or being written; retry next poll
        cut = raw.rfind(b"\n") + 1
        prefix += raw[:min(cut, 256 - len(prefix))]
        self.at[name] = (identity, at + cut, prefix)
        out = []
        for line in raw[:cut].splitlines():
            try: event = json.loads(line)
            except (ValueError, RecursionError): continue
            if valid_event(event): out.append(event)
        return out
    def place(self, e, s):
        """An event as the window wants it: which project and which file in it."""
        if e.get("k") != "file": return e
        path = e["path"]; root = self.root(path) or (s["dir"] if path.startswith(s["dir"].rstrip("/") + "/") and s["dir"] != str(HOME) else "")
        if root and (root == str(HOME) or any(path.startswith(str(t) + "/") for t in outside.TEMPS) and not s["dir"].startswith(root)): root = ""
        return {**e, "root": root, "rel": os.path.relpath(path, root) if root else path}
    def window(self, s):
        """The window an agent runs in: its own word, else the one whose process it came from."""
        if s.get("window") or s["over"]: return s.get("window")
        if s["session"] in self.placed: return self.placed[s["session"]]
        if time.time() > self.won:
            self.wins = {}; self.asked = set(); self.won = time.time() + 5
            for w in outside.windows(): self.wins.setdefault(w.get("pid"), []).append(w.get("id"))
        p = s["pid"]
        for _ in range(12):
            if p in self.wins:
                if len(self.wins[p]) == 1: return self.wins[p][0]
                # Takumi's terminal holds every window in one process, and says which.
                if s["session"] in self.asked: return None
                self.asked.add(s["session"])
                try: got = subprocess.run(["takumi", "agent", "show", "--where", str(s["pid"])], capture_output=True, text=True, timeout=3).stdout.strip()
                except (OSError, subprocess.SubprocessError): got = ""
                if got.isdigit(): self.placed[s["session"]] = int(got); return int(got)
                return None
            got = stat(p)
            if not got or got[1] <= 1: return None
            p = got[1]
        return None
    def look(self):
        self.agents = self.cards(); live = [s for s in self.agents if not s["over"]]
        for s in self.agents:
            new = [self.place(e, s) for e in self.tail(s)]
            if new: self.evs.setdefault(s["session"], []).extend(new); say(k="ev", s=s["session"], e=new)
        observed, usage = self.discovery.sessions(self.agents)
        cards = []
        for s in self.agents + observed:
            evs = self.evs.get(s["session"], [])
            goal = next((e["goal"] for e in reversed(evs) if e["k"] == "turn"), "")
            cards.append({"s": s["session"], "agent": s["agent"], "name": s.get("name") or NAMES.get(s["agent"], s["agent"]), "dir": s["dir"], "root": self.root(s["dir"]) or s["dir"],
                          "state": s["state"], "since": s["since"], "changed": s["changed"], "window": self.window(s), "pid": s.get("pid") or 0, "plan": s.get("plan") or [], "goal": goal,
                          "over": s["over"], "observed": s.get("observed", False), "stopped": bool(s.get("stopped")) or (RUN / "agents-stopped").exists(), "hears": any(e["k"] in ("run", "turn", "ask") for e in evs)})
        self.tell("agents", k="agents", list=cards)
        self.tell("usage", k="usage", bySession=usage)
        self.folders(live, observed)
        for s in live: outside.baseline(s["session"])
        if time.time() >= self.next_out:
            begun = time.time(); out = []
            if self.agents:                          # the ended ones too: what an agent left is there when it is not
                procs = outside.Processes(live)
                out = outside.apps(procs, live) + self.temp.look(self.agents, self.evs, procs) + outside.home(self.agents, self.evs, list(self.projects))
            self.left(out)
            self.tell("out", k="out", list=out)
            self.next_out = time.time() + max(OUTSIDE, 25 * (time.time() - begun))
    def left(self, out):
        """Temporary files in the folder Takumi gave an agent nothing else is known of any more."""
        live = {s["own"] for s in self.agents}
        for root in outside.TEMPS:
            for d in root.glob("takumi-agent-*") if root.is_dir() else []:
                name = d.name[13:]
                if name in live: continue
                try:
                    if d.stat().st_uid != outside.UID or not any(d.iterdir()): continue
                    b, whole = outside.size(str(d))
                except OSError: continue
                out.append({"id": f"temp:{d}", "s": None, "of": name.split("-")[0], "how": "left", "kind": "temp", "name": d.name, "path": str(d), "size": b, "whole": whole, "folder": True, "t": round(d.stat().st_mtime), "used": False})
    def folders(self, live, observed):
        heard = {}
        want = {}
        for s in self.agents:
            for e in self.evs.get(s["session"], []):
                if e["k"] == "file" and e.get("root"):
                    want.setdefault(e["root"], 0); want[e["root"]] = max(want[e["root"]], e["t"])
                    if "guess" not in e: heard[e["path"]] = max(heard.get(e["path"], 0), e["t"])
        for s in live:
            r = self.root(s["dir"]) or (s["dir"] if s["dir"] not in (str(HOME), "/") else "")
            if r: want[r] = max(want.get(r, 0), s["changed"])
        for root in sorted(want, key=lambda r: -want[r])[:6]:
            if not os.path.isdir(root): continue
            p = self.projects.get(root)
            if not p: p = self.projects[root] = Project(root)
            here = [s for s in live if (self.root(s["dir"]) or s["dir"]) == root]
            if not p.land or time.time() >= p.next and int(time.time()) % 60 < FOLDERS:
                p.land = p.map(); self.tell("world:" + root, k="world", root=root, name=p.name, land=p.land, files=sum(n for _, n in p.land))
            if not here or time.time() < p.next: continue
            # An unconnected agent in a project we already watch rules out
            # attributing an unexplained edit to a single registered session.
            shared = any((self.root(s["dir"]) or s["dir"]) == root for s in observed)
            for e in p.look(min(s["since"] for s in here), heard):
                e = {**e, "root": root, "rel": os.path.relpath(e["path"], root), "id": f"seen:{e['path']}:{e['t']}"}
                self.whose(e, here, shared)
    def whose(self, e, here, shared=False):
        """A change nobody said a word about. While one agent alone runs a command, that command made it; an agent that
        never says what it does, alone in the folder, most likely did; anything else may be yours."""
        by = [s for s in here if outside.running(self.evs.get(s["session"], []), e["t"])]
        mute = [s for s in here if not any(x["k"] in ("run", "turn") for x in self.evs.get(s["session"], []))]
        if len(by) == 1: who, e["guess"] = by[0]["session"], "command"
        elif not shared and not by and len(here) == 1 and mute: who, e["guess"] = mute[0]["session"], "alone"
        else: who, e["guess"] = "", "unknown"
        self.evs.setdefault(who, []).append(e)
        say(k="ev", s=who, e=[e])

def main():
    w = Watch(); first = True
    once = "--once" in sys.argv
    gone = select.poll(); gone.register(1, select.POLLERR | select.POLLHUP)
    while True:
        w.look()
        if first: say(k="now", t=time.time()); first = False
        if once: return
        if gone.poll(LOOK * 1000): return                                       # the window closed
if __name__ == "__main__":
    try: main()
    except (KeyboardInterrupt, BrokenPipeError): os._exit(0)
