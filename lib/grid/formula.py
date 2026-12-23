"""Grid's formulas (docs/grid.md): reading them, moving the cells they name, and working them out. No file, no clock but
the one it is given, nothing run: a formula can only read the table it is in.

A formula names cells (B2, $B$2, B2:B9, B:B) or a column by its heading: "Price * Count" reads this row's cells,
"SUM(Price)" the whole column under it. Decimals are written with a point and arguments parted by a comma or a
semicolon, in every language. An answer is a number, words, true or false, nothing (None), a line to draw (Line), or a
Wrong, which says why there is none."""
import datetime as dt
import math
import random
import re
import statistics

ROWS, COLS = 20000, 702              # the last cell a table can have is ZZ20000
LONGEST = 32767                      # letters in one cell, typed or answered: what other spreadsheets hold
STEPS = 400                          # signs in one formula, so none is deeper than Python can follow
EPOCH = dt.datetime(1899, 12, 30)    # a date is the days since: what every other spreadsheet counts from


class Wrong(Exception):
    """No answer, and why: kind is one of KINDS; say is an English sentence, its {names} filled from args."""
    def __init__(self, kind, say, **args):
        super().__init__(say)
        self.kind, self.say, self.args_ = kind, say, args

    def __eq__(self, other): return isinstance(other, Wrong) and (self.kind, self.say, self.args_) == (other.kind, other.say, other.args_)
    __hash__ = Exception.__hash__


# What a cell with no answer shows, and what other spreadsheets call it.
KINDS = {"divide": ("÷ 0", "#DIV/0!"), "name": ("no such name", "#NAME?"), "value": ("not a number", "#VALUE!"),
         "gone": ("gone", "#REF!"), "loop": ("reads itself", "#REF!"), "match": ("no match", "#N/A"),
         "number": ("no answer", "#NUM!"), "read": ("cannot be read", "#ERROR!")}


class Line:
    """What SPARK answers: the numbers of a small line drawn in the cell."""
    def __init__(self, points): self.points = points
    def __eq__(self, other): return isinstance(other, Line) and other.points == self.points


# --- Names of cells ---

def letters(c):
    out = ""
    c += 1
    while c: c, r = divmod(c - 1, 26); out = chr(65 + r) + out
    return out


def column(s):
    n = 0
    for ch in s.upper(): n = n * 26 + ord(ch) - 64
    return n - 1


def cell_name(r, c): return letters(c) + str(r + 1)


CELL = re.compile(r"(\$?)([A-Za-z]{1,3})(\$?)([0-9]{1,7})$")


def cell_at(s):
    """B2 as (row, column), from nought; None when it is not a cell a table has."""
    m = CELL.match(s.strip())
    if not m: return None
    r, c = int(m[4]) - 1, column(m[2])
    return (r, c) if 0 <= r < ROWS and c < COLS else None


# --- Reading ---
# A formula is kept as its pieces, each with what stood before it, so moving a cell changes that cell's name and nothing
# else of what was typed.
PIECE = re.compile(r"""
  (?P<text>"(?:[^"]|"")*")
 |(?P<gone>\#REF!)
 |(?P<area>\$?[A-Za-z]{1,3}\$?[0-9]{1,7}:\$?[A-Za-z]{1,3}\$?[0-9]{1,7}(?![\w.]))
 |(?P<cols>\$?[A-Za-z]{1,3}:\$?[A-Za-z]{1,3}(?![\w.]))
 |(?P<number>(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+-]?[0-9]+)?(?![\w.]))
 |(?P<head>\[[^\[\]]+\])
 |(?P<word>\$?[^\W\d][\w.$]*)
 |(?P<op><=|>=|<>|[-+*/^&=<>%(),;:\u00d7÷\u2212\u2264\u2265\u2260])
""", re.X)
SAME = {"\u00d7": "*", "÷": "/", "\u2212": "-", "\u2264": "<=", "\u2265": ">=", "\u2260": "<>", ";": ","}


def pieces(src):
    """The pieces of what follows the "=": [kind, words, space before]."""
    out, at = [], 0
    while at < len(src):
        m = re.compile(r"\s+").match(src, at)
        gap = m[0] if m else ""
        at += len(gap)
        if at >= len(src): break
        m = PIECE.match(src, at)
        if not m: raise Wrong("read", "“{what}” cannot be read here", what=src[at:at + 12])
        kind, word = m.lastgroup, m[0]
        if kind == "word":
            if CELL.match(word):
                kind = "cell"
                if cell_at(word) is None: kind = "word"
            elif "$" in word: raise Wrong("read", "“{what}” cannot be read here", what=word)
        out.append([kind, word, gap])
        at = m.end()
    # Two words side by side are one heading ("Unit price"): nothing else can stand there.
    joined = []
    for i, p in enumerate(out):
        call = i + 1 < len(out) and out[i + 1][1] == "("
        if p[0] == "word" and not call and joined and joined[-1][0] == "word" and p[2]:
            joined[-1][1] += " " + p[1]
        else: joined.append(p)
    return joined


def join(ps): return "".join(p[2] + p[1] for p in ps)


def ends(word):
    """An area's corners, put right: (top, left, bottom, right)."""
    a, b = word.split(":")
    (r1, c1), (r2, c2) = cell_at(a) or (-1, -1), cell_at(b) or (-1, -1)
    if r1 < 0 or r2 < 0: raise Wrong("gone", "{cell} is past the last cell a table can have", cell=word.upper())
    return min(r1, r2), min(c1, c2), max(r1, r2), max(c1, c2)


def col_ends(word):
    a, b = (column(x.replace("$", "")) for x in word.split(":"))
    if max(a, b) >= COLS: raise Wrong("gone", "{cell} is past the last cell a table can have", cell=word.upper())
    return min(a, b), max(a, b)


RANK = {"=": 1, "<>": 1, "<": 1, ">": 1, "<=": 1, ">=": 1, "&": 2, "+": 3, "-": 3, "*": 4, "/": 4, "^": 6}


