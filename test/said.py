#!/usr/bin/env python3
"""What the commands say in the Core and in the Palette's rows (test/words): short messages, why a password is asked,
cards, why something failed. `takumi notice`, `notify-send`, `core_sudo` and the small functions a command wraps them
in are read as bash would split them, a row's title and subtitle as jq reads them.

  said.py whole    the sentences handed over whole: `takumi notice`, lib/core.sh and the Core say them in the
                   person's language when a catalogue has them, so every catalogue should
  said.py by-hand  the messages that would stay English everywhere: a name or a number put into English words by
                   hand ("Copied $name"; `words "Copied {name}" name="$name"` says it in the language), and a
                   sentence given straight to notify-send, which translates nothing
  said.py rows     the Palette's titles and subtitles that are a whole sentence, which the shell says in the
                   language (shell/Core/Providers.qml said)
  said.py rows-by-hand   the ones put together from English pieces, still English everywhere
  said.py grid     what Grid's engine says (lib/grid): its sentences, why a cell has no answer, what a cell with none
                   shows, and the words a function's arguments go by. The window and the commands say them in the language"""
import re, sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
SENDERS = ("takumi notice", "capture_notice", "notify-send", "routine_tell")
# A function that sends its own arguments on is a sender too (say, tell, urgent).
SENDS = re.compile(r"takumi notice|capture_notice|notify-send")
HANDS_ON = re.compile(r'(?:takumi notice|capture_notice|notify-send)[^\n]*"\$(?:@|\{?[1-9])|words_as_is')
# The same in every language: a colour as it was copied, the room by its number.
AS_IS = re.compile(r"^(rgb\(|Takumi · )")
# The names coredumpctl gives its fields (commands/debug/crash): read, never said.
FIELD = re.compile(r"^(Command Line|User Unit|Unit|Executable|Timestamp|Signal|PID)$")


def quoted(s, i):
    """The index after the double-quoted string that opens at i."""
    i += 1
    while i < len(s):
        if s[i] == "\\": i += 2
        elif s[i] == '"': return i + 1
        elif s.startswith("$(", i): i = within(s, i + 2)
        else: i += 1
    return i


def within(s, i):
    """The index after the ) that closes a $( whose inside starts at i."""
    deep = 1
    while i < len(s):
        c = s[i]
        if c == "\\": i += 2
        elif c == "'": i = s.index("'", i + 1) + 1
        elif c == '"': i = quoted(s, i)
        elif s.startswith("$(", i): i = within(s, i + 2)
        else:
            deep += (c == "(") - (c == ")")
            i += 1
            if deep == 0: return i
    return i


def arguments(s):
    """The words of the simple command that goes on at s, as they are written."""
    out, word, i = [], "", 0
    while i < len(s):
        c, j = s[i], i + 1
        if s.startswith("\\\n", i): i += 2; continue
        if c == "\\": j = i + 2
        elif c == "'": j = s.index("'", i + 1) + 1
        elif c == '"': j = quoted(s, i)
        elif s.startswith("$(", i): j = within(s, i + 2)
        elif c in " \t":
            if word: out.append(word)
            word = ""; i = j; continue
        elif c in ";&|)\n<>": break
        word += s[i:j]; i = j
    return out + ([word] if word else [])


def plain(text):
    """What is left of a string's own words once every $(…), ${…} and $name is taken out."""
    out, i = "", 0
    while i < len(text):
        if text[i] == "\\": out += text[i + 1:i + 2]; i += 2
        elif text.startswith("$(", i): i = within(text, i + 2)
        elif text.startswith("${", i): i = text.find("}", i) + 1 or len(text)
        elif re.match(r"\$\w", text[i:]): i += re.match(r"\$(\d|\w+)", text[i:]).end()
        else: out += text[i]; i += 1
    return out


