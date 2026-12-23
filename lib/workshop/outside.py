"""What agents leave outside their projects (docs/workshop.md): the apps and servers they started, the temporary files
they made, the settings in your home they changed. Linux does not write down who made a file, so each says how it is
known: "sure" (open in a process of the agent's, in the temporary folder Takumi gave it, or named by it in a command or a
change), "likely" (it came while that agent alone ran a command), or nobody: then the window says Takumi cannot tell."""
import os, re, stat as S, subprocess, json, time
from pathlib import Path
from common import AGENTS, HOME, PROC, args, stat

UID = os.getuid()
TEMPS = [Path(p) for p in os.environ.get("TAKUMI_TEMPS", "/tmp:/var/tmp").split(":")]
# The desktop's own, and what every app keeps there while it runs.
NOT_THEIRS = re.compile(r"^(\.|systemd-private|takumi-(?!agent-)|firefox|mozilla|Temp-|dbus-|ssh-|runtime-|qtsingle|qipc|pulse-|xauth|plasma|org\.|com\.|snap|flatpak|tmux-)", re.I)
# Settings that reach past a project, worth a look when an agent changes them.
WATCHED = [".npmrc", ".yarnrc", ".yarnrc.yml", ".gitconfig", ".config/git/config", ".config/git/ignore", ".bashrc", ".bash_profile", ".profile", ".zshrc", ".zshenv",
           ".config/fish/config.fish", ".ssh/config", ".ssh/authorized_keys", ".pypirc", ".config/pip/pip.conf", ".cargo/config.toml", ".docker/config.json", ".config/mise/config.toml"]
AGENTS_OWN = (".claude", ".claude.json", ".codex", ".gemini", ".config/opencode", ".local/share/opencode", ".local/state/opencode", ".cache", ".local/state/takumi")
MARKS = {b"CLAUDE_CODE_CHILD_SESSION": "claude", b"CODEX_THREAD_ID": "codex"}

def baseline(session):
    """The watched settings as they are when an agent begins, so one it changes can be put back."""
    to = AGENTS / "home" / session
    if to.exists(): return
    to.mkdir(parents=True, mode=0o700)
    for name in WATCHED:
        f = HOME / name
        try:
            if f.is_file() and f.stat().st_size <= 262144:
                fd = os.open(to / name.replace("/", "%"), os.O_WRONLY | os.O_CREAT, 0o600)
                with os.fdopen(fd, "wb") as g: g.write(f.read_bytes())
        except OSError: pass

def size(path, most=4000):
    """(bytes, whether that is all): a folder is counted up to `most` files, so a huge one costs nothing here."""
    try: st = os.lstat(path)
    except OSError: return 0, True
    if not S.S_ISDIR(st.st_mode): return st.st_blocks * 512 if hasattr(st, "st_blocks") else st.st_size, True
    total, n, left = 0, 0, [path]
    while left:
        try: here = list(os.scandir(left.pop()))
        except OSError: continue
        for e in here:
            n += 1
            if n > most: return total, False
            try:
                if e.is_dir(follow_symlinks=False): left.append(e.path)
                else: total += e.stat(follow_symlinks=False).st_blocks * 512
            except OSError: pass
    return total, True

class Processes:
    """One look at your processes: whose each is, what it has open, which port it listens on."""
    marks = {}                                       # (pid, start) -> (kind, value): an environment does not change
    def __init__(self, sessions):
        self.all, self.kids = {}, {}
        try: pids = [int(p) for p in os.listdir(PROC) if p.isdigit()]
        except OSError: pids = []
        for p in pids:
            try:
                if os.stat(PROC / str(p)).st_uid != UID: continue
            except OSError: continue
            s = stat(p)
            if s: self.all[p] = s; self.kids.setdefault(s[1], []).append(p)
        self.owner = {}                              # pid -> session
        for s in sessions:
            todo = list(self.kids.get(s["pid"], []))
            while todo:
                p = todo.pop()
                if p in self.owner: continue
                self.owner[p] = s["session"]; todo += self.kids.get(p, [])
        names = {s["session"] for s in sessions}; heads = self.heads = {s["pid"]: s["session"] for s in sessions}
        for p, (name, up, start) in self.all.items():      # let go by the agent, and still marked by it
            if p in self.owner or p in heads: continue
            key = (p, start)
            if key not in self.marks: self.marks[key] = self.mark(p)
            kind, value = self.marks[key]
            if kind == "session" and value in names: self.owner[p] = value
            elif kind == "agent":
                of = [s["session"] for s in sessions if s["agent"] == value]
                if len(of) == 1: self.owner[p] = of[0]
        for key in [k for k in self.marks if k[0] not in self.all]: del self.marks[key]
        self.open, self.sockets = {}, {}             # path -> pids, socket inode -> pid
        for p in self.all:
            try: fds = os.listdir(PROC / str(p) / "fd")
            except OSError: continue
            for l in [f"fd/{f}" for f in fds] + ["cwd", "exe"]:
                try: to = os.readlink(PROC / str(p) / l)
                except OSError: continue
                if to.startswith("socket:["): self.sockets.setdefault(to[8:-1], p)
                elif to.startswith("/"): self.open.setdefault(to, set()).add(p)
    @staticmethod
    def mark(p):
        try: env = (PROC / str(p) / "environ").read_bytes().split(b"\0")
        except OSError: return "", ""
        for v in env:
            if v.startswith(b"TAKUMI_AGENT_SESSION="): return "session", v[21:].decode("utf-8", "replace")
        for v in env:
            if v.split(b"=", 1)[0] in MARKS: return "agent", MARKS[v.split(b"=", 1)[0]]
        return "", ""
    def whose(self, p): return self.owner.get(p) or self.heads.get(p)      # one an agent started, or the agent itself
    def users(self, path):
        inside = path.rstrip("/") + "/"
        return {p for to, ps in self.open.items() if to == path or to.startswith(inside) for p in ps}
    def ports(self):
        out = {}
        for name in ("tcp", "tcp6"):
            try: rows = (PROC / "net" / name).read_text().splitlines()[1:]
            except OSError: continue
            for r in rows:
                c = r.split()
                if len(c) > 9 and c[3] == "0A" and c[9] in self.sockets: out.setdefault(self.sockets[c[9]], int(c[1].rsplit(":", 1)[1], 16))
        return out

