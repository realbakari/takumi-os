#!/usr/bin/env python3
"""Grid's engine (docs/grid.md): the tables in your folder, for the commands and for the window. Started by lib/grid.sh.

  engine.py serve            the window's: a request a line on standard input, an answer a line on standard output
  engine.py <verb> …         a command's: one JSON object, {out, say, with, …}; the exit status is the command's

A table is one file, <name>.grid. Whoever changes it takes the lock, reads the file again if another changed it since,
puts the change on top and writes a new file in its place: the window, a command and an agent can work in one table at
once, and none writes over another. Nothing here deletes: a table taken out goes to the Trash."""
import csv
import errno
import datetime as dt
import fcntl
import hashlib
import io
import json
import os
import re
import select
import shlex
import subprocess
import sys
import tempfile
import time
import unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import formula as F                                    # noqa: E402
import table as T                                      # noqa: E402
from formula import Wrong, Line, cell_name, letters    # noqa: E402

END = ".grid"
MANY = 40 * 1024 * 1024                     # a file larger than this is not read
HOME = os.path.expanduser("~")
FOLDER = os.environ.get("TAKUMI_GRID_FOLDER") or os.path.join(HOME, "Documents", "Tables")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local", "state"), "takumi", "grid")


class Stop(Exception):
    """A command ends here: its exit status, what it says, and what fills the {names} in it."""
    def __init__(self, code, say, **args):
        super().__init__(say)
        self.code, self.say, self.with_ = code, say, args


def moment():
    """Now, or the moment a test says it is."""
    s = os.environ.get("TAKUMI_NOW")
    return dt.datetime.fromtimestamp(int(s)) if s and s.isdigit() else dt.datetime.now()


# --- The folder ---

def plain_name(s, spare="Table"):
    """A name a file can have in every system: 80 letters and 180 bytes at most, never hidden."""
    s = "".join(ch for ch in T.whole(s) if ch >= " " and ch != "\x7f")
    s = re.sub(r"\s+", " ", re.sub(r'[*?"<>|]', "", re.sub(r"[/\\:]", "-", s))).strip(". ")[:80]
    while len(s.encode()) > 180: s = s[:-1]
    return s.strip(". ") or spare


def id_ok(i): return isinstance(i, str) and i.endswith(END) and len(i) > len(END) and "/" not in i and not i.startswith(".") and "\0" not in i and T.whole(i) == i


def path_of(i): return os.path.join(FOLDER, i)


def free(folder, name, end, but=None):
    """A name no file there has yet: "Budget", "Budget 2"."""
    n, got = 2, name + end
    while os.path.lexists(os.path.join(folder, got)) and not (but and os.path.exists(but) and os.path.exists(os.path.join(folder, got)) and os.path.samefile(but, os.path.join(folder, got))):
        got, n = "%s %d%s" % (name, n, end), n + 1
    return got


def stamp(path):
    try: s = os.stat(path)
    except OSError: return None
    return (s.st_mtime_ns, s.st_size, s.st_ino)


def load(path, marks, now=moment):
    """A table from its file. Stop when it cannot be read as one."""
    try:
        if os.path.getsize(path) > MANY: raise Stop(6, "{name} is too large to open here", name=os.path.basename(path)[:-len(END)])
        with open(path, encoding="utf-8") as f: text = f.read()
    except OSError as e: raise Stop(4 if isinstance(e, FileNotFoundError) else 6, "{name} cannot be read", name=os.path.basename(path)[:-len(END)])
    except UnicodeDecodeError: raise Stop(6, "{name} is not a table", name=os.path.basename(path)[:-len(END)])
    t = T.Table(marks, now)
    try: t.take(text)
    except (ValueError, RecursionError) as e:
        raise Stop(6, "{name} was made by a newer Takumi" if str(e) == "newer" else "{name} is not a table", name=os.path.basename(path)[:-len(END)])
    return t


def write_whole(path, data, new=False):
    """The whole file or none of it: written beside, then put in its place. new: never over another. Answers its stamp."""
    folder = os.path.dirname(path)
    os.makedirs(folder, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".takumi-", dir=folder)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        try: mode = os.stat(path).st_mode & 0o777
        except OSError: mode = 0o666 & ~UMASK
        try: os.chmod(tmp, mode)
        except OSError: pass                 # a disk that keeps no modes
        mark = stamp(tmp)
        if not new: os.replace(tmp, path); return mark
        try: os.link(tmp, path); os.unlink(tmp); return mark
        except OSError as e:
            if e.errno not in (errno.EPERM, errno.ENOTSUP, errno.EOPNOTSUPP, errno.EMLINK, errno.ENOSYS): raise
        # A USB stick has no second names for a file: the name is taken first, empty, and the whole file put over it.
        os.close(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, mode))
        try: os.replace(tmp, path)
        except BaseException: os.unlink(path); raise
        return mark
    except BaseException:
        try: os.unlink(tmp)
        except OSError: pass
        raise


UMASK = os.umask(0); os.umask(UMASK)


class Lock:
    """One change at a time, whoever makes it. The lock is Takumi's own file, never one in your folder."""
    def __enter__(self):
        os.makedirs(STATE, mode=0o700, exist_ok=True)
        self.f = open(os.path.join(STATE, "lock"), "w")
        until = time.monotonic() + 10
        while True:
            try: fcntl.flock(self.f, fcntl.LOCK_EX | fcntl.LOCK_NB); return self
            except OSError:
                if time.monotonic() > until: self.f.close(); raise Stop(1, "Another change is still being written")
                time.sleep(0.02)

    def __exit__(self, *a): self.f.close()


def tables():
    """The tables in the folder: their file names, the newest first."""
    try: names = os.listdir(FOLDER)
    except FileNotFoundError: return []
    except OSError: raise Stop(6, "The folder {folder} cannot be read", folder=FOLDER.replace(HOME, "~", 1))
    out = []
    for n in names:
        p = path_of(n)
        if id_ok(n) and not os.path.islink(p) and os.path.isfile(p):
            s = stamp(p)
            if s: out.append((n, s))
    return sorted(out, key=lambda x: -x[1][0])


def folded(s): return "".join(ch for ch in unicodedata.normalize("NFD", s) if not unicodedata.combining(ch)).casefold().strip()


def find(word):
    """The table a person or an agent means, by its name or its file's."""
    names = [n for n, _ in tables()]
    if word in names: return word
    for same in (lambda n: n[:-len(END)] == word, lambda n: folded(n[:-len(END)]) == folded(word)):
        hit = [n for n in names if same(n)]
        if len(hit) == 1: return hit[0]
    if not names: raise Stop(4, "There is no table called {name}: there are none yet", name=word)
    raise Stop(4, "There is no table called {name}. There are: {names}", name=word, names=", ".join(n[:-len(END)] for n in names[:12]))


def excerpt(t):
    """What a table is about, in a line: its first words, as they stand."""
    out = []
    for at in sorted(t.cells):
        k = t.cells[at][0]
        if k and k[0] != "=" and isinstance(T.value_of(k), str): out.append(k.lstrip("'").strip())
        if len(out) > 7: break
    return " \u00b7 ".join(x for x in out if x)[:160]


