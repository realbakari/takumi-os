"""What Hands shows on the screen (docs/hands.md, "What it shows you"): one small file, draw.json, that the shell draws
(shell/Hands/Drawing.qml). {"rev", "items"}, each item in logical pixels of the output it names, one of these kinds:

  next     the act Hands is about to do, is doing or has just done: how (press, fill, choose, type, keys, drag, scroll,
           click, command), says (the words for it), name, x, y, w, h (its exact place; w and h 0 for a bare point;
           none for a command), hold (what the line lies under: the thing's own words or shape, ground.held), tail
           (the words that finish its name, where they fit, and base, the line its letters stand on), tells (the Core says
           it in words, as the thing itself cannot: no place, a name cut short, no words beside it), pen (where the writing begins in an empty field), serves (the person's own words it is for), x2, y2 and
           hold2 (where a drag ends), text (what will be written), now (reach: about to; hold: it waits for a yes; act;
           done; missed: the screen changed), under (what a yes covers besides it: places in the window), at and ms
           (since when, and for how long it is shown before it happens), n, of (which of how many), ahead (the ones
           after it, held the same way)
  teach    the place the person is to act on: do (press, type, choose, drag), x, y, w, h, hold, tail
  words    plain words: text, x, y, w, h, size, color, ground (the colour behind them), plain (one plain colour there:
           no plate is needed), side (of what they are about), hold (what that is), lead (the line that joins them to it,
           where they are not beside it: see joined())
  notes    several things explained at once, in one column so that no line crosses another: x, y, w, h, ground, plain,
           size, rows [{text, x, y, w, h, hold, lead}]
  label    words that finish a thing's name, on its own line: hold, tail, share (the line under it is drawn that long,
           of the whole of x, w)
  mark     this one: a line under a thing: hold
  looks    who is shown the screen while its engine reads it, on the window's own upper edge: text, size, x, y, w, h, ground
  arrow    a line from one thing to another: hold, hold2
  list     a plan: title, rows [{text, done}], x, y, w, h, now (the row being worked on)
  sketch   strokes, boxes, color

Words find their own place: beside what they are about, where the window is plain and no control is (ground.py). What is
drawn belongs to the window it was drawn over: it moves with it, and is away while that window is out of sight or
another lies over it. Only the next act and the plan belong to nobody.

Beside the items, "map" says where something is on the screen (ground.map), so a line can go where the least is.
"""
from __future__ import annotations

import collections
import json
import math
import re
import threading
import unicodedata

from desk import core_at_top, now_ms, text_scale, write_atomic
from ground import GAP, OWN, OWN_HIGH, Ground, between, meet

BAND = 72            # logical px at the Core's edge of the screen that nothing is drawn over
EDGE = 12            # and at the others
SIZE = 18            # of words, in px at the usual text size, where nothing else is asked
WIDES = (300, 220, 420)      # widths tried for words, in this order
LINE = 1.4           # a line's height against its size
TAIL = 14            # the size of words that finish a thing's name, where the thing's own is not known
BESIDE = 7           # logical px between a name and the words that finish it
POINT = 28           # what is held of a bare point
LEAD = 8             # logical px between a joining line and the words it ends at
NOTE = 15            # the size of notes
FAR = 56             # words further than this from what they are about are joined to it

# How wide each printable ASCII character is in the interface's face at weight 500, in hundredths of its size. A letter
# with a mark is as wide as the letter; one of a script not here is taken a little wide, never narrow.
_WIDE = dict(zip(map(chr, range(32, 127)), (
    27, 30, 49, 64, 65, 99, 65, 31, 37, 37, 52, 67, 30, 46, 30, 37, 65, 42, 62, 63, 66, 60, 63, 57, 63, 63, 30, 32, 67, 67, 67, 53,
    98, 71, 66, 73, 72, 60, 59, 75, 74, 27, 58, 69, 57, 91, 76, 77, 64, 77, 65, 65, 65, 74, 71, 100, 70, 70, 64, 37, 37, 37, 48, 46,
    34, 57, 62, 58, 62, 59, 38, 62, 60, 25, 25, 56, 25, 89, 60, 60, 62, 62, 39, 54, 34, 60, 57, 83, 56, 58, 56, 44, 35, 44, 67)))