class Reader:
    def __init__(self, ps):
        self.ps, self.at, self.deep, self.steps = ps, 0, 0, 0

    def peek(self):
        return SAME.get(self.ps[self.at][1], self.ps[self.at][1]) if self.at < len(self.ps) and self.ps[self.at][0] == "op" else None

    def whole(self):
        if not self.ps: raise Wrong("read", "There is nothing after the =")
        node = self.level(0)
        if self.at < len(self.ps): self.lost()
        return node

    def lost(self):
        if self.at >= len(self.ps): raise Wrong("read", "The formula stops too soon")
        raise Wrong("read", "“{what}” cannot be read here", what=self.ps[self.at][1])

    def level(self, floor):
        self.deep += 1
        if self.deep > 80: raise Wrong("read", "The formula has too many brackets inside one another")
        left = self.sign()
        while True:
            op = self.peek()
            if op not in RANK or RANK[op] <= floor: break
            self.at += 1
            self.steps += 1
            if self.steps > STEPS: raise Wrong("read", "The formula is too long")
            left = ("two", op, left, self.level(RANK[op] - (op == "^")))   # powers go from the right
        self.deep -= 1
        return left

    def sign(self):
        op = self.peek()
        if op in ("-", "+"):
            self.at += 1
            inner = self.level(5)               # tighter than times, looser than a power: -2^2 is -4, as in Calculator
            return ("minus", inner) if op == "-" else inner
        node = self.one()
        while self.peek() == "%": self.at += 1; node = ("percent", node)
        return node

    def one(self):
        if self.at >= len(self.ps): self.lost()
        kind, word, _ = self.ps[self.at]
        if kind == "op":
            if word != "(": self.lost()
            self.at += 1
            node = self.level(0)
            self.shut()
            return node
        self.at += 1
        if kind == "number": return ("is", float(word))
        if kind == "text": return ("is", word[1:-1].replace('""', '"'))
        if kind == "gone": return ("gone",)
        if kind == "cell": return ("cell",) + cell_at(word)
        if kind == "area": return ("area",) + ends(word)
        if kind == "cols":
            a, b = col_ends(word)
            return ("cols", a, b)
        if kind == "head": return ("head", word[1:-1].strip())
        if self.peek() == "(":
            self.at += 1
            args = []
            if self.peek() == ")": self.at += 1; return ("do", word.upper(), args)
            while True:
                args.append(("is", None) if self.peek() in (",", ")") else self.level(0))
                if self.peek() == ",": self.at += 1; continue
                self.shut()
                return ("do", word.upper(), args)
        if word.upper() in ("TRUE", "FALSE"): return ("is", word.upper() == "TRUE")
        return ("head", word)

    def shut(self):
        if self.at >= len(self.ps): raise Wrong("read", "A bracket is not closed")
        if self.peek() != ")": self.lost()
        self.at += 1


def read(src): return Reader(pieces(src)).whole()


def tidy(src):
    """As typed, with the names of cells and functions in capitals and the brackets left open closed."""
    try: ps = pieces(src)
    except Wrong: return src
    for i, p in enumerate(ps):
        if p[0] in ("cell", "area", "cols") or p[0] == "word" and (i + 1 < len(ps) and ps[i + 1][1] == "(" or p[1].upper() in ("TRUE", "FALSE")): p[1] = p[1].upper()
        elif p[1] == ";": p[1] = ","
    depth = sum(1 for p in ps if p[1] == "(") - sum(1 for p in ps if p[1] == ")")
    return join(ps) + ")" * max(0, depth)


# --- Moving ---

def renamed(word, move):
    m = CELL.match(word)
    to = move(int(m[4]) - 1, column(m[2]), m[3] == "$", m[1] == "$")
    if to is None or not (0 <= to[0] < ROWS and 0 <= to[1] < COLS): return None
    return m[1] + letters(to[1]) + m[3] + str(to[0] + 1)


def moved(src, cell, area=None, cols=None):
    """A formula with every cell it names put where cell(row, column, row fixed, column fixed) says. None: that cell is
    gone. area(top, left, bottom, right) and cols(first, last) say where a whole stretch goes, when it is not the corners'."""
    try: ps = pieces(src)
    except Wrong: return src
    for p in ps:
        if p[0] == "cell": p[1] = renamed(p[1], cell) or "#REF!"
        elif p[0] == "area":
            if area:
                try: to = area(*ends(p[1]))
                except Wrong: continue
                if to is None: p[1] = "#REF!"; continue
                marks = [CELL.match(x) for x in p[1].split(":")]
                p[1] = ":".join(m[1] + letters(c) + m[3] + str(r + 1) for m, (r, c) in zip(marks, ((to[0], to[1]), (to[2], to[3]))))
            else:
                a, b = (renamed(x, cell) for x in p[1].split(":"))
                p[1] = a + ":" + b if a and b else "#REF!"
        elif p[0] == "cols":
            a, b = p[1].split(":")
            if cols: to = cols(*col_ends(p[1]))
            else:
                one, two = (cell(0, column(x.replace("$", "")), True, x.startswith("$")) for x in (a, b))
                to = (one[1], two[1]) if one and two else None
            if to is None or min(to) < 0 or max(to) >= COLS: p[1] = "#REF!"
            else: p[1] = "$" * a.startswith("$") + letters(to[0]) + ":" + "$" * b.startswith("$") + letters(to[1])
    return join(ps)


def shifted(src, dr, dc):
    """As it reads when copied so many rows down and columns across."""
    return moved(src, lambda r, c, rf, cf: (r if rf else r + dr, c if cf else c + dc))


# --- Working out ---

# Words that are a number. Not everything Python would take: "nan", "inf" and "1_000" are words.
FIGURE = re.compile(r"[-+]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][-+]?[0-9]+)?$")


def number(v):
    if v is None: return 0.0
    if isinstance(v, bool): return 1.0 if v else 0.0
    if isinstance(v, (int, float)): return float(v)
    if isinstance(v, str):
        if FIGURE.match(v.strip()): return finite(float(v.strip()))
        raise Wrong("value", "“{what}” is not a number", what=v[:40])
    if isinstance(v, Wrong): raise v
    raise Wrong("value", "A line drawn in a cell is not a number")


def said(v):
    """A value as words: what & and the text functions see."""
    if v is None: return ""
    if isinstance(v, bool): return "TRUE" if v else "FALSE"
    if isinstance(v, (int, float)): return plain(v)
    if isinstance(v, Wrong): raise v
    return v if isinstance(v, str) else ""


def plain(v):
    """A number with a point and no more digits than it means."""
    if v == int(v) and abs(v) < 1e15: return str(int(v))
    return repr(float("%.15g" % v))


