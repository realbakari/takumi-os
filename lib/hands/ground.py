#!/usr/bin/env python3
"""What the screen is like behind Hands' words (docs/hands.md, "Words beside the work"): where it is plain, how light it
is there, and whether it changed.

    g = Ground.read(picture, width, height)     # the look's own picture and the output's size in logical pixels; or None
    g.place((w, h), near, within, avoid)        -> {"x", "y", "w", "h", "side", "plain", "ground"} or None
    g.tone(box)                                 -> {"ground": "#rrggbb", "plain": bool}
    g.behind(box, edge=False)                   -> "#rrggbb", whatever is written there
    g.base(box)                                 -> the y the letters written there stand on, or None
    g.runs(box)                                 -> what is written or drawn in a box, along its line: [(x, w), …]
    g.held(box, within)                         -> the thing's own words in it, and the free room before and after them
    g.shaped(box)                               -> whether it is drawn with a fill or a border of its own
    g.over(x0, x1, y)                           -> whether a line drawn there would lie on a picture or on letters
    g.map()                                     -> where something is, for a line that wants to cross as little as it can
    g.changed(other, box=None)                  -> the share of the screen, or of a box, that is no longer the same

Boxes are (x, y, w, h) in logical pixels of the output. The picture is the one the look already took, read at an eighth
of its size (a JPEG gives that without being decoded in full, https://pillow.readthedocs.io/en/stable/reference/Image.html
Image.draft): about 160 by 90 cells whatever the screen. A cell is busy where its colour differs from the one beside or
below it, so a line of text is, and a hairline is not. Where a word begins and ends takes the picture as it is, read once
for a look, in grey. Both stay in memory, and only until the next look.
"""
from __future__ import annotations

import io
import threading

CELLS = 160          # cells across, at most
STEP = 7             # of 255: a difference between two cells that is something, not a gradient or noise
SAME = 12            # of 255: a cell that has changed less than this is the same
GAP = 16             # logical px between words and what they are about
FAR = 420            # words further than this from what they are about are not beside it
EVEN = 2             # of 255: more than this between two cells of one plain place, and it lies across two panes
ACROSS = 60          # which is as bad as lying this much further away
INK = 34             # of 255: a pixel this much lighter or darker than what is behind it is written or drawn
TOGETHER = 15        # logical px: a wider gap ends a thing's name (an icon and its word stand closer, columns do not)
EDGED = 6            # of 255: the least a fill or a border stands out from what is round it
SPECK = 7            # logical px: a mark no wider than this is not a word (a dot, a rule, a selected row's edge)
OWN = 260            # a thing no wider and no taller than this is held as it is: a button, a tab, a field's label
OWN_HIGH = 52
ROW = 40             # logical px: words this much nearer one end than the other stand in a row, not on a button
LONGEST = 404        # and what is held of a longer one: its icon and the start of its name
REACH = 90           # words that finish a name stand no further from it than this
MAP = 80             # cells across in map()


def meet(a, b) -> bool:
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


def between(a, b) -> tuple:
    """How far apart two boxes are, across and down; 0 where they overlap that way."""
    return (max(b[0] - (a[0] + a[2]), a[0] - (b[0] + b[2]), 0), max(b[1] - (a[1] + a[3]), a[1] - (b[1] + b[3]), 0))


