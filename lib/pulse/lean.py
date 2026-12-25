"""Rests the apps you are not using when memory runs short (takumi pulse lean, docs/tuning.md "Apps that rest").

A rested app keeps running. The kernel is asked, app by app, to press what the app has not touched into the compressed
swap (cgroup v2's memory.reclaim: https://docs.kernel.org/admin-guide/cgroup-v2.html), and gives each page back when the
app reaches for it. No root: your own service manager owns the groups your apps run in.

    lean.py watch <auto|on>    until stopped; ends at once when auto and this computer has room
"""
import json, os, re, subprocess, sys, time
from pathlib import Path

MB = 1 << 20
SMALL = 6_000_000      # kB: under it auto is on, as for browser tabs (takumi app tabs)
SHORT, ROOM = 0.40, 0.50        # apps rest when less than SHORT of the memory is free, until ROOM is
TIGHT = 0.15                    # less than this, and an app rests after TIGHT_AGE
AGE, TIGHT_AGE = 600, 180       # seconds since you were last in it
BUSY = 0.25                     # of one core: an app that builds or plays a film is hard at work, looked at or not
REACHES = 0.25                  # of what was just pressed: an app that takes this much back is using it, so no more
LOOK = 20                       # seconds between looks
STEP, PAUSE = 32 * MB, 0.25     # a little at a time, so nothing you do waits for it
KEEP = 0.25                     # what an app is left with: the part it needs again first
LEAST = 40 * MB                 # an app this small is not worth the work
SWAP_LEFT = 0.20                # of the swap stays free