def windows():
    try: got = json.loads(subprocess.run(["niri", "msg", "--json", "windows"], capture_output=True, timeout=3).stdout or b"[]")
    except (OSError, ValueError, subprocess.SubprocessError): return []
    return [w for w in got if isinstance(w, dict)]

def called(pid, name):
    """A server's name as a person knows it: its script's under an interpreter, a module's after -m."""
    argv = args(pid)
    if re.match(r"(node|bun|deno|python[\d.]*|ruby|java|sh|bash)$", name) and len(argv) > 1:
        if "-c" in argv or "-e" in argv: return name          # a program written on the line has no name of its own
        if "-m" in argv[:-1]: return argv[argv.index("-m") + 1]
        script = next((a for a in argv[1:] if not a.startswith("-")), "")
        base = re.sub(r"\.(c|m)?[jt]s$|\.py$|\.rb$", "", os.path.basename(script))
        if base in ("index", "main", "server", "cli", "app", "bin"): base = os.path.basename(os.path.dirname(script)) or base
        if base: return base
    return name

def apps(procs, sessions):
    out, seen = [], set()
    ports = procs.ports()
    for w in windows():
        p = w.get("pid"); s = procs.owner.get(p)
        if s and p not in seen:
            seen.add(p)
            out.append({"id": f"app:{p}", "s": s, "kind": "app", "how": "sure", "name": str(w.get("app_id") or procs.all[p][0]), "title": str(w.get("title") or "")[:80], "window": w.get("id"), "pid": p, "start": procs.all[p][2], "port": ports.get(p)})
    for p, port in ports.items():
        s = procs.owner.get(p)
        if s and p not in seen: out.append({"id": f"app:{p}", "s": s, "kind": "app", "how": "sure", "name": called(p, procs.all[p][0]), "pid": p, "start": procs.all[p][2], "port": port})
    return out

def spans(evs):
    """When an agent ran commands: [(from, until or None)]."""
    out, open_ = [], {}
    for e in evs:
        if e.get("k") in ("idle", "end"): out += [(t, e["t"]) for t in open_.values()]; open_ = {}      # its turn ended: so did they
        if e.get("k") != "run": continue
        if e.get("state") == "now": open_[e.get("id") or e["what"]] = e["t"]
        else: out.append((open_.pop(e.get("id") or e["what"], e["t"] - 1), e["t"]))
    return out + [(t, None) for t in open_.values()]
def running(evs, t, until=None): return (until is None or t <= until + 1) and any(a - .5 <= t <= (b + 1 if b else t) for a, b in spans(evs))
def said(evs, path):
    """True when the agent named this path itself."""
    rx = re.compile(re.escape(path) + r"(?![\w.-])")
    return any(rx.search(str(e.get("what") or e.get("path") or "")) for e in evs)

