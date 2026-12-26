#!/usr/bin/env python3
"""The guide's own rules (docs/writing-the-guide.md), read from its pages. A line for each one broken."""
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, "lib")
import guide  # noqa: E402

D = Path("guide")
bad = []
groups = guide.contents(str(D))
listed = [p["id"] for g in groups for p in g["pages"]]
files = sorted(f.stem for f in D.glob("*.md") if f.stem != "README")


def say(page, what):
    bad.append(f"{page}.md: {what}")


for p in listed:
    if p not in files:
        say("README", f"lists {p}.md, which is not there")
for p in files:
    if p not in listed:
        say("README", f"does not list {p}.md, so nobody finds it")
if len(set(listed)) != len(listed):
    say("README", "lists a page twice")

book = {p["id"]: p for g in guide.book(str(D)) for p in g["pages"]}
anchors = {i: {b["id"] for b in p["blocks"] if b["t"] == "h"} for i, p in book.items()}
KEYS = Path("config/niri/takumi/defaults.kdl").read_text(encoding="utf-8")
bound = {m.lower() for m in re.findall(r"(?m)^\s+((?:[A-Za-z0-9_]+\+)*[A-Za-z0-9_]+)\b[^{\n]*\{", KEYS)}
bound = {b.replace("super+", "mod+") for b in bound}
# The keys that mean the same in every app come from the keyboard's own layer (keyd).
layer = ""
for line in Path("default/keyd/default.conf").read_text(encoding="utf-8").split("\n"):
    if line.startswith("["):
        layer = {"[cmd:M]": "mod+", "[cmd+shift:M-S]": "mod+shift+"}.get(line.strip(), "")
    elif layer and " = " in line:
        bound.add(layer + {",": "comma"}.get(line.split(" = ")[0], line.split(" = ")[0]))
MODS = {"super": "mod", "ctrl": "ctrl", "alt": "alt", "shift": "shift"}
NAMED = {"enter": "return", "esc": "escape", "←": "left", "→": "right", "↑": "up", "↓": "down", "page up": "page_up", "page down": "page_down",
         ",": "comma", ".": "period", "/": "slash", "-": "minus", "=": "equal", "`": "grave", "print": "print", "[": "bracketleft", "]": "bracketright", ";": "semicolon", "'": "apostrophe", "\\": "backslash"}
commands = {str(c.relative_to("commands")).replace("/", " ") for c in Path("commands").glob("*/*")}


def walk(blocks):
    for b in blocks:
        yield b
        for item in b.get("items", []):
            yield from walk(item)


def pieces(b):
    if b["t"] in ("p", "note"):
        yield b["s"]
    elif b["t"] == "table":
        for row in [b["head"]] + b["rows"]:
            yield from row


def known_key(k):
    """Super+… is the desktop's own: it has to be bound. Super+1 to 9 are written as one."""
    parts = [x.lower() for x in re.split(r"\+(?=.)", k)]
    if parts[0] != "super" or parts[-1] in MODS:   # Super+Ctrl alone: held with a number or the wheel
        return True
    mods, key = parts[:-1], NAMED.get(parts[-1], parts[-1])
    want = {MODS.get(m, m) for m in mods}
    for b in bound:
        have = b.split("+")
        if set(have[:-1]) == want and (have[-1] == key or key in ("left", "right", "up", "down") and have[-1] == key):
            return True
    return False