def true(v):
    if isinstance(v, str):
        if v.upper() in ("TRUE", "FALSE"): return v.upper() == "TRUE"
        raise Wrong("value", "“{what}” is neither true nor false", what=v[:40])
    return number(v) != 0


def order(v): return (0, float(v)) if isinstance(v, (int, float)) and not isinstance(v, bool) else (2, v) if isinstance(v, bool) else (1, v.casefold()) if isinstance(v, str) else (0, 0.0)


def compare(op, a, b):
    for v in (a, b):
        if isinstance(v, Wrong): raise v
    if a is None: a = "" if isinstance(b, str) else 0.0
    if b is None: b = "" if isinstance(a, str) else 0.0
    x, y = order(a), order(b)
    if x[0] == 0 and y[0] == 0 and math.isclose(x[1], y[1], rel_tol=1e-13, abs_tol=0): y = x
    return {"=": x == y, "<>": x != y, "<": x < y, ">": x > y, "<=": x <= y, ">=": x >= y}[op]


def finite(v):
    if isinstance(v, complex) or v != v or v in (math.inf, -math.inf): raise Wrong("number", "The answer is no number a table can hold")
    return v


def fitting_in(s):
    if len(s) > LONGEST: raise Wrong("value", "That is more words than a cell can hold")
    return s


def two(op, a, b):
    if op in ("=", "<>", "<", ">", "<=", ">="): return compare(op, a, b)
    if op == "&": return fitting_in(said(a) + said(b))
    x, y = number(a), number(b)
    try:
        if op == "+":
            s = x + y
            return 0.0 if abs(s) < 1e-15 * max(abs(x), abs(y)) * 4 else finite(s)   # 0.3 - 0.1 - 0.2 is nothing
        if op == "-": return two("+", x, -y)
        if op == "*": return finite(x * y)
        if op == "/":
            if y == 0: raise Wrong("divide", "Nothing divides by zero")
            return finite(x / y)
        return finite(x ** y)
    except ZeroDivisionError: raise Wrong("divide", "Nothing divides by zero")
    except OverflowError: raise Wrong("number", "The answer is no number a table can hold")


def day(v):
    n = number(v)
    if not -600000 < n < 2900000: raise Wrong("number", "That is no date")
    try: return EPOCH + dt.timedelta(days=n)
    except OverflowError: raise Wrong("number", "That is no date")


def serial(d):
    if not isinstance(d, dt.datetime): d = dt.datetime(d.year, d.month, d.day)
    gone = d - EPOCH
    return gone.days + gone.seconds / 86400


def months_on(d, n):
    y, m = divmod(d.year * 12 + d.month - 1 + int(n), 12)
    if not 1 <= y <= 9999: raise Wrong("number", "That is no date")
    last = (dt.datetime(y + (m == 11), (m + 1) % 12 + 1, 1) - dt.timedelta(days=1)).day if y < 9999 or m < 11 else 31
    return d.replace(year=y, month=m + 1, day=min(d.day, last)), last


def rounded(v, places, how):
    """As people round: a half goes away from nought, and 2.675 is the number that was typed, not the one it is kept as."""
    from decimal import Decimal, ROUND_HALF_UP, ROUND_UP, ROUND_DOWN
    p = int(places)
    if abs(p) > 300: return v
    ways = {"near": ROUND_HALF_UP, "up": ROUND_UP, "down": ROUND_DOWN}
    try: return float(Decimal(plain(v)).quantize(Decimal(1).scaleb(-p), rounding=ways[how]))
    except ArithmeticError: return v


def pattern(want):
    """Whether words fit "a*", "?x": each part between stars is looked for once, after the one before it, so no pattern
    takes longer than its length times the words'."""
    if len(want) > 255: raise Wrong("value", "That is more words than can be looked for")
    parts = [re.compile("".join("." if x == "?" else re.escape(x) for x in p), re.S) for p in want.split("*")]
    size = [len(p) for p in want.split("*")]
    def fits(s):
        if len(parts) == 1: return parts[0].fullmatch(s) is not None
        if len(s) < size[0] + size[-1] or not parts[0].match(s) or not parts[-1].fullmatch(s, len(s) - size[-1]): return False
        at, end = size[0], len(s) - size[-1]
        for p in parts[1:-1]:
            m = p.search(s, at, end)
            if not m: return False
            at = m.end()
        return True
    return fits


def wanted(rule):
    """What COUNTIF and its kin look for: 5, "Rent", ">=5", "<>done", "a*", "?x"."""
    if isinstance(rule, Wrong): raise rule
    op, want = "=", rule
    if isinstance(rule, str):
        m = re.match(r"(<=|>=|<>|<|>|=)(.*)$", rule, re.S)
        if m: op, want = m[1], m[2]
        if FIGURE.match(want.strip()): want = float(want)
        else:
            if re.fullmatch(r"\d{4}-\d\d-\d\d", want):
                try: want = serial(dt.datetime.strptime(want, "%Y-%m-%d"))
                except ValueError: pass
    if isinstance(want, str) and op in ("=", "<>"):
        if want == "": return (lambda v: v is None or v == "") if op == "=" else (lambda v: v is not None and v != "")
        like = pattern(want.casefold())
        same = lambda v: isinstance(v, str) and like(v.casefold())
        return same if op == "=" else lambda v: not same(v)
    if want is None: want = 0.0
    def fits(v):
        if v is None or isinstance(v, Wrong): return op == "<>"
        if isinstance(v, str) != isinstance(want, str) or isinstance(v, bool) != isinstance(want, bool): return op == "<>"
        return compare(op, v, want)
    return fits