# --- What a change was, so it can go back ---

def differs(old, new):
    """The cells that are not the same in two tables: {cell: [before, after]}, nothing where there was none."""
    out = {}
    for k in old.keys() | new.keys():
        a, b = old.get(k), new.get(k)
        if a is not b and a != b: out[k] = (a, b)
    return out


def shape(t): return t.heading, dict(t.widths)


def seal(t): return hashlib.sha256(t.text().encode()).hexdigest()


def steps():
    """The changes kept, the oldest first: their files' names."""
    folder, out = os.path.join(STATE, "steps"), []
    try: names = os.listdir(folder)
    except OSError: return out
    for f in names:
        if not f.endswith(".json"): continue
        try: out.append((os.stat(os.path.join(folder, f)).st_mtime, f))
        except OSError: pass
    return sorted(out)


def step_of(f):
    try:
        with open(os.path.join(STATE, "steps", f), encoding="utf-8") as g: s = json.load(g)
        return s if isinstance(s, dict) else {}
    except (OSError, ValueError): return {}


def renamed_steps(old, new):
    """A table's kept changes go with it to its new name; new None: they were another table's, and are forgotten."""
    for at, f in steps():
        s, p = step_of(f), os.path.join(STATE, "steps", f)
        if s.get("table") != old: continue
        try:
            if new is None: os.unlink(p)
            else: write_whole(p, json.dumps(dict(s, table=new), ensure_ascii=False).encode()); os.utime(p, (at, at))
        except OSError: pass


def kept_step(name, diff, before, after, who, moves, mark, written, shift):
    """Keeps a command's change for `takumi grid back`: sixty of them, fourteen days. moves: it put cells in other places
    (rows added, taken out, sorted), so it can only go back while the whole table is as it left it."""
    folder = os.path.join(STATE, "steps")
    os.makedirs(folder, mode=0o700, exist_ok=True)
    body = {"table": name, "who": who, "cells": {cell_name(*k): v for k, v in diff.items()}, "before": [before[0], before[1]], "after": [after[0], after[1]],
            "moves": moves, "mark": mark, "is": hashlib.sha256(written).hexdigest(), "shift": shift}
    data = json.dumps(body, ensure_ascii=False).encode()
    step = hashlib.sha256(data + str(time.time_ns()).encode()).hexdigest()[:10]
    write_whole(os.path.join(folder, step + ".json"), data)
    os.chmod(os.path.join(folder, step + ".json"), 0o600)
    old = steps()
    for i, (at, f) in enumerate(old):
        if i < len(old) - 60 or time.time() - at > 14 * 86400:
            try: os.unlink(os.path.join(folder, f))
            except OSError: pass
    return step


def look_of(v): return (v[0], T.good_look(v[1])) if v else None


def put_back(t, diff, before, after):
    """Undoes a change where what it left still stands. Another change to the same cells since is never lost."""
    for k, (_, b) in diff.items():
        if t.cells.get(k) != b: raise Stop(5, "It was changed again since, so it is left as it is")
    if before[0] != after[0] and t.heading != after[0]: raise Stop(5, "It was changed again since, so it is left as it is")
    for k, (a, _) in diff.items():
        if a is None: t.cells.pop(k, None)
        else: t.cells[k] = a
    if before[0] != after[0]: t.heading = before[0]
    if before[1] != after[1]: t.widths = dict(before[1])
    t.forget()


# --- One change by a command ---

def change(word, marks, do, moves=False):
    """Runs do(table) on the table of that name, under the lock, and writes it. Answers (name, table, diff, step)."""
    with Lock():
        i = find(word)
        mark = stamp(path_of(i))
        t = load(path_of(i), marks)
        readable(i, t)
        old, before = dict(t.cells), shape(t)
        try: got = do(t)
        except Wrong as w: raise Stop(2, w.say, **w.args_)
        diff, after = differs(old, t.cells), shape(t)
        if not diff and before == after: return i, t, {}, None, got
        data = t.text().encode()
        step = kept_step(i, diff, before, after, os.environ.get("TAKUMI_WHO", ""), moves, mark, data, got if moves else None)
        way_back("grid", "back", step)
        try: write_whole(path_of(i), data)
        except OSError: raise Stop(1, "{name} cannot be written", name=i[:-len(END)])
        return i, t, diff, step, got


def readable(i, t):
    """A table whose file holds what Grid does not know is never written over: that would lose it."""
    if t.lost: raise Stop(6, "{name} holds something Grid cannot read, at {cells}, so it is left as it is", name=i[:-len(END)], cells=", ".join(t.lost[:5]) + ("\u2026" if len(t.lost) > 5 else ""))


def way_back(*words):
    """The takumi line that puts it back, for whoever keeps it (lib/undo.sh): said before anything is changed."""
    to = os.environ.get("TAKUMI_UNDO_FILE")
    if not to: return
    try:
        with open(to, "w") as f: f.write("takumi " + " ".join(shlex.quote(w) for w in words) + "\n\n")
    except OSError: pass


# --- What a command prints ---

def area_of(word, t):
    """A2:D20, B7, C:D, 3:5, a heading, or nothing for all that is in use, as (top, left, bottom, right)."""
    last = t.last()
    if not word: return 0, 0, max(0, last[0]), max(0, last[1])
    s = word.strip().upper().replace("$", "")
    at = F.cell_at(s)
    if at: return at + at
    try:
        if re.fullmatch(r"[A-Z]{1,3}[0-9]+:[A-Z]{1,3}[0-9]+", s): return F.ends(s)
        if re.fullmatch(r"[A-Z]{1,3}:[A-Z]{1,3}", s):
            a, b = F.col_ends(s)
            return 0, a, max(0, last[0]), b
        m = re.fullmatch(r"(\d+):(\d+)", s)
        if m and 0 < int(m[1]) <= F.ROWS and 0 < int(m[2]) <= F.ROWS: return min(int(m[1]), int(m[2])) - 1, 0, max(int(m[1]), int(m[2])) - 1, max(0, last[1])
    except Wrong as w: raise Stop(2, w.say, **w.args_)
    c = t.heads().get(T.head_key(word))
    if c is not None: return 0, c, max(0, last[0]), c
    raise Stop(2, "{cells} names no cells: say B2, A1:D20 or a column's heading", cells=word)


def areas_of(word, t): return [area_of(w, t) for w in word.split(",") if w.strip()]


def line_of(word, t):
    """A row by its number or a column by its letters or heading: (down, place)."""
    s = word.strip()
    if re.fullmatch(r"\d{1,6}", s) and 0 < int(s) <= F.ROWS: return True, int(s) - 1
    c = t.heads().get(T.head_key(s))
    if c is not None: return False, c
    if re.fullmatch(r"[A-Za-z]{1,3}", s) and F.column(s) < F.COLS: return False, F.column(s)
    raise Stop(2, "{line} is no row or column: say 3, C or a column's heading", line=word)


