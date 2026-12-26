#!/usr/bin/env python3
"""Reads the guide (guide/*.md) for the Guide app, the Palette, a terminal and the assistant. docs/writing-the-guide.md
says how a page is written; guide/README.md is the contents: each `##` a group, each line of it a page.

  guide.py <folder> book                    everything, as JSON
  guide.py <folder> serve                   the book as one line, then an answer to each line typed (its window)
  guide.py <folder> find <words>...         the sections that answer, best first, a line each
  guide.py <folder> rows <words>...         the same as Palette rows
  guide.py <folder> read <page>[#section]   a page or one section of it, as plain words
  guide.py <folder> where <page>[#section]  the page and section it means, or status 1
"""
import json
import math
import os
import re
import sys
import unicodedata

KEY = re.compile(r"^(?:(?:Super|Ctrl|Alt|Shift|Cmd|Win|Option|Fn)(?:\+.+)?|Esc|Enter|Tab|Space|Return|Backspace|Delete|"
                 r"Home|End|Print|Caps Lock|Page (?:Up|Down)|F\d{1,2}|[←→↑↓]|[A-Z])$")
TRY = re.compile(r"^<!--\s*try:\s*(.+?)\s*\|\s*(.+?)\s*-->$")
WORDS = re.compile(r"^<!--\s*words:\s*(.+?)\s*-->$")
ITEM = re.compile(r"^(?:([-*])|(\d+)\.) +(.*)$")
INLINE = re.compile(r"`([^`]+)`|\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)\s]+)\)")
# Words that say nothing about what is looked for.
SMALL = set("a an and are can do does for from how i in is it my of on or the to what when where why with you your "
            "me not no use using have has there this that".split())


# Lists of everything name every word there is; what says how to do it comes first.
LISTS = ("coming-from", "keys", "takumi-apps")


def slug(text):
    """The name GitHub gives a heading in a link."""
    text = re.sub(r"[^\w\- ]", "", plain(spans(text)).strip().lower())
    return text.replace(" ", "-")


def fold(text):
    text = unicodedata.normalize("NFKD", text)
    return "".join(c for c in text if not unicodedata.combining(c)).lower()


def spans(text):
    """A line as pieces: t words, b bold, k a key, c what is typed, a a link (h: where to)."""
    out, at = [], 0
    for m in INLINE.finditer(text):
        if m.start() > at:
            out.append({"k": "t", "s": text[at:m.start()]})
        if m.group(1) is not None:
            out.append({"k": "k" if KEY.match(m.group(1)) else "c", "s": m.group(1)})
        elif m.group(2) is not None:
            for inner in spans(m.group(2)):
                out.append(dict(inner, k="b") if inner["k"] == "t" else inner)
        else:
            out.append({"k": "a", "s": plain(spans(m.group(3))), "h": m.group(4)})
        at = m.end()
    if at < len(text):
        out.append({"k": "t", "s": text[at:]})
    return out


def plain(pieces):
    return "".join(p["s"] for p in pieces)


def cells(line):
    line = re.sub(r"\\\|", "\0", line.strip())
    return [spans(c.strip().replace("\0", "|")) for c in line.strip("|").split("|")]