class Works:
    """Works one formula out. of(r, c) gives a cell's answer; body(heading) gives (column, first row, last row) of what
    stands under a heading; at is the formula's own cell; now is the moment it is."""
    def __init__(self, of, body, at, now, last, skip=lambda c: (), line=None):
        self.of, self.body, self.at, self.now, self.last = of, body, at, now, last
        self.skip = skip      # the totals in a column, which its heading does not mean
        self.line = line      # line(column, first, last): its answers there at once, for long sums

    # One value.
    def one(self, n):
        k = n[0]
        if k == "is": return n[1]
        if k == "cell": return self.fair(self.of(n[1], n[2]))
        if k == "two": return two(n[1], self.one(n[2]), self.one(n[3]))
        if k == "minus": return 0.0 - number(self.one(n[1]))
        if k == "percent": return number(self.one(n[1])) / 100
        if k == "gone": raise Wrong("gone", "A cell this reads was deleted")
        if k == "head":
            c, top, _ = self.body(n[1], self.at)
            if self.at[0] < top: raise Wrong("value", "{name} is a whole column: say what to do with it, such as SUM({name})", name=n[1])
            return self.fair(self.of(self.at[0], c))
        if k in ("area", "cols"):
            a = n[1:] if k == "area" else (0, n[1], ROWS - 1, n[2])
            if a[1] == a[3] and a[0] <= self.at[0] <= a[2] and a[1] != self.at[1]: return self.fair(self.of(self.at[0], a[1]))   # this row's
            if a[0] == a[2] and a[1] <= self.at[1] <= a[3] and a[0] != self.at[0]: return self.fair(self.of(a[0], self.at[1]))   # this column's
            raise Wrong("value", "Several cells stand where one is wanted")
        return self.call(n[1], n[2])

    def fair(self, v):
        if isinstance(v, Wrong): raise v
        return v

    # A stretch of values: rows of them, as many as are in use. A sum over stretches (SUM(Price * Count)) goes cell by cell.
    def many(self, n):
        k = n[0]
        if k == "head":
            c, top, end = self.body(n[1], self.at)
            no = self.skip(c)
            return [[None if r in no else self.of(r, c)] for r in range(top, end + 1)]
        if k in ("area", "cols"):
            t, l, b, r = n[1:] if k == "area" else (0, n[1], ROWS - 1, n[2])
            if k == "cols": b = self.last[0]
            else: b, r = min(b, max(t, self.last[0])), min(r, max(l, self.last[1]))
            return [[self.of(y, x) for x in range(l, r + 1)] for y in range(t, b + 1)]
        if k == "two" and (self.wide(n[2]) or self.wide(n[3])):
            a, b = self.many(n[2]), self.many(n[3])
            high, across = max(len(a), len(b)), max(len(a[0]) if a else 0, len(b[0]) if b else 0)
            pick = lambda m, y, x: m[0 if len(m) == 1 else y][0 if len(m[0]) == 1 else x] if m and (len(m) == 1 or y < len(m)) and (len(m[0]) == 1 or x < len(m[0])) else None
            return [[self.tried(lambda: two(n[1], pick(a, y, x), pick(b, y, x))) for x in range(across)] for y in range(high)]
        if k in ("minus", "percent") and self.wide(n[1]):
            by = -1 if k == "minus" else 0.01
            return [[self.tried(lambda v=v: number(v) * by) for v in row] for row in self.many(n[1])]
        return [[self.tried(lambda: self.one(n))]]

    def tried(self, f):
        try: return f()
        except Wrong as w: return w

    def wide(self, n):
        return n[0] in ("area", "cols", "head") or n[0] == "two" and (self.wide(n[2]) or self.wide(n[3])) or n[0] in ("minus", "percent") and self.wide(n[1])

    def flat(self, ns): return [v for n in ns for row in self.many(n) for v in row]

    def numbers(self, ns):
        """The numbers in a stretch; words and empty cells in it are passed over, a number written in the formula never is."""
        out = []
        for n in ns:
            if self.line and (n[0] == "area" and n[2] == n[4] or n[0] == "cols" and n[1] == n[2]):
                t, b = (n[1], n[3]) if n[0] == "area" else (0, self.last[0])
                got = self.line(n[2] if n[0] == "area" else n[1], t, min(b, self.last[0]))
                fit = [v for v in got if type(v) is float]
                if len(fit) < len(got):
                    for v in got:
                        if isinstance(v, Wrong): raise v
                out += fit
            elif self.wide(n) or n[0] == "cell":
                for row in self.many(n):
                    for v in row:
                        if isinstance(v, Wrong): raise v
                        if isinstance(v, (int, float)) and not isinstance(v, bool): out.append(float(v))
            else: out.append(number(self.one(n)))
        return out

    def pairs(self, rules):
        """Which places fit every (stretch, rule) given."""
        if len(rules) < 2 or len(rules) % 2: raise Wrong("read", "A stretch and what to look for in it come in pairs")
        fit = None
        for i in range(0, len(rules), 2):
            vs, ok = self.flat([rules[i]]), wanted(self.one(rules[i + 1]))
            these = [ok(v) for v in vs]
            if fit is not None and len(these) != len(fit) and all(n[0] == "head" for n in rules[::2]):
                # Two columns by their headings, one with a total at its foot: the rows both have
                least = min(len(these), len(fit)); these, fit = these[:least], fit[:least]
            if fit is not None and len(these) != len(fit): raise Wrong("value", "The stretches are not of one length")
            fit = these if fit is None else [a and b for a, b in zip(fit, these)]
        return fit

    def call(self, name, args):
        f = FUNCTIONS.get(name)
        if f is None: raise Wrong("name", "There is no function called {name}", name=name)
        least, most, do = f[0], f[1], f[2]
        if len(args) < least or most is not None and len(args) > most:
            raise Wrong("read", "{name} is written {name}({how})", name=name, how=f[3])
        try:
            v = do(self, args)
            if isinstance(v, str): fitting_in(v)
            return float(v) if type(v) is int else v
        except (ValueError, OverflowError, ZeroDivisionError): raise Wrong("number", "There is no number for this")


FUNCTIONS = {}


def fn(name, how, least=None, most=-1):
    """how: its arguments as the window shows them; [these] may be left out, … means as many as wanted."""
    words = [w.strip() for w in how.replace("[", "").replace("]", "").split(",") if w.strip()]
    must = [w for w in re.sub(r"\[[^\]]*\]", "", how).split(",") if w.strip() and "\u2026" not in w]
    lo = len(must) if least is None else least
    hi = (None if "\u2026" in how else len(words)) if most == -1 else most
    def keep(f):
        for n in name.split(): FUNCTIONS[n] = (lo, hi, f, how)
        return f
    return keep


def plainly(name, how, f):
    """A function of plain numbers."""
    fn(name, how)(lambda w, a: finite(f(*[number(w.one(x)) for x in a])))


def least_one(ns):
    if not ns: raise Wrong("divide", "There are no numbers to work with")
    return ns