def why(v): return {"say": v.say, "with": {k: str(x) for k, x in v.args_.items()}}


def in_words(t, at):
    """A cell for someone who reads: its answer, and the standard name of an error with why there is none."""
    v = t.work().get(at)
    if isinstance(v, Wrong):
        s = v.say
        for k, x in v.args_.items(): s = s.replace("{%s}" % k, str(x))
        return "%s (%s)" % (F.KINDS[v.kind][1], s)
    if isinstance(v, Line): return "(a line)"
    return t.show(at)[0].replace("\u2212", "-")


def split_row(s):
    """"Rent | 900" as cells; \\| is a bar in the words."""
    return [c.replace("\0", "|").strip() for c in s.replace("\\|", "\0").split("|")]


def answers(t, diff):
    """After a change: what the formulas written answer, and every cell that has none."""
    t.work()
    lines = ["%s = %s" % (cell_name(*k), in_words(t, k)) for k, (_, b) in sorted(diff.items()) if b and b[0][:1] == "="][:40]
    told = {k for k, (_, b) in diff.items() if b and b[0][:1] == "="}
    lines += ["%s = %s" % (cell_name(*k), in_words(t, k)) for k, v in sorted((k, v) for k, v in t.values.items() if isinstance(v, Wrong) and k not in told)][:20]
    return "\n".join(lines)


def read_csv(path, marks):
    """The rows of a file of values, whatever parts them and however its letters are kept."""
    if os.path.getsize(path) > MANY: raise Stop(6, "{name} is too large to open here", name=os.path.basename(path))
    with open(path, "rb") as f: raw = f.read()
    if raw[:2] in (b"\xff\xfe", b"\xfe\xff"): text = raw.decode("utf-16", "replace")
    else:
        try: text = raw.decode("utf-8-sig")
        except UnicodeDecodeError: text = raw.decode("cp1252", "replace")
    if "\0" in text: raise Stop(6, "{name} is not a file of values", name=os.path.basename(path))
    m = re.match(r"sep=(.)\r?\n", text)
    if m: sep, text = m[1], text[m.end():]
    elif str(path).lower().endswith(".tsv"): sep = "\t"
    else:
        # What parts it is what comes equally often in its first lines, outside quotes
        head = [re.sub(r'"[^"]*"', "", x) for x in text[:20000].splitlines()[:20] if x.strip()]
        best = [(min(h.count(s) for h in head), sum(h.count(s) for h in head), s) for s in "\t;|,"] if head else []
        sep = max(best)[2] if best and max(best)[0] else max(best, key=lambda b: b[1])[2] if best and max(b[1] for b in best) else ","
    csv.field_size_limit(MANY)
    rows = [r for r in csv.reader(io.StringIO(text, newline=""), delimiter=sep)]
    while rows and not any(x.strip() for x in rows[-1]): rows.pop()
    if len(rows) > F.ROWS or max([0] + [len(r) for r in rows]) > F.COLS or sum(len(r) for r in rows) > T.MOST:
        raise Stop(6, "{name} has more cells than a table can hold", name=os.path.basename(path))
    if any(len(x) > F.LONGEST for r in rows for x in r): raise Stop(6, "{name} has more words in one cell than a table can hold", name=os.path.basename(path))
    # A point or a comma before the decimals: what a file's numbers say, not what is usual here
    m = T.Marks({}); m.months, m.names, m.day, m.first_month = marks.months, marks.names, marks.day, marks.first_month
    cells = [x.strip() for r in rows[:400] for x in r]
    if sep != "," and sum(1 for x in cells if re.fullmatch(r"-?[\d. ]*\d,\d+", x)) > sum(1 for x in cells if re.fullmatch(r"-?[\d, ]*\d\.\d+", x)): m.point, m.comma = ",", "."
    # 24.12.26 is a day only where a whole column is written so: one alone may be a version
    short = re.compile(r"\d{1,2}\.\d{1,2}\.(\d\d)$")
    m.days = {x for x in range(max([0] + [len(r) for r in rows])) for col in [[r[x].strip() for r in rows[1:] if x < len(r) and r[x].strip()]] if len(col) > 1 and all(short.match(c) for c in col)}
    m.loose = False
    return rows, m


def from_csv(path, marks):
    """A table from such a file. What starts with = in someone else's file is words, never a formula."""
    rows, m = read_csv(path, marks)
    t = T.Table(marks, moment)
    now = moment()
    for y, r in enumerate(rows):
        for x, s in enumerate(r):
            s = s.strip()
            if not s: continue
            m.loose = x in m.days
            if s[0] == "'" and T.runs(s[1:]): s = s[1:]; kept, look = "'" + s, {}
            else: kept, look = ("'" + s, {}) if s[0] in "='" else T.entry(s, m, now)
            t.cells[(y, x)] = (T.whole(kept), look)
    first = [T.value_of(t.cells.get((0, x), ("",))[0]) for x in range(max([0] + [len(r) for r in rows]))]
    t.heading = len(rows) > 1 and all(isinstance(v, str) for v in first) and len(set(v.casefold() for v in first)) == len(first)
    t.forget()
    return t


def make(name, t):
    """A new file for a table, under a name nothing has yet."""
    with Lock():
        for _ in range(20):
            i = free(FOLDER, plain_name(name), END)
            try: write_whole(path_of(i), t.text().encode(), new=True); renamed_steps(i, None); return i
            except FileExistsError: continue
            except OSError: raise Stop(1, "{name} cannot be written", name=plain_name(name))
    raise Stop(1, "{name} cannot be written", name=plain_name(name))


def brought(src, marks):
    """The table in a file from anywhere: one of Grid's own, or one of values."""
    if not src.endswith(END): return from_csv(src, marks)
    t = load(src, marks)
    readable(os.path.basename(src), t)
    return t


def rename(i, name):
    with Lock():
        if not os.path.isfile(path_of(i)): raise Stop(4, "There is no table called {name}", name=i[:-len(END)])
        if not name.strip(): raise Stop(2, "A table needs a name")
        to = free(FOLDER, plain_name(name), END, path_of(i))
        if to != i:
            try: os.rename(path_of(i), path_of(to))
            except OSError: raise Stop(1, "{name} cannot be written", name=plain_name(name))
            renamed_steps(to, None); renamed_steps(i, to)
        return to