def blocks(lines):
    """Lines as blocks. What is indented under a list's item belongs to it, and is read the same way."""
    out, para, i = [], [], 0

    def close():
        if para:
            out.append({"t": "p", "s": spans(" ".join(para))})
            para.clear()

    while i < len(lines):
        line = lines[i]
        bare = line.strip()
        if not bare:
            close()
        elif bare.startswith("```"):
            close()
            code = []
            i += 1
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code.append(lines[i])
                i += 1
            out.append({"t": "code", "s": "\n".join(code)})
        elif bare.startswith("<!--"):
            close()
            while "-->" not in bare and i + 1 < len(lines):
                i += 1
                bare += " " + lines[i].strip()
            m = TRY.match(bare)
            if m:
                out.append({"t": "try", "q": m.group(1), "s": m.group(2)})
            m = WORDS.match(bare)
            if m:
                heads = [b for b in out if b["t"] == "h"]
                if heads:
                    heads[-1]["words"] = m.group(1)   # other names for the section it stands under, or the page's
        elif re.match(r"^#{1,4} ", bare) and line == line.lstrip():
            close()
            level, text = bare.split(" ", 1)
            out.append({"t": "h", "n": len(level), "s": plain(spans(text)), "id": slug(text)})
        elif bare.startswith(">"):
            close()
            said = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                said.append(lines[i].strip()[1:].strip())
                i += 1
            i -= 1
            kind = "note"
            m = re.match(r"^\[!(NOTE|TIP|WARNING|IMPORTANT|CAUTION)\]$", said[0])
            if m:
                kind = {"IMPORTANT": "note", "CAUTION": "warning"}.get(m.group(1), m.group(1).lower())
                said = said[1:]
            out.append({"t": "note", "kind": kind, "s": spans(" ".join(s for s in said if s))})
        elif bare.startswith("|"):
            close()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                if not re.match(r"^\|[\s:|-]+\|$", lines[i].strip()):
                    rows.append(cells(lines[i]))
                i += 1
            i -= 1
            out.append({"t": "table", "head": rows[0], "rows": rows[1:]})
        elif re.match(r"^!\[[^\]]*\]\([^)]+\)$", bare):
            close()
            m = re.match(r"^!\[([^\]]*)\]\(([^)]+)\)$", bare)
            out.append({"t": "pic", "s": m.group(1), "src": m.group(2)})   # beside the page: pictures/<name>.jpg
        elif ITEM.match(line):
            close()
            i = items(lines, i, out)
            continue
        else:
            para.append(bare)
        i += 1
    close()
    return out


def items(lines, i, out):
    """One list from line i on; returns the line after it."""
    ordered = ITEM.match(lines[i]).group(2) is not None
    made = {"t": "steps" if ordered else "list", "items": []}
    while i < len(lines):
        m = ITEM.match(lines[i])
        if not m or (m.group(2) is not None) != ordered:
            break
        body = [m.group(3)]
        i += 1
        while i < len(lines) and (not lines[i].strip() or lines[i][:1] in " \t"):
            # A blank line ends the item unless what follows it is still indented.
            if not lines[i].strip():
                ahead = next((x for x in lines[i:] if x.strip()), "")
                if ahead[:1] not in (" ", "\t"):
                    break
            body.append(lines[i])
            i += 1
        # Taken out by the least indent there is; a wrapped line of the item's own words loses all of it.
        rest = [x for x in body[1:] if x.strip()]
        cut = min((len(x) - len(x.lstrip()) for x in rest), default=0)
        made["items"].append(blocks([body[0]] + [x[cut:] for x in body[1:]]))
        while i < len(lines) and not lines[i].strip():
            nxt = next((x for x in lines[i:] if x.strip()), "")
            if ITEM.match(nxt) and (ITEM.match(nxt).group(2) is not None) == ordered:
                i += 1
            else:
                break
    out.append(made)
    return i


def words_of(block):
    """Every word a reader sees in a block, for finding and for reading aloud."""
    t = block["t"]
    if t in ("p", "note"):
        return plain(block["s"])
    if t in ("h", "code"):
        return block["s"]
    if t == "table":
        return "\n".join(" · ".join(plain(c) for c in row if plain(c)) for row in [block["head"]] + block["rows"])
    if t in ("steps", "list"):
        lines = []
        for n, item in enumerate(block["items"], 1):
            said = [w for w in (words_of(b) for b in item) if w]
            lines.append((f"{n}. " if t == "steps" else "- ") + "\n   ".join("\n".join(said).split("\n")))
        return "\n".join(lines)
    return ""


