"""What a tool of an agent's did to files, read from what the agent says about it (its hooks' own words, documented by
each tool: docs/workshop.md), and what a command's answer comes to in a few words."""
import difflib, os, re
from common import LINES, SECRET, code, plain

def shown(rows):
    """The lines worth showing: those round the first change, a line before it."""
    first = next((i for i, r in enumerate(rows) if r[:1] in "+-"), 0)
    return [r[:1] + code(r[1:]) for r in rows[max(0, first - 1):][:LINES]]
def compare(old, new):
    """(added, removed, rows) between two texts."""
    rows = [r for r in difflib.unified_diff(old.splitlines(), new.splitlines(), lineterm="", n=2) if not r.startswith(("---", "+++", "@@"))]
    return sum(r[0] == "+" for r in rows), sum(r[0] == "-" for r in rows), rows
def private(path):
    return bool(SECRET.search(path)) or os.path.islink(path)

def change(path, how, add, gone, rows, original=None):
    e = {"k": "file", "path": path, "how": how, "add": add, "del": gone}
    if private(path) or (original and private(original)): e["secret"] = True
    elif rows: e["code"] = shown(rows)
    return e

def patch(text, cwd):
    """apply_patch's own form: *** Update File, Add File, Delete File, Move to, then lines with +, - or a space."""
    out, path, original, how, rows = [], None, None, "", []
    def done():
        if path: out.append(change(path, how, sum(r[:1] == "+" for r in rows), sum(r[:1] == "-" for r in rows), rows, original))
    for line in text.splitlines():
        m = re.match(r"\*\*\* (Update|Add|Delete) File: (.+)", line)
        if m:
            done(); rows = []
            how = {"Update": "edit", "Add": "new", "Delete": "gone"}[m[1]]
            original = None
            path = whole(m[2].strip(), cwd)
        elif line.startswith("*** Move to: "): original, path = path, whole(line[13:].strip(), cwd)
        elif line.startswith(("***", "@@")): continue
        elif path and line[:1] in ("+", "-", " "): rows.append(line)
    done()
    return out
def whole(path, cwd):
    return os.path.normpath(os.path.join(cwd or "/", os.path.expanduser(path)))

def files(tool, given, answer, cwd):
    """The files one use of a tool changed."""
    given = given if isinstance(given, dict) else {}
    answer = answer if isinstance(answer, dict) else {}
    if tool == "apply_patch": return patch(str(given.get("command") or given.get("patch") or ""), cwd)
    path = given.get("file_path") or given.get("notebook_path") or given.get("filePath") or given.get("path")
    if not path: return []
    path = whole(str(path), cwd)
    hunks = answer.get("structuredPatch")
    if isinstance(hunks, list) and hunks:
        rows = [str(r) for h in hunks if isinstance(h, dict) for r in h.get("lines") or []]
        return [change(path, "edit", sum(r[:1] == "+" for r in rows), sum(r[:1] == "-" for r in rows), rows)]
    if tool in ("Write", "write", "write_file"):
        text = str(given.get("content") or "")
        old = answer.get("originalFile")
        if isinstance(old, str): return [change(path, "edit", *compare(old, text))]
        lines = text.splitlines()
        if answer.get("type") == "update":                       # it was there, and nobody said what it held
            return [change(path, "rewritten", None, None, ["+" + r for r in lines[:LINES]])]
        return [change(path, "new", len(lines), 0, ["+" + r for r in lines])]
    edits = given.get("edits") if isinstance(given.get("edits"), list) else [given]
    add = gone = 0; rows = []
    for e in edits:
        a, d, r = compare(str(e.get("old_string") or e.get("oldString") or ""), str(e.get("new_string") or e.get("newString") or e.get("new_source") or ""))
        add += a; gone += d; rows += r
    return [change(path, "edit", add, gone, rows)]

ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
def result(text, failed):
    """(kept, words) of a command's answer: how many tests passed and failed when it says so. No words when it says
    nothing Workshop can read: then the window says only that it finished or failed."""
    text = ANSI.sub("", str(text or ""))[-20000:]
    good = bad = None
    for line in reversed(text.splitlines()):
        p, f = re.search(r"\b(\d+) (?:tests? )?pass(?:ed|ing)\b", line), re.search(r"\b(\d+) (?:tests? )?fail(?:ed|ing|ures?)\b", line)
        if p and good is None: good = int(p[1])
        if f and bad is None: bad = int(f[1])
        if good is not None and bad is not None or (p and f): break
    if bad: failed = True
    out = {"state": "bad" if failed else "ok"}
    if good is not None: out["passed"] = good
    if bad: out["failed"] = bad
    m = re.match(r"\s*Exit code (\d+)", text)
    if failed and m: out["code"] = int(m[1])
    if failed and good is None and not bad:
        why = next((l for l in reversed(text.splitlines()) if re.search(r"error|fatal|cannot|not found|denied", l, re.I)), "")
        if why: out["why"] = plain(why, 120)
    return out
