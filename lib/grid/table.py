"""One table of Grid's (docs/grid.md): its cells, what they show, everything that can be done to them, and its file.

A cell keeps what was typed, written one way whatever the language: "1200", "0.12", "2026-12-24", "TRUE", "=SUM(B2:B9)",
or words; an apostrophe in front makes words of anything. How it looks is kept beside it: form (money, percent, date…),
places, bold, italic, side, fill and ink. The file is JSON, a cell a line, so a person, a backup or git can read it."""
import bisect
import calendar
import datetime as dt
import functools
import json
import locale
import math
import os
import re

import formula as F
from formula import Wrong, Line, ROWS, COLS, LONGEST, cell_name, letters

TINTS = ("red", "yellow", "green", "cyan", "blue", "violet")
FORMS = ("number", "money", "percent", "date", "time", "moment", "words")
MOST = 200000          # cells in one table
NUMBER = re.compile(r"-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:e[+-]?[0-9]+)?$")
DAY = re.compile(r"(\d{4})-(\d\d)-(\d\d)(?:[ T](\d\d):(\d\d)(?::(\d\d))?)?$")
TIME = re.compile(r"(\d{1,2}):(\d\d)(?::(\d\d))?$")
SIGNS = "$€\u00a3\u00a5\u20b9\u20a6\u20a9\u20ab\u20aa\u20b1\u20ba\u20b4\u20bd\u20b5"
CODES = ("USD EUR GBP JPY CNY INR CHF CAD AUD NZD SEK NOK DKK PLN CZK HUF BRL ZAR KES TZS UGX RWF MWK ZMW NGN GHS XOF XAF CDF BIF ETB EGP MAD TRY "
         "MXN SGD HKD KRW THB IDR AED SAR ILS MK KSh TSh USh FRw R$ C$ A$ kr z\u0142 R").split()