# Numbers
fn("SUM", "numbers, \u2026")(lambda w, a: finite(math.fsum(w.numbers(a))))
fn("PRODUCT", "numbers, \u2026")(lambda w, a: finite(math.prod(w.numbers(a))))
fn("AVERAGE", "numbers, \u2026")(lambda w, a: statistics.fmean(least_one(w.numbers(a))))
fn("MEDIAN", "numbers, \u2026")(lambda w, a: statistics.median(least_one(w.numbers(a))))
fn("MODE", "numbers, \u2026")(lambda w, a: statistics.mode(least_one(w.numbers(a))))
fn("MIN", "numbers, \u2026")(lambda w, a: min(w.numbers(a), default=0.0))
fn("MAX", "numbers, \u2026")(lambda w, a: max(w.numbers(a), default=0.0))
fn("COUNT", "values, \u2026")(lambda w, a: float(sum(1 for v in w.flat(a) if isinstance(v, (int, float)) and not isinstance(v, bool))))
fn("COUNTA", "values, \u2026")(lambda w, a: float(sum(1 for v in w.flat(a) if v is not None)))
fn("COUNTBLANK", "cells")(lambda w, a: float(sum(1 for v in w.flat(a) if v is None or v == "")))


def spread(root):
    def f(w, a):
        ns = w.numbers(a)
        if len(ns) < 2: raise Wrong("divide", "Two numbers are needed at least")
        return statistics.stdev(ns) if root else statistics.variance(ns)
    return f


fn("STDEV", "numbers, \u2026")(spread(True))
fn("VAR", "numbers, \u2026")(spread(False))


def ranked(big):
    def f(w, a):
        ns, k = sorted(w.numbers(a[:1]), reverse=big), int(number(w.one(a[1])))
        if not 1 <= k <= len(ns): raise Wrong("number", "There are {n} numbers, so there is no number {k}", n=len(ns), k=k)
        return ns[k - 1]
    return f


fn("LARGE", "numbers, place")(ranked(True))
fn("SMALL", "numbers, place")(ranked(False))


@fn("RANK", "value, numbers, [rising]")
def _rank(w, a):
    v, ns = number(w.one(a[0])), w.numbers(a[1:2])
    if v not in ns: raise Wrong("match", "{what} is not among them", what=plain(v))
    up = len(a) > 2 and true(w.one(a[2]))
    return float(1 + sum(1 for x in ns if (x < v if up else x > v)))


plainly("ABS", "value", abs)
plainly("SIGN", "value", lambda v: float((v > 0) - (v < 0)))
plainly("INT", "value", lambda v: float(math.floor(v)))
plainly("TRUNC", "value, [places]", lambda v, p=0: rounded(v, p, "down"))
plainly("ROUND", "value, [places]", lambda v, p=0: rounded(v, p, "near"))
plainly("ROUNDUP", "value, [places]", lambda v, p=0: rounded(v, p, "up"))
plainly("ROUNDDOWN", "value, [places]", lambda v, p=0: rounded(v, p, "down"))
plainly("CEILING", "value, [step]", lambda v, s=1: 0.0 if s == 0 else rounded(math.ceil(round(v / s, 12)) * s, 12, "near"))
plainly("FLOOR", "value, [step]", lambda v, s=1: 0.0 if s == 0 else rounded(math.floor(round(v / s, 12)) * s, 12, "near"))
plainly("SQRT", "value", math.sqrt)
plainly("EXP", "value", math.exp)
plainly("LN", "value", math.log)
plainly("LOG", "value, [base]", lambda v, b=10: math.log10(v) if b == 10 else math.log(v) / math.log(b))
plainly("LOG10", "value", math.log10)
plainly("POWER", "value, power", lambda v, p: two("^", v, p))
plainly("SIN", "radians", math.sin)
plainly("COS", "radians", math.cos)
plainly("TAN", "radians", math.tan)
fn("PI", "")(lambda w, a: math.pi)


@fn("MOD", "value, divisor")
def _mod(w, a):
    x, y = number(w.one(a[0])), number(w.one(a[1]))
    if y == 0: raise Wrong("divide", "Nothing divides by zero")
    return x - y * math.floor(x / y)


fn("RAND", "")(lambda w, a: random.random())
plainly("RANDBETWEEN", "least, most", lambda a, b: float(random.randint(math.ceil(a), math.floor(b))))


@fn("SUMPRODUCT", "numbers, \u2026")
def _sumproduct(w, a):
    sets = [w.flat([x]) for x in a]
    if all(n[0] == "head" for n in a): least = min(len(s) for s in sets); sets = [s[:least] for s in sets]
    if len({len(s) for s in sets}) > 1: raise Wrong("value", "The stretches are not of one length")
    out = []
    for vs in zip(*sets):
        for v in vs:
            if isinstance(v, Wrong): raise v
        out.append(math.prod(float(v) if isinstance(v, (int, float)) else 0.0 for v in vs))
    return finite(math.fsum(out))


# Choosing
@fn("IF", "test, then, [else]")
def _if(w, a): return w.one(a[1]) if true(w.one(a[0])) else w.one(a[2]) if len(a) > 2 else False


@fn("IFS", "test, then, \u2026", 2)
def _ifs(w, a):
    if len(a) % 2: raise Wrong("read", "A test and its answer come in pairs")
    for i in range(0, len(a), 2):
        if true(w.one(a[i])): return w.one(a[i + 1])
    raise Wrong("match", "None of the tests is true")


@fn("SWITCH", "value, is, then, \u2026, [else]", 3, None)
def _switch(w, a):
    v = w.one(a[0])
    for i in range(1, len(a) - 1, 2):
        if compare("=", v, w.one(a[i])): return w.one(a[i + 1])
    if len(a) % 2 == 0: return w.one(a[-1])
    raise Wrong("match", "Nothing here is {what}", what=said(v))


@fn("CHOOSE", "place, first, second, \u2026", 2, None)
def _choose(w, a):
    k = int(number(w.one(a[0])))
    if not 1 <= k < len(a): raise Wrong("value", "There is no choice number {k}", k=k)
    return w.one(a[k])


@fn("IFERROR", "value, otherwise")
def _iferror(w, a):
    try: return w.one(a[0])
    except Wrong: return w.one(a[1])


@fn("IFNA", "value, otherwise")
def _ifna(w, a):
    try: return w.one(a[0])
    except Wrong as e:
        if e.kind != "match": raise
        return w.one(a[1])


