#!/usr/bin/env python3
"""takumi agent clear and restore (docs/workshop.md): temporary files an agent left, taken away and kept for a day, and a
setting in your home as it was before an agent began.
  clear.py away <path>…      prints the name of what was kept, then "<path><tab>moved|used|gone|not" and its bytes
  clear.py back <name>       puts all of it where it was; "taken" for a place something else has now
  clear.py setting <path>    prints the file that holds it as it was, "none" when there was none, or nothing
  clear.py put <path> <from> the file as <from> holds it ("none" takes it away)"""
import json, os, shutil, stat as S, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pathlib import Path
from common import AGENTS, HOME, PROC
import outside

KEPT = Path(os.environ.get("TAKUMI_AGENT_STATE") or HOME / ".local/state/takumi/agents") / "cleared"
DAY = 86400

def prune():
    for d in KEPT.glob("*") if KEPT.is_dir() else []:
        if d.name.isdigit() and time.time() - int(d.name) > DAY: shutil.rmtree(d, ignore_errors=True)
def ours(path):
    """Only what lies straight in a temporary folder, or in one Takumi gave an agent, and is yours."""
    p = Path(path); up = p.parent
    if not (up in outside.TEMPS or up.parent in outside.TEMPS and up.name.startswith("takumi-agent-")): return None
    if p.name in ("", ".", "..") or os.path.normpath(path) != path: return None
    try: st = os.lstat(p)
    except OSError: return "gone"
    return st if st.st_uid == outside.UID and (S.S_ISREG(st.st_mode) or S.S_ISDIR(st.st_mode)) else None

def away(paths):
    prune()
    name = str(int(time.time()))
    while (KEPT / name).exists(): name = str(int(name) + 1)
    procs = outside.Processes([]); to = KEPT / name; moved = []; said = []
    for i, path in enumerate(dict.fromkeys(paths)):
        st = ours(path)
        if st is None or st == "gone": said.append((path, st or "not", 0)); continue
        if procs.users(path): said.append((path, "used", 0)); continue
        b, _ = outside.size(path)
        to.mkdir(parents=True, mode=0o700, exist_ok=True)
        try:
            if shutil.disk_usage(to).free < b + 268435456: said.append((path, "room", b)); continue
            shutil.move(path, to / str(i), copy_function=shutil.copy2)
        except (OSError, shutil.Error): said.append((path, "not", 0)); continue
        moved.append([str(i), path])
        (to / "list.json").write_text(json.dumps(moved)); said.append((path, "moved", b))
    print(name if moved else "-")
    for s in said: print(*s, sep="\t")
def back(name):
    d = KEPT / name
    if not name.isdigit() or not (d / "list.json").is_file(): return 4
    left = []
    for i, path in json.loads((d / "list.json").read_text()):
        if os.path.lexists(path): print(path, "taken", 0, sep="\t"); left.append([i, path]); continue
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        shutil.move(d / i, path); print(path, "moved", outside.size(path)[0], sep="\t")
    if left: (d / "list.json").write_text(json.dumps(left))
    else: shutil.rmtree(d)
    return 0
def setting(path):
    rel = os.path.relpath(path, HOME)
    if rel not in outside.WATCHED: return 4
    homes = AGENTS / "home"
    # The newest agent whose beginning differs from now: its change is the one to take back.
    try: now = Path(path).read_bytes()
    except OSError: now = None
    for d in sorted(homes.iterdir() if homes.is_dir() else [], key=lambda d: -d.stat().st_mtime):
        f = d / rel.replace("/", "%")
        was = f.read_bytes() if f.is_file() else None
        if was != now: print(f if was is not None else "none"); return 0
    return 5
def put(path, source):
    if os.path.relpath(path, HOME) not in outside.WATCHED: return 4
    path = os.path.realpath(path)
    if source == "none":
        if os.path.exists(path): os.unlink(path)
        return 0
    mode = os.stat(path).st_mode & 0o777 if os.path.exists(path) else 0o600
    new = path + ".takumi-new"
    fd = os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, mode)
    with os.fdopen(fd, "wb") as f: f.write(Path(source).read_bytes())
    os.chmod(new, mode); os.replace(new, path)
    return 0
if __name__ == "__main__":
    what, *rest = sys.argv[1:]
    sys.exit({"away": lambda: away(rest), "back": lambda: back(rest[0]), "setting": lambda: setting(rest[0]), "put": lambda: put(*rest)}[what]() or 0)