def sent():
    """Every quoted argument of every message: (file, line, the text between its quotes, sent past `takumi notice`)."""
    for f in sorted([*root.glob("commands/*/*"), *root.glob("lib/*.sh")]):
        if f.suffix == ".py": continue
        rel, s = str(f.relative_to(root)), f.read_text(errors="replace")
        own = {}
        for m in re.finditer(r"(?m)^([a-z_]+)\(\) *\{(?:[^\n]*\}[^\n}]*$|[^\n]*(?:\n(?!\})[^\n]*)*)", s):
            if m.group(1) not in SENDERS and SENDS.search(m.group(0)) and HANDS_ON.search(m.group(0)):
                own[m.group(1)] = "notify-send" in m.group(0)
        names = [re.escape(x) for x in SENDERS] + [rf"(?<![\w$./-]){o}(?= +[\"$a-z-])" for o in own]
        for m in re.finditer("|".join(names), s):
            start = s.rfind("\n", 0, m.start()) + 1
            before = s[start:m.start()]
            if before.lstrip().startswith("#") or "command -v" in before[-14:]: continue
            straight = own.get(m.group(0), m.group(0) == "notify-send")
            for w in arguments(s[m.end():]):
                w = re.sub(r"^[\w=-]+=(?=\")", "", w)     # --action=why="See why"
                if len(w) > 2 and w[0] == w[-1] == '"' and quoted(w, 0) == len(w):
                    text = re.sub(r"^default=", "", w[1:-1]) if straight else w[1:-1]     # -A "default=See why"
                    yield rel, s.count("\n", 0, m.start()) + 1, text, straight
        # A button's words kept in an array on their way to notify-send: args=(--action=why="$why")
        for m in re.finditer(r'(?m)^[^#\n]*?--action=\w+=(?=")|(?<=")(?: +)--action=\w+=(?=")', s):
            yield rel, s.count("\n", 0, m.end()) + 1, s[m.end() + 1:quoted(s, m.end()) - 1], True


# Where a sentence kept in a variable comes out: a line of the Core's, the password's prompt, a message.
COMES_OUT = re.compile(r'''(?:core_(?:sudo|note|wrong|done|fail +\S+|progress +\S+ +\S+)|takumi +notice +[\w-]+|(?<![\w$./-])(?:notice|fail|say|stop|put) +(?:\d+ +)?) *"\$\{?(\w+)\}?"''')
# A library leaves its reason in a variable of this kind for the command to say.
LEFT_FOR = re.compile(r"\b(?!agents_)[a-z]+_(?:why|reason)\b")
CARD = re.compile(r'\b(?:kicker|title|detail|secretLabel|copyLabel): *(?=[("])')


def kept():
    """The rest of what reaches a person: (file, line, text). A sentence kept in a variable that one of those says, one
    a command's own last word prints before it leaves (fail "…", say "…"), the password's reason, and a card's words."""
    for f in sorted([*root.glob("commands/*/*"), *root.glob("lib/*.sh")]):
        if f.suffix == ".py": continue
        rel, s = str(f.relative_to(root)), f.read_text(errors="replace")
        at = lambda i: s.count("\n", 0, i) + 1
        code = lambda i: not s[s.rfind("\n", 0, i) + 1:i].lstrip().startswith("#")
        # Its own last words: a function that prints what it is given and leaves, hands it to a line of the Core's, or
        # to another such function.
        own = [(m.group(1), m.group(0)) for m in re.finditer(r"(?m)^ *([a-z_]+)\(\) *\{(?:[^\n]*\}[^\n}]*$|[^\n]*(?:\n(?! *\})[^\n]*)*)", s)]
        leaves, before = ["core_sudo"], 0
        while len(leaves) != before:
            before = len(leaves)
            on = "|".join(map(re.escape, leaves))
            leaves += [name for name, body in own if name not in leaves and name not in SENDERS and re.search(r'"(?:failed )?\$[12]"', body)
                       and re.search(rf'\bexit\b|\bcore_[a-z]+\b[^\n;]*"\$[12]"|(?<![\w$./-])(?:{on}) "\$[12]"', body)]
        names = set(COMES_OUT.findall(s)) | set(LEFT_FOR.findall(s)) | set(re.findall(rf"(?<![\w$./-])(?:{'|'.join(map(re.escape, leaves))}) +(?:\d+ +)?\"\$\{{?(\w+)\}}?\"", s))
        for name in names:
            for m in re.finditer(rf'(?<![\w$]){name}=(?=")', s):
                if code(m.start()): yield rel, at(m.start()), s[m.end() + 1:quoted(s, m.end()) - 1]
        for m in re.finditer(rf"(?<![\w$./-])(?:{'|'.join(map(re.escape, leaves))}) +(?=[\"$\d])", s):
            if not code(m.start()): continue
            words = arguments(s[m.end():])
            for w in words[:1] if m.group(0).startswith("core_sudo") else words:
                if len(w) > 2 and w[0] == w[-1] == '"' and quoted(w, 0) == len(w): yield rel, at(m.start()), w[1:-1]
        if "kicker" in s:
            for m in CARD.finditer(s):
                i = m.end() + (s[m.end()] == "(")
                if s[i] == '"' and code(m.start()): yield rel, at(m.start()), s[i + 1:jq_end(s, i) - 1] + ("$card" if s[m.end()] == "(" and "+" in s[jq_end(s, i):jq_end(s, i) + 3] else "")