_WIDE.update({"’": 28, "‘": 28, "“": 47, "”": 47, "„": 45, "–": 50, "—": 100, "…": 91, "·": 30, "→": 95, "×": 67, "ß": 63})


def advance(c: str) -> float:
    """How wide a character is, against its size."""
    if unicodedata.combining(c):
        return 0.0
    w = _WIDE.get(c) or _WIDE.get(unicodedata.normalize("NFD", c)[0])
    if w:
        return w / 100
    return 1.0 if unicodedata.east_asian_width(c) in "WF" else 0.78 if c.isupper() else 0.64


def measure(text: str, size: float, wide: float) -> tuple:
    """How large words are once set in lines no wider than `wide`: (w, h). Lines break between words, and anywhere
    between East Asian characters."""
    widest, lines = 0.0, 0
    for para in text.split("\n"):
        at = 0.0
        lines += 1
        for piece in re.findall(r"[ᄀ-ᇿ⺀-鿿ꥠ-꥿가-퟿豈-﫿＀-￯]|[^\sᄀ-ᇿ⺀-鿿ꥠ-꥿가-퟿豈-﫿＀-￯]+|\s+", para):
            w = sum(map(advance, piece)) * size * 1.02      # a hair more, as another face may be set
            if piece.isspace():
                at += w if at else 0
                continue
            if at and at + w > wide:
                lines += 1
                at = 0.0
            while w > wide:                     # one word longer than a line
                lines += 1
                widest, w = wide, w - wide
            at += w
            widest = max(widest, at)
    return math.ceil(min(widest, wide)) + 2, math.ceil(lines * size * LINE)


def moved(item: dict, dx: int, dy: int) -> None:
    """An item with every place in it moved."""
    for k, by in (("x", dx), ("y", dy), ("x2", dx), ("y2", dy)):
        if k in item:
            item[k] += by
    for k in ("of", "hold", "hold2", "tail", "pen"):
        if item.get(k):
            moved(item[k], dx, dy)
    for b in item.get("boxes") or []:
        moved(b, dx, dy)
    for row in item.get("rows") or []:
        moved(row, dx, dy)
    if item.get("base"):
        item["base"] += dy
    if item.get("lead"):
        item["lead"] = [v + (dy if i % 2 else dx) for i, v in enumerate(item["lead"])]
    if item.get("strokes"):
        item["strokes"] = [[[x + dx, y + dy] for x, y in s] for s in item["strokes"]]


def joined(hold: dict, words, high: float, run: float | None = None) -> list:
    """The line from a thing to the words about it: from under the thing, level, to beside the words' first line, `high`
    tall. [x, y, x, y, and a curve's two handles and its end]: a level stretch as far as `run`, then one stroke that is
    level at both ends."""
    x, y, w, _ = words
    after = x + w / 2 > hold["x"] + hold["w"] / 2
    way, foot = 1 if after else -1, under(hold)
    a = hold["x"] + hold["w"] if after else hold["x"]
    b, at = (x - LEAD if after else x + w + LEAD), y + high / 2
    turn = a if run is None or (run - a) * way <= 0 or (b - run) * way < LEAD else run
    if abs(at - foot) < 3:              # as good as level: it is
        at = foot
    reach = max(12.0, min(120.0, 0.5 * abs(b - turn) + 0.12 * abs(at - foot)))
    return [round(v, 1) for v in (a, foot, turn, foot, turn + way * reach, foot, b - way * reach, at, b, at)]


def under(hold: dict) -> float:
    """Where the line under a thing runs: just under its letters, or just clear of its own shape (Line.js, under())."""
    if hold.get("point"):
        return hold["y"] + hold["h"] / 2 + 14
    return hold["y"] + hold["h"] + 4 if hold.get("own") else hold["y"] + hold["h"] / 2 + 13