def truths(w, a):
    out = []
    for v in w.flat(a):
        if isinstance(v, Wrong): raise v
        if v is not None and not (isinstance(v, str) and len(a) == 1 and w.wide(a[0])): out.append(true(v))
    if not out: raise Wrong("value", "There is nothing to test")
    return out


fn("AND", "tests, \u2026")(lambda w, a: all(truths(w, a)))
fn("OR", "tests, \u2026")(lambda w, a: any(truths(w, a)))
fn("NOT", "test")(lambda w, a: not true(w.one(a[0])))
fn("ISBLANK", "cell")(lambda w, a: w.tried(lambda: w.one(a[0])) is None)
fn("ISERROR", "value")(lambda w, a: isinstance(w.tried(lambda: w.one(a[0])), Wrong))
fn("ISNUMBER", "value")(lambda w, a: (lambda v: isinstance(v, (int, float)) and not isinstance(v, bool))(w.tried(lambda: w.one(a[0]))))
fn("ISTEXT", "value")(lambda w, a: isinstance(w.tried(lambda: w.one(a[0])), str))


# Counting what fits
fn("COUNTIF", "cells, what")(lambda w, a: float(sum(w.pairs(a))))
fn("COUNTIFS", "cells, what, \u2026", 2)(lambda w, a: float(sum(w.pairs(a))))


def fitting(w, values, rules):
    vs, fit = w.flat([values]), w.pairs(rules)
    if len(vs) < len(fit): vs += [None] * (len(fit) - len(vs))
    out = []
    for v, ok in zip(vs, fit):
        if not ok: continue
        if isinstance(v, Wrong): raise v
        if isinstance(v, (int, float)) and not isinstance(v, bool): out.append(float(v))
    return out


fn("SUMIF", "cells, what, [numbers]")(lambda w, a: math.fsum(fitting(w, a[2] if len(a) > 2 else a[0], a[:2])))
fn("SUMIFS", "numbers, cells, what, \u2026", 3)(lambda w, a: math.fsum(fitting(w, a[0], a[1:])))
fn("AVERAGEIF", "cells, what, [numbers]")(lambda w, a: statistics.fmean(least_one(fitting(w, a[2] if len(a) > 2 else a[0], a[:2]))))
fn("AVERAGEIFS", "numbers, cells, what, \u2026", 3)(lambda w, a: statistics.fmean(least_one(fitting(w, a[0], a[1:]))))
fn("MINIFS", "numbers, cells, what, \u2026", 3)(lambda w, a: min(fitting(w, a[0], a[1:]), default=0.0))
fn("MAXIFS", "numbers, cells, what, \u2026", 3)(lambda w, a: max(fitting(w, a[0], a[1:]), default=0.0))


# Finding
def place(vs, v, way):
    """Where v is among vs. way 0: the same; 1: the last not above it, in a rising list; -1: the last not below, falling."""
    if way == 0:
        ok = wanted(v) if isinstance(v, str) and ("*" in v or "?" in v) else lambda x: x is not None and not isinstance(x, Wrong) and compare("=", x, v)
        for i, x in enumerate(vs):
            if ok(x): return i
    else:
        found = None
        for i, x in enumerate(vs):
            if x is None or isinstance(x, Wrong) or isinstance(x, str) != isinstance(v, str): continue
            if compare("<=" if way > 0 else ">=", x, v): found = i
            else: break
        if found is not None: return found
    raise Wrong("match", "Nothing matches {what}", what=said(v) or "“”")


@fn("MATCH", "what, cells, [way]")
def _match(w, a):
    way = number(w.one(a[2])) if len(a) > 2 else 0
    return float(place(w.flat(a[1:2]), w.one(a[0]), (way > 0) - (way < 0)) + 1)


def held(vs, r, c):
    if not (0 <= r < len(vs) and 0 <= c < len(vs[0] if vs else [])): raise Wrong("gone", "There is no such place in those cells")
    v = vs[r][c]
    if isinstance(v, Wrong): raise v
    return v


@fn("INDEX", "cells, row, [column]")
def _index(w, a):
    vs, r = w.many(a[0]), int(number(w.one(a[1])))
    if len(a) == 2 and len(vs) == 1: return held(vs, 0, r - 1)
    return held(vs, r - 1, int(number(w.one(a[2]))) - 1 if len(a) > 2 else 0)


def lookup(turned):
    def f(w, a):
        vs, k = w.many(a[1]), int(number(w.one(a[2])))
        if turned: vs = [list(x) for x in zip(*vs)]
        near = len(a) > 3 and true(w.one(a[3]))
        return held(vs, place([row[0] for row in vs], w.one(a[0]), 1 if near else 0), k - 1)
    return f


fn("VLOOKUP", "what, cells, column, [closest]")(lookup(False))
fn("HLOOKUP", "what, cells, row, [closest]")(lookup(True))


@fn("XLOOKUP", "what, cells, answers, [otherwise]")
def _xlookup(w, a):
    vs, to = w.flat(a[1:2]), w.flat(a[2:3])
    try: i = place(vs, w.one(a[0]), 0)
    except Wrong as e:
        if len(a) > 3 and e.kind == "match": return w.one(a[3])
        raise
    if i >= len(to): raise Wrong("gone", "There is no such place in those cells")
    if isinstance(to[i], Wrong): raise to[i]
    return to[i]


def where(row):
    def f(w, a):
        if not a: return float(w.at[0 if row else 1] + 1)
        n = a[0]
        if n[0] == "head": c, top, _ = w.body(n[1], w.at); return float((w.at[0] if row else c) + 1)
        if n[0] == "cols": return 1.0 if row else float(n[1] + 1)
        if n[0] not in ("cell", "area"): raise Wrong("value", "A cell is wanted here")
        return float(n[1 if row else 2] + 1)
    return f


fn("ROW", "[cell]")(where(True))
fn("COLUMN", "[cell]")(where(False))
fn("ROWS", "cells")(lambda w, a: float(a[0][3] - a[0][1] + 1) if a[0][0] == "area" else float(len(w.many(a[0]))))
fn("COLUMNS", "cells")(lambda w, a: float(a[0][4] - a[0][2] + 1) if a[0][0] == "area" else float(len((w.many(a[0]) or [[0]])[0])))