def jq_end(s, i):
    """The index after the jq string that opens at i; an inner \\(…) may hold strings of its own."""
    i += 1
    while i < len(s) and s[i] != '"':
        if s.startswith("\\(", i):
            deep, i = 1, i + 2
            while i < len(s) and deep:
                if s[i] == '"': i = jq_end(s, i); continue
                deep += (s[i] == "(") - (s[i] == ")")
                i += 1
        else: i += 2 if s[i] == "\\" else 1
    return i + 1


def pieces(s):
    """A jq expression cut into its words, strings and signs."""
    out, i = [], 0
    while i < len(s):
        if s[i].isspace(): i += 1; continue
        j = jq_end(s, i) if s[i] == '"' else i + (len(re.match(r"[\w.$]+|//|.", s[i:], re.S).group(0)))
        out.append(s[i:j]); i = j
    return out


def parts(toks, at):
    """The pieces cut wherever one of `at` stands outside every bracket and if … end."""
    out, deep = [[]], 0
    for t in toks:
        if deep == 0 and t in at: out.append([]); continue
        deep += (t in ("(", "[", "{", "if")) - (t in (")", "]", "}", "end"))
        out[-1].append(t)
    return out


def whole(toks):
    """(the sentences this may come out as, the English pieces put together by hand)"""
    while len(toks) > 1 and toks[0] == "(" and toks[-1] == ")" and len(parts(toks[1:-1], ())) == 1 and shut(toks): toks = toks[1:-1]
    if len(toks) == 1 and toks[0].startswith('"'):
        text = toks[0][1:-1]
        return ([], [text]) if "\\(" in text else ([text.replace('\\"', '"')], [])
    if toks and toks[0] == "if" and toks[-1] == "end" and shut(toks):
        inner, sentences, joined = parts(toks[1:-1], ("then", "elif", "else")), [], []
        signs = [t for t, d in depth(toks[1:-1]) if d == 0 and t in ("then", "elif", "else")]
        for sign, branch in zip(signs, inner[1:]):
            if sign != "elif": a, b = whole(branch); sentences += a; joined += b
        return sentences, joined
    if len(parts(toks, ("//",))) > 1:
        both = [whole(p) for p in parts(toks, ("//",))]
        return [x for a, _ in both for x in a], [x for _, b in both for x in b]
    return [], [t[1:-1] for t, d in depth(toks) if t.startswith('"')] if "+" in toks else []


def depth(toks):
    deep = 0
    for t in toks:
        if t in (")", "]", "}", "end"): deep -= 1
        yield t, deep
        if t in ("(", "[", "{", "if"): deep += 1


def shut(toks):
    """The bracket or the if that opens these pieces is the one that ends them."""
    return all(d > 0 for _, d in list(depth(toks))[1:-1])


def rows():
    """(file, line, a title or subtitle that is a whole sentence, or None, its English pieces)"""
    for f in sorted(root.glob("commands/palette/*")):
        rel, s = str(f.relative_to(root)), f.read_text(errors="replace").replace("'\"'\"'", "\u2019\u2019\u2019\u2019\u2019")
        for m in re.finditer(r"\b(?:title|subtitle): *", s):
            i, deep = m.end(), 0
            while i < len(s) and not (deep == 0 and s[i] in ",})]'"):
                if s[i] == '"': i = jq_end(s, i); continue
                deep += (s[i] in "([{") - (s[i] in ")]}")
                i += 1
            sentences, joined = whole(pieces(s[m.end():i]))
            line = s.count("\n", 0, m.start()) + 1
            for x in sentences: yield rel, line, x.replace("\u2019" * 5, "'"), None
            if joined: yield rel, line, None, [x.replace("\u2019" * 5, "'") for x in joined]
        # A file whose rows are kept as a table: id|Title|glyph|What it does, one to a line.
        for table in re.finditer(r"<<'([A-Z]+)'\n(.*?)\n\1\n", s, re.S):
            for i, line in enumerate(table.group(2).split("\n")):
                fields = line.split("|")
                for x in fields if len(fields) > 2 and not line.startswith("#") else []:
                    if re.match(r"[A-Z]", x) and not re.match(r"(Super|Shift|Ctrl|Alt)\+", x): yield rel, s.count("\n", 0, table.start(2)) + 1 + i, x, None
        # A file whose rows are made by a function of its own: row <id> <title> <subtitle> …
        if re.search(r"(?m)^row\(\) *\{.*(?:title=|t=)", s) or re.search(r"(?m)^row\(\) *\{\s*#.*title", s):
            for m in re.finditer(r"(?m)(?:^|[;&{] *)\s*row (?=[\"\w])", s):
                for w in arguments(s[m.end():]):
                    if len(w) > 2 and w[0] == w[-1] == '"' and quoted(w, 0) == len(w):
                        own = plain(w[1:-1]).strip()
                        if "$" not in w: yield rel, s.count("\n", 0, m.start()) + 1, own, None
                        elif re.search(r"[A-Za-z]{3}", own): yield rel, s.count("\n", 0, m.start()) + 1, None, [w[1:-1]]
    # What a family Takumi can get is: the last field of lib/font.sh's list (commands/palette/fonts).
    s = (root / "lib/font.sh").read_text()
    for table in re.finditer(r"<<'FONTS'\n(.*?)\nFONTS\n", s, re.S):
        for i, line in enumerate(table.group(1).split("\n")):
            yield "lib/font.sh", s.count("\n", 0, table.start(1)) + 1 + i, line.split("|")[-1], None