def points(lead: list, n: int = 14) -> list:
    """A joining line as points along it."""
    x0, y0, x1, y1, ax, ay, bx, by, x2, y2 = lead
    out = [(x0 + (x1 - x0) * i / n, y0) for i in range(n)] if abs(x1 - x0) > 1 else []
    for i in range(n + 1):
        t = i / n
        k = ((1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3)
        out.append((k[0] * x1 + k[1] * ax + k[2] * bx + k[3] * x2, k[0] * y1 + k[1] * ay + k[2] * by + k[3] * y2))
    return out


def crossings(lines: list) -> int:
    """How often lines, each a list of points, cross one another."""
    def side(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    n = 0
    for i, one in enumerate(lines):
        for other in lines[i + 1:]:
            for a, b in zip(one, one[1:]):
                for c, d in zip(other, other[1:]):
                    n += side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
    return n


def together(lines: list) -> int:
    """How many pairs of lines, each a list of points, run on top of one another for a stretch, so that they read as
    one."""
    def even(line, step=8.0):
        out, left = [line[0]], step
        for (x0, y0), (x1, y1) in zip(line, line[1:]):
            far = math.hypot(x1 - x0, y1 - y0)
            while far >= left > 0:
                x0, y0 = x0 + (x1 - x0) * left / far, y0 + (y1 - y0) * left / far
                far -= left
                left = step
                out.append((x0, y0))
            left -= far
        return out
    lines, n = [even(line) for line in lines], 0
    for i, a in enumerate(lines):
        for b in lines[i + 1:]:
            n += sum(any(abs(x - u) < 6 and abs(y - v) < 6 for u, v in b) for x, y in a) > 3
    return n


def cut(hold: dict, a: float = 0.0, b: float = 1.0) -> dict:
    """The stretch of what is held between two shares of its width."""
    return hold if (a, b) == (0.0, 1.0) else {**hold, "x": round(hold["x"] + a * hold["w"]), "w": round((b - a) * hold["w"])}


def box_of(item: dict):
    return tuple(item[k] for k in ("x", "y", "w", "h")) if item and all(k in item for k in ("x", "y", "w", "h")) else None


def tail_box(item: dict):
    """Where the words that finish a thing's name stand."""
    t, h = item.get("tail"), item.get("hold")
    if not t or not h:
        return None
    w = min(t["w"], measure(t["text"], t["size"], 10000)[0])
    return (t["x"] if t["side"] == "after" else t["x"] - w, h["y"], w, h["h"])


class Show:
    def __init__(self, path: str, see):
        self.path, self.eyes = path, see
        self.lock = threading.RLock()
        self.items: "collections.OrderedDict[str, dict]" = collections.OrderedDict()
        self.rev = 0
        self.n = 0
        self.output, self.origin, self.size = "", (0, 0), (0, 0)
        self.window = None          # the window in front in the last look, on its output: {"id", "x", "y", "w", "h"}
        self.controls: list = []    # the boxes of its parts
        self.ground = None
        self.sharp = None           # the ground of the last look, whose picture shows a word's edges
        self.map = None
        self.own: list = []         # where Hands' own words were in that picture: not the page's
        self.stale = False          # something was done since, so the picture may no longer be what is there

    # --- The file ---

    def write(self) -> None:
        with self.lock:
            self.rev += 1
            items = [{k: v for k, v in i.items() if k != "away"} for i in self.items.values() if not i.get("away")]
            write_atomic(self.path, json.dumps({"rev": self.rev, "items": items, **({"map": self.map} if self.map else {})},
                                               ensure_ascii=False))

    def put(self, item: dict) -> str:
        """One item, new or in place of the one with its id. -> its id"""
        with self.lock:
            if not item.get("id"):
                self.n += 1
                item["id"] = "d%d" % self.n
            item.setdefault("output", self.output)
            item.setdefault("win", dict(self.window) if self.window else None)
            self.items[item["id"]] = item
            self.write()
            return item["id"]

    def drop(self, *ids: str) -> None:
        with self.lock:
            gone = [self.items.pop(i, None) for i in ids]
            if any(gone):
                self.write()

    def clear(self, ids=()) -> None:
        """The drawings given, a group's by its name; all of them when none is. The next act is not a drawing."""
        with self.lock:
            want = {str(i) for i in ids}
            for k, item in list(self.items.items()):
                if k != "next" and (not want or k in want or item.get("group") in want):
                    del self.items[k]
            self.write()

    def end(self) -> None:
        with self.lock:
            self.items.clear()
            self.write()

    # --- Where things are ---

    def look(self, seen: dict, origin=(0, 0)) -> None:
        """What the last look saw: where the window in front and its parts are, and where there is nothing."""
        with self.lock:
            self.output = seen.get("output") or self.output
            self.origin = origin
            self.size = (seen.get("width") or 0, seen.get("height") or 0)
            w = next((w for w in seen.get("windows") or [] if w.get("focused")), None)
            box = self.local(w) if w else None
            self.window = {"id": w.get("id"), **box} if box else None
            self.controls = [b for b in (box_of(self.local(p) or {}) for p in seen.get("parts") or []
                                         if isinstance(p, dict) and not p.get("local_only")) if b]
            self.ground = self.sharp = Ground.read(seen.get("picture"), *self.size)
            self.map = None
            self.own = self.up()
            self.stale = False

    def local(self, thing: dict):
        """A window's or a part's box on its output, {"x", "y", "w", "h"}; None where it has no place or no size."""
        x, y, w, h = (thing.get(k) for k in ("x", "y", "w", "h"))
        if None in (x, y, w, h) or w <= 0 or h <= 0:
            return None
        return {"x": round(x - self.origin[0]), "y": round(y - self.origin[1]), "w": round(w), "h": round(h)}

    def up(self, but: str = "") -> list:
        """The boxes of the words drawn now."""
        return [b for k, i in self.items.items() if k != but and not i.get("away") for b in (box_of(i), tail_box(i)) if b and b[2] > 0]

    def follow(self, windows) -> None:
        """What is drawn belongs to its window: moved as it moves, away while it is out of sight or under another, and
        gone for good when it closed or took another size, as nothing in it is where it was."""
        with self.lock:
            front = next((w for w in windows or [] if w.get("focused")), None)
            change = False
            for k, item in list(self.items.items()):
                then = item.get("win")
                if not then or k == "next":
                    continue
                w = next((w for w in windows or [] if w.get("id") == then["id"]), None)
                now = self.local(w) if w else None
                if w is None or (now and (abs(now["w"] - then["w"]) > 2 or abs(now["h"] - then["h"]) > 2)):
                    del self.items[k]
                    change = True
                    continue
                away = now is None
                if now and (now["x"], now["y"]) != (then["x"], then["y"]):
                    moved(item, now["x"] - then["x"], now["y"] - then["y"])
                    then.update(x=now["x"], y=now["y"])
                    change = True
                if now and front and front.get("id") != then["id"]:
                    over, mine = self.local(front), box_of(item) or box_of(item.get("hold") or item.get("of") or {}) or box_of(now)
                    away = bool(over and mine and meet(box_of(over), mine))
                if away != bool(item.get("away")):
                    item["away"] = away
                    change = True
            if change:
                self.write()

    # --- The next act ---

    def next(self, now: str = "reach", ms: int = 0, **aim) -> None:
        """An act, told before it happens. There is one such item, so its mark goes on from one act to the next."""
        with self.lock:
            if self.map is None and self.sharp is not None:
                self.map = self.sharp.map()
            item = {"id": "next", "kind": "next", "output": self.output, "win": None, "now": now, "ms": ms,
                    **{k: v for k, v in aim.items() if v is not None}}
            finish = item.pop("finish", None)
            if item.get("text"):                # in a field that holds something already, after it
                line = " ".join(str(item["text"]).split())
                finish = "→ " + (line if len(line) <= 48 else line[:47].rstrip() + "…")
            item.update(self.held(box_of(item), finish, bool(item.get("text"))))
            hold, name = item.get("hold"), str(item.get("name") or "")
            item["tells"] = not hold or not (item.get("tail") or item.get("pen")) or self.sharp is None or hold.get("point", False) \
                or measure(name, 12, 1e6)[0] > hold["w"] * 1.05
            if "x2" in item:
                item["hold2"] = self.held((item["x2"], item["y2"], 0, 0)).get("hold")
            item["ahead"] = [{**{k: v for k, v in a.items() if k not in ("finish", "x", "y", "w", "h")}, **self.held(box_of(a), a.get("finish"))}
                             for a in item.get("ahead") or []]
            item["under"] = [cut(u, *b[4:]) for b, u in ((b, self.held(tuple(b[:4])).get("hold")) for b in item.get("under") or []) if u]
            self.items.pop("look", None)
            item["at"] = now_ms()
            self.items["next"] = item
            self.write()

    def held(self, box, finish=None, writes: bool = False, whole: bool = False) -> dict:
        """What the line lies under, for a thing's box: its own words or shape (ground.held), and where the words that
        finish its name fit on the same line; for an empty field that is written in, the place where the writing begins.
        `whole`: the box is a place somebody chose, so it is taken as it is where nothing is written in it, or no picture says.
        {"hold", "tail", "pen"}, each left out where there is none."""
        if box is None:
            return {}
        x, y, w, h = box
        if not w or not h:                  # a bare point
            hold = {"x": round(x - POINT / 2), "y": round(y - POINT / 2), "w": POINT, "h": POINT, "own": True, "point": True}
            rooms = {}
        elif self.sharp is None:            # no picture to read: the thing as it is, no more of it than its start
            own = whole or w <= OWN and h <= OWN_HIGH
            hold = {"x": x, "y": y, "w": w, "h": h, "own": True} if own else \
                {"x": x + 8, "y": y if h <= OWN_HIGH else y + 6, "w": min(120, w - 16), "h": min(h, 24) if h > OWN_HIGH else h, "own": False}
            rooms = {}
        else:
            within = box_of(self.window) if self.window and meet(box_of(self.window), box) else None
            hold = self.sharp.held(box, within)
            rooms = {"after": hold.pop("after"), "before": hold.pop("before")}
            if whole and hold.get("empty"):
                hold.update(x=x, y=y, w=w, h=h, own=True)
        if self.sharp is not None:
            hold["ground"] = self.sharp.behind((hold["x"] - 8, hold["y"] - 6, hold["w"] + 16, hold["h"] + 12), True)
        out = {"hold": hold}
        if writes and hold.get("empty") and w and h:        # what will be written, shown where it begins
            tall = h > OWN_HIGH
            out["pen"] = {"x": round(x + 9), "y": round(y + 8 if tall else y), "w": round(w - 18), "h": round(min(h - 16, 120) if tall else h),
                          "ground": self.sharp.behind(box)}
        elif finish:
            tail = self.tail(finish, rooms, hold)
            out.update({"tail": tail} if tail else {})
        if self.sharp is not None and self.sharp.over(hold["x"], hold["x"] + hold["w"], under(hold)):
            hold["busy"] = True
        return out

    def tail(self, finish, rooms: dict, hold: dict) -> dict | None:
        """The words that finish a thing's name, where they fit: after it, or before it. `finish` is the words, or
        {"after", "before"} where the two sides are worded differently. None when neither side has the room."""
        if not finish:
            return None
        words = finish if isinstance(finish, dict) else {"after": finish}
        for side in ("after", "before"):
            text = str(words.get(side) or "").strip()
            size = round(TAIL * text_scale())
            need = measure(text, size, 10000)[0] + 2 * BESIDE if text else 0
            for x, w in rooms.get(side) or ():
                if text and w >= need:
                    at = x + BESIDE if side == "after" else x + w - BESIDE
                    base = self.sharp.base((hold["x"] + (24 if hold["w"] > 90 else 0), hold["y"] + 3, hold["w"] - (24 if hold["w"] > 90 else 0), hold["h"] - 6))
                    return {"text": text, "side": side, "x": round(at), "w": round(w - 2 * BESIDE), "size": size,
                            "ground": self.sharp.behind((x, hold["y"], w, hold["h"])), **({"base": base} if base else {})}
        return None

    def now(self, state: str, **more) -> None:
        with self.lock:
            if "next" in self.items:
                self.items["next"].update(now=state, at=now_ms(), **more)
                self.write()
            self.stale = self.stale or state == "act"

    def rest(self) -> None:
        self.drop("next")

    def looking(self, text: str) -> bool:
        """Who is shown the screen, in quiet words on the upper edge of the window in front, where that has the room."""
        with self.lock:
            if not self.window or self.sharp is None:
                return False
            x, y, w, h = box_of(self.window)
            size = round(12 * text_scale())
            within = (x + EDGE, max(0, y) + 4, w - 2 * EDGE, min(48, h))
            need = measure(text, size, 1e6)
            at = next((p for p in (self.sharp.place(need, (x + round(w * f), max(0, y) + 24, 1, 1), within, self.controls, self.own)
                                   for f in (0.7, 0.6, 0.5, 0.4)) if p), None)
            if at is None:
                return False
            self.put({"id": "look", "kind": "looks", "text": text, "size": size, **at})
            return True

    # --- Words beside the work ---

    def _ground(self):
        """The screen's picture as it is now, where something was done since the look."""
        if self.stale and self.ground is not None:
            try:
                self.ground = Ground.read(self.eyes.picture_now(), *self.size) or self.ground
            except Exception:
                pass
            self.own, self.stale = self.up(), False
        return self.ground

    def _field(self) -> tuple:
        """The output without the Core's edge."""
        w, h = self.size
        return (EDGE, BAND if core_at_top() else EDGE, w - 2 * EDGE, h - BAND - EDGE)

    def place(self, text: str, near, size: float = SIZE, wides=WIDES, but: str = "", extra: float = 0) -> dict | None:
        """Where words go: beside `near` (a box), first in clear room of its window, then anywhere clear on the screen,
        else on a plate where they cover least. None where nothing is known of the screen."""
        with self.lock:
            if not self.size[0] or near is None:
                return None
            ground, field = self._ground(), self._field()
            avoid = self.controls + self.up(but)
            fields = [field]
            if self.window and meet(box_of(self.window), near):
                w = box_of(self.window)
                x0, y0 = max(w[0] + EDGE, field[0]), max(w[1] + EDGE, field[1])
                fields.insert(0, (x0, y0, min(w[0] + w[2] - EDGE, field[0] + field[2]) - x0,
                                  min(w[1] + w[3] - EDGE, field[1] + field[3]) - y0))
            whole = measure(text, size, max(wides))
            if whole[1] <= math.ceil(size * LINE):          # a short sentence stands on one line where there is room for it
                wides = (max(wides), *(v for v in wides if v != max(wides)))
            for within in fields:
                for wide in wides if ground else ():
                    w, h = measure(text, size, wide)
                    at = ground.place((w, h + extra), near, within, avoid, self.own)
                    if at:
                        return at
            w, h = measure(text, size, wides[0])
            return self._least((w, h + extra), near, field, avoid, ground)

    @staticmethod
    def _least(size, near, within, avoid, ground) -> dict | None:
        w, h = size
        best = None
        for side, x, y in (("after", near[0] + near[2] + GAP, near[1]), ("under", near[0], near[1] + near[3] + GAP),
                           ("before", near[0] - w - GAP, near[1]), ("over", near[0], near[1] - h - GAP),
                           ("under", near[0] + near[2] - w, near[1] + near[3] + GAP),
                           ("over", near[0] + near[2] - w, near[1] - h - GAP)):
            x = min(max(x, within[0]), within[0] + within[2] - w)
            y = min(max(y, within[1]), within[1] + within[3] - h)
            box = (x, y, w, h)
            if x < within[0] or y < within[1] or meet(box, near):
                continue
            dx, dy = between(box, near)
            cost = 60 * sum(meet(box, b) for b in avoid) + (ground.busy(box) if ground else 0) + (dx + dy) / 10
            if best is None or cost < best[0]:
                best = (cost, side, box)
        if best is None:
            return None
        x, y, w, h = best[2]
        tone = ground.tone(best[2]) if ground else {}
        return {"x": round(x), "y": round(y), "w": round(w), "h": round(h), "side": best[1], **tone, "plain": False}

    def words(self, text: str, near, size: float = SIZE, color: str = "ink", line: bool = False, **more):
        """Words beside a box; `line` joins them to it where they had to stand further off. -> the item's id, or None
        when there is nowhere"""
        with self.lock:
            size = round(size * text_scale())
            at = self.place(text, near, size, but=str(more.get("id") or ""))
            if at is None:
                return None
            hold = self.held(near).get("hold")
            item = {"kind": "words", "text": text, "size": size, "color": color, **at, **({"hold": hold} if hold else {}), **more}
            box = box_of(at)
            if line and hold and max(between(box, box_of(hold))) > FAR:
                item["lead"] = joined(hold, box, size * LINE)
            return self.put(item)

    # --- Several things explained at once ---

    def notes(self, notes: list, size: float = NOTE):
        """A short note for each of several things: [(text, box), …]. Where every note fits on its own thing's line it
        finishes the name there. Otherwise all of them stand in one column, beside the window or in clear room inside it,
        each level with its thing as far as that goes and in the order that keeps their lines apart. -> the ids, or None
        when there is nowhere."""
        with self.lock:
            if not self.size[0] or not notes:
                return None
            self.n += 1
            group, size = "n%d" % self.n, round(size * text_scale())
            things = [{"text": t, "box": b, **self.held(b, {"after": t, "before": t})} for t, b in notes]     # a note is whole on either side
            if all(t.get("tail") for t in things) and not self._over([tail_box(t) for t in things]):
                return [self.put({"id": "%s-%d" % (group, i), "kind": "label", "group": group, "text": t["text"],
                                  "hold": t["hold"], "tail": t["tail"]}) for i, t in enumerate(things)]
            best = None
            for column in self._columns(things, size):
                mid = lambda t: t["hold"]["y"] + t["hold"]["h"] / 2  # noqa: E731
                for order in ((lambda t: (mid(t), -t["hold"]["x"])), (lambda t: (mid(t), t["hold"]["x"])), (lambda t: -t["hold"]["x"]), (lambda t: t["hold"]["x"])):
                    laid = self._lay(sorted(things, key=order), column, size)
                    if laid and (best is None or laid[0] < best[0]):
                        best = laid
            if best is None:
                return None
            return [self.put({"id": group, "kind": "notes", "group": group, "size": size, **best[1]})]

    @staticmethod
    def _over(boxes: list) -> bool:
        return any(meet(a, b) for i, a in enumerate(boxes) for b in boxes[i + 1:])

    def _columns(self, things: list, size: float) -> list:
        """Where a column of notes could stand: right of the window, left of it, and in clear room inside it.
        [{"x", "w", "top", "end", "run", "after"}], run the edge the lines stay level to."""
        field, out = self._field(), []
        window = box_of(self.window) if self.window else None
        left = min(t["hold"]["x"] for t in things)
        right = max(t["hold"]["x"] + t["hold"]["w"] for t in things)
        if window:
            room = field[0] + field[2] - (window[0] + window[2] + 40)
            if room >= 130:
                out += [{"x": window[0] + window[2] + 40, "w": min(260, room), "top": field[1], "end": field[1] + field[3], "run": run, "after": True}
                        for run in (window[0] + window[2], None)]
            room = window[0] - 40 - field[0]
            if room >= 130:
                w = min(260, room)
                out += [{"x": window[0] - 40 - w, "w": w, "top": field[1], "end": field[1] + field[3], "run": run, "after": False}
                        for run in (window[0], None)]
        ground = self._ground()
        if ground is not None:
            within = field if window is None else (max(field[0], window[0] + EDGE), max(field[1], window[1] + EDGE), 0, 0)
            if window:
                within = (within[0], within[1], min(field[0] + field[2], window[0] + window[2] - EDGE) - within[0],
                          min(field[1] + field[3], window[1] + window[3] - EDGE) - within[1])
            near = (left, min(t["hold"]["y"] for t in things), right - left, max(t["hold"]["y"] + t["hold"]["h"] for t in things) - min(t["hold"]["y"] for t in things))
            for after, side in ((True, (right + 28, within[1], within[0] + within[2] - right - 28, within[3])),
                                (False, (within[0], within[1], left - 28 - within[0], within[3]))):
                for wide in (340, 260, 200):
                    sizes = [measure(t["text"], size, wide) for t in things]
                    w, h = max(a for a, _ in sizes), sum(b for _, b in sizes) + 12 * (len(sizes) - 1)
                    at = ground.place((w, h), near, side, self.controls + self.up(), self.own) if side[2] >= w and side[3] >= h else None
                    if at:
                        out.append({"x": at["x"], "w": wide, "top": at["y"], "end": at["y"] + h, "run": None, "after": after})
                        break
        return out

    def _lay(self, things: list, column: dict, size: float):
        """Notes in a column, in this order: each level with its own thing, moved only as far as its neighbours ask.
        -> (cost, what the item is), or None when they do not fit."""
        gap, high = 12, size * LINE
        sizes = [measure(t["text"], size, column["w"]) for t in things]
        if sum(h for _, h in sizes) + gap * (len(sizes) - 1) > column["end"] - column["top"] + 1:
            return None
        ys = [under(t["hold"]) - high / 2 for t in things]
        at = column["top"]
        for i, (_, h) in enumerate(sizes):              # down from the top, then back up from the foot
            ys[i] = max(ys[i], at)
            at = ys[i] + h + gap
        at = column["end"]
        for i in range(len(ys) - 1, -1, -1):
            ys[i] = min(ys[i], at - sizes[i][1])
            at = ys[i] - gap
        widest = max(w for w, _ in sizes)
        x = column["x"] if column["after"] else column["x"] + column["w"] - widest
        rows, lines = [], []
        for t, (w, h), y in zip(things, sizes, ys):
            lead = joined(t["hold"], (x, y, w, h), high, column["run"])
            rows.append({"text": t["text"], "x": round(x), "y": round(y), "w": round(w), "h": round(h), "hold": t["hold"], "lead": lead})
            far = t["hold"]["x"] if column["after"] else t["hold"]["x"] + t["hold"]["w"]
            lines.append([(far, lead[1]), *points(lead)])       # with the line under the thing itself
        box = (x, rows[0]["y"], widest, rows[-1]["y"] + rows[-1]["h"] - rows[0]["y"])
        ground, tone = self._ground(), {"plain": False}
        if ground is not None:
            tone = ground.tone((box[0] - 6, box[1] - 4, box[2] + 12, box[3] + 8))
        cost = 400 * (crossings(lines) + together(lines) + any(meet(box, c) for c in self.controls))
        cost += 60 * (not tone["plain"]) + 90 * (not column["after"])       # on the side that is read next, where there is one
        cost += sum(abs(l[-1][0] - l[0][0]) * 0.1 + abs(l[-1][1] - l[0][1]) for l in lines) / len(lines)
        return cost, {"x": round(box[0]), "y": round(box[1]), "w": round(box[2]), "h": round(box[3]), "rows": rows, **tone}

    # --- The plan ---

    def plan(self, title: str, rows: list, near=None) -> str:
        """A plan stands where there is clear room for it, beside the work, and steps aside when a window's parts come
        under it (aside)."""
        with self.lock:
            item = {"id": "l", "kind": "list", "title": title, "rows": [{"text": r, "done": False} for r in rows], "now": 0, "win": None}
            for size in (round(n * text_scale()) for n in (SIZE, 16, NOTE)):    # smaller before it stands on somebody's work
                head = round(13 * text_scale())
                w, h = measure("\n".join(rows), size, 320)
                item.update(size=size, w=max(w, measure(title, head, 320)[0]), h=h + 12 * len(rows) + round(1.6 * head))
                if self._stand(item, near):
                    break
            self.items["l"] = item
            return self.put(item)

    def _stand(self, item: dict, near=None) -> bool:
        """Where a plan stands: in clear room of the window or beside it, else on a plate beside the window, else at the
        corner where it covers least. False when only the last was left."""
        size, field = (item["w"], item["h"]), self._field()
        ground, avoid = self._ground(), self.controls + self.up("l")
        window = box_of(self.window or {})
        if near is None:                    # beside the window in front, by its top edge; else a corner of the screen
            near = window or (field[0], field[1], 1, 1)
            near = (near[0] + near[2] - 1, near[1], 1, 1)
        at, found = ground.place(size, near, field, avoid, self.own) if ground else None, True
        if at is None:
            pad, spots = 14, []             # a plate reaches that much further than its words
            if window:
                spots = [(x, max(field[1] + pad, window[1] + pad)) for x in (window[0] + window[2] + GAP + pad, window[0] - GAP - pad - size[0])]
            spots = [(x, y) for x, y in spots if x >= field[0] + pad - 4 and x + size[0] + pad - 4 <= field[0] + field[2] and y + size[1] + pad <= field[1] + field[3]]
            found = bool(spots)
            corners = [(x, y) for x in (field[0] + field[2] - size[0] - pad, field[0] + pad) for y in (field[1] + pad, field[1] + field[3] - size[1] - pad)]
            corners.sort(key=lambda p: sum(meet((*p, *size), b) for b in avoid) * 100 + (ground.busy((*p, *size)) if ground else 0))
            x, y = (spots or corners)[0]
            at = {"x": round(x), "y": round(y), "plain": False}
        item.update(at)
        item["w"], item["h"] = size
        return found

    def aside(self) -> None:
        with self.lock:
            item = self.items.get("l")
            if item and any(meet(box_of(item), b) for b in self.controls):
                before = box_of(item)
                self._stand(item)
                if box_of(item) != before:
                    self.write()

    def tick(self, row: int) -> bool:
        with self.lock:
            item = self.items.get("l")
            if not item or not 0 <= row < len(item["rows"]):
                return False
            item["rows"][row]["done"] = True
            item["now"] = next((i for i, r in enumerate(item["rows"]) if not r["done"]), -1)
            self.write()
            return True
