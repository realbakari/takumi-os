#!/usr/bin/env python3
"""What stops a window from loading that a text search does not see (test/qml): a property set twice in one object
("Property value set multiple times"), an import that leaves the folder Quickshell loads from (an app's folder
is shell/apps: what is outside is reached through its Look and Parts links, or not at all),
a parent where there is none, and a Behavior whose time is read too late."""
import re, sys
from pathlib import Path

shell = Path("shell"); bad = 0
def say(f, n, what):
    global bad; bad = 1; print(f"{f}:{n}: {what}")

def bare(text):
    """Comments and strings blanked, lines kept."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("//", i):
            while i < n and text[i] != "\n": i += 1
            continue
        if text.startswith("/*", i):
            j = text.find("*/", i + 2); j = n if j < 0 else j + 2
            out.append(re.sub(r"[^\n]", " ", text[i:j])); i = j; continue
        if c in "\"'`":
            j = i + 1
            while j < n and text[j] != c and (c == "`" or text[j] != "\n"): j += 2 if text[j] == "\\" else 1
            out.append('""' + "\n" * text.count("\n", i, min(j + 1, n))); i = j + 1; continue
        if c == "/" and re.search(r"[(,=:\[!&|?{};]\s*$", "".join(out[-12:])):   # a regular expression
            j, cls = i + 1, False
            while j < n and text[j] != "\n" and (cls or text[j] != "/"):
                if text[j] == "\\": j += 1
                elif text[j] == "[": cls = True
                elif text[j] == "]": cls = False
                j += 1
            out.append('""'); i = j + 1; continue
        out.append(c); i += 1
    return "".join(out)

for f in sorted(shell.rglob("*.qml")):
    if f.is_symlink() or any(p.is_symlink() for p in f.parents): continue
    raw = f.read_text(encoding="utf-8")
    root = shell / "apps" if (shell / "apps") in f.parents else shell
    for n, line in enumerate(raw.splitlines(), 1):
        m = re.match(r'\s*import\s+"([^"]+)"', line)
        if m and m[1].count("../") > len(f.parent.relative_to(root).parts):
            say(f, n, f'imports "{m[1]}", outside the folder Quickshell loads it from ({root})')
    stack, start, line = [], 0, 1          # each open brace: the names set in it, or None for code
    for m in re.finditer(r"[{};\n]|(?<![\w.])[a-z][\w.]*(?=\s*:(?!:))", text := bare(raw)):
        t = m[0]
        if t == "\n": line += 1; start = m.end() if stack and stack[-1] is not None else start
        elif t == "{":
            before = text[max(0, m.start() - 80):m.start()]
            stack.append({} if re.search(r"(?:^|[\s:\[,(])[A-Z]\w*(?:\.[A-Z]\w*)*\s*(?:on\s+[\w.]+\s*)?$", before) else None); start = m.end()
        elif t == "}":
            if stack: stack.pop()
            start = m.end()
        elif t == ";": start = m.end()
        elif stack and stack[-1] is not None and text[start:m.start()].strip() == "":
            if t in stack[-1]: say(f, line, f"{t} is set twice in one object (first on line {stack[-1][t]}): the file will not load")
            else: stack[-1][t] = line
    # Only what is drawn has a parent: inside a Connections, a Timer or a Process the word is not defined, and what
    # uses it stops there, seen only in the journal. Give the item an id.
    for m in re.finditer(r"(?<!\w)(Connections|Timer|Process|FileView|IpcHandler|Socket|SocketServer)\s*\{", text):
        i, depth = m.end(), 1
        while depth and i < len(text): depth += (text[i] == "{") - (text[i] == "}"); i += 1
        for u in re.finditer(r"(?<![.\w])parent\b", text[m.end():i]):
            say(f, text.count("\n", 0, m.end() + u.start()) + 1, f"a {m[1]} has no parent: name the item it means with an id")
    # A Behavior starts its animation before the bindings inside it hear of the change: a time or curve chosen by what
    # the property follows (win.open ? enter : exit) is still the last one's, so things leave as slowly as they came.
    # Its own targetValue is right in time, and so is the value it leaves from (thing.opacity > 0.5).
    for m in re.finditer(r"(?<!\w)Behavior on ([\w.]+)\s*\{", text):
        i, depth = m.end(), 1
        while depth and i < len(text): depth += (text[i] == "{") - (text[i] == "}"); i += 1
        for u in re.finditer(r"(?:duration|bezierCurve|easing\.type)\s*:([^;?{}\n]*)\?(?![.?])", text[m.end():i]):
            if not re.search(r"\btargetValue\b|\." + re.escape(m[1]) + r"\b|\breduceMotion\b", u[1]):
                say(f, text.count("\n", 0, m.end() + u.start()) + 1, f"this Behavior picks its time by{u[1].rstrip()}, read too late: use its own targetValue")
sys.exit(bad)