titles = {}
for i, p in book.items():
    raw = (D / f"{i}.md").read_text(encoding="utf-8")
    want = next(l for l in (D / "README.md").read_text(encoding="utf-8").split("\n") if f"({i}.md)" in l)
    named = re.search(r"\[([^\]]+)\]", want).group(1)
    if p["title"] != named:
        say(i, f'is called "{p["title"]}", and "{named}" in README.md')
    if not p["words"]:
        say(i, "has no <!-- words: … --> line, so other names for it find nothing")
    if raw.count("\n# ") + raw.startswith("# ") != 1:
        say(i, "has more than one title")
    first = p["blocks"][0] if p["blocks"] else None
    if not first or first["t"] != "p":
        say(i, "does not begin by saying what it helps you do")
    elif re.match(r"(?i)this (page|guide|section)\b", guide.plain(first["s"])):
        say(i, 'begins with "This page …": begin with what the reader can do')
    heads = [b for b in p["blocks"] if b["t"] == "h"]
    if len({h["id"] for h in heads}) != len(heads):
        say(i, "has two headings of one name: a link finds the first only")
    for h in heads:
        if h["n"] > 3:
            say(i, f'"{h["s"]}" is a fourth level; make it a page or a paragraph')
        if h["s"].endswith((".", ":")):
            say(i, f'the heading "{h["s"]}" ends in a mark')
        if re.match(r"[A-Z][a-z]+ing\b", h["s"]) and h["s"].split()[0] not in ("Bring", "Nothing", "Something", "Everything", "During"):
            say(i, f'the heading "{h["s"]}" says -ing; a task begins with its verb')
    notes = [b for b in walk(p["blocks"]) if b["t"] == "note"]
    if len(notes) > 3:
        say(i, f"has {len(notes)} notes; past three nobody reads them")
    count = len(re.findall(r"\w+", re.sub(r"(?m)^\|.*$|```.*?```", "", raw, flags=re.S)))
    if count > 1300:
        say(i, f"is {count} words long; make two pages of it")
    for b in walk(p["blocks"]):
        if b["t"] == "steps" and len(b["items"]) > 9:
            say(i, f"has {len(b['items'])} steps in a row; cut them into sections")
        if b["t"] == "steps" and len(b["items"]) == 1:
            say(i, "numbers a single step")
        if b["t"] == "pic" and not os.path.isfile(b["src"][7:]):
            say(i, f"shows a picture that is not there: {b['src']}")
        if b["t"] == "table" and any(len(r) != len(b["head"]) for r in b["rows"]):
            say(i, "has a table row with more or fewer cells than its head")
        if b["t"] == "code":
            for c in re.findall(r"(?m)^\s*(?:sudo )?takumi ([a-z-]+(?: [a-z-]+)?)", b["s"]):
                if c not in commands and c.split()[0] + " main" not in commands and c.split()[0] not in {x.split()[0] for x in commands if " " not in c}:
                    say(i, f"names a command that does not exist: takumi {c}")
        for s in pieces(b):
            for x in s:
                if x["k"] == "a" and not re.match(r"https?:", x["h"]):
                    to, _, at = x["h"].partition("#")
                    to = to[:-3] if to.endswith(".md") else to or i
                    if to not in book:
                        say(i, f"links to {x['h']}, which is no page of the guide")
                    elif at and at not in anchors[to]:
                        say(i, f"links to {x['h']}: no such heading there")
                if x["k"] == "a" and x["s"].lower() in ("here", "this", "this page", "click here", "link"):
                    say(i, f'has a link that says only "{x["s"]}"')
                if x["k"] == "k" and not known_key(x["s"]):
                    say(i, f"names a key that is not bound: {x['s']}")
                if x["k"] == "c" and x["s"].startswith("takumi "):
                    w = x["s"].split()[1:]
                    if w and w[0] not in {c.split()[0] for c in commands}:
                        say(i, f"names a command that does not exist: {x['s']}")
        if b["t"] in ("p", "note"):
            for line in re.split(r"(?<=[.!?])\s+(?=[A-Z])", guide.plain(b["s"])):
                n = len(line.split())
                if n > 34:
                    say(i, f'has a sentence of {n} words: "{line[:60]}…"')
        if re.search(r"\*\*|\]\(|<!--|^#", guide.words_of(b)) and b["t"] != "code":
            say(i, f'leaves Markdown on the page: "{guide.words_of(b)[:60]}"')
    for m in re.finditer(r"(?ms)^\s*<!--(.*?)-->", raw):
        if not re.match(r"\s*(words|try):", m.group(1)):
            say(i, f"has a comment that means nothing: {m.group(0)[:60]}")
    if re.search(r"(?i)\b(simply|just click|easy|easily|please)\b", re.sub(r"`[^`]*`|\*\*[^*]*\*\*", "", raw)):
        say(i, f'says "{re.search(r"(?i)(simply|just click|easy|easily|please)", raw).group(0)}": it is no help to someone who is stuck')

print("\n".join(bad))
sys.exit(1 if bad else 0)
