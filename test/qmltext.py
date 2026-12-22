"""QML as the checks read it: the text with its comments and strings blanked, every place kept, and the objects in it
with the properties set directly on each. Not a parser of QML: enough of one for test/qml-objects.py and
test/ui-rules.py."""
import re
from pathlib import Path


def blank(text, strings=True):
    """Comments, and with them strings and regular expressions, blanked; the length and the lines stay as they are."""
    out, i, n = list(text), 0, len(text)

    def wipe(a, b, quote=False):
        if quote and not strings: return
        for k in range(a, min(b, n)):
            if text[k] != "\n": out[k] = " "
        if quote: out[a] = '"'; out[min(b, n) - 1] = '"'
    last = ""                                 # the last thing that was not a space
    while i < n:
        c = text[i]
        if text.startswith("//", i):
            j = text.find("\n", i); j = n if j < 0 else j
            wipe(i, j); i = j; continue
        if text.startswith("/*", i):
            j = text.find("*/", i + 2); j = n if j < 0 else j + 2
            wipe(i, j); i = j; continue
        if c in "\"'`":
            j = i + 1
            while j < n and text[j] != c and (c == "`" or text[j] != "\n"): j += 2 if text[j] == "\\" else 1
            wipe(i, j + 1, True); i = j + 1; last = '"'; continue
        if c == "/" and last and last in "(,=:[!&|?{};":
            j, cls = i + 1, False
            while j < n and text[j] != "\n" and (cls or text[j] != "/"):
                if text[j] == "\\": j += 1
                elif text[j] == "[": cls = True
                elif text[j] == "]": cls = False
                j += 1
            wipe(i, j + 1, True); i = j + 1; last = '"'; continue
        if not c.isspace(): last = c
        i += 1
    return "".join(out)


class Thing:
    """One object: what it is, where it starts, and what is set on it, as written but for the comments."""
    def __init__(self, kind, line, inside): self.kind, self.line, self.inside, self.set = kind, line, inside, {}
    def __getitem__(self, name): return self.set.get(name, (0, ""))[1]


def things(raw):
    text = blank(raw); said = blank(raw, strings=False); found = []; stack = []; line = 1
    begins = True                             # at the start of a statement
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "\n": line += 1; begins = True; i += 1; continue
        if c == "{":
            m = re.search(r"(?:^|[\s:\[,(])([A-Z]\w*(?:\.[A-Z]\w*)*)\s*(?:on\s+[\w.]+\s*)?$", text[max(0, i - 80):i])
            here = Thing(m[1], line, next((s for s in reversed(stack) if s), None)) if m else None
            if here: found.append(here)
            stack.append(here); begins = True; i += 1; continue
        if c == "}":
            if stack: stack.pop()
            begins = True; i += 1; continue
        if c == ";": begins = True; i += 1; continue
        if begins and stack and stack[-1]:
            m = re.compile(r"[ \t]*(?:(?:readonly |required |default )*property\s+[\w.<>]+\s+)?([A-Za-z][\w.]*)[ \t]*:(?!:)[ \t]*").match(text, i)
            if m:
                # The value: to the end of its statement, over the lines that go on from the one before
                j, depth = m.end(), 0
                while j < n:
                    d = text[j]
                    if d in "([{": depth += 1
                    elif d in ")]}":
                        if depth == 0: break
                        depth -= 1
                    elif depth == 0 and d == ";": break
                    elif depth == 0 and d == "\n" and not (re.match(r"\s*(?:[?:+|&.*/<>=-]|$)", text[j + 1:j + 200].split("\n")[0]) and text[j + 1:].strip()[:1] in "?:+|&.*/<>=-") \
                            and text[m.end():j].rstrip()[-1:] not in ("?", ":", "+", "|", "&", ",", "(", "="): break
                    j += 1
                stack[-1].set.setdefault(m[1], (line, said[m.end():j].strip()))
                i = m.end(); begins = False; continue
        if not c.isspace(): begins = False
        i += 1
    return found


def files(folder="shell"):
    """Every QML file once: shell/apps reaches Look and Parts through links."""
    for f in sorted(Path(folder).rglob("*.qml")):
        if not f.is_symlink() and not any(p.is_symlink() for p in f.parents): yield f