# Words
def strung(between, words):
    """Words one after another, given up as soon as they are more than a cell holds."""
    out, size = [], 0
    for s in words:
        size += len(s) + (len(between) if out else 0)
        if size > LONGEST: raise Wrong("value", "That is more words than a cell can hold")
        out.append(s)
    return between.join(out)


fn("CONCAT", "words, \u2026")(lambda w, a: strung("", (said(v) for v in w.flat(a))))
FUNCTIONS["CONCATENATE"] = FUNCTIONS["CONCAT"]          # the name sheets from elsewhere say


@fn("TEXTJOIN", "between, skip empty, words, \u2026")
def _textjoin(w, a):
    skip = true(w.one(a[1]))
    return strung(said(w.one(a[0])), (s for s in (said(v) for v in w.flat(a[2:])) if s or not skip))


fn("LEN", "words")(lambda w, a: float(len(said(w.one(a[0])))))
fn("UPPER", "words")(lambda w, a: said(w.one(a[0])).upper())
fn("LOWER", "words")(lambda w, a: said(w.one(a[0])).lower())
fn("PROPER", "words")(lambda w, a: re.sub(r"[^\W\d_]+", lambda m: m[0][0].upper() + m[0][1:].lower(), said(w.one(a[0]))))
fn("TRIM", "words")(lambda w, a: " ".join(said(w.one(a[0])).split()))
fn("EXACT", "words, words")(lambda w, a: said(w.one(a[0])) == said(w.one(a[1])))
fn("VALUE", "words")(lambda w, a: number(w.one(a[0])))


def many_of(w, a, i):
    n = int(number(w.one(a[i]))) if len(a) > i else 1
    if n < 0: raise Wrong("value", "A count cannot be under nought")
    return n


fn("LEFT", "words, [count]")(lambda w, a: said(w.one(a[0]))[:many_of(w, a, 1)])
fn("RIGHT", "words, [count]")(lambda w, a: (lambda s, n: s[len(s) - n:] if 0 < n < len(s) else s if n else "")(said(w.one(a[0])), many_of(w, a, 1)))
fn("MID", "words, start, count")(lambda w, a: said(w.one(a[0]))[max(0, many_of(w, a, 1) - 1):][:many_of(w, a, 2)])


@fn("REPT", "words, times")
def _rept(w, a):
    s, n = said(w.one(a[0])), many_of(w, a, 1)
    if len(s) * n > LONGEST: raise Wrong("value", "That is more words than a cell can hold")
    return s * n


def seek(folded):
    def f(w, a):
        what, s, start = said(w.one(a[0])), said(w.one(a[1])), many_of(w, a, 2)
        i = (s.casefold() if folded else s).find(what.casefold() if folded else what, max(0, start - 1))
        if i < 0: raise Wrong("match", "“{what}” is not in it", what=what)
        return float(i + 1)
    return f


fn("FIND", "what, words, [start]")(seek(False))
fn("SEARCH", "what, words, [start]")(seek(True))


@fn("SUBSTITUTE", "words, what, with, [which]")
def _substitute(w, a):
    s, old, new = (said(w.one(x)) for x in a[:3])
    if not old: return s
    if len(a) < 4:
        if len(s) + s.count(old) * (len(new) - len(old)) > LONGEST: raise Wrong("value", "That is more words than a cell can hold")
        return s.replace(old, new)
    at, k = -1, many_of(w, a, 3)
    for _ in range(max(1, k)):
        at = s.find(old, at + 1)
        if at < 0: return s
    return s[:at] + new + s[at + len(old):]


def day_as(d, form):
    """A day or a time in a form such as "d mmmm yyyy" or "h:mm AM/PM"; what stands in quotes stands as it is."""
    parts = re.findall(r'"[^"]*"|\\.|am/pm|a/p|y+|m+|d+|h+|s+|.', form, re.S | re.I)
    half = any(p.lower() in ("am/pm", "a/p") for p in parts)
    out, hour = "", False
    for i, p in enumerate(parts):
        t, n = p.lower(), len(p)
        if p[0] == '"' and n > 1: out += p[1:-1]
        elif p[0] == "\\" and n > 1: out += p[1:]
        elif t == "am/pm": out += "AM" if d.hour < 12 else "PM"
        elif t == "a/p": out += "A" if d.hour < 12 else "P"
        elif t[0] == "y": out += "%04d" % d.year if n > 2 else "%02d" % (d.year % 100)
        elif t[0] == "d": out += d.strftime("%A" if n > 3 else "%a") if n > 2 else "%0*d" % (n, d.day)
        elif t[0] == "h": out += "%0*d" % (min(2, n), (d.hour + 11) % 12 + 1 if half else d.hour); hour = True
        elif t[0] == "s": out += "%0*d" % (min(2, n), d.second)
        elif t[0] == "m" and (hour or parts[i + 1:i + 2] == [":"] and parts[i + 2:i + 3] and parts[i + 2][0].lower() == "s"): out += "%0*d" % (min(2, n), d.minute); hour = False
        elif t[0] == "m": out += d.strftime("%B" if n > 3 else "%b") if n > 2 else "%0*d" % (n, d.month)
        else: out += p
    return out


@fn("TEXT", "value, form")
def _text(w, a):
    v, form = w.one(a[0]), said(w.one(a[1]))
    bare = re.sub(r'"[^"]*"|\\.', lambda m: "\0" * len(m[0]), form)
    if re.search(r"[dmyhs]", bare, re.I) and not re.search(r"[0#]", bare): return day_as(day(v), form)
    plainly_ = lambda s: re.sub(r'"([^"]*)"|\\(.)', lambda m: m[1] if m[1] is not None else m[2], s)
    m = re.search(r"[#0,]*[#0](?:\.([0#]+))?", bare)
    if not m: return plainly_(form)
    n = number(v) * (100 if "%" in bare else 1)
    rest, whole = m[1] or "", m[0].partition(".")[0]
    s = "%.*f" % (len(rest), abs(rounded(n, len(rest), "near")))
    a_, dot, b_ = s.partition(".")
    a_ = a_.zfill(whole.replace(",", "").count("0"))
    if a_ == "0" and "0" not in whole: a_ = ""
    while b_ and len(b_) > len(rest.rstrip("#")) and b_[-1] == "0": b_ = b_[:-1]
    if "," in whole: a_ = re.sub(r"(?<=\d)(?=(?:\d{3})+$)", ",", a_)
    s = a_ + ("." + b_ if b_ else "")
    return ("-" if n < 0 and re.search("[1-9]", s) else "") + plainly_(form[:m.start()]) + s + plainly_(form[m.end():])