class Marks:
    """How numbers and dates are written here: the wrapper says it from the formats in use (lib/words.sh)."""
    def __init__(self, env=os.environ):
        self.point = env.get("TAKUMI_GRID_POINT") or "."
        self.comma = env.get("TAKUMI_GRID_COMMA", ",")
        self.day = env.get("TAKUMI_GRID_DAY") or "{day} {month} {year}"
        place = env.get("TAKUMI_GRID_PLACE") or "C"
        # Whether 3/4 is March the fourth: as dates are written here (the formats in use, not the language).
        self.first_month = False
        try:
            here = locale.setlocale(locale.LC_TIME, env.get("LC_ALL") or env.get("LC_TIME") or env.get("LANG") or "C")
            f = locale.nl_langinfo(locale.D_FMT)
            self.first_month = here not in ("C", "POSIX") and (f.startswith("%D") or 0 <= f.find("%m") < f.find("%d") and not f.lower().startswith("%y"))
        except (locale.Error, AttributeError, ValueError): pass
        try: locale.setlocale(locale.LC_TIME, place)
        except locale.Error: locale.setlocale(locale.LC_TIME, "C")
        self.months = ["%d\u6708" % i for i in range(1, 13)] if "\u6708" in self.day else [calendar.month_abbr[i].strip(".") for i in range(1, 13)]
        self.loose = self.point == ","     # 24.12.26 is a day where days are written with points; elsewhere it may be a version
        # Names that go on by themselves when they are carried on: Monday, Tuesday; Jan, Feb
        english = ("Monday Tuesday Wednesday Thursday Friday Saturday Sunday", "Mon Tue Wed Thu Fri Sat Sun",
                   "January February March April May June July August September October November December", "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
        self.rounds = [list(calendar.day_name), list(calendar.day_abbr), list(calendar.month_name)[1:], list(calendar.month_abbr)[1:]] + [x.split() for x in english]
        self.names = {}
        for i in range(1, 13):
            for n in (calendar.month_abbr[i], calendar.month_name[i], "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()[i - 1],
                      "January February March April May June July August September October November December".split()[i - 1]):
                self.names[n.casefold().strip(".")] = i

    def figure(self, v, places=None, group=False):
        """A number as it is written here; places None: the ones it has, ten figures at most."""
        if places is None:
            if v and (abs(v) >= 1e15 or abs(v) < 1e-6): return ("%.6g" % v).replace(".", self.point)
            s = F.plain(float("%.10g" % v)) if v != int(v) else str(int(v))
        else: s = "%.*f" % (places, F.rounded(v, places, "near"))
        if s.startswith("-") and not s.strip("-0."): s = s[1:]
        whole, dot, rest = s.partition(".")
        if group:
            sign, digits = ("-", whole[1:]) if whole.startswith("-") else ("", whole)
            whole = sign + re.sub(r"(?<=\d)(?=(?:\d{3})+$)", lambda _: self.comma, digits)
        return (whole + self.point + rest if dot else whole).replace("-", "\u2212")

    def date(self, d): return self.day.replace("{day}", str(d.day)).replace("{month}", self.months[d.month - 1]).replace("{year}", str(d.year)).replace("{weekday}", "").strip(" ,")


# --- What was typed ---

def real_day(y, m, d):
    try: return dt.datetime(y, m, d)
    except ValueError: return None


def typed_day(s, marks, now):
    t = s.strip().strip(".")
    m = DAY.match(t)
    if m:
        d = real_day(int(m[1]), int(m[2]), int(m[3]))
        if d is None or m[4] and (int(m[4]) > 23 or int(m[5]) > 59): return None
        return (d.strftime("%Y-%m-%d") + (" %s:%s" % (m[4], m[5]) if m[4] else ""), "moment" if m[4] else "date")
    m = re.match(r"(\d{1,2})([./])(\d{1,2})\2(\d{4}|\d\d)$", t)
    if m and len(m[4]) == 2 and m[2] == "." and not marks.loose: m = None      # 1.2.10 is a version
    if m:
        a, b, y = int(m[1]), int(m[3]), int(m[4])
        if y < 100: y += 2000 if y < 70 else 1900
        if marks.first_month and m[2] == "/": a, b = b, a
        d = real_day(y, b, a)
        return (d.strftime("%Y-%m-%d"), "date") if d else None
    m = re.match(r"(\d{1,2})\.?\s+([^\W\d]+)\.?(?:,?\s+(\d{4}))?$", t)
    m2 = None if m else re.match(r"([^\W\d]+)\.?\s+(\d{1,2})(?:,?\s+(\d{4}))?$", t)
    if m or m2:
        n, word, y = (int(m[1]), m[2], m[3]) if m else (int(m2[2]), m2[1], m2[3])
        month = marks.names.get(word.casefold())
        if month:
            d = real_day(int(y) if y else now.year, month, n)
            if d: return (d.strftime("%Y-%m-%d"), "date")
    return None


def typed_number(s, marks):
    """(a number as text, the places it was typed with, whether its thousands were parted), or None."""
    t = s.strip().replace("\u2212", "-").replace("\u00a0", " ").replace("\u202f", " ").replace("\u2019", "'")
    if t.startswith("(") and t.endswith(")") and re.search(r"\d", t): t = "-" + t[1:-1].strip()
    sign = ""
    if t[:1] == "+" and " " in t: return None            # a phone number
    if t[:1] in "+-": sign, t = ("-" if t[0] == "-" else ""), t[1:].strip()
    if not t or not re.match(r"[0-9.,' ]+(?:[eE][+-]?\d+)?$", t) or not re.search(r"\d", t): return None
    body, e, power = re.match(r"([^eE]*)([eE]?)(.*)$", t).groups()
    if e and body.isdigit() and power.isdigit(): return None      # 1E5 is a part's number; 1e+5 and 1.0e5 are numbers
    grouped = False
    for parts in sorted({marks.comma.replace("\u00a0", " ").replace("\u202f", " ").replace("\u2019", "'"), " ", "'"} - {""}):
        if parts in body:
            if parts == marks.point: continue
            if parts == " " and marks.comma.strip(): return None    # 099 123 456: figures apart are a phone number, but where thousands are written so
            whole = body.split(marks.point)[0]
            if not re.fullmatch(r"\d{1,3}(?:%s\d{3})+" % re.escape(parts), whole): return None
            body, grouped = body.replace(parts, ""), True
    body = body.replace(marks.point, ".", 1) if marks.point != "." else body
    if not re.fullmatch(r"\d*\.?\d*", body) or body in ("", "."): return None
    # A code or a phone number is words: 007, +265…, a card's sixteen figures
    whole, dot, rest = body.partition(".")
    if len(whole) > 1 and whole[0] == "0" or len((whole + rest).strip("0")) > 15: return None
    v = float(sign + (body if body[0] != "." else "0" + body) + e + power)
    if v in (math.inf, -math.inf): return None
    text = F.plain(v)
    return text.replace("e+", "e"), len(rest) if dot else 0, grouped


def entry(s, marks, now):
    """What was typed, as a cell keeps it, and the look it asks for: ("1200", {"form": "money", "sign": "$"})."""
    t = s.strip()
    if t == "": return "", {}
    if t[0] == "'": return s.strip("\n"), {}
    if t[0] == "=" and len(t) > 1: return "=" + F.tidy(t[1:].strip()), {}
    if t.upper() in ("TRUE", "FALSE"): return t.upper(), {}
    if t.endswith("%"):
        n = typed_number(t[:-1], marks)
        if n: return F.plain(float("%.15g" % (float(n[0]) / 100))), dict({"form": "percent"}, **({"places": n[1]} if n[1] else {}))
    neg = t[0] in "-\u2212(" and "-" or ""
    bare = t.strip("()") if t[0] == "(" and t[-1] == ")" else t.lstrip("-\u2212")
    for sign in sorted(list(SIGNS) + CODES, key=len, reverse=True):
        rest, after = None, False
        if bare.startswith(sign) and (len(sign) == 1 and sign in SIGNS or sign.endswith("$") or re.match(r"[\s\d.]", bare[len(sign):] or "x")): rest = bare[len(sign):]
        elif bare.endswith(sign) and re.search(r"[\d\s\u00a0\u202f]$", bare[:-len(sign)]): rest, after = bare[:-len(sign)], True
        if rest is None: continue
        n = typed_number(rest, marks)
        if n and not n[0].startswith("-"):
            look = {"form": "money", "sign": sign}      # cents show when there are some, two of them
            if n[1] > 2: look["places"] = n[1]
            if after: look["after"] = True
            return (neg if float(n[0]) else "") + n[0], look
    n = typed_number(t, marks)
    if n: return n[0], dict({"form": "number", "places": n[1]} if n[2] else {"places": n[1]} if n[1] and n[0] != t.replace(marks.point, ".").lstrip("+") else {})
    m = TIME.match(t)
    if m and int(m[1]) < 24 and int(m[2]) < 60 and int(m[3] or 0) < 60: return "%02d:%s%s" % (int(m[1]), m[2], ":" + m[3] if m[3] else ""), {"form": "time"}
    d = typed_day(t, marks, now)
    if d: return d[0], {"form": d[1]}
    # Words that would be read as something else another time are kept as words.
    kept = s.replace("\r", "").replace("\n", " ").replace("\t", " ")
    return ("'" + kept if value_of(kept.strip()) != kept.strip() else kept), {}


@functools.lru_cache(maxsize=100000)
def value_of(kept):
    """What a kept cell (not a formula) is worth: a number, words, true or false, or None."""
    if kept == "": return None
    if kept[0] == "'": return kept[1:]
    if NUMBER.match(kept):
        v = float(kept)
        return v if v not in (math.inf, -math.inf) else kept
    if kept in ("TRUE", "FALSE"): return kept == "TRUE"
    m = DAY.match(kept)
    if m:
        d = real_day(int(m[1]), int(m[2]), int(m[3]))
        if d: return F.serial(d.replace(hour=int(m[4] or 0) % 24, minute=int(m[5] or 0) % 60))
    m = TIME.match(kept)
    if m and int(m[1]) < 24 and int(m[2]) < 60: return (int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3] or 0)) / 86400
    return kept


LOOK = {"form": FORMS, "places": range(0, 11), "sign": None, "after": (True,), "bold": (True,), "italic": (True,), "side": ("left", "middle", "right"), "fill": TINTS, "ink": TINTS}


def good_look(look):
    """Only what a look can hold: a file is read as data, whoever wrote it."""
    out = {}
    for k, v in look.items() if isinstance(look, dict) else ():
        if k == "sign":
            if isinstance(v, str) and 0 < len(v) <= 4: out[k] = v
        elif k in LOOK and (v is True or not isinstance(v, bool)) and isinstance(v, (str, int, bool)) and v in LOOK[k]: out[k] = v
    return out


def whole(s):
    """Words that can be written to a file: half a letter (a lone surrogate) is no letter."""
    return re.sub("[\ud800-\udfff]", "\ufffd", s)