class Ground:
    def __init__(self, cells, cols, rows, width, height, picture=None):
        self.cells, self.cols, self.rows = cells, cols, rows      # cells: bytes, three a cell, row by row
        self.width, self.height = width, height
        self.cw, self.ch = width / cols, height / rows
        self.picture = picture
        self._sums = self._grey = None
        self._lock = threading.Lock()

    @classmethod
    def read(cls, picture, width, height):
        """None where there is no picture, or no Pillow (python-pillow) to read it: Hands then speaks in the Core."""
        if not picture or not width or not height:
            return None
        try:
            from PIL import Image
            with Image.open(io.BytesIO(picture)) as im:
                cols = min(CELLS, im.width)
                rows = max(1, round(cols * im.height / im.width))
                im.draft("RGB", (cols, rows))                       # a JPEG only; a hint, so the size is fixed below
                small = im.convert("RGB").resize((cols, rows), Image.Resampling.BOX)
                return cls(small.tobytes(), cols, rows, width, height, picture)
        except Exception:
            return None

    # --- Busy or plain ---

    def sums(self):
        """Busy cells counted from the top left corner, so any box is four reads."""
        if self._sums is None:
            c, cols, rows = self.cells, self.cols, self.rows
            stride, wide = cols * 3, cols + 1
            s = [0] * (wide * (rows + 1))
            for y in range(rows):
                run, at, above = 0, y * stride, y * wide + 1
                below = y < rows - 1
                for x in range(cols):
                    i = at + x * 3
                    r, g, b = c[i], c[i + 1], c[i + 2]
                    busy = False
                    if x < cols - 1:
                        busy = abs(r - c[i + 3]) > STEP or abs(g - c[i + 4]) > STEP or abs(b - c[i + 5]) > STEP
                    if not busy and below:
                        j = i + stride
                        busy = abs(r - c[j]) > STEP or abs(g - c[j + 1]) > STEP or abs(b - c[j + 2]) > STEP
                    run += busy
                    s[above + wide + x] = s[above + x] + run
            self._sums = s
        return self._sums

    def _cell(self, box):
        """The cells a box touches: (left, top, right, bottom), the last two past the end."""
        x, y, w, h = box
        l, t = int(x // self.cw), int(y // self.ch)
        r, b = int(-(-(x + w) // self.cw)), int(-(-(y + h) // self.ch))
        return max(0, l), max(0, t), min(self.cols, max(r, l + 1)), min(self.rows, max(b, t + 1))

    def busy(self, box) -> int:
        l, t, r, b = self._cell(box)
        if r <= l or b <= t:
            return 0
        s, wide = self.sums(), self.cols + 1
        return s[b * wide + r] - s[t * wide + r] - s[b * wide + l] + s[t * wide + l]

    def spread(self, box) -> int:
        """The widest difference in one channel between the cells of a box, taken along its middle row and column."""
        l, t, r, b = self._cell(box)
        if r <= l or b <= t:
            return 0
        c, mid, most = self.cells, (t + b) // 2, 0
        row = c[(mid * self.cols + l) * 3:(mid * self.cols + r) * 3]
        at = (l + r) // 2
        col = b"".join(c[(y * self.cols + at) * 3:(y * self.cols + at) * 3 + 3] for y in range(t, b))
        for k in range(3):
            both = row[k::3] + col[k::3]
            most = max(most, max(both) - min(both))
        return most

    def tone(self, box) -> dict:
        """The colour behind a box, and whether it is one plain colour there."""
        l, t, r, b = self._cell(box)
        n = max(1, (r - l) * (b - t))
        total = [0, 0, 0]
        for y in range(t, b):
            row = self.cells[(y * self.cols + l) * 3:(y * self.cols + r) * 3]
            for k in range(3):
                total[k] += sum(row[k::3])
        return {"ground": "#%02x%02x%02x" % tuple(round(v / n) for v in total), "plain": self.busy(box) == 0}

    def behind(self, box, edge: bool = False) -> str:
        """The colour behind what stands in a box, or with `edge` just inside its edges: the middling cell's, so words
        and icons count for nothing."""
        l, t, r, b = self._cell(box)
        cells = []
        for y in range(t, b):
            for x in range(l, r):
                if not edge or y in (t, b - 1) or x in (l, r - 1):
                    i = (y * self.cols + x) * 3
                    cells.append(tuple(self.cells[i:i + 3]))
        cells.sort(key=lambda c: c[0] * 299 + c[1] * 587 + c[2] * 114)
        return "#%02x%02x%02x" % cells[len(cells) // 2] if cells else "#808080"

    # --- What is written in a thing ---

    def grey(self):
        """The picture as it is, in grey, a pixel for each logical one. Read once, whoever asks first."""
        with self._lock:
            if self._grey is None and self.picture:
                try:
                    from PIL import Image
                    with Image.open(io.BytesIO(self.picture)) as im:
                        size = (round(self.width), round(self.height))
                        im.draft("L", size)
                        im = im.convert("L")
                        self._grey = im if im.size == size else im.resize(size, Image.Resampling.BOX)
                except Exception:
                    self._grey = False
                self.picture = None
            return self._grey or None

    def runs(self, box, together: int = TOGETHER) -> list:
        """What is written or drawn in a box, along it: [(x, w), …], things closer than `together` as one. What fills the
        whole height is an edge or a rule, not writing."""
        im = self.grey()
        x0, y0 = max(0, round(box[0])), max(0, round(box[1]))
        x1, y1 = min(round(self.width), round(box[0] + box[2])), min(round(self.height), round(box[1] + box[3]))
        if im is None or x1 - x0 < 1 or y1 - y0 < 1:
            return []
        from PIL import Image
        cut = im.crop((x0, y0, x1, y1))
        many = cut.histogram()
        behind = max(range(256), key=lambda v: sum(many[max(0, v - 2):v + 3]))
        ink = cut.point([255 if abs(v - behind) > INK else 0 for v in range(256)])
        w, h = ink.size
        along = ink.resize((w, 1), Image.Resampling.BOX).tobytes()
        out: list = []
        for x, v in enumerate(along):
            share = v * h / 255                     # how many of its pixels
            if share < 0.9 or share > 0.86 * h > 12:
                continue
            if out and x - (out[-1][0] + out[-1][1]) <= together:
                out[-1][1] = x + 1 - out[-1][0]
            else:
                out.append([x, 1])
        return [(x0 + x, n) for x, n in out]

    def held(self, box, within=None) -> dict:
        """What the line closes round. A small thing is held as it is; a row, a tile or a page by its own words, no more
        than LONGEST of them. -> {"x", "y", "w", "h"} of that, "own": whether it is the thing's own shape, "empty":
        whether nothing is written in it, "after" and "before": the free room on the same line to finish its name in,
        [(x, w), …], nearest first."""
        x, y, w, h = box
        within = within or (0, 0, self.width, self.height)
        line = self._line(box)
        # Without the edge a field or a button is drawn with.
        edge = 6 if line[1] >= 30 else 3 if line[1] >= 22 else 0
        words = [r for r in self.runs((x + 3, line[0] + edge, w - 6, line[1] - 2 * edge)) if r[1] > SPECK]
        own = w <= OWN and h <= OWN_HIGH
        if own and words:           # a row of a list, however short, is held by its words too, and so is a bare word
            own = ((x + w - words[-1][0] - words[-1][1]) - (words[0][0] - x) <= ROW or len(words) > 1) and self.shaped(box)
        if own:
            hold, line = (x, y, w, h), (y, h)
        else:
            first = words[0] if words else (x + 8, min(120, w - 16))
            hold = (first[0], line[0], min(first[1], LONGEST), line[1])
        # What else stands on that line, out to the window's edges.
        strip = (within[0] + 4, line[0] + 2, within[2] - 8, max(6, line[1] - 4))
        right, left = hold[0] + hold[2], hold[0]
        others = [r for r in self.runs(strip, 5) if r[0] + r[1] <= left + 1 or r[0] >= right - 1]
        out = {"x": round(hold[0]), "y": round(hold[1]), "w": round(hold[2]), "h": round(hold[3]), "own": own,
               "empty": not words}
        out["after"] = self._free(right, strip[0] + strip[2], [r for r in others if r[0] >= right - 1])
        out["before"] = self._free(-left, -strip[0], [(-(r[0] + r[1]), r[1]) for r in others if r[0] + r[1] <= left + 1], -1)
        return out

    def shaped(self, box) -> bool:
        """Whether a thing is drawn with a shape of its own, a fill or a border, and is not just the words in it: its upper
        or its lower edge is there to be seen for the most of its length."""
        im = self.grey()
        x0, x1 = max(0, round(box[0]) + 6), min(round(self.width), round(box[0] + box[2]) - 6)     # without round corners
        if im is None or x1 - x0 < 6:
            return True
        for y in (round(box[1]), round(box[1] + box[3])):
            strip = im.crop((x0, max(0, y - 3), x1, min(round(self.height), y + 3)))
            w, h = strip.size
            cells = strip.tobytes()
            if h > 1 and sum(max(cells[c::w]) - min(cells[c::w]) > EDGED for c in range(w)) > 0.6 * w:
                return True
        return False

    def over(self, x0, x1, y) -> bool:
        """Whether a line drawn from x0 to x1 at y would lie on something: a picture, letters."""
        im = self.grey()
        if im is None or x1 - x0 < 1:
            return False
        many = im.crop((max(0, round(x0)), max(0, round(y) - 2), min(round(self.width), round(x1)), min(round(self.height), round(y) + 2))).histogram()
        behind = max(range(256), key=lambda v: sum(many[max(0, v - 2):v + 3]))
        return sum(n for v, n in enumerate(many) if abs(v - behind) > INK / 2) > 0.12 * sum(many)

    def base(self, box):
        """The line the letters in a box stand on: the y just under them, where most of the ink of a line of text ends at
        once. None where that is not plain to see: a picture, two lines, a script without such a line."""
        im = self.grey()
        x0, y0 = max(0, round(box[0])), max(0, round(box[1]))
        x1, y1 = min(round(self.width), round(box[0] + box[2])), min(round(self.height), round(box[1] + box[3]))
        if im is None or x1 - x0 < 8 or y1 - y0 < 10:
            return None
        from PIL import Image
        cut = im.crop((x0, y0, x1, y1))
        many = cut.histogram()
        behind = max(range(256), key=lambda v: sum(many[max(0, v - 2):v + 3]))
        ink = cut.point([255 if abs(v - behind) > 2 * INK else 0 for v in range(256)])
        down = ink.resize((1, ink.size[1]), Image.Resampling.BOX).tobytes()
        most = max(down)
        if most < 6:
            return None
        rows = [i for i, v in enumerate(down) if v > 0.12 * most]
        if not 5 <= rows[-1] - rows[0] + 1 <= 26:
            return None
        falls = sorted(((down[i] - (down[i + 1] if i + 1 < len(down) else 0), i) for i in rows if i > (rows[0] + rows[-1]) / 2), reverse=True)
        if not falls or falls[0][0] < 0.35 * most:
            return None
        return y0 + falls[0][1] + 1

    @staticmethod
    def _free(at, end, others, way: int = 1):
        """The free stretches after a place on a line: the first, or one just past a mark that is no word, or wider than
        the first and still near. -> [(x, w), …], nearest first"""
        out, x = [], at
        for r in sorted(others) + [(end, 0)]:
            if x - at > REACH:
                break
            if r[0] - x >= 16:
                out.append((round(x), round(r[0] - x)) if way > 0 else (round(-r[0]), round(r[0] - x)))
            x = max(x, r[0] + r[1])
        return out

    def _line(self, box) -> tuple:
        """The line of writing a tall or wide thing is held by: (y, h). A row's only one; under a picture its name; of a
        page the first."""
        x, y, w, h = box
        if h <= OWN_HIGH:
            return y, h
        im = self.grey()
        x0, y0, x1, y1 = max(0, round(x)), max(0, round(y)), min(round(self.width), round(x + w)), min(round(self.height), round(y + h))
        if im is None or x1 <= x0 or y1 <= y0:
            return y + 6, 24
        from PIL import Image
        cut = im.crop((x0, y0, x1, y1))
        many = cut.histogram()
        behind = max(range(256), key=lambda v: sum(many[max(0, v - 2):v + 3]))
        ink = cut.point([255 if abs(v - behind) > INK else 0 for v in range(256)])
        down = ink.resize((1, ink.size[1]), Image.Resampling.BOX).tobytes()
        lines: list = []
        for i, v in enumerate(down):
            if v * ink.size[0] / 255 < 1.5 or v > 230:
                continue
            if lines and i - (lines[-1][0] + lines[-1][1]) <= 3:
                lines[-1][1] = i + 1 - lines[-1][0]
            else:
                lines.append([i, 1])
        words = [ln for ln in lines if 6 <= ln[1] <= 30]
        if not words:
            return y0 + 6, 24
        # Under a picture stands its name; a page begins with its first line.
        pictures = [ln for ln in lines if ln[1] > 30]
        after = [ln for ln in words if pictures and ln[0] > pictures[0][0]]
        top, high = (after or words)[0]
        mid = y0 + top + high / 2
        return round(mid - 12), 24

    # --- What a line crosses ---

    def map(self) -> dict:
        """Where something is on the screen, coarse: {"cols", "rows", "bits": a hex digit for four cells, row by row}."""
        cols = min(MAP, self.cols)
        rows = max(1, round(cols * self.height / self.width))
        cw, ch = self.width / cols, self.height / rows
        bits = "".join("1" if self.busy((c * cw + 1, r * ch + 1, cw - 2, ch - 2)) else "0" for r in range(rows) for c in range(cols))
        bits += "0" * (-len(bits) % 4)
        return {"cols": cols, "rows": rows, "bits": "%0*x" % (len(bits) // 4, int(bits, 2))}

    # --- A place for words ---

    def place(self, size, near, within=None, avoid=(), ignore=(), rtl=False):
        """The plain place for size = (w, h) nearest to `near`: beside it first (after it, in reading order), then
        under it, before it, over it. Never over `near`, an `avoid` box (a control, even an empty field) or anything
        that is drawn there now, except in the `ignore` boxes: Hands' own words, which are about to go. None when
        there is no such place within FAR of it."""
        w, h = size
        within = within or (0, 0, self.width, self.height)
        x0, y0 = max(0, within[0]), max(0, within[1])
        x1, y1 = min(self.width, within[0] + within[2]) - w, min(self.height, within[1] + within[3]) - h
        if x1 < x0 or y1 < y0:
            return None
        blocked = [b for b in avoid if b[2] > 0 and b[3] > 0]
        # What Hands drew itself is not in the way: the ground under it is taken to be as it is round it.
        mine = [b for b in ignore if b[2] > 0 and b[3] > 0]
        xs = self._stops(x0, x1, (near[0], near[0] + near[2] + GAP, near[0] - w - GAP, near[0] + near[2] - w), self.cw)
        ys = self._stops(y0, y1, (near[1], near[1] + near[3] + GAP, near[1] - h - GAP, near[1] + near[3] - h,
                                  near[1] + (near[3] - h) / 2), self.ch)
        tries = []
        for y in ys:
            for x in xs:
                box = (x, y, w, h)
                dx, dy = between(box, near)
                if dx < GAP and dy < GAP:
                    continue
                far = (dx * dx + dy * dy) ** 0.5
                if far > FAR:
                    continue
                side = ("after" if (x > near[0]) != rtl else "before") if dx >= GAP and (dx > dy or dy < GAP) \
                    else ("under" if y > near[1] else "over")
                # Near, on the side that is read next, and lined up with it: its first edge best, a point further a
                # point worse.
                cost = far + {"after": 0, "under": 10, "before": 26, "over": 18}[side]
                if side in ("after", "before"):
                    middle = abs(y + h / 2 - near[1] - near[3] / 2)         # a line of words stands on the thing's own line
                    cost += 0.35 * (middle if h <= near[3] + 6 else min(abs(y - near[1]), middle))
                else:
                    cost += 0.35 * min(abs(x - near[0]), 6 + abs(x + w - near[0] - near[2]))
                tries.append((cost, x, y, side))
        best = None
        for cost, x, y, side in sorted(tries):
            if best is not None and cost >= best[0]:
                break
            box, pad = (x, y, w, h), (x - 6, y - 4, w + 12, h + 8)
            if any(meet(box, b) for b in blocked):
                continue
            n = self.busy(pad)
            if n and mine:
                n -= sum(self.busy(self._common(pad, b)) for b in mine if meet(pad, b))
            if n > 0:
                continue
            cost += ACROSS * (self.spread(pad) > EVEN)      # half on a side pane, half on the page
            if best is None or cost < best[0]:
                best = (cost, box, side)
        if best is None:
            return None
        x, y, _, _ = best[1]
        return {"x": round(x), "y": round(y), "w": round(w), "h": round(h), "side": best[2], **self.tone(best[1])}

    @staticmethod
    def _common(a, b):
        x, y = max(a[0], b[0]), max(a[1], b[1])
        return (x, y, min(a[0] + a[2], b[0] + b[2]) - x, min(a[1] + a[3], b[1] + b[3]) - y)

    @staticmethod
    def _stops(low, high, exact, step):
        """Places to try from low to high, a step apart, with the ones that line up exactly with the subject."""
        out = {low, high} | {v for v in exact if low <= v <= high}
        n = int((high - low) / step)
        out.update(low + i * step for i in range(n + 1))
        return sorted(out)

    # --- Did it change? ---

    def changed(self, other, box=None) -> float:
        if other is None or (other.cols, other.rows) != (self.cols, self.rows):
            return 1.0
        l, t, r, b = self._cell(box or (0, 0, self.width, self.height))
        n = (r - l) * (b - t)
        if n <= 0:
            return 0.0
        k = 0
        for y in range(t, b):
            i, j = (y * self.cols + l) * 3, (y * self.cols + r) * 3
            p, q = self.cells[i:j], other.cells[i:j]
            if p == q:
                continue
            k += sum(abs(p[m] - q[m]) > SAME or abs(p[m + 1] - q[m + 1]) > SAME or abs(p[m + 2] - q[m + 2]) > SAME
                     for m in range(0, j - i, 3))
        return k / n
