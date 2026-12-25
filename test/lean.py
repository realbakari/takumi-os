"""lib/pulse/lean.py against a computer made of numbers: which apps rest, when, how far, and when it stops. Run by test/pulse."""
import importlib.util, json, sys, tempfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("lean", Path(__file__).parent.parent / "lib/pulse/lean.py")
lean = importlib.util.module_from_spec(spec); spec.loader.exec_module(lean)
MB, bad, n = lean.MB, 0, 0

def check(what, ok):
    global bad, n
    n += 1
    if not ok: bad += 1; print("   FAIL:", what)

class Fake(lean.Computer):
    """Apps: name -> [held MB, last in it, work each second]. What is pressed is half as big in the swap."""
    def __init__(self, total=4000, free=1200, swap=4000, **apps):
        super().__init__()
        self.total, self.free, self.swap, self.left = total, free, swap, swap
        self.t, self.app, self.front, self.pressed, self.come, self.uses, self.back = 10000.0, apps, None, [], None, None, 0
    def now(self): return self.t
    def sleep(self, s):
        self.t += s
        if self.come and self.pressed: self.front = self.come
    def memory(self): return tuple(int(v * 1024) for v in (self.total, self.free, self.swap, self.left))
    def windows(self): return [{"pid": k, "app_id": k, "is_focused": k == self.front, "focus_timestamp": {"secs": v[1], "nanos": 0}} for k, v in self.app.items()]
    def group(self, pid): return None if pid == "shell" else pid
    def name(self, w): return w["app_id"].capitalize()
    def held(self, g): return int(self.app[g][0] * MB)
    def worked(self, g): return self.t * self.app[g][2]
    def reached(self, g): return self.back
    def press(self, g, size):
        if g == self.uses and len(self.pressed) >= 3: self.back += 20 * MB
        mb = min(size / MB, self.app[g][0]); self.app[g][0] -= mb; self.free += mb / 2; self.left -= mb; self.pressed.append(g); return True

def run(f, looks=2):
    l = lean.Lean(f)
    for _ in range(looks): l.look(); f.t += 20
    return l

f = Fake(old=[800, 1000, 0], new=[800, 9900, 0], front=[900, 9000, 0]); f.front = "front"; l = run(f)
check("an app left ten minutes ago rests, down to a quarter", round(f.app["old"][0]) == 200 and l.rested["old"]["name"] == "Old")
check("the one you are in and the one you just left keep everything", f.app["front"][0] == 900 and f.app["new"][0] == 800)
f = Fake(free=2400, old=[800, 1000, 0]); run(f); check("with room, nothing rests", not f.pressed)
f = Fake(free=1500, old=[1600, 1000, 0], older=[800, 500, 0]); run(f)
check("the one left longest goes first, and it stops once half is free", f.pressed[0] == "older" and f.free < 2050 and f.app["old"][0] > 400)
f = Fake(build=[600, 1000, 0.6], old=[600, 1000, 0.001]); run(f); check("an app hard at work is left alone", f.app["build"][0] == 600 and f.app["old"][0] < 600)
f = Fake(music=[600, 1000, 0.05]); f.uses = "music"; run(f); check("an app that reaches for what was pressed keeps the rest: music, a download", 0 < len(f.pressed) <= 5)
f = Fake(old=[600, 1000, 0]); run(f, 1); check("the first look only watches: whether it works is not known yet", not f.pressed)
f = Fake(swap=0, old=[800, 1000, 0]); run(f); check("without swap, nothing", not f.pressed)
f = Fake(swap=1000, old=[2000, 1000, 0]); run(f); check("a fifth of the swap stays free", f.left >= 160)
f = Fake(shell=[900, 100, 0]); run(f); check("the desktop never", not f.pressed)
f = Fake(small=[30, 1000, 0]); run(f); check("a small one is not worth it", not f.pressed)
f = Fake(old=[2000, 1000, 0]); f.come = "old"; run(f); check("you come back while it is pressed: it stops within a second", 0 < len(f.pressed) <= 4)
f = Fake(free=400, late=[600, 9700, 0]); run(f); check("almost no memory left: after three minutes", f.app["late"][0] < 600)
f = Fake(old=[400, 1000, 0]); l = run(f, 6); once = len(f.pressed)
check("rested once, not over and over", once == 10)
f.app["old"][1] = f.t; f.t += 1; l.look(); check("back in it, it no longer counts as resting", not l.rested)
del f.app["old"]; l.look(); check("a closed app is forgotten", not l.last)

with tempfile.TemporaryDirectory() as d:
    state = Path(d) / "takumi/lean.json"; f = Fake(old=[800, 1000, 0]); l = lean.Lean(f, state); l.look(); f.t += 20; l.look()
    a = json.loads(state.read_text())["apps"]; check("Pulse can read who rests", a[0]["name"] == "Old" and a[0]["was"] == 800 * MB and a[0]["now"] == 200 * MB)
    g = Path(d) / "sys"; p = Path(d) / "proc"; app = "/user.slice/user-1000.slice/user@1000.service/app.slice/app-niri-foot-7.scope"
    for pid, group in ((7, app), (8, "/user.slice/user-1000.slice/user@1000.service/session.slice/takumi-shell.service"), (9, "/user.slice/user-1000.slice/session-1.scope")):
        (p / str(pid)).mkdir(parents=True); (p / str(pid) / "cgroup").write_text(f"0::{group}\n")
    (g / app[1:]).mkdir(parents=True); (g / app[1:] / "memory.current").write_text("1048576\n"); (g / app[1:] / "cpu.stat").write_text("usage_usec 2500000\nuser_usec 1\n"); (g / app[1:] / "memory.reclaim").write_text(""); (g / app[1:] / "memory.stat").write_text("anon 1\nworkingset_refault_anon 2\n")
    c = lean.Computer(p, g)
    check("only what runs in your apps' slice", c.group(7) == app and c.group(8) is None and c.group(9) is None and c.group(99) is None and c.group(None) is None)
    check("what an app holds and how much it worked", c.held(app) == MB and c.worked(app) == 2.5 and c.reached(app) > 0 and c.reached("/gone") == 0 and c.held("/gone") == 0 and c.worked("/gone") is None)
    check("the kernel is asked in its own words", c.press(app, 5) and (g / app[1:] / "memory.reclaim").read_text() == "5 swappiness=max")
    check("a group that went away is no error", c.press("/gone", 5) is False)

print(f"   {n} checks on apps that rest"); sys.exit(1 if bad else 0)