def grid():
    """From the engine as Python reads it: Stop's and Wrong's sentence, every "say", and the tables of words."""
    import ast
    def words(node): return [n.value for n in ast.walk(node) if isinstance(n, ast.Constant) and isinstance(n.value, str)]
    for f in sorted((root / "lib/grid").glob("*.py")):
        for n in ast.walk(ast.parse(f.read_text())):
            if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in ("Stop", "Wrong") and len(n.args) > 1:
                yield from (w for w in words(n.args[1]) if w not in ("usage", "newer"))
            elif isinstance(n, ast.Dict):
                for k, v in zip(n.keys, n.values):
                    if isinstance(k, ast.Constant) and k.value == "say" and isinstance(v, (ast.Constant, ast.IfExp)): yield from (w for w in words(v) if w not in ("", "usage"))
            elif isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name):
                if n.targets[0].id == "KINDS": yield from (v.elts[0].value for v in n.value.values)
                if n.targets[0].id == "says":   # one row, several rows: the sentence is known by the second
                    for v in ast.walk(n.value):
                        if isinstance(v, ast.Dict): yield from (pair.elts[1].value for pair in v.values)
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(root / "lib/grid"))
    import formula
    for f in formula.FUNCTIONS.values(): yield from (w for w in (x.strip().strip("[]") for x in f[3].split(",")) if w and w != "…")


def main(how):
    out = set()
    if how == "grid":
        print("\n".join(sorted(set(grid()))))
        return
    if how.startswith("rows"):
        for f, line, sentence, joined in rows():
            if how == "rows" and sentence and re.match(r"[A-Z]", sentence) and re.search("[ …]", sentence): out.add(sentence)
            if how == "rows-by-hand" and joined and any(re.search(r"[A-Za-z]{3}", re.sub(r"\\\(.*?\)", "", x)) for x in joined): out.add(f"{f}:{line}: " + " + ".join(joined))
        if out: print("\n".join(sorted(out)))
        return
    for f, line, text, straight in sent():
        own = plain(text)
        if AS_IS.match(text) or not re.search(r"[A-Za-z]{2}", own): continue
        if straight or re.search(r"(?<!\\)\$", text):
            if how == "by-hand": out.add(f"{f}:{line}: {text}")
        elif how == "whole": out.add(own)
    for f, line, text in kept():
        own = plain(text)
        if FIELD.match(own) or own.startswith("usage"): continue
        if how == "by-hand" and re.match(r"\$", text) and re.match(r"[^A-Za-z]*[a-z']{2,} [a-z']{2,}", own): out.add(f"{f}:{line}: {text}")
        if not re.match(r"[A-Z]", own) or not re.search(r"[A-Za-z]{2}", own): continue
        if re.search(r"(?<!\\)\$", text):
            if how == "by-hand" and re.search(r"[A-Za-z]{3,} [A-Za-z]|[A-Za-z]{4,}", own): out.add(f"{f}:{line}: {text}")
        elif how == "whole": out.add(own)
    if out: print("\n".join(sorted(out)))


main(sys.argv[1] if len(sys.argv) > 1 else "whole")