class Computer:
    """What is read and written, so that the tests can stand in for it."""
    def __init__(self, proc="/proc", groups="/sys/fs/cgroup"):
        self.proc, self.groups = Path(proc), Path(groups)

    def now(self): return time.monotonic()
    def sleep(self, s): time.sleep(s)

    def memory(self):
        """All, free, swap, free swap: in kB."""
        v = {}
        for line in (self.proc / "meminfo").read_text().splitlines():
            k, _, rest = line.partition(":")
            v[k] = int(rest.split()[0])
        return v["MemTotal"], v.get("MemAvailable", v["MemTotal"]), v.get("SwapTotal", 0), v.get("SwapFree", 0)

    def windows(self):
        try:
            r = subprocess.run(["niri", "msg", "--json", "windows"], capture_output=True, timeout=5)
            w = json.loads(r.stdout) if r.returncode == 0 else []
            return w if isinstance(w, list) else []
        except (OSError, ValueError, subprocess.SubprocessError):
            return []

    def name(self, w):
        """What its window belongs to, in the words you know: Takumi's own are named by their title."""
        app = w.get("app_id") or ""
        if "quickshell" in app.lower(): return w.get("title") or "Takumi"
        dirs = [os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"),
                *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share:/var/lib/flatpak/exports/share").split(":")]
        for d in dirs:
            if "/" in app or not app: break
            try: named = re.search(r"^Name=(.+)$", (Path(d) / "applications" / f"{app}.desktop").read_text(errors="replace"), re.M)
            except OSError: continue
            if named: return named[1].strip()
        return app.rsplit(".", 1)[-1].capitalize()

    def group(self, pid):
        """The group of an app of yours, or None: only what runs in app.slice, never the desktop."""
        try:
            line = (self.proc / str(int(pid)) / "cgroup").read_text().split("::", 1)[1].splitlines()[0]
        except (OSError, IndexError, TypeError, ValueError):
            return None
        return line if re.search(r"/app\.slice/.+\.(scope|service)$", line) and ".." not in line else None

    def _file(self, group, name): return self.groups / group.lstrip("/") / name

    def held(self, group):
        try: return int(self._file(group, "memory.current").read_text())
        except (OSError, ValueError): return 0

    def worked(self, group):
        """Processor time so far, in seconds."""
        try: return int(re.search(r"^usage_usec (\d+)", self._file(group, "cpu.stat").read_text(), re.M)[1]) / 1e6
        except (OSError, TypeError): return None

    def reached(self, group):
        """Bytes it has taken back from the swap so far."""
        try: return int(re.search(r"^workingset_refault_anon (\d+)", self._file(group, "memory.stat").read_text(), re.M)[1]) * os.sysconf("SC_PAGE_SIZE")
        except (OSError, TypeError): return 0

    def press(self, group, size):
        """Asks for <size> back. False when the kernel had no more to give."""
        for words in (f"{size} swappiness=max", str(size)):
            try:
                with open(self._file(group, "memory.reclaim"), "w") as f: f.write(words)
                return True
            except OSError as e:
                if e.errno != 22: return False      # 22: a kernel before 6.14 does not know swappiness=max
        return False


class Lean:
    def __init__(self, computer, state=None):
        self.c, self.state = computer, state
        self.rested = {}     # group: {name, was, now, at}
        self.last = {}       # group: (when, processor time)

    def apps(self):
        """Your apps with a window: group -> (when you were last in one of its windows, its name). In use: never."""
        found = {}
        for w in self.c.windows():
            g = self.c.group(w.get("pid"))
            if not g: continue
            at = w.get("focus_timestamp") or {}
            at = float("inf") if w.get("is_focused") else at.get("secs", 0) + at.get("nanos", 0) / 1e9
            old = found.get(g)
            found[g] = (max(at, old[0]) if old else at, old[1] if old else self.c.name(w))
        return found

    def busy(self, group, now):
        """Did it work since the last look? Not known yet counts as yes."""
        used, before = self.c.worked(group), self.last.get(group)
        if used is None: return True
        self.last[group] = (now, used)
        return before is None or now - before[0] < 1 or (used - before[1]) / (now - before[0]) > BUSY

    def due(self, apps, now, age):
        out = []
        for g, (at, name) in apps.items():
            quiet = not self.busy(g, now)
            r = self.rested.get(g)
            if r and at > r["at"]:
                del self.rested[g]; r = None        # you were in it again
            if not quiet or now - at < age: continue
            held = self.c.held(g)
            if held < LEAST or (r and (now - r["at"] < AGE or held < r["now"] * 1.5 + 32 * MB)): continue
            out.append((at, g, name, held))
        return sorted(out)

    def rest(self, group, name, held):
        """Presses one app, a little at a time; stops when you come back to it, when it reaches for what was pressed,
        or when there is room."""
        goal, now, step, back = max(LEAST // 2, int(held * KEEP)), held, 0, self.c.reached(group)
        while now > goal:
            if step % 4 == 0 and self.apps().get(group, (float("inf"),))[0] == float("inf"): break
            all_, free, swap, left = self.c.memory()
            if free >= ROOM * all_ or swap == 0 or left < SWAP_LEFT * swap: break
            more = self.c.press(group, min(STEP, now - goal)); step += 1
            then, now = now, self.c.held(group)
            if not more and then - now < MB: break
            self.c.sleep(PAUSE)
            before, back = back, self.c.reached(group)
            if back - before > REACHES * STEP: break
        if held - now >= 8 * MB:
            self.rested[group] = {"name": name, "was": held, "now": now, "at": self.c.now()}
        return held - now

    def look(self):
        all_, free, swap, left = self.c.memory()
        apps, now = self.apps(), self.c.now()
        for g in [g for g in self.rested if g not in apps]: del self.rested[g]
        for g in [g for g in self.last if g not in apps]: del self.last[g]
        due = self.due(apps, now, TIGHT_AGE if free < TIGHT * all_ else AGE)
        if free < SHORT * all_ and swap and left >= SWAP_LEFT * swap:
            for _, g, name, held in due:
                self.rest(g, name, held)
                all_, free, *_ = self.c.memory()
                if free >= ROOM * all_: break
        self.say()

    def say(self):
        """What rests now, for Pulse."""
        if not self.state: return
        said = json.dumps({"apps": [{k: r[k] for k in ("name", "was", "now")} for r in self.rested.values()]})
        if said == getattr(self, "said", None): return
        f = Path(self.state); f.parent.mkdir(parents=True, exist_ok=True)
        new = f.with_name(f.name + ".new"); new.write_text(said + "\n"); os.replace(new, f)
        self.said = said


def main(argv):
    if len(argv) != 2 or argv[0] != "watch" or argv[1] not in ("auto", "on"):
        print("usage: lean.py watch <auto|on>", file=sys.stderr); return 2
    c = Computer(os.environ.get("TAKUMI_PROC", "/proc"), os.environ.get("TAKUMI_CGROUPS", "/sys/fs/cgroup"))
    if argv[1] == "auto" and c.memory()[0] >= SMALL: return 0
    state = Path(os.environ["XDG_RUNTIME_DIR"]) / "takumi/lean.json" if os.environ.get("XDG_RUNTIME_DIR") else None
    lean = Lean(c, state)
    try:
        while True:
            lean.look(); c.sleep(LOOK)
    finally:
        if state: state.unlink(missing_ok=True)


if __name__ == "__main__":
    import signal

    def stop(*_):
        signal.signal(signal.SIGTERM, signal.SIG_IGN)      # a second one would cut the tidying up short
        sys.exit(0)
    signal.signal(signal.SIGTERM, stop)
    sys.exit(main(sys.argv[1:]))