def trash(path):
    """Into the Trash, where Files can put it back; by hand where gio has none for that disk."""
    try:
        if subprocess.run(["gio", "trash", "--", path], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0: return
    except OSError: pass
    if not os.path.lexists(path): return
    from urllib.parse import quote
    root = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share"), "Trash")
    for d in ("files", "info"): os.makedirs(os.path.join(root, d), exist_ok=True)
    base, end = os.path.splitext(os.path.basename(path))
    name, n = base + end, 2
    while os.path.lexists(os.path.join(root, "files", name)) or os.path.exists(os.path.join(root, "info", name + ".trashinfo")): name, n = "%s %d%s" % (base, n, end), n + 1
    info = os.path.join(root, "info", name + ".trashinfo")
    with open(info, "w") as f: f.write("[Trash Info]\nPath=%s\nDeletionDate=%s\n" % (quote(path), time.strftime("%Y-%m-%dT%H:%M:%S")))
    try: os.rename(path, os.path.join(root, "files", name))
    except OSError: os.unlink(info); raise Stop(1, "It could not be moved to the Trash")


def untrash(path, data):
    """Back from the Trash, the newest that was at this place; where that cannot be found, what stood in it is written again."""
    from urllib.parse import unquote
    root, best = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share"), "Trash"), None
    try: infos = [f for f in os.listdir(os.path.join(root, "info")) if f.endswith(".trashinfo")]
    except OSError: infos = []
    for f in infos:
        try:
            with open(os.path.join(root, "info", f), encoding="utf-8") as g: said = dict(x.split("=", 1) for x in g.read().splitlines() if "=" in x)
        except (OSError, ValueError): continue
        kept = os.path.join(root, "files", f[:-len(".trashinfo")])
        if unquote(said.get("Path", "")) == path and os.path.isfile(kept) and (best is None or said.get("DeletionDate", "") > best[0]): best = (said.get("DeletionDate", ""), kept, os.path.join(root, "info", f))
    i = free(FOLDER, os.path.basename(path)[:-len(END)], END)
    if best:
        try: os.rename(best[1], path_of(i)); os.unlink(best[2]); return i
        except OSError: pass
    try: write_whole(path_of(i), data, new=True)
    except OSError: raise Stop(1, "{name} cannot be written", name=i[:-len(END)])
    return i


def sent_out(i, t, to):
    """A copy for other programs: to is a file ending in .csv, .tsv or .ods. Never over another file."""
    end = os.path.splitext(to)[1].lower()
    if end not in (".csv", ".tsv", ".ods"): raise Stop(2, "Say a file that ends in .csv, .tsv or .ods")
    if end == ".ods":
        import ods
        data = ods.written(t, i[:-len(END)])
    else: data = t.csv("\t" if end == ".tsv" else ",").encode("utf-8")
    try: write_whole(to, data, new=True)
    except FileExistsError: raise Stop(5, "{file} is there already", file=to.replace(HOME, "~", 1))
    except OSError: raise Stop(1, "{file} cannot be written", file=to.replace(HOME, "~", 1))


def verb(name, args, marks):
    """What each command does. Answers {out, say, with}."""
    def want(least, most=None):
        if not least <= len(args) <= (most if most is not None else least): raise Stop(2, "usage")
    if name == "list":
        want(0)
        rows = []
        for i, s in tables():
            try: t = load(path_of(i), marks); last = t.last(); rows.append({"id": i, "name": i[:-len(END)], "modified": s[0] // 10 ** 9, "rows": last[0] + 1, "columns": last[1] + 1, "excerpt": excerpt(t)})
            except Stop as e: rows.append({"id": i, "name": i[:-len(END)], "modified": s[0] // 10 ** 9, "problem": e.say})
        return {"json": {"folder": FOLDER, "tables": rows}, "out": "\n".join("%s  (%d \u00d7 %d)" % (r["name"], r.get("rows", 0), r.get("columns", 0)) for r in rows)}
    if name == "show":
        want(1, 2)
        i = find(args[0]); t = load(path_of(i), marks)
        parts = areas_of(args[1], t) if len(args) > 1 else [area_of("", t)]
        lines, cells, left = [], {}, 4000
        for a, l, b, r in parts:
            b, r = min(b, max(a, t.last()[0])), min(r, max(l, t.last()[1]))
            lines.append("| | " + " | ".join(letters(x) for x in range(l, r + 1)) + " |")
            for y in range(a, b + 1):
                if left <= 0: lines.append("\u2026 up to row %d: say the rows you want, such as %d:%d" % (b + 1, y + 1, min(b + 1, y + 200))); break
                row = []
                for x in range(l, r + 1):
                    left -= 1
                    k = t.cells.get((y, x), ("",))[0]
                    s = in_words(t, (y, x)).replace("|", "\\|")
                    if k: cells[cell_name(y, x)] = {"shows": in_words(t, (y, x)), **({"formula": k} if k[0] == "=" else {})}
                    row.append(s + ("  `" + k + "`" if k[:1] == "=" else ""))
                lines.append("| %d | " % (y + 1) + " | ".join(row) + " |")
        head = "%s, %d rows and %d columns in use%s" % (i[:-len(END)], t.last()[0] + 1, t.last()[1] + 1, ", headings in row 1" if t.heading else "")
        return {"json": {"id": i, "heading": t.heading, "cells": cells}, "out": head + "\n" + "\n".join(lines)}
    if name == "new":
        want(1, 15)
        t = T.Table(marks, moment)
        rows = [split_row(a) for a in args[1:]]
        if rows:
            t.heading = len(rows) > 1 and all(c and isinstance(T.value_of(T.entry(c, marks, moment())[0]), str) and c[0] != "=" for c in rows[0])
            try: t.enter((0, 0), rows)
            except Wrong as w: raise Stop(2, w.say, **w.args_)
        i = make(args[0], t)
        return {"json": {"id": i}, "out": answers(t, {k: (None, v) for k, v in t.cells.items()}), "say": "{name} is made", "with": {"name": i[:-len(END)]}}
    if name == "set":
        want(3, 16)
        def do(t):
            a = area_of(args[1], t)
            if a[:2] != a[2:]: raise Stop(2, "Say the one cell to start from, such as B2")
            t.enter(a[:2], [split_row(x) for x in args[2:]])
        i, t, diff, step, _ = change(args[0], marks, do)
        if not step: return {"say": "It stands that way already"}
        return {"out": answers(t, diff), "count": len(diff), "one": "{n} cell changed in {name}", "say": "{n} cells changed in {name}", "with": {"name": i[:-len(END)]}}
    if name == "clear":
        want(2)
        i, t, diff, step, _ = change(args[0], marks, lambda t: t.clear(areas_of(args[1], t)))
        if not step: return {"say": "It stands that way already"}
        return {"out": answers(t, {}), "count": len(diff), "one": "{n} cell emptied in {name}", "say": "{n} cells emptied in {name}", "with": {"name": i[:-len(END)]}}
    if name in ("insert", "delete"):
        want(2, 3)
        n = args[2] if len(args) > 2 else "1"
        if not re.fullmatch(r"[1-9]\d{0,3}", n): raise Stop(2, "{n} is no number of rows or columns", n=n)
        def do(t):
            down, at = line_of(args[1], t)
            (t.make_room if name == "insert" else t.close_up)(down, at, int(n))
            return {"down": down, "at": at, "delta": int(n) if name == "insert" else -int(n)}
        i, t, diff, step, shift = change(args[0], marks, do, True)
        down = shift["down"]
        if not step: return {"say": "It stands that way already"}
        says = {("insert", True): ("{n} row added to {name}", "{n} rows added to {name}"), ("insert", False): ("{n} column added to {name}", "{n} columns added to {name}"),
                ("delete", True): ("{n} row taken out of {name}", "{n} rows taken out of {name}"), ("delete", False): ("{n} column taken out of {name}", "{n} columns taken out of {name}")}[(name, down)]
        return {"out": answers(t, {}), "count": int(n), "one": says[0], "say": says[1], "with": {"name": i[:-len(END)]}}
    if name == "sort":
        want(2, 3)
        if len(args) > 2 and args[2] not in ("up", "down"): raise Stop(2, "usage")
        def do(t):
            down, c = line_of(args[1], t)
            if down: raise Stop(2, "{line} is no row or column: say 3, C or a column's heading", line=args[1])
            t.sort(c, args[2:] == ["down"])
        i, t, diff, step, _ = change(args[0], marks, do, True)
        return {"say": "{name} is sorted by {column}" if step else "It stands that way already", "with": {"name": i[:-len(END)], "column": args[1]}}
    if name == "style":
        want(3, 16)
        look = {}
        for w in args[2:]:
            k, _, v = w.partition("=")
            k, v = k.strip().lower(), v.strip()
            if k == "plain" and not v: look = {x: None for x in T.LOOK if x not in ("places", "sign", "after")}
            elif k in ("bold", "italic") and v.lower() in ("", "on", "off"): look[k] = None if v.lower() == "off" else True
            elif k in ("fill", "ink") and v.lower() in T.TINTS + ("none",): look[k] = None if v.lower() == "none" else v.lower()
            elif k == "side" and v.lower() in ("left", "middle", "right", "none"): look[k] = None if v.lower() == "none" else v.lower()
            elif k == "form" and v.split(":")[0].lower() in T.FORMS + ("none",):
                look = {"form": None if v.lower() == "none" else v.split(":")[0].lower(), **look}
                if v.lower().startswith("money:") and 0 < len(v[6:]) <= 4: look["sign"] = v[6:]
            elif k == "places" and re.fullmatch(r"\d|10", v): look[k] = int(v)
            else: raise Stop(2, "{look} is no look: say bold, italic, fill=green, ink=red, side=right, form=money:€, form=percent, form=date or places=2", look=w)
        i, t, diff, step, _ = change(args[0], marks, lambda t: t.dress(areas_of(args[1], t), look))
        if not step: return {"say": "It stands that way already"}
        return {"count": len(diff), "one": "{n} cell changed in {name}", "say": "{n} cells changed in {name}", "with": {"name": i[:-len(END)]}}
    if name == "headings":
        want(2)
        if args[1] not in ("on", "off"): raise Stop(2, "usage")
        def do(t): t.heading = args[1] == "on"; t.forget()
        i, t, diff, step, _ = change(args[0], marks, do)
        return {"say": ("The first row of {name} is its headings" if t.heading else "The first row of {name} is a row like the others") if step else "It stands that way already", "with": {"name": i[:-len(END)]}}
    if name == "rename":
        want(2)
        i = find(args[0])
        to = rename(i, args[1])
        if to != i: way_back("grid", "rename", to[:-len(END)], i[:-len(END)])
        return {"say": "{name} is called {new} now", "with": {"name": i[:-len(END)], "new": to[:-len(END)]}} if to != i else {"say": "It stands that way already"}
    if name == "remove":
        want(1)
        i = find(args[0])
        with Lock(): trash(path_of(i))
        return {"say": "{name} is in the Trash", "with": {"name": i[:-len(END)]}}
    if name == "back":
        want(1)
        if not re.fullmatch(r"[0-9a-f]{10}", args[0]): raise Stop(2, "usage")
        try:
            with open(os.path.join(STATE, "steps", args[0] + ".json"), encoding="utf-8") as f: s = json.load(f)
        except (OSError, ValueError): raise Stop(4, "That change is no longer kept")
        diff = {F.cell_at(k): (look_of(a), look_of(b)) for k, (a, b) in s["cells"].items()}
        wide = lambda x: (x[0], {int(k): v for k, v in x[1].items()})
        def do(t):
            if s.get("moves") and seal(t) != s.get("is"): raise Stop(5, "It was changed again since, so it is left as it is")
            put_back(t, diff, wide(s["before"]), wide(s["after"]))
        i, t, _, step, _ = change(s["table"], marks, do, bool(s.get("moves")))
        return {"say": "{name} is as it was before" if step else "It stands that way already", "with": {"name": i[:-len(END)]}}
    if name == "import":
        want(1)
        src = os.path.abspath(os.path.expanduser(args[0]))
        if not os.path.isfile(src): raise Stop(4, "There is no file {file}", file=args[0])
        i = make(os.path.splitext(os.path.basename(src))[0], brought(src, marks))
        return {"json": {"id": i}, "say": "{name} is made from {file}, which is left as it is", "with": {"name": i[:-len(END)], "file": os.path.basename(src)}}
    if name == "export":
        want(2)
        i = find(args[0])
        to = os.path.abspath(os.path.expanduser(args[1]))
        if os.path.isdir(to): to = os.path.join(to, free(to, i[:-len(END)], ".csv"))
        if not os.path.isdir(os.path.dirname(to)): raise Stop(4, "There is no folder {folder}", folder=os.path.dirname(to).replace(HOME, "~", 1))
        sent_out(i, load(path_of(i), marks), to)
        return {"json": {"file": to}, "say": "{name} is copied to {file}", "with": {"name": i[:-len(END)], "file": to.replace(HOME, "~", 1)}}
    raise Stop(2, "usage")


# --- The window's own ---

class Desk:
    """The table that is open, its undo, and what the window has been told of it."""
    def __init__(self, marks):
        self.marks = marks
        self.history = {}      # recent tables in this window, keyed by id and checked against the file on return
        self.revision = 0      # changes between opening a cell for editing and committing its draft
        self.shut()
        self.heard = {}        # what the list said of a file, by its mark
        self.held = None       # what was copied
        self.binned = None     # the table last put in the Trash, and what stood in it

    def shut(self):
        self.free()
        self.id, self.t, self.mark, self.base = "", None, None, ({}, (False, {}))
        self.past, self.next, self.told, self.stood = [], [], {}, {}
        self.owed = False      # a change is not written yet
        self.moved = False     # and it put cells in other places
        self.seen = set()      # the kept changes there were at the last look

    # From a change here until it is written the lock is this window's, so a command waits that moment instead of
    # changing the table under it.
    lock, since = None, 0.0
    def hold(self):
        if self.lock is None: self.lock, self.since = Lock().__enter__(), time.monotonic()
    def free(self):
        if self.lock is not None: self.lock.__exit__(); self.lock = None

    # What stands in the file, and what stands here
    def stand(self, i):
        """The table in a file as it is this moment, and the file's stamp: read again when it changed meanwhile."""
        p = path_of(i)
        if os.path.islink(p): raise Stop(6, "{name} is a link to a file elsewhere: open that one", name=i[:-len(END)])
        for _ in range(5):
            now = stamp(p)
            t = load(p, self.marks)
            if now and stamp(p) == now: return t, now
        raise Stop(5, "Another change is still being written")

    def open(self, i):
        seen = {f for _, f in steps()}
        t, mark = self.stand(i)
        if self.id and not self.owed and (self.past or self.next):
            self.history[self.id] = (self.mark, seal(self.t), self.past, self.next)
            if len(self.history) > 16: del self.history[next(iter(self.history))]
        self.shut()
        self.id, self.t, self.mark, self.seen = i, t, mark, seen
        self.revision += 1
        saved = self.history.pop(i, None)
        if saved and saved[0] == mark and saved[1] == seal(t):
            self.past, self.next = saved[2:]
        self.base = (dict(t.cells), shape(t))

    def look(self):
        """Another hand may have changed the file: its changes come in, as one step of this window's undo. Stop when it
        is gone or no longer a table: what is here is never written over what is there then."""
        if not self.id: return None
        now = stamp(path_of(self.id))
        if now == self.mark: return None
        if now is None:
            # Under another name it is the same file still
            i = next((n for n, s in tables() if s == self.mark), None)
            if i is None: raise Stop(4, "{name} is no longer in its folder. Make a copy to keep what is here", name=self.id[:-len(END)])
            self.id = i
            return {"who": "", "cells": [], "count": 0, "name": i[:-len(END)]}
        try: t, now = self.stand(self.id)
        except Stop: raise Stop(6, "{name} was changed by another program and cannot be read now. Make a copy to keep what is here", name=self.id[:-len(END)])
        theirs = differs(self.base[0], t.cells)
        new = [f for _, f in steps() if f not in self.seen]
        by = [s for s in (step_of(f) for f in new) if s.get("table") == self.id]
        # Only a command that accounts for the entire transition can tell the editor where a row went.
        # An untracked rewrite or a batch may include a sort, even if the labels are unchanged.
        known = len(by) == 1 and by[0].get("mark") == list(self.mark) and by[0].get("is") == seal(t)
        moves = not known or bool(by[0].get("moves"))
        if self.owed and theirs and (self.moved or moves):
            # Rows moved on one side and cells changed on the other: which cell is which can no longer be told
            raise Stop(5, "{name} was changed elsewhere at the same time. Make a copy to keep what is here", name=self.id[:-len(END)])
        self.seen.update(new)
        was, old = dict(self.t.cells), shape(self.t)
        mine = differs(self.base[0], self.t.cells) if self.owed else {}
        self.t.cells, self.t.lost = dict(t.cells), t.lost
        for k, (_, b) in mine.items(): self.t.put(k, *(b or ("", {})))
        if not self.owed or shape(self.t) == self.base[1]: self.t.heading, self.t.widths = t.heading, dict(t.widths)
        self.t.forget()
        self.mark, self.base = now, (dict(t.cells), shape(t))
        diff = differs(was, self.t.cells)
        if not diff and old == shape(self.t): return None
        self.revision += 1
        self.past.append((diff, old, shape(self.t))); self.next = []
        return {"who": by[-1].get("who", "") if by else "", "cells": [list(k) for k in list(theirs)[:4000]], "count": len(theirs),
                "moves": moves, "shift": by[0].get("shift") if known and moves else None}

    def write(self):
        """The change just made goes to the file, on top of what another made meanwhile."""
        if not self.owed: self.free(); return
        try:
            self.hold()
            came = self.look()
            readable(self.id, self.t)
            self.mark = write_whole(path_of(self.id), self.t.text().encode())
            self.base, self.owed, self.moved = (dict(self.t.cells), shape(self.t)), False, False
        finally: self.free()
        return came

    def step(self, do):
        old, before = dict(self.t.cells), shape(self.t)
        try: got = do()
        except BaseException:
            self.t.cells, (self.t.heading, self.t.widths) = old, before
            self.t.forget()
            raise
        diff, after = differs(old, self.t.cells), shape(self.t)
        if diff or before != after:
            self.past.append((diff, before, after)); self.next = []
            if len(self.past) > 400: self.past.pop(0)
            self.owed = True
        return got

    def turn(self, back):
        a, b = (self.past, self.next) if back else (self.next, self.past)
        if not a: return None
        diff, before, after = a.pop()
        for k, (x, y) in diff.items():
            v = x if back else y
            if v is None: self.t.cells.pop(k, None)
            else: self.t.cells[k] = v
        self.t.heading, self.t.widths = (before[0], dict(before[1])) if back else (after[0], dict(after[1]))
        self.t.forget()
        b.append((diff, before, after))
        self.owed = True
        ks = list(diff)
        return [min(k[0] for k in ks), min(k[1] for k in ks), max(k[0] for k in ks), max(k[1] for k in ks)] if ks else None

    def cell(self, at):
        kept, own = self.t.cells[at]
        s, kind = self.t.show(at)
        out = {"t": s, "k": kind}
        look = {k: v for k, v in own.items() if k in ("bold", "italic", "side", "fill", "ink")}
        if look: out["l"] = look
        typed = self.t.typed(at)
        if typed != s: out["i"] = typed
        v = self.t.values.get(at)
        if kind == "e": out["w"] = why(v)
        elif kind == "s":
            lo, hi = min(v.points), max(v.points)
            out["p"] = [round((p - lo) / (hi - lo), 4) if hi > lo else 0.5 for p in v.points]
        elif kind == "n":
            f = self.t.form(at)
            if f.get("form") in (None, "number") and f.get("places") is None and v != int(v): out["v"] = v
            if f.get("form"): out["f"] = f["form"]
        return out

    def news(self):
        """What the window does not know yet: the cells that show something else now, and the ones that show nothing."""
        self.t.work()
        # A cell that is no formula shows the same as long as it stands as it was: only the rest is looked at again.
        trees, was, told, now = self.t.trees, self.stood, self.told, {}
        for k, v in self.t.cells.items(): now[k] = told[k] if k not in trees and k in told and was.get(k) is v else self.cell(k)
        self.stood = dict(self.t.cells)
        cells = {"%d,%d" % k: v for k, v in now.items() if self.told.get(k) != v}
        gone = ["%d,%d" % k for k in self.told if k not in now]
        self.told = now
        last = self.t.last()
        return {"cells": cells, "gone": gone, "info": {"id": self.id, "revision": self.revision, "name": self.id[:-len(END)], "heading": self.t.heading, "rows": last[0] + 1, "cols": last[1] + 1,
                                                       "widths": {str(c): w for c, w in self.t.widths.items()}, "heads": {str(c): T.said_head(self.t.bare(self.t.cells[(0, c)][0])) for c in self.t.heads().values()}, "back": bool(self.past), "again": bool(self.next)}}

    def list(self):
        rows, heard = [], {}
        for i, s in tables():
            r = self.heard.get(i)
            if not r or r[0] != s:
                try: t = load(path_of(i), self.marks); last = t.last(); r = (s, {"id": i, "name": i[:-len(END)], "modified": s[0] // 10 ** 9, "excerpt": excerpt(t), "rows": last[0] + 1, "cols": last[1] + 1})
                except Stop as e: r = (s, {"id": i, "name": i[:-len(END)], "modified": s[0] // 10 ** 9, "excerpt": "", "problem": {"say": e.say, "with": e.with_}})
            heard[i] = r
            rows.append(r[1])
        self.heard = heard
        return rows

    def search(self, word):
        """Look beyond the short list excerpt without sending whole tables to the window."""
        needle, hits = folded(word), []
        for i, _ in tables():
            if needle in folded(i[:-len(END)]):
                hits.append(i)
                continue
            try: t = self.t if i == self.id else load(path_of(i), self.marks)
            except Stop: continue
            if any(needle in folded(cell[0]) for cell in t.cells.values()): hits.append(i)
        return hits

    # While a formula is typed: what it reads so far, and what could be typed next.
    def draft(self, src, caret, at_):
        out = {"areas": [], "offers": [], "call": None}
        if not src.startswith("="): return out
        try: ps = F.pieces(src[1:])
        except Wrong:
            try: ps = F.pieces(src[1:caret])
            except Wrong: ps = []
        at, heads = 1, self.t.heads()
        self.t.work()
        within = []             # the function each bracket belongs to, and which of its arguments this is
        for i, p in enumerate(ps):
            start = at + len(p[2]); at = start + len(p[1])
            if p[1] == "(":
                f = ps[i - 1][1].upper() if i and ps[i - 1][0] == "word" else ""
                within.append([f, 0] if f in F.FUNCTIONS or not within else list(within[-1]))
            elif p[1] == ")": within and within.pop()
            elif p[1] in (",", ";") and within: within[-1][1] += 1
            try:
                if self.t.is_head(p, heads): c = heads[T.head_key(p[1])]; a = [at_[0], c, at_[0], c]
                elif p[0] == "cell": a = list(F.cell_at(p[1]) * 2)
                elif p[0] == "area": a = list(F.ends(p[1]))
                elif p[0] == "cols": a = [0, F.col_ends(p[1])[0], max(0, self.t.last()[0]), F.col_ends(p[1])[1]]
                elif p[0] in ("head", "word") and T.head_key(p[1].strip("[]")) in heads and not (i + 1 < len(ps) and ps[i + 1][1] == "("):
                    c, t, b = self.t.body(p[1].strip("[]"), None); a = [t, c, max(t, b), c]
                    if not (within and within[-1][0] in F.FUNCTIONS and F.stretches(*within[-1])): a = [at_[0], c, at_[0], c]
                else: continue
            except Wrong: continue
            out["areas"].append({"a": a, "from": start, "to": at})
        head = src[1:caret]
        m = re.search(r"(?:^|[^\w.$\]])(\[?[^\W\d][\w. ]*)$", head)
        if m and src[caret:caret + 1] not in ("(",) and not re.match(r"[\w.]", src[caret:caret + 1] or " ") and head.count('"') % 2 == 0:
            word = m[1]; w = word.strip("[").casefold()
            if w and not (F.cell_at(word) and len(word) > 1):
                for k, c in heads.items():
                    name = self.t.bare(self.t.cells[(0, c)][0])
                    if k.startswith(w) and k != w: out["offers"].append({"put": T.said_head(name), "say": name, "column": letters(c)})
                for f in sorted(F.FUNCTIONS):
                    if f.casefold().startswith(w): out["offers"].append({"put": f + "(", "say": f, "how": F.FUNCTIONS[f][3]})
                out["offers"], out["word"] = out["offers"][:7], len(word)
        # The function the caret is in, and which of its arguments
        stack, quote = [], False
        for m in re.finditer(r'"|([^\W\d][\w.]*)?\(|\)|,|;', head):
            if m[0] == '"': quote = not quote
            elif quote: continue
            elif m[0].endswith("("): stack.append([m[1].upper() if m[1] else "", 0])
            elif m[0] == ")": stack and stack.pop()
            elif stack: stack[-1][1] += 1
        inside = next((s for s in reversed(stack) if s[0] in F.FUNCTIONS), None)
        if inside: out["call"] = {"name": inside[0], "how": F.FUNCTIONS[inside[0]][3], "at": inside[1]}
        return out

    def do(self, r):
        """One request of the window's. The answer has what changed in what it shows."""
        d, t = r.get("do"), self.t
        got = {}
        if d == "list": return {"list": self.list(), "folder": FOLDER}
        if d == "search": return {"matches": self.search(r["word"])}
        if d == "open":
            self.open(r["id"])
            return {**self.news(), "whole": True}
        if d == "new":
            t = T.Table(self.marks, moment)
            t.heading = True
            if r.get("rows"): t.enter((0, 0), r["rows"])
            for c, w in (r.get("widths") or {}).items(): t.widths[int(c)] = int(w)
            for a, look in r.get("looks") or []: t.dress([a], look)
            self.open(make(r.get("name") or "Table", t))
            return {**self.news(), "whole": True, "made": True}
        if d == "import":
            src = r["file"]
            i = make(os.path.splitext(os.path.basename(src))[0], brought(src, self.marks))
            self.open(i)
            return {**self.news(), "whole": True, "from": os.path.basename(src)}
        if d == "remove":
            i = r.get("id") or self.id
            if i == self.id: self.write()
            with Lock():
                try:
                    with open(path_of(i), "rb") as f: data = f.read()
                except OSError: raise Stop(4, "There is no table called {name}", name=i[:-len(END)])
                trash(path_of(i))
            self.binned = (path_of(i), data)
            if i == self.id: self.shut()
            return {**({"shut": True} if not self.id else {}), "say": "{name} is in the Trash", "with": {"name": i[:-len(END)]}, "binned": i}
        if d == "unremove":
            if not self.binned: return {}
            with Lock(): i = untrash(*self.binned)
            self.binned = None
            self.open(i)
            return {**self.news(), "whole": True}
        if d == "duplicate":
            # The open one as it stands here: the way to keep it when its own file is gone or spoilt
            if r["id"] == self.id: t = self.t
            else: t, _ = self.stand(r["id"]); readable(r["id"], t)
            self.open(make(r["id"][:-len(END)], t))
            return {**self.news(), "whole": True}
        if d == "save": return {}       # serve flushed the file before accepting this request
        if d == "close": self.shut(); return {"shut": True}
        if t is None: return {}
        if d == "look":
            came = self.look()
            return {**self.news(), "came": came} if came else {}
        if d == "sums": return {"sums": t.sums(r["areas"]), "reads": t.reads_of(tuple(r["at"])) if r.get("at") else []}
        if d == "find":
            word = folded(r["word"])
            t.work()
            hits = [k for k in sorted(t.cells) if word and (word in folded(t.show(k)[0]) or word in folded(t.cells[k][0]))]
            return {"found": [list(k) for k in hits[:2000]], "count": len(hits)}
        if d == "draft": return {"draft": self.draft(r["src"], r["caret"], r.get("at") or [0, 0])}
        if d == "tick": t.forget(); return self.news()
        if d == "rename":
            self.write()
            self.id = rename(self.id, r["name"])      # the same file, so its stamp stands
            return {**self.news(), "renamed": True}
        if d == "copy":
            self.held = dict(t.copy(r["area"]), id=self.id, cut=bool(r.get("cut")))
            return {"copied": self.held["text"]}
        if d == "export":
            to = r["file"]
            to = os.path.join(os.path.dirname(to), free(os.path.dirname(to), *os.path.splitext(os.path.basename(to))))
            sent_out(self.id, t, to)
            return {"say": "{name} is copied to {file}", "with": {"name": self.id[:-len(END)], "file": to.replace(HOME, "~", 1)}, "file": to}
        # What changes the table. Another hand's change comes in first, so this one lands on what is really there.
        self.hold()
        try: return self.alter(d, r, got)
        finally:
            if not self.owed: self.free()

    def alter(self, d, r, got):
        came, t = self.look(), self.t
        readable(self.id, t)
        if (came and came.get("moves")) or r.get("revision", self.revision) != self.revision:
            # A refresh may already have run, but the editor was still committing to the old address.
            return {**self.news(), "came": came, "say": "The table changed. Review your edit and try again.", "with": {}, "missed": True}
        if d == "set": self.step(lambda: t.enter(tuple(r["at"]), r["rows"]))
        elif d == "clear": self.step(lambda: t.clear(r["areas"]))
        elif d == "total":
            got["area"] = self.step(lambda: t.add_up(r["area"], r.get("name", "SUM")))
            if got["area"] is None: raise Stop(2, "There are no numbers to add up here")
        elif d == "plain": self.step(lambda: t.dress(r["areas"], {k: None for k in T.LOOK if k not in ("places", "sign", "after")}))
        elif d == "dress": self.step(lambda: t.dress(r["areas"], r["look"]))
        elif d == "insert": self.step(lambda: t.make_room(r["down"], r["at"], r["count"]))
        elif d == "delete": self.step(lambda: t.close_up(r["down"], r["at"], r["count"]))
        elif d == "sort": got["sorted"] = self.step(lambda: t.sort(r["column"], r.get("falling", False), r.get("area")))
        elif d == "fill": self.step(lambda: t.fill(r["from"], r["to"]))
        elif d == "heading":
            def turn(): t.heading = bool(r["on"]); t.forget()
            self.step(turn)
        elif d == "width":
            def wide():
                for c, w in r["widths"].items(): t.widths[int(c)] = max(24, min(1200, int(w)))
            self.step(wide)
        elif d == "paste":
            h, text = self.held, r["text"].replace("\r\n", "\n")
            if h and h["text"] == text.rstrip("\n") or h and h["text"] == text:
                cut = h["cut"] and h["id"] == self.id and r.get("move", True) is True
                if cut: self.held, got["moved"] = None, True      # cut once, pasted once, whether it could be or not
                got["area"] = self.step(lambda: t.paste(h, r["areas"], cut))[-1]
            else:
                rows = [x.split("\t") for x in text.rstrip("\n").split("\n")]
                if '"' in text:         # words in quotes may run over lines, when every quote is closed; else they are only quotes
                    csv.field_size_limit(MANY)
                    try: rows = list(csv.reader(io.StringIO(text.rstrip("\n"), newline=""), delimiter="\t", strict=True))
                    except csv.Error: pass
                a = r["areas"][0]
                if len(rows) == 1 and len(rows[0]) == 1: rows = [[rows[0][0]] * (a[3] - a[1] + 1)] * min(a[2] - a[0] + 1, 5000)
                self.step(lambda: t.enter((a[0], a[1]), rows))
                got["area"] = (a[0], a[1], a[0] + len(rows) - 1, a[1] + max(len(x) for x in rows) - 1)
        elif d in ("undo", "redo"): got["area"] = self.turn(d == "undo")
        else: return {}
        if self.owed and d in ("insert", "delete", "sort", "undo", "redo") or got.pop("moved", False): self.moved = True
        return {**self.news(), "owed": self.owed, **got, **({"came": came} if came else {})}


def serve(marks):
    out = sys.stdout
    desk = Desk(marks)
    def say(v): out.write(json.dumps(v, ensure_ascii=False, separators=(",", ":")) + "\n"); out.flush()
    def write():
        if not desk.owed: return
        try:
            came = desk.write()
            say({"kept": True, **({**desk.news(), "came": came} if came else {})})
        except Exception as e:
            if not isinstance(e, (Stop, OSError)): print("grid: %s: %s" % (type(e).__name__, e), file=sys.stderr)
            say({"kept": False, "say": e.say if isinstance(e, Stop) else "{name} cannot be written", "with": e.with_ if isinstance(e, Stop) else {"name": desk.id[:-len(END)]}})
    buf = b""
    fd = sys.stdin.fileno()
    while True:
        more = os.read(fd, 1 << 20)
        if not more: break
        buf += more
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            n = None
            try:
                r = json.loads(line)
                if not isinstance(r, dict): raise ValueError("no request")
                n = r.get("n")
                if r.get("do") in ("open", "new", "import", "close", "remove", "rename", "unremove", "duplicate", "save"):
                    discard = r.get("do") == "close" and r.get("leave") is True
                    if not discard: write()
                    copy = r.get("do") == "duplicate" and r.get("id") == desk.id
                    if desk.owed and not (discard or copy): raise Stop(1, "{name} cannot be written", name=desk.id[:-len(END)])
                if r.get("do") in ("open", "rename", "remove", "duplicate") and r.get("id") is not None and not id_ok(r["id"]): raise Stop(2, "{name} is not a table", name=str(r["id"]))
                say({"n": n, "ok": True, **desk.do(r)})
            except Stop as e: say({"n": n, "ok": False, "code": e.code, "say": e.say, "with": {k: str(v) for k, v in e.with_.items()}})
            except Wrong as e: say({"n": n, "ok": False, "say": e.say, "with": {k: str(v) for k, v in e.args_.items()}})
            except Exception as e:        # whatever one request does, the table and the next request stand
                print("grid: %s: %s" % (type(e).__name__, e), file=sys.stderr)
                say({"n": n, "ok": False, "say": "That did not work", "with": {}})
        # A failed write frees the lock. Polling the folder must not then save a draft
        # while the person is deciding whether to retry, copy it or discard it.
        if desk.owed and desk.lock is not None and (time.monotonic() - desk.since > 1 or not select.select([fd], [], [], 0.05)[0]): write()
    write()


def main(argv):
    marks = T.Marks()
    sys.setrecursionlimit(6000)              # a long formula is a deep one
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if argv[:1] == ["serve"]: return serve(marks) or 0
    try: print(json.dumps(verb(argv[0] if argv else "", argv[1:], marks), ensure_ascii=False))
    except Stop as e:
        print(json.dumps({"code": e.code, "say": e.say, "with": {k: str(v) for k, v in e.with_.items()}}, ensure_ascii=False))
        return e.code
    return 0


if __name__ == "__main__":
    try: sys.exit(main(sys.argv[1:]))
    except BrokenPipeError: sys.exit(1)