def head_key(name):
    """What a heading is known by: no capitals, and round brackets for square ones, which a formula puts round a heading."""
    return name.replace("[", "(").replace("]", ")").strip().casefold()


def runs(s):
    """Words that a program opening them from a file of values would take for a formula: =…, @…, and +… or -… that calls
    something. A phone number (+265 1) and a line of a list (- milk) are neither."""
    return s[:1] in ("=", "@") or bool(re.match(r"[+-].*[A-Za-z].*[(|!]", s))


class Table:
    def __init__(self, marks=None, now=None):
        self.cells = {}          # (row, column) -> (what is kept, its look)
        self.heading = False     # its first row names the columns: it stays in sight, is never sorted, and formulas can say its names
        self.widths = {}         # column -> width in the window's units
        self.marks = marks or Marks({})
        self.now = now or dt.datetime.now
        self.values, self.trees, self.known, self.stale = {}, {}, {}, True
        self.lost = []           # what its file holds that is no cell here: such a file is shown, and never written over

    # --- Its file ---
    def text(self):
        out = ['{"takumi": "table", "version": 1, "heading": %s, "widths": %s, "cells": {' % (json.dumps(self.heading), json.dumps({letters(c): w for c, w in sorted(self.widths.items())}))]
        rows = ['"%s": %s' % (cell_name(r, c), json.dumps(k if not look else [k, look], ensure_ascii=False)) for (r, c), (k, look) in sorted(self.cells.items())]
        return out[0] + ("\n" + ",\n".join(rows) if rows else "") + "\n}}\n"

    def take(self, text):
        """Reads a file's text. ValueError when it is not a table."""
        v = json.loads(text)
        if not isinstance(v, dict) or v.get("takumi") != "table" or not isinstance(v.get("cells"), dict): raise ValueError("not a table")
        if not isinstance(v.get("version"), int) or v["version"] > 1: raise ValueError("newer")
        cells, lost = {}, []
        for name, kept in v["cells"].items():
            at = F.cell_at(name) if isinstance(name, str) and "$" not in name else None
            look = {}
            if isinstance(kept, list) and len(kept) == 2 and isinstance(kept[1], dict): kept, look = kept[0], good_look(kept[1])
            # A number or a true written bare, as another program or an agent may: the same as in quotes
            if isinstance(kept, bool): kept = "TRUE" if kept else "FALSE"
            elif isinstance(kept, int) and abs(kept) >= 10 ** 15: kept = "'" + str(kept)
            elif isinstance(kept, (int, float)) and math.isfinite(kept): kept = F.plain(float(kept)).replace("e+", "e")
            if at is None or not isinstance(kept, str) or len(cells) >= MOST: lost.append(whole(str(name))[:20]); continue
            if kept or look: cells[at] = (whole(kept), look)
        self.lost = lost
        self.cells, self.heading = cells, v.get("heading") is True
        w = v.get("widths")
        self.widths = {F.column(k): max(24, min(1200, n)) for k, n in (w.items() if isinstance(w, dict) else ())
                       if isinstance(k, str) and re.fullmatch(r"[A-Z]{1,3}", k) and F.column(k) < COLS and isinstance(n, int) and not isinstance(n, bool)}
        self.forget()

    # --- What its formulas answer ---
    def forget(self): self.stale = True

    def last(self):
        """The last row and column in use."""
        filled = [k for k, v in self.cells.items() if v[0] != ""]
        return (max((r for r, _ in filled), default=-1), max((c for _, c in filled), default=-1))

    def heads(self):
        """The columns by their headings, the first of a name only, without capitals."""
        out = {}
        if self.heading:
            for c in sorted(c for r, c in self.cells if r == 0):
                kept = self.cells[(0, c)][0]
                if kept and not kept.startswith("="): out.setdefault(head_key(self.bare(kept)), c)
        return out

    def body(self, name, at=None):
        """What stands under a heading: (column, first row, last row). Totals at a column's foot are not in what
        it totals; one between its rows is passed over (self.feet)."""
        if self.heading is False: raise Wrong("name", "There is no column called {name}: headings are off", name=name)
        c = self.named.get(head_key(name))
        if c is None: raise Wrong("name", "There is no column called {name}", name=name)
        end = self.foot.get(c, self.edge[0])
        if at and at[1] == c and at[0] > 0: end = min(end, at[0] - 1)
        return c, 1, end

    def set_up(self):
        """Reads every formula, and finds what each one needs."""
        self.edge, self.named = self.last(), self.heads()
        self.trees, self.wrong, self.columns = {}, {}, {}
        for at, (kept, _) in self.cells.items():
            if kept[:1] == "=" and len(kept) > 1:
                # A formula reads the same way each time: most of a table's stand as they were a moment ago.
                tree = self.known.get(kept)
                if tree is None:
                    try: tree = F.read(kept[1:])
                    except Wrong as w: tree = w
                    if len(self.known) > MOST: self.known.clear()
                    self.known[kept] = tree
                if isinstance(tree, Wrong): self.wrong[at] = tree
                else: self.trees[at] = tree
            if kept: self.columns.setdefault(at[1], []).append(at[0])
        for rows in self.columns.values(): rows.sort()
        # A foot: a cell of a column that adds up ones over it. A heading means the rows, never the totals of them.
        self.feet, self.foot = {}, {}
        for (r, c), tree in self.trees.items():
            if r == 0: continue
            for n, wide in F.walk(tree):
                if wide and (n[0] == "head" and self.named.get(head_key(n[1])) == c
                             or n[0] == "area" and n[2] <= c <= n[4] and n[3] < r and n[3] > n[1] and n[2] == n[4]):
                    self.feet.setdefault(c, set()).add(r)
        for c, feet in self.feet.items():
            for r in reversed(self.columns[c]):
                if r not in feet: break
                self.foot[c] = r - 1

    def needs(self, at):
        """The cells with formulas that this one reads."""
        r0, c0 = at
        for n, wide in F.walk(self.trees[at]):
            if n[0] == "cell":
                if (n[1], n[2]) in self.trees: yield (n[1], n[2])
                continue
            no = ()
            if n[0] == "head":
                try: c, t, b = self.body(n[1], at)
                except Wrong: continue
                if not wide: t = b = r0
                else: no = self.feet.get(c, ())
                t, l, b, r = t, c, b, c
            elif n[0] == "cols": t, l, b, r = 0, n[1], ROWS, n[2]
            else: t, l, b, r = n[1:]
            for c in range(l, min(r, self.edge[1]) + 1):
                rows = self.formulas.get(c)
                if not rows: continue
                # The ones from the top that are worked out already are not looked at again: a running total reads them all each time.
                s = self.settled.get(c, 0)
                while s < len(rows) and (rows[s], c) in self.done: s += 1
                self.settled[c] = s
                for y in rows[max(bisect.bisect_left(rows, t), s):bisect.bisect_right(rows, b)]:
                    if y not in no: yield (y, c)

    def line(self, c, t, b):
        """The answers in a column from one row to another, at once."""
        got = self.lines.get(c)
        if got is None:
            got = self.lines[c] = [None] * (self.edge[0] + 1)
            for y in self.columns.get(c, ()): got[y] = self.values.get((y, c))
        return got[t:b + 1]

    def work(self):
        """Every cell's answer. Each formula is worked out after the ones it reads; the ones that read themselves say so."""
        if not self.stale: return self.values
        self.set_up()
        self.formulas, self.settled, self.lines, self.forms, self.done = {}, {}, {}, {}, set()
        for r, c in self.trees: self.formulas.setdefault(c, []).append(r)
        for rows in self.formulas.values(): rows.sort()
        vals = self.values = {}
        for at, (kept, _) in self.cells.items():
            if at in self.trees or not kept: continue
            vals[at] = self.wrong.get(at) or value_of(kept)
        now, of = self.now(), lambda r, c: vals.get((r, c))
        skip = lambda c: self.feet.get(c, ())
        done, doing = self.done, {}
        def answered(at, v):
            vals[at] = v
            if at[1] in self.lines: self.lines[at[1]][at[0]] = v
        for start in self.trees:
            if start in done: continue
            path = [(start, self.needs(start))]
            doing[start] = 0
            while path:
                at, more = path[-1]
                step = next((n for n in more if n not in done), None)
                if step is None:
                    path.pop(); doing.pop(at, None); done.add(at)
                    if at not in vals:
                        try: v = F.Works(of, self.body, at, now, self.edge, skip, self.line).one(self.trees[at])
                        except Wrong as w: v = w
                        except RecursionError: v = Wrong("read", "The formula has too many brackets inside one another")
                        answered(at, 0.0 if v is None else v)
                    # What it reads has its form by now, so its own is found in one look.
                    try: self.forms[at] = self.hint(self.trees[at], at)
                    except RecursionError: self.forms[at] = None
                elif step in doing:
                    ring = [p[0] for p in path[doing[step]:]]
                    names = ", ".join(cell_name(*x) for x in ring[:6]) + ("\u2026" if len(ring) > 6 else "")
                    for x in ring: answered(x, Wrong("loop", "This reads itself, through {cells}", cells=names))
                else:
                    doing[step] = len(path)
                    path.append((step, self.needs(step)))
        self.stale = False
        return vals

    def changing(self):
        """Whether a formula answers otherwise by itself: the time, or chance."""
        return any(x in F.CHANGES for t in self.trees.values() for x in F.calls(t))

    # --- What a cell shows ---
    def form(self, at):
        """The form a cell shows its number in: its own, or that of what its formula reads."""
        kept, look = self.cells.get(at, ("", {}))
        if look.get("form") or kept[:1] != "=": return look
        self.work()
        found = self.forms.get(at)
        return dict({k: v for k, v in found.items() if k in ("form", "sign", "after")}, **look) if found else look

    def hint(self, n, at):
        k = n[0]
        def of(x): return self.hint(x, at)
        def here(r, c):
            look = self.cells.get((r, c), ("", {}))[1]
            got = look if look.get("form") else self.forms.get((r, c))
            return got if got and got.get("form") and got["form"] != "words" else None
        if k == "cell": return here(n[1], n[2])
        if k in ("area", "cols"):
            t, l = (n[1], n[2]) if k == "area" else (0, n[1])
            # Only the first three populated rows can supply a format. Avoid
            # walking the whole column for every running total in the sheet.
            rows = self.columns.get(l, ())
            start = bisect.bisect_left(rows, max(t, int(self.heading)))
            for r in rows[start:start + 3]:
                if k == "area" and r > n[3]: break
                hint = here(r, l)
                if hint: return hint
            return None
        if k == "head":
            try: c, t, b = self.body(n[1], at)
            except Wrong: return None
            return next((h for h in (here(r, c) for r in range(t, min(b, t + 2) + 1)) if h), None)
        if k == "minus": return of(n[1])
        if k == "two":
            if n[1] in ("+", "-"):
                a, b = of(n[2]), of(n[3])
                days = ("date", "moment")
                if n[1] == "-" and a and b and a["form"] in days and b["form"] in days: return None
                return a or b
            if n[1] in ("*", "/"):
                a, b = of(n[2]), of(n[3])
                if a and a["form"] == "money": return None if n[1] == "/" and b and b["form"] == "money" else a
                if n[1] == "*" and b and b["form"] == "money": return b
            return None
        if k == "do":
            if n[1] in ("TODAY", "DATE", "EDATE", "EOMONTH"): return {"form": "date"}
            if n[1] == "NOW": return {"form": "moment"}
            if n[1] in ("PMT", "FV", "PV", "SUM", "AVERAGE", "MIN", "MAX", "MEDIAN", "MODE", "LARGE", "SMALL", "ROUND", "ROUNDUP", "ROUNDDOWN", "ABS", "SUMIFS",
                        "AVERAGEIFS", "MINIFS", "MAXIFS", "NPV", "TRUNC", "IFERROR", "IFNA", "STDEV", "SUMPRODUCT"):
                order = n[2] if n[1] not in ("PMT", "FV", "PV", "NPV") else n[2][::-1]
                return next((h for h in (of(a) for a in order) if h), None)
            if n[1] in ("SUMIF", "AVERAGEIF") and n[2]: return of(n[2][-1] if len(n[2]) > 2 else n[2][0])
            if n[1] in ("IF", "CHOOSE", "XLOOKUP") : return next((h for h in (of(a) for a in n[2][2 if n[1] == "XLOOKUP" else 1:]) if h), None)
        return None

    def shown(self, v, look):
        """A value in a look, as written here: (words, kind). kinds: n number, t words, b true or false, e no answer, s a line."""
        m = self.marks
        if v is None: return "", "t"
        if isinstance(v, Wrong): return F.KINDS[v.kind][0], "e"
        if isinstance(v, Line): return "", "s"
        if isinstance(v, bool): return ("TRUE" if v else "FALSE"), "b"
        if isinstance(v, str): return v, "t"
        form, places = look.get("form"), look.get("places")
        if form in ("date", "time", "moment"):
            try:
                d = F.day(v + 1 / 172800)
                clock = "%02d:%02d" % (d.hour, d.minute) + (":%02d" % d.second if form == "time" and d.second and abs(v * 1440 - round(v * 1440)) > 1e-6 else "")
                return (m.date(d) if form == "date" else clock if form == "time" else m.date(d) + " " + clock), "n"
            except Wrong: pass
        if form == "money":
            s, sign = m.figure(abs(v), places if places is not None else 0 if v == int(v) else 2, True), look.get("sign", "$")
            wide = "\u00a0" if look.get("after") or sign[-1:].isalpha() else ""
            s = s + (wide or "\u00a0") + sign if look.get("after") else sign + wide + s
            return ("\u2212" if v < 0 and re.search(r"[1-9]", s) else "") + s, "n"
        if form == "percent":
            p = places if places is not None else 0 if abs(v * 100 - round(v * 100)) < 1e-9 else 1
            return m.figure(v * 100, p) + "%", "n"
        if form == "number": return m.figure(v, places if places is not None else None if v != int(v) and abs(v) < 1e-2 else 0 if v == int(v) else 2, True), "n"
        return m.figure(v, places), "n"

    def show(self, at):
        kept, _ = self.cells.get(at, ("", {}))
        v = self.work().get(at)
        look = self.form(at)
        if look.get("form") == "words" and isinstance(v, float): return self.marks.figure(v), "t"
        return self.shown(v, look)

    def typed(self, at):
        """What stands in the cell when it is opened to be changed, as a person here would type it."""
        kept, look = self.cells.get(at, ("", {}))
        if not kept or kept[0] in "='": return kept
        v, m = value_of(kept), self.marks
        if isinstance(v, float):
            if DAY.match(kept) or TIME.match(kept): return kept
            if look.get("form") == "percent": return F.plain(float("%.12g" % (v * 100))).replace(".", m.point) + "%"
            return re.sub(r"^(-?\d+)e(\d)", r"\1e+\2", kept).replace(".", m.point)      # 1e5 typed is words
        return kept

    # --- What is done to it. Every one leaves self.cells a new dictionary's worth of changes for step() to find. ---
    def put(self, at, kept, look):
        if kept == "" and not look: self.cells.pop(at, None)
        else:
            if at not in self.cells and len(self.cells) >= MOST: raise Wrong("gone", "A table holds {n} cells at most", n=MOST)
            self.cells[at] = (kept, look)

    def fits(self, r, c):
        if not (0 <= r < ROWS and 0 <= c < COLS): raise Wrong("gone", "That runs past the last cell a table can have, {cell}", cell=cell_name(ROWS - 1, COLS - 1))

    def enter(self, at, rows):
        """Cells as if typed, from a corner on. Nothing typed empties one; its look stays."""
        now = self.now()
        self.fits(at[0] + max(0, len(rows) - 1), at[1] + max([1] + [len(r) for r in rows]) - 1)
        heads, before = {}, self.heads()
        for y, row in enumerate(rows):
            for x, s in enumerate(row):
                if s is None: continue
                if len(s) > LONGEST: raise Wrong("value", "That is more words than a cell can hold")
                s = whole(s)
                spot = (at[0] + y, at[1] + x)
                was, look = self.cells.get(spot, ("", {}))
                if look.get("form") == "words" and s[:1] not in ("=", "'"): kept, asks = s and (s if value_of(s) == s else "'" + s), {}
                else: kept, asks = entry(s, self.marks, now)
                if kept[:1] == "=": kept = self.meant(kept)
                if asks and not (look.get("form") and asks.get("form") in (None, "number") and look["form"] in ("money", "percent", "number")):
                    look = dict({k: v for k, v in look.items() if k not in ("form", "places", "sign", "after")}, **asks)
                elif asks == {} and look.get("form") in ("date", "time", "moment") and kept and NUMBER.match(kept): look = {k: v for k, v in look.items() if k != "form"}
                # 12 typed into a column of percents is twelve percent
                if look.get("form") == "percent" and not asks.get("form") and NUMBER.match(kept or "x") and was: kept = F.plain(float("%.15g" % (float(kept) / 100)))
                if spot[0] == 0 and self.heading and was and kept != was: heads[self.bare(was)] = self.bare(kept)
                self.put(spot, kept, look)
        if self.heading and at[0] == 0: self.still_said(before, heads)
        self.rename_heads(heads)
        self.forget()

    def meant(self, kept):
        """A formula as typed, where Q1 is a heading and the cell Q1 is empty: the heading is what is meant."""
        heads = self.heads()
        if not any(F.cell_at(h) for h in heads): return kept
        try: ps = F.pieces(kept[1:])
        except Wrong: return kept
        for p in ps:
            if self.is_head(p, heads): p[1] = "[" + self.bare(self.cells[(0, heads[head_key(p[1])])][0]) + "]"
        return "=" + F.join(ps)

    def is_head(self, p, heads):
        return p[0] == "cell" and "$" not in p[1] and head_key(p[1]) in heads and not self.cells.get(F.cell_at(p[1]), ("",))[0]

    def still_said(self, before, renamed):
        """A heading typed anew may not take a name that formulas say already: they would read another column unasked."""
        after, said = self.heads(), None
        taken = [n for n, c in before.items() if after.get(n) not in (None, c)] + [head_key(b) for a, b in renamed.items() if head_key(b) in before and head_key(a) != head_key(b)]
        if not taken: return
        said = {head_key(p[1].strip("[]")) for k, _ in self.cells.values() if k[:1] == "=" for p in self.parts(k) if p[0] in ("head", "word")}
        for name in taken:
            olds = [head_key(a) for a, b in renamed.items() if head_key(b) == name]
            if name in said or any(a in said for a in olds): raise Wrong("name", "Another column is called {name} already, and formulas say it", name=self.bare(self.cells[(0, after[name])][0]))

    def parts(self, kept):
        try: return F.pieces(kept[1:])
        except Wrong: return []

    def bare(self, kept): return (kept[1:] if kept[:1] == "'" else kept).strip()

    def rename_heads(self, heads):
        """A heading that changes keeps the formulas that say its name."""
        heads = {head_key(a): b for a, b in heads.items() if a and b and head_key(a) != head_key(b) and not b.startswith("=")}
        # Only when no other column has the old name still
        still = self.heads()
        heads = {a: b for a, b in heads.items() if a not in still}
        if not heads: return
        for at, (kept, look) in list(self.cells.items()):
            if kept[:1] != "=": continue
            try: ps = F.pieces(kept[1:])
            except Wrong: continue
            hit = False
            for i, p in enumerate(ps):
                if p[0] not in ("head", "word") or i + 1 < len(ps) and ps[i + 1][1] == "(": continue
                to = heads.get(head_key(p[1].strip("[]")))
                if to: p[1], hit = said_head(to), True
            if hit: self.cells[at] = ("=" + F.join(ps), look)

    def clear(self, areas, looks=False):
        for t, l, b, r in areas:
            for at in self.within(t, l, b, r):
                kept, look = self.cells[at]
                self.put(at, "", {} if looks else look)
        self.forget()

    def within(self, t, l, b, r):
        if (b - t + 1) * (r - l + 1) < len(self.cells): return [(y, x) for y in range(t, b + 1) for x in range(l, r + 1) if (y, x) in self.cells]
        return [k for k in self.cells if t <= k[0] <= b and l <= k[1] <= r]

    def dress(self, areas, look):
        """Changes only what look says; a None takes that away. Whole rows and columns are dressed where they are in use."""
        last = self.last()
        for t, l, b, r in areas:
            if b - t >= ROWS - 1: b = max(t, last[0])
            if r - l >= COLS - 1: r = max(l, last[1])
            if (b - t + 1) * (r - l + 1) > 20000: raise Wrong("gone", "That is too many cells to change at once")
            for y in range(t, b + 1):
                for x in range(l, r + 1):
                    kept, was = self.cells.get((y, x), ("", {}))
                    new = dict(was)
                    if "more" in look:
                        seen = self.form((y, x))
                        if not isinstance(self.work().get((y, x)), float) or seen.get("form") in ("date", "time", "moment"): continue
                        now = seen.get("places")
                        if now is None:
                            s, _ = self.shown(self.values[(y, x)], seen)
                            now = len(re.sub(r"\D", "", s.partition(self.marks.point)[2])) if self.marks.point in s else 0
                        new["places"] = max(0, min(10, now + look["more"]))
                        if seen.get("form"): new.update({k: v for k, v in seen.items() if k in ("form", "sign", "after")})
                    for k, v in look.items():
                        if k == "more": continue
                        if k == "form":
                            for gone in ("places", "sign", "after"): new.pop(gone, None)
                            if v == "words" and isinstance(value_of(kept), float) and kept[:1] != "=": kept = "'" + self.typed((y, x))
                            elif v != "words" and was.get("form") == "words" and kept[:1] == "'": kept, more = entry(kept[1:], self.marks, self.now())
                        if v is None: new.pop(k, None)
                        else: new[k] = v
                    self.put((y, x), kept, good_look(new))
        self.forget()

    def rewrite(self, cell, area=None, cols=None):
        for at, (kept, look) in list(self.cells.items()):
            if kept[:1] == "=": self.cells[at] = ("=" + F.moved(kept[1:], cell, area, cols), look)

    def make_room(self, down, at, n):
        """Empty rows (down) or columns before at. Every formula follows the cells it names."""
        if down and at == 0 and self.heading: raise Wrong("value", "The headings stay in the first row: add rows under them")
        i, most = (0, ROWS) if down else (1, COLS)
        if any(k[i] >= at and k[i] + n >= most and self.cells[k][0] for k in self.cells): self.fits(ROWS, COLS)
        go = lambda v: v + n if v >= at else v
        self.cells = {((go(r), c) if down else (r, go(c))): v for (r, c), v in self.cells.items() if (go(r) if down else go(c)) < most}
        if down:
            self.rewrite(lambda r, c, rf, cf: (go(r), c), lambda t, l, b, r: (go(t), l, min(ROWS - 1, go(b)), r), lambda a, b: (a, b))
            # A new row looks like the one over it, but for the headings
            if at > (1 if self.heading else 0):
                for (r, c), (_, look) in list(self.cells.items()):
                    if r == at - 1 and look:
                        for k in range(n): self.cells.setdefault((at + k, c), ("", look))
        else:
            self.rewrite(lambda r, c, rf, cf: (r, go(c)), lambda t, l, b, r: (t, go(l), b, min(COLS - 1, go(r))), lambda a, b: (go(a), go(b)))
            self.widths = {go(c): w for c, w in self.widths.items() if go(c) < COLS}
        self.forget()

    def close_up(self, down, at, n):
        """Takes whole rows or columns away. A formula that named one says that it is gone."""
        end = at + n
        go = lambda v: None if at <= v < end else v - n if v >= end else v
        def span(a, b):
            if at <= a and b < end: return None
            return (at if at <= a < end else go(a)), (at - 1 if at <= b < end else go(b))
        gone_heads = down and at == 0
        self.cells = {((go(r), c) if down else (r, go(c))): v for (r, c), v in self.cells.items() if go(r if down else c) is not None}
        def cell(r, c, rf, cf):
            v = go(r if down else c)
            return None if v is None else (v, c) if down else (r, v)
        def area(t, l, b, r):
            s = span(t, b) if down else span(l, r)
            return None if s is None else (s[0], l, s[1], r) if down else (t, s[0], b, s[1])
        self.rewrite(cell, area, (lambda a, b: (a, b)) if down else span)
        if not down: self.widths = {go(c): w for c, w in self.widths.items() if go(c) is not None}
        if gone_heads: self.heading = False
        self.forget()

    def copy(self, area):
        t, l, b, r = area
        last = self.last()
        b, r = min(b, max(t, last[0])), min(r, max(l, last[1]))
        return {"area": [t, l, b, r], "cells": {(y - t, x - l): self.cells[(y, x)] for y, x in self.within(t, l, b, r)},
                "text": "\n".join("\t".join(self.flat((y, x)) for x in range(l, r + 1)) for y in range(t, b + 1))}

    def flat(self, at):
        s = self.typed(at) if self.cells.get(at, ("",))[0][:1] not in ("=", "'") and self.form(at).get("form") in (None, "words") else self.show(at)[0]
        return s.replace("\t", " ").replace("\n", " ").replace("\u2212", "-").replace("\u00a0", " ")

    def paste(self, held, areas, cut):
        """Puts what was copied down, as often as fits a larger choice. Cut: it moves, and what read it follows."""
        t, l, b, r = held["area"]
        if cut and {(y - t, x - l): self.cells[(y, x)] for y, x in self.within(t, l, b, r)} != held["cells"]:
            raise Wrong("gone", "What was cut has changed since: cut it again")
        high, wide = b - t + 1, r - l + 1
        done = []
        for T, L, B, R in areas:
            down = max(1, (B - T + 1) // high) if (B - T + 1) % high == 0 and not cut else 1
            over = max(1, (R - L + 1) // wide) if (R - L + 1) % wide == 0 and not cut else 1
            self.fits(T + high * down - 1, L + wide * over - 1)
            if cut:
                into = lambda y, x: (y - t + T, x - l + L) if t <= y <= b and l <= x <= r else (y, x)
                cells = {k: v for k, v in self.cells.items() if not (t <= k[0] <= b and l <= k[1] <= r) and not (T <= k[0] < T + high and L <= k[1] < L + wide)}
                cells.update({into(*k): self.cells[k] for k in self.within(t, l, b, r)})
                self.cells = cells
                whole = lambda a, c, d, e: (T + a - t, L + c - l, T + d - t, L + e - l) if t <= a and d <= b and l <= c and e <= r else (a, c, d, e)
                # A column cut from top to bottom goes on being the one that A:A names
                full = t == 0 and T == 0 and not any(l <= x <= r and y > b for y, x in self.cells)
                self.rewrite(lambda y, x, rf, cf: into(y, x), whole, lambda a, c: (a - l + L, c - l + L) if full and l <= a and c <= r else (a, c))
            else:
                for i in range(down):
                    for j in range(over): self.lay(held["cells"], T + i * high, L + j * wide, high, wide, t, l)
            done.append((T, L, T + high * down - 1, L + wide * over - 1))
        self.forget()
        return done

    def lay(self, cells, T, L, high, wide, t, l):
        for y in range(high):
            for x in range(wide):
                kept, look = cells.get((y, x), ("", {}))
                if kept[:1] == "=": kept = "=" + F.shifted(kept[1:], T - t, L - l)
                self.put((T + y, L + x), kept, look)

    def fill(self, src, dst):
        """Carries src on into dst, which holds it: formulas move along, numbers, days and names with a number go on."""
        t, l, b, r = src
        T, L, B, R = dst
        self.fits(B, R)
        down = B > b or T < t
        lanes = range(l, r + 1) if down else range(t, b + 1)
        for lane in lanes:
            line = [self.cells.get((i, lane) if down else (lane, i), ("", {})) for i in (range(t, b + 1) if down else range(l, r + 1))]
            a, z = (t, b) if down else (l, r)
            step = series(line, self.marks)
            for i in range(T if down else L, (B if down else R) + 1):
                if a <= i <= z: continue
                k = (i - a) % len(line)
                kept, look = line[k]
                if kept[:1] == "=": kept = "=" + F.shifted(kept[1:], *((i - (a + k), 0) if down else (0, i - (a + k))))
                elif step: kept = step(i - a)
                self.put((i, lane) if down else (lane, i), kept, look)
        self.forget()

    def rows_of(self, c):
        """The rows a sort of column c moves: from the top down, without the headings, or a total under them."""
        self.work()
        top = 1 if self.heading else 0
        used = sorted({r for r, _ in ((k) for k, v in self.cells.items() if v[0]) if r >= top})
        if not used: return None
        end = used[0]
        for r in used[1:]:
            if r > end + 1: break
            end = r
        feet = [r for (r, x), tree in self.trees.items() if used[0] < r <= end
                and any(w and (n[0] == "area" and n[2] == n[4] == x and n[1] < n[3] < r or n[0] == "head" and self.named.get(head_key(n[1])) == x) for n, w in F.walk(tree))]
        if feet: end = min(feet) - 1
        return (used[0], end) if end > used[0] else None

    def sort(self, c, falling=False, area=None):
        """Orders rows by a column. Numbers, then words, then true and false; empty ones and ones with no answer last."""
        if area: t, l, b, r = area
        else:
            span = self.rows_of(c)
            if span is None: return False
            t, b = span
            l, r = 0, max(c, self.last()[1])
        vals = self.work()
        def key(y):
            v = vals.get((y, c))
            return (0, F.order(v)) if v is not None and not isinstance(v, (Wrong, Line)) else (1, (0, 0.0))
        rows = list(range(t, b + 1))
        good = sorted((y for y in rows if key(y)[0] == 0), key=key, reverse=falling)
        order = good + [y for y in rows if key(y)[0]]
        if falling: order = [y for _, group in grouped(good, key) for y in group] + [y for y in rows if key(y)[0]]
        if order == rows: return False
        lines = {y: {x: self.cells.pop((y, x)) for x in range(l, r + 1) if (y, x) in self.cells} for y in rows}
        for to, y in zip(rows, order):
            for x, (kept, look) in lines[y].items():
                if kept[:1] == "=" and to != y:   # what it says of its own row goes with it, and the rest stays
                    kept = "=" + F.moved(kept[1:], lambda a, b_, rf, cf: (a + to - y if a == y and not rf else a, b_), lambda *a: (a[0] + to - y, a[1], a[2] + to - y, a[3]) if a[0] == a[2] == y else a, lambda a, b_: (a, b_))
                self.cells[(to, x)] = (kept, look)
        self.forget()
        return True

    # --- For people ---
    def sums(self, areas):
        """What a choice of cells adds up to, in the form of what is in it."""
        vals, seen, ns, form = self.work(), set(), [], None
        filled = 0
        for a in areas:
            for at in self.within(*a):
                if at in seen or vals.get(at) is None: continue
                seen.add(at); filled += 1
                v = vals[at]
                if isinstance(v, float):
                    ns.append(v)
                    if form is None: form = self.form(at)
        if len(ns) < 2: return {"filled": filled, "numbers": len(ns)}
        form = {k: v for k, v in (form or {}).items() if k in ("form", "sign", "after", "places")}
        say = lambda v: self.shown(v, form)[0]
        out = {"filled": filled, "numbers": len(ns), "least": say(min(ns)), "most": say(max(ns))}
        mean = math.fsum(ns) / len(ns)
        if form.get("form") not in ("date", "time", "moment"):
            out["sum"] = say(float("%.15g" % math.fsum(ns)))
            out["mean"] = self.shown(mean, dict(form, places=max(form.get("places") or 0, 2)) if mean != int(mean) else form)[0]
        return out

    def add_up(self, area, name="SUM"):
        """Totals: under every column of a choice that has numbers in it, or, for one cell, of the numbers right over it.
        A column that is added up whole is said by its heading. Returns where they went, or None with nothing to add up."""
        vals = self.work()
        num = lambda y, x: isinstance(vals.get((y, x)), float)
        t, l, b, r = area
        b, r = min(b, max(t, self.edge[0])), min(r, max(l, self.edge[1]))
        if (t, l) == (b, r):
            b = t - 1
            while t > 0 and num(t - 1, l): t -= 1
            if t > b: return None
        if self.heading and t == 0: t = 1
        put, named = {}, self.heads()
        for x in range(l, r + 1):
            if not any(num(y, x) for y in range(t, b + 1)): continue
            if (b + 1, x) in self.cells and self.cells[(b + 1, x)][0]: raise Wrong("value", "{cell} has something in it", cell=cell_name(b + 1, x))
            head = self.bare(self.cells.get((0, x), ("", {}))[0])
            whole = t == 1 and named.get(head_key(head)) == x and not self.feet.get(x) and b >= max(y for y in self.columns[x])
            put[x] = "=%s(%s)" % (name, said_head(head) if whole else "%s:%s" % (cell_name(t, x), cell_name(b, x)))
        if not put: return None
        self.fits(b + 1, max(put))
        for x, kept in put.items(): self.put((b + 1, x), kept, self.cells.get((b + 1, x), ("", {}))[1])
        self.forget()
        return [b + 1, min(put), b + 1, max(put)]

    def reads_of(self, at):
        """The stretches a formula reads, for the window to point at: [[top, left, bottom, right], …]."""
        self.work()
        out = []
        if at not in self.trees: return out
        for n, wide in F.walk(self.trees[at]):
            if n[0] == "cell": a = [n[1], n[2], n[1], n[2]]
            elif n[0] == "area": a = list(n[1:])
            elif n[0] == "cols": a = [0, n[1], max(0, self.edge[0]), n[2]]
            else:
                try: c, t, b = self.body(n[1], at)
                except Wrong: continue
                a = [t, c, b, c] if wide else [at[0], c, at[0], c]
            if a not in out: out.append(a)
        return out[:12]

    def csv(self, sep=","):
        import csv, io
        last, vals = self.last(), self.work()
        f = io.StringIO()
        w = csv.writer(f, delimiter=sep, lineterminator="\r\n")
        def cell(at):   # words another program would run as a formula get the ' that keeps them words; reading takes it off
            s = self.raw(at, vals)
            return "'" + s if isinstance(vals.get(at), str) and runs(s) else s
        for y in range(last[0] + 1): w.writerow([cell((y, x)) for x in range(last[1] + 1)])
        return f.getvalue()

    def raw(self, at, vals):
        """A cell for another program: a point in numbers, the year first in days, and no form."""
        v = vals.get(at)
        if v is None or isinstance(v, Line): return ""
        if isinstance(v, Wrong): return F.KINDS[v.kind][1]
        if isinstance(v, float):
            form = self.form(at).get("form")
            try:
                if form == "date": return F.day(v).strftime("%Y-%m-%d")
                if form == "moment": return (F.day(v + 1 / 172800)).strftime("%Y-%m-%d %H:%M")
                if form == "time": return (F.day(v + 1 / 172800)).strftime("%H:%M")
            except Wrong: pass
        return F.said(v)


def grouped(rows, key):
    """Equal rows keep their order when the rest is turned round."""
    out = []
    for y in rows:
        if out and out[-1][0] == key(y): out[-1][1].append(y)
        else: out.append((key(y), [y]))
    for _, g in out: g.sort()
    return out


def said_head(name):
    """A heading as a formula says it: bare when nothing else could be meant."""
    try: ps = F.pieces(name)
    except Wrong: ps = []
    if len(ps) == 1 and ps[0][0] == "word" and name.upper() not in ("TRUE", "FALSE") and F.join(ps) == name: return name
    return "[" + name.replace("[", "(").replace("]", ")") + "]"


def series(line, marks):
    """How a line of cells goes on: a function from a place, counted from its first, to what is kept there; None: it repeats."""
    kepts = [k for k, _ in line]
    if any(not k or k[0] == "=" for k in kepts): return None
    vals = [value_of(k) for k in kepts]
    days = [DAY.match(k) and not DAY.match(k)[4] for k in kepts]
    if all(days):
        ds = [F.day(v) for v in vals]
        if len(ds) > 1 and len({d.day for d in ds}) == 1:
            gaps = {(b.year - a.year) * 12 + b.month - a.month for a, b in zip(ds, ds[1:])}
            if len(gaps) == 1 and gaps != {0}: return lambda i, g=gaps.pop(): F.months_on(ds[0], g * i)[0].strftime("%Y-%m-%d")
        gap = vals[1] - vals[0] if len(vals) > 1 else 1.0
        if all(abs(b - a - gap) < 1e-9 for a, b in zip(vals, vals[1:])): return lambda i: F.day(vals[0] + gap * i).strftime("%Y-%m-%d")
        return None
    if all(isinstance(v, float) and NUMBER.match(k) for v, k in zip(vals, kepts)):
        if len(vals) < 2: return None
        gap = vals[1] - vals[0]
        if all(math.isclose(b - a, gap, rel_tol=1e-9, abs_tol=1e-12) for a, b in zip(vals, vals[1:])): return lambda i: F.plain(float("%.12g" % (vals[0] + gap * i)))
        return None
    if all(isinstance(v, str) for v in vals):
        for names in marks.rounds:
            known = {n.casefold(): i for i, n in enumerate(names)}
            at = [known.get(v.strip().casefold()) for v in vals]
            if None in at: continue
            gap = (at[1] - at[0]) % len(names) if len(at) > 1 else 1
            if gap == 0 or any((b - a) % len(names) != gap for a, b in zip(at, at[1:])): continue
            as_typed = str.upper if vals[0].isupper() and len(vals[0].strip()) > 1 else str.lower if vals[0].islower() else str
            return lambda i: as_typed(names[(at[0] + gap * i) % len(names)])
        ms = [re.match(r"(.*?)(\d{1,9})$", v, re.S) for v in vals]
        if all(ms) and len({m[1] for m in ms}) == 1 and ms[0][1].strip():
            first, gap = int(ms[0][2]), int(ms[1][2]) - int(ms[0][2]) if len(ms) > 1 else 1
            if all(int(b[2]) - int(a[2]) == gap for a, b in zip(ms, ms[1:])):
                wide = len(ms[0][2]) if ms[0][2][0] == "0" else 0
                def go(i):
                    s = ms[0][1] + str(max(0, first + gap * i)).zfill(wide)
                    return s if value_of(s) == s else "'" + s
                return go
    return None
