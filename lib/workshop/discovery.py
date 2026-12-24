"""Local, read-only process discovery for Workshop, independent of agent hooks."""
import os
import time
from typing import NamedTuple

from common import NAMES, PROC, args, named

# Recent Node releases set /proc/<pid>/stat's name independently of argv[0].
INTERPRETERS = {"node", "nodejs", "node-MainThread", "bun", "deno"}
TICKS = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")


class Process(NamedTuple):
    pid: int
    parent: int
    start: int
    ticks: int
    rss: int
    agent: str
    service: bool


def identify(pid, name):
    # A native binary, an npm launcher, or a JS entry point. Never treat an
    # argument to a shell, editor or build tool as the name of a session.
    if name in NAMES:
        return name
    if name not in INTERPRETERS and not name.startswith(("claude-", "codex-", "opencode-", "gemini-")):
        return ""
    return named(pid, name) or ""


def processes():
    try:
        entries = list(PROC.iterdir())
    except OSError:
        return {}
    found = {}
    uid = os.getuid()
    for path in entries:
        if not path.name.isdecimal():
            continue
        try:
            if path.stat().st_uid != uid:
                continue
            raw = (path / "stat").read_text(errors="replace")
            name, _, rest = raw.partition("(")[2].rpartition(")")
            fields = rest.split()
            if fields[0] in ("Z", "X", "x"):
                continue
            pid = int(path.name)
            agent = identify(pid, name)
            service = agent == "opencode" and args(pid)[1:3] == ["serve", "--service"]
            found[pid] = Process(pid, int(fields[1]), int(fields[19]),
                                 int(fields[11]) + int(fields[12]), int(fields[21]) * PAGE,
                                 agent, service)
        except (OSError, IndexError, ValueError):
            continue
    return found


class Discovery:
    def __init__(self):
        self.last = None
        self.snapshot = {}
        self.load = {}
        self.starts = {}
        self.history = {}

    def scan(self):
        now = time.monotonic()
        if self.last is not None and now - self.last < 2:
            return False
        old, elapsed = self.snapshot, now - (self.last or 0)
        self.snapshot = processes()
        self.last = now
        self.load = {}
        for p in self.snapshot.values():
            before = old.get(p.pid)
            if before and before.start == p.start and p.ticks >= before.ticks:
                self.load[p.pid] = (p.ticks - before.ticks) * 100 / (TICKS * elapsed)

        return True

    def sessions(self, registered):
        """Return ephemeral cards and current resource use. Never register,
        adopt, take snapshots of settings or open a discovered project's files."""
        fresh = self.scan()
        known = {s["pid"]: s for s in registered if not s["over"]}
        # Collapse launcher chains and service children (e.g. OpenCode serve).
        # A hook may register the inner binary, while Takumi launches the outer one.
        groups = {}
        for p in self.snapshot.values():
            agent = known[p.pid]["agent"] if p.pid in known else p.agent
            if not agent:
                continue
            top, parent = p, p.parent
            for _ in range(32):
                up = self.snapshot.get(parent)
                if not up or up.pid <= 1:
                    break
                if up.pid in known:
                    if known[up.pid]["agent"] == agent:
                        top = up
                    break
                if up.agent == agent:
                    top = up
                parent = up.parent
            groups.setdefault(top, []).append(p)

        cards, usage, starts = [], {}, {}
        for top, group in groups.items():
            owner = known.get(top.pid) or next((known[p.pid] for p in group if p.pid in known), None)
            if not owner and top.service:
                continue  # a background service can outlive its last terminal
            if owner:
                key = owner["session"]
            else:
                try:
                    cwd = os.readlink(PROC / str(top.pid) / "cwd")
                    cwd.encode("utf-8")
                except (OSError, UnicodeError):
                    continue
                if not cwd.startswith("/") or cwd.endswith(" (deleted)"):
                    continue
                key = f"live-{top.pid}-{top.start}"
                starts[key] = self.starts.get(key, int(time.time()))
                cards.append(dict(session=key, agent=top.agent, name=NAMES[top.agent],
                                  pid=top.pid, dir=cwd, since=starts[key], changed=starts[key],
                                  state="running", over=False, observed=True))
            usage[key] = {"memory": sum(p.rss for p in group),
                          "cpu": round(sum(self.load[p.pid] for p in group))
                          if all(p.pid in self.load for p in group) else None}
            history = self.history.get(key, [])
            if fresh and usage[key]["cpu"] is not None:
                history = (history + [usage[key]["cpu"]])[-30:]
            usage[key]["history"] = history
        self.history = {s: u["history"] for s, u in usage.items()}
        self.starts = starts
        return cards, usage