def page(folder, name):
    with open(os.path.join(folder, name + ".md"), encoding="utf-8") as f:
        lines = f.read().split("\n")
    made = blocks(lines)
    meant = next((b.get("words", "") for b in made if b["t"] == "h" and b["n"] == 1), "")
    for b in made:
        if b["t"] == "pic":
            b["src"] = "file://" + os.path.abspath(os.path.join(folder, b["src"]))
    title = next((b["s"] for b in made if b["t"] == "h" and b["n"] == 1), name)
    return {"id": name, "title": title, "words": meant, "blocks": [b for b in made if not (b["t"] == "h" and b["n"] == 1)]}


def contents(folder):
    """The groups of README.md: [{title, pages: [{id, what}]}]."""
    groups = []
    with open(os.path.join(folder, "README.md"), encoding="utf-8") as f:
        for b in blocks(f.read().split("\n")):
            if b["t"] == "h" and b["n"] == 2:
                groups.append({"title": b["s"], "pages": []})
            elif b["t"] == "list" and groups:
                for item in b["items"]:
                    said = item[0]["s"]
                    if said and said[0]["k"] == "a" and re.fullmatch(r"[a-z0-9-]+\.md", said[0]["h"]):
                        what = plain(said[1:]).lstrip(": ")
                        groups[-1]["pages"].append({"id": said[0]["h"][:-3], "what": what[:1].upper() + what[1:]})
    return groups


def book(folder):
    groups = contents(folder)
    for g in groups:
        g["pages"] = [dict(page(folder, p["id"]), what=p["what"]) for p in g["pages"]
                      if os.path.isfile(os.path.join(folder, p["id"] + ".md"))]
    return [g for g in groups if g["pages"]]


def sections(groups):
    """Every page cut at its headings: what is found, and what is read."""
    for g in groups:
        for p in g["pages"]:
            now = {"page": p["id"], "at": "", "title": p["title"], "of": g["title"], "words": p["words"] + " " + p["what"], "blocks": []}
            for b in p["blocks"]:
                if b["t"] == "h" and b["n"] == 2:
                    yield now
                    now = {"page": p["id"], "at": b["id"], "title": b["s"], "of": p["title"], "words": b.get("words", ""), "blocks": []}
                else:
                    now["blocks"].append(b)
            yield now


def first_words(s):
    """What a section says first, short enough for a line."""
    for b in s["blocks"]:
        if b["t"] in ("p", "note"):
            said = plain(b["s"]).rstrip(":")
            return said if len(said) <= 140 else said[:140].rsplit(" ", 1)[0] + "…"
    return ""


def split(text):
    """The words of a text; a joined one as its parts and whole, so "wifi" finds Wi-Fi."""
    out = []
    for w in re.findall(r"[\w'’+-]+", fold(text).replace("’", "'")):
        parts = [x for x in re.split(r"[-+]", w) if x]
        out.extend(parts)
        if len(parts) > 1:
            out.append("".join(parts))
    return out


def stem(w):
    short = re.sub(r"(ings?|ers?|ed|es|s)$", "", w)
    return short if len(short) >= 3 else w


def same(asked, word):
    """The word as it is typed so far, or another form of it: print, printer, printing."""
    return word.startswith(asked) or len(asked) > 3 and word.startswith(stem(asked)) and len(word) - len(stem(asked)) <= 4 and stem(word) == stem(asked)