# Days
fn("TODAY", "")(lambda w, a: float(math.floor(serial(w.now))))
fn("NOW", "")(lambda w, a: serial(w.now))


@fn("DATE", "year, month, day of month")
def _date(w, a):
    y, m, d = (int(number(w.one(x))) for x in a)
    if not 1 <= y <= 9999: raise Wrong("number", "That is no date")
    return serial(months_on(dt.datetime(y, 1, 1), m - 1)[0]) + d - 1


for _name, _part in (("YEAR", "year"), ("MONTH", "month"), ("DAY", "day"), ("HOUR", "hour"), ("MINUTE", "minute")):
    fn(_name, "date")(lambda w, a, p=_part: float(getattr(day(number(w.one(a[0])) + 1e-9), p)))


@fn("WEEKDAY", "date, [start]")
def _weekday(w, a):
    kind, d = int(number(w.one(a[1]))) if len(a) > 1 else 1, day(w.one(a[0])).weekday()
    return float((d + 1) % 7 + 1 if kind == 1 else d + 1 if kind == 2 else d)


plainly("DAYS", "until, from", lambda b, a: float(math.floor(b) - math.floor(a)))
fn("EDATE", "date, months")(lambda w, a: serial(months_on(day(w.one(a[0])), number(w.one(a[1])))[0]))


@fn("EOMONTH", "date, months")
def _eomonth(w, a):
    d, last = months_on(day(w.one(a[0])), number(w.one(a[1])))
    return serial(d.replace(day=last, hour=0, minute=0, second=0))


@fn("NETWORKDAYS", "start, until, [days off]")
def _networkdays(w, a):
    x, y = math.floor(number(w.one(a[0]))), math.floor(number(w.one(a[1])))
    if abs(y - x) > 400000: raise Wrong("number", "That is no date")
    off = {math.floor(v) for v in w.numbers(a[2:3])}
    lo, hi = min(x, y), max(x, y)
    n = sum(1 for d in range(lo, hi + 1) if day(d).weekday() < 5 and d not in off)
    return float(n if x <= y else -n)


# Money
def grows(r, n): return (1 + r) ** n


@fn("PMT", "rate, payments, loan, [left], [at start]")
def _pmt(w, a):
    r, n, pv = (number(w.one(x)) for x in a[:3])
    fv = number(w.one(a[3])) if len(a) > 3 else 0.0
    early = len(a) > 4 and true(w.one(a[4]))
    if n == 0: raise Wrong("divide", "Nothing divides by zero")
    if r == 0: return -(pv + fv) / n
    return finite(-(pv * grows(r, n) + fv) * r / ((grows(r, n) - 1) * (1 + r if early else 1)))


@fn("FV", "rate, payments, payment, [now]")
def _fv(w, a):
    r, n, pay = (number(w.one(x)) for x in a[:3])
    pv = number(w.one(a[3])) if len(a) > 3 else 0.0
    return finite(-(pv + pay * n) if r == 0 else -(pv * grows(r, n) + pay * (grows(r, n) - 1) / r))


@fn("PV", "rate, payments, payment, [left]")
def _pv(w, a):
    r, n, pay = (number(w.one(x)) for x in a[:3])
    fv = number(w.one(a[3])) if len(a) > 3 else 0.0
    return finite(-(fv + pay * n) if r == 0 else -(fv + pay * (grows(r, n) - 1) / r) / grows(r, n))


@fn("NPV", "rate, amounts, \u2026")
def _npv(w, a):
    r = number(w.one(a[0]))
    return finite(math.fsum(v / grows(r, i + 1) for i, v in enumerate(w.numbers(a[1:]))))


@fn("SPARK", "numbers")
def _spark(w, a):
    ns = w.numbers(a)
    if len(ns) < 2: raise Wrong("value", "A line needs two numbers at least")
    if len(ns) > 120: ns = [ns[round(i * (len(ns) - 1) / 119)] for i in range(120)]
    return Line(ns)


CHANGES = {"RAND", "RANDBETWEEN", "NOW", "TODAY"}     # another answer each time, or each day
# What takes whole stretches: a heading in it is its column, not this row's cell.
STRETCH = {"SUM", "PRODUCT", "AVERAGE", "MEDIAN", "MODE", "MIN", "MAX", "COUNT", "COUNTA", "COUNTBLANK", "STDEV", "VAR", "SUMPRODUCT",
           "AND", "OR", "CONCAT", "CONCATENATE", "SPARK"}
STRETCH_AT = {"LARGE": {0}, "SMALL": {0}, "RANK": {1}, "COUNTIF": {0}, "SUMIF": {0, 2}, "AVERAGEIF": {0, 2}, "MATCH": {1}, "INDEX": {0},
              "VLOOKUP": {1}, "HLOOKUP": {1}, "XLOOKUP": {1, 2}, "ROWS": {0}, "COLUMNS": {0}, "NETWORKDAYS": {2}}


def stretches(name, i):
    """Whether argument i of a function is a whole stretch."""
    if name in STRETCH: return True
    if name == "COUNTIFS": return i % 2 == 0
    if name in ("SUMIFS", "AVERAGEIFS", "MINIFS", "MAXIFS"): return i == 0 or i % 2 == 1
    if name in ("TEXTJOIN",): return i >= 2
    if name == "NPV": return i >= 1
    return i in STRETCH_AT.get(name, ())


def walk(n, wide=False):
    """Every cell, stretch and heading a formula reads: (node, whether as a stretch)."""
    k = n[0]
    if k in ("cell", "area", "cols", "head"): yield n, wide
    elif k == "two": yield from walk(n[2], wide); yield from walk(n[3], wide)
    elif k in ("minus", "percent"): yield from walk(n[1], wide)
    elif k == "do":
        for i, a in enumerate(n[2]): yield from walk(a, stretches(n[1], i))


def calls(n):
    if n[0] == "do":
        yield n[1]
        for a in n[2]: yield from calls(a)
    elif n[0] == "two": yield from calls(n[2]); yield from calls(n[3])
    elif n[0] in ("minus", "percent"): yield from calls(n[1])