class Temporary:
    """The temporary files. What is known of each is kept while Takumi watches: a file open for a moment stays its maker's."""
    def __init__(self): self.known, self.first, self.sizes = {}, {}, {}
    def one(self, path, st, sessions, evs, procs):
        """(session or None, how) for one entry, or None when it is nobody's business here."""
        if path in self.known:
            own, how = self.known[path]; now = next((s["session"] for s in sessions if first(s) == own), None)
            return (now, how) if now else (None, "unknown")
        owners = {procs.whose(p) for p in procs.users(path)} - {None}
        got = None
        if len(owners) == 1: got = (owners.pop(), "sure")
        else:
            by = [s["session"] for s in sessions if said(evs.get(s["session"], []), path)]
            if len(by) == 1: got = (by[0], "sure")
        if got: self.known[path] = (next(first(s) for s in sessions if s["session"] == got[0]), got[1]); return got
        if any(not procs.whose(p) for p in procs.users(path)): return None       # an app of yours has it open
        came = min(st.st_mtime, st.st_ctime, self.first.setdefault(path, time.time()))
        by = [s["session"] for s in sessions if running(evs.get(s["session"], []), came, s.get("until"))]
        if len(by) == 1: return by[0], "likely"
        return (None, "unknown") if len(by) > 1 or any(not s.get("over") and s["state"] == "working" and s["changed"] <= came for s in sessions) else None
    def look(self, sessions, evs, procs):
        out = []
        since = min((s["since"] for s in sessions), default=time.time())
        for root in TEMPS:
            try: here = list(os.scandir(root))
            except OSError: continue
            for e in here:
                own = next((s for s in sessions if e.name == f"takumi-agent-{first(s)}"), None)
                if own:                                # the folder Takumi gave it: all in it is its own
                    try: inside = list(os.scandir(e.path))
                    except OSError: continue
                    for i in inside: self.add(out, i, lambda *_: (own["session"], "sure"), sessions, evs, procs)
                elif not NOT_THEIRS.match(e.name): self.add(out, e, self.one, sessions, evs, procs, since)
        return out
    def add(self, out, e, whose, sessions, evs, procs, since=0):
        try: st = e.stat(follow_symlinks=False)
        except OSError: return
        if st.st_uid != UID or max(st.st_mtime, st.st_ctime) < since or not (S.S_ISREG(st.st_mode) or S.S_ISDIR(st.st_mode)): return
        m = re.match(r"claude-\d+$", e.name)           # Claude Code's own folder, one for all of its sessions
        if m:
            of = [s["session"] for s in sessions if s["agent"] == "claude" and not s.get("over")] or [s["session"] for s in sessions if s["agent"] == "claude"]
            got = (of[0], "sure") if len(of) == 1 else (None, "unknown") if of else None
        else: got = whose(e.path, st, sessions, evs, procs)
        if not got: return
        key = (e.path, st.st_mtime)
        if key not in self.sizes or S.S_ISDIR(st.st_mode) and time.time() - self.sizes[key][2] > 15: self.sizes[key] = (*size(e.path), time.time())
        b, whole = self.sizes[key][:2]
        out.append({"id": f"temp:{e.path}", "s": got[0], "how": got[1], "kind": "temp", "name": e.name, "path": e.path, "size": b, "whole": whole,
                    "folder": S.S_ISDIR(st.st_mode), "t": round(min(st.st_mtime, st.st_ctime)), "used": bool(procs.users(e.path))})

def home(sessions, evs, roots):
    """Settings and files in your home, outside every project, that an agent changed."""
    out, seen = [], set()
    for s in sessions:
        for e in reversed(evs.get(s["session"], [])):
            p = str(e.get("path") or "")
            if e.get("k") != "file" or p in seen or not p.startswith(str(HOME) + "/"): continue
            rel = p[len(str(HOME)) + 1:]
            if any(p.startswith(r + "/") for r in roots) or rel.startswith(AGENTS_OWN) or any(p.startswith(str(t) + "/") for t in TEMPS): continue
            seen.add(p); out.append({"id": f"home:{p}", "s": s["session"], "how": "sure", "kind": "home", "name": "~/" + rel, "path": p, "t": e["t"], "back": back(first(s), rel)})
    for name in WATCHED:
        f = HOME / name
        if str(f) in seen: continue
        try: t = f.stat().st_mtime
        except OSError: continue
        by = [s for s in sessions if t >= s["since"] and changed(first(s), name, f) and (said(evs.get(s["session"], []), name) or running(evs.get(s["session"], []), t, s.get("until")))]
        if len(by) == 1: out.append({"id": f"home:{f}", "s": by[0]["session"], "how": "likely", "kind": "home", "name": "~/" + name, "path": str(f), "t": t, "back": True})
    return out
def first(s): return s.get("own") or s["session"]            # its name while it ran: an ended one is kept under a longer one
def kept(session, name): return AGENTS / "home" / session / name.replace("/", "%")
def back(session, name): return name in WATCHED and (AGENTS / "home" / session).is_dir()
def changed(session, name, f):
    if not (AGENTS / "home" / session).is_dir(): return False
    try: was = kept(session, name).read_bytes()
    except OSError: was = None
    try: return f.read_bytes() != was
    except OSError: return False