def find(folder, text, most=12, groups=None):
    typed = split(text)
    asked = [w for w in typed if w not in SMALL and len(w) > 1] or typed
    if not asked:
        return []
    groups = groups or book(folder)
    pages = {p["id"]: split(p["title"] + " " + p["words"]) for g in groups for p in g["pages"]}
    all_ = []
    for s in sections(groups):
        if s["at"] != "learn-more":
            all_.append((s, split(s["title"]), split(s["words"]), pages[s["page"]], split("\n".join(words_of(b) for b in s["blocks"]))))
    # A word few sections have says more about what is looked for than one they all have.
    has = {w: [any(same(w, x) for f in row[1:] for x in f) for row in all_] for w in asked}
    rare = {w: math.log(1 + len(all_) / max(1, sum(h))) for w, h in has.items()}
    found = []
    for n, (s, name, own, meta, body) in enumerate(all_):
        hit = [w for w in asked if has[w][n]]
        # Everything asked for, or all but one of three or more.
        if not hit or len(hit) < len(asked) and (len(asked) < 3 or len(hit) < len(asked) - 1):
            continue
        score = 0.0
        for w in hit:
            here = max(10 * any(same(w, x) for x in name), 9 * any(same(w, x) for x in own), 5 * any(same(w, x) for x in meta))
            score += rare[w] * (here + min(sum(1 for x in body if same(w, x)), 4))
        said = " ".join(name + own), " ".join(body)
        for a, b in zip(asked, asked[1:]):   # said side by side, as they were typed
            score += 6 * (f"{a} {b}" in said[0]) + 4 * (f"{a} {b}" in said[1])
        # A title that is only what was asked for comes before one that also says something else.
        score += 6 * len(hit) / max(len([x for x in name if x not in SMALL]), len(hit)) - 15 * (len(asked) - len(hit))
        if s["page"] in LISTS:
            score *= 0.6
        found.append((score, s))
    found.sort(key=lambda f: -f[0])
    return [dict(page=s["page"], at=s["at"], title=s["title"], of=s["of"], says=first_words(s), score=round(n, 2)) for n, s in found[:most]]


def where(folder, name):
    """A page or a section by its name in a link; the section alone when only one page has it."""
    name = re.sub(r"\.md(?=#|$)", "", name.strip())
    p, _, at = name.partition("#")
    groups = book(folder)
    for s in sections(groups):
        if s["page"] == p and (s["at"] == at):
            return s["page"], s["at"]
        if s["page"] == p and at and any(b["t"] == "h" and b["id"] == at for b in s["blocks"]):
            return p, at
    return None


def read(folder, name):
    got = where(folder, name)
    if not got:
        return None
    out, on = [], False
    for s in sections(book(folder)):
        if s["page"] == got[0] and (not got[1] or s["at"] == got[1]):
            on = True
            out.append(s["title"])
            out.extend(w for w in (words_of(b) for b in s["blocks"]) if w)
    return "\n\n".join(out) if on else None


def main(argv):
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2
    folder, verb, rest = argv[0], argv[1], " ".join(argv[2:])
    if verb == "book":
        json.dump(book(folder), sys.stdout, ensure_ascii=False, separators=(",", ":"))
    elif verb == "serve":
        kept = book(folder)
        print(json.dumps({"book": kept}, ensure_ascii=False), flush=True)
        for line in sys.stdin:
            asked = line.rstrip("\n")
            print(json.dumps({"asked": asked, "found": find(folder, asked, groups=kept)}, ensure_ascii=False), flush=True)
    elif verb == "find":
        got = find(folder, rest)
        for f in got:
            print(f"{f['page']}{'#' + f['at'] if f['at'] else ''}\t{f['title']} ({f['of']})\t{f['says']}")
        return 0 if got else 1
    elif verb == "rows":
        for n, f in enumerate(find(folder, re.sub(r"^(help( with)?|guide)\s+", "", rest, flags=re.I), 4)):
            to = f["page"] + ("#" + f["at"] if f["at"] else "")
            print(json.dumps({"id": "guide:" + to, "title": f["title"], "subtitle": f["of"],
                              "glyph": "info", "kind": "Guide", "steady": True, "keywords": rest,
                              "run": ["takumi", "guide", "open", to], "score": round(0.6 - n * 0.02, 3)}, ensure_ascii=False))
    elif verb in ("read", "where"):
        if verb == "where":
            got = where(folder, rest)
            if got:
                print("#".join(x for x in got if x))
            return 0 if got else 1
        said = read(folder, rest)
        if said is None:
            return 1
        print(said)
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
