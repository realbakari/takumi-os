#!/usr/bin/env python3
"""Hands' eyes (docs/hands.md): what is on the screen it works on, as one dict, taken again after every act.

    look(output=None, limits=LIMITS) -> {"output", "x", "y", "width", "height", "picture", "scale", "windows",
                          "focused", "parts", "parts_ms", "parts_cut", "parts_fresh", "taken"}
                                               # x, y: the output's place on the layout; picture: JPEG bytes
    outputs()         -> [{"name", "x", "y", "width", "height", "scale", "focused"}]
    closer(box)       -> JPEG bytes: a part of the last look's output at the screen's own sharpness

Just before an act, without a new picture (each a call or two):
    glance()               -> {"windows"} as niri has them now, placed as the last look placed them; None if niri
                              did not answer
    picture_now()          -> the last look's output as it is now, as small as will do to see whether it changed
    focus_now()            -> {"id"} of the focused window now ({"id": None}: none); None if niri did not answer
    recheck(part_id)       -> {"why", "part"}: is the last look's part still the one planned on (why "" when it is)
    bring_into_view(part_id) -> the part, scrolled into view first when it is clipped inside a scrolled container

The picture is grim's, of one output, a JPEG read from its stdout: no file is written. It is as sharp as the screen
where the engine can read it so, else scaled by grim itself to what the engine takes (LIMITS): a window's words stay
words on a large screen. Beside a PNG of the same screen the JPEG took a third of the time and was a third of the size
(26 ms and 97 KB against 73 ms and 321 KB). Outputs, workspaces and windows come from `niri msg -j`. The parts are the focused
window's named parts, read through AT-SPI (gi.repository.Atspi): visible and actionable first, at most 150, in
logical pixels of the global layout. Reading them is capped (nodes, depth, time) and timed: `parts_ms` says what
it cost and `parts_cut` whether the cap ended it. They are read fresh from the app, never from libatspi's own cache
(`parts_fresh`): libatspi caches nothing in a process that runs no AT-SPI event loop, as this one, until a call
turns caching on, and whatever it holds is cleared (clear_cache) before the apps are listed, before each walk and
before each recheck. set_cache_mask is never called: in at-spi2-core 2.62, calling it on one app turns caching on
for every app in the process, whose reads then went stale, and on the desktop it kept an app started later from
being found. Measured on a GTK 3 window, a walk costs 6.5 ms either way and clear_cache 0.03 ms.

TAKUMI_HANDS_FAKE_SEE=<dir> makes look() return <dir>/look.json (and <dir>/look.png as the picture), for tests.
The calls made just before an act read the screen as it is "now": look.json with <dir>/now.json laid over it, and
over that the first line of <dir>/glances.jsonl, which each call takes away.

Run by hand on a real session: `python3 lib/hands/see.py` prints a look without the picture and with what the
parts cost; `--record` prints the focused window's tree in the form test/hands-act reads; `--a11y on|off` sets
the AT-SPI bus's IsEnabled, which Chromium and Electron read when they start.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import time

LIMITS = (1568, 1568)  # the longest edge and the most 28 px squares of a picture the engine takes as it is (and, where an
                       # engine has one, the longest its shorter edge may be)
WIDEST = 1920         # and no engine is sent a wider one: more pixels cost time and say no more
QUALITY = 88          # of the JPEG: text keeps its edges
MAX_PARTS = 150
WALK_NODES = 3000     # nodes read at most for one look
WALK_DEPTH = 48
WALK_SECONDS = 0.8    # and the time they may take,
WALK_FLOOR = 120      # once this many are read: one slow call (an app's first answer) does not leave a look bare
WALK_CHILDREN = 400   # children read of one node (a long list's first rows are the visible ones)
SLACK = 32            # logical px a part may move between the look and the act and still be pressed, at its new centre

# Roles a person presses, types into or chooses from, as AT-SPI names them (a push button is "button" since
# at-spi2-core 2.50, "push button" before). Their insides (a button's label) are not listed again.
ACTIONABLE = {
    "button", "push button", "toggle button", "check box", "radio button", "menu item", "check menu item",
    "radio menu item", "link", "entry", "password text", "combo box", "page tab", "slider", "spin button",
    "switch", "list item", "tree item", "menu", "push button menu", "toggle", "editbar", "search box",
}
LEAVES = {"button", "push button", "toggle button", "check box", "radio button", "link", "entry", "password text",
          "spin button", "slider", "switch", "image", "label", "static", "icon"}
# Roles that only hold others: an action on one of these is not a part to press.
CONTAINERS = {"application", "frame", "window", "dialog", "filler", "panel", "section", "scroll pane",
              "viewport", "document web", "document frame", "internal frame", "layered pane", "split pane",
              "tool bar", "menu bar", "status bar", "grouping", "landmark", "form", "article", "table",
              "tree", "tree table", "list", "list box", "page tab list", "redundant object", "unknown"}
# Roles that clip what is inside them: a part beyond their edge is scrolled out of sight.
CLIPS = {"scroll pane", "viewport"}
# Named roles worth reading when room is left after the actionable ones.
INFORMATIVE = {"heading", "label", "static", "image", "icon", "status bar", "alert", "notification",
               "paragraph", "caption", "title bar", "dialog", "table cell", "text", "description value"}
SHOWN_STATES = {"enabled", "sensitive", "focusable", "focused", "checked", "selected", "pressed", "expanded",
                "collapsed", "editable", "multi-line", "read-only", "required", "indeterminate", "checkable",
                "selectable", "invalid-entry", "has-popup", "modal"}

# The last look's parts and their live nodes (for act.Hands.part()), the outputs, and where the focused window's own
# coordinates start on the layout and how far they reach (for the checks made just before an act).
_last = {"parts": {}, "nodes": {}, "outs": [], "origin": (0, 0), "bounds": (None, None)}


# ---- niri -------------------------------------------------------------------------------------------------

FAILED = object()


def _niri(*args, failed=None):
    """`niri msg -j <args>`, read; `failed` when niri did not answer (None by default, as for an answer of null)."""
    try:
        r = subprocess.run(["niri", "msg", "-j", *args], capture_output=True, timeout=3, check=True)
        return json.loads(r.stdout or b"null")
    except (OSError, subprocess.SubprocessError, ValueError):
        return failed


def outputs() -> list:
    """The outputs in use, in logical pixels of the global layout, from `niri msg -j outputs`."""
    data = _niri("outputs") or {}
    focused = (_niri("focused-output") or {}).get("name")
    out = []
    for name, o in sorted(data.items()):
        lg = (o or {}).get("logical")
        if not lg:          # turned off
            continue
        out.append({"name": name, "x": lg["x"], "y": lg["y"], "width": lg["width"], "height": lg["height"],
                    "scale": float(lg.get("scale") or 1), "focused": name == focused})
    if out and not any(o["focused"] for o in out):
        out[0]["focused"] = True
    return out


def layout_extent(outs: list) -> tuple:
    """The box round every output: (x, y, width, height). The virtual pointer's absolute motion is against it."""
    if not outs:
        return (0, 0, 0, 0)
    x0 = min(o["x"] for o in outs)
    y0 = min(o["y"] for o in outs)
    x1 = max(o["x"] + o["width"] for o in outs)
    y1 = max(o["y"] + o["height"] for o in outs)
    return (x0, y0, x1 - x0, y1 - y0)


def single_tile_origin(output, layout):
    """Takumi centers a lone column. The Core reserves space at just one edge."""
    width, height = layout.get("tile_size") or (0, 0)
    if not (0 < width <= output["width"] and 0 < height <= output["height"]):
        return None
    config = Path.home() / ".config"
    gap = 0 if (config / "niri/takumi/gaps.kdl").is_file() else 10
    try:
        settings = Path(os.environ.get("TAKUMI_SHELL_FILE") or config / "takumi/shell.toml").read_text()
    except (OSError, UnicodeError):
        settings = ""
    top = re.search(r'^core_place\s*=\s*"top"', settings, re.M)
    spare = output["height"] - height
    inset = min(gap, spare / 2)
    return (output["width"] - width) / 2, spare - inset if top else inset


def windows(outs: list, data=None) -> list:
    """`niri msg -j windows` (or its answer, given as data), with each window's output and, where niri says (a
    visible window on an active workspace), its place in logical pixels of the global layout; None where it does
    not."""
    spaces = {w.get("id"): w for w in (_niri("workspaces") or [])}
    by_name = {o["name"]: o for o in outs}
    out = []
    rows = (data if data is not None else _niri("windows")) or []
    tiled = {}
    for w in rows:
        if not w.get("is_floating"):
            key = w.get("workspace_id")
            tiled[key] = tiled.get(key, 0) + 1
    for w in rows:
        space = spaces.get(w.get("workspace_id")) or {}
        o = by_name.get(space.get("output"))
        lay = w.get("layout") or {}
        pos = lay.get("tile_pos_in_workspace_view")
        inferred = False
        if (pos is None and o and space.get("is_active") and not w.get("is_floating")
                and lay.get("pos_in_scrolling_layout") == [1, 1] and tiled.get(w.get("workspace_id")) == 1):
            pos = single_tile_origin(o, lay)
            inferred = pos is not None
        off = lay.get("window_offset_in_tile") or [0, 0]
        size = lay.get("window_size") or [None, None]
        x = y = None
        if pos is not None and o and space.get("is_active", True):
            x, y = round(o["x"] + pos[0] + off[0]), round(o["y"] + pos[1] + off[1])
        out.append({"id": w.get("id"), "app_id": w.get("app_id") or "", "title": w.get("title") or "",
                    "pid": w.get("pid"), "focused": bool(w.get("is_focused")),
                    "output": space.get("output"), "x": x, "y": y, "inferred": inferred,
                    "w": round(size[0]) if size[0] is not None else None,
                    "h": round(size[1]) if size[1] is not None else None})
    return out


# ---- the picture --------------------------------------------------------------------------------------------

def picture_size(data: bytes) -> tuple:
    """A PNG's or a JPEG's own size, from its header."""
    if len(data) >= 24 and data[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", data[16:24])
    if data[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(data) and data[i] == 0xFF:
            kind, size = data[i + 1], struct.unpack(">H", data[i + 2:i + 4])[0]
            if 0xC0 <= kind <= 0xCF and kind not in (0xC4, 0xC8, 0xCC):      # a frame header: height, then width
                h, w = struct.unpack(">HH", data[i + 5:i + 9])
                return w, h
            i += 2 + size
    return (0, 0)


def kind_of(data: bytes) -> str:
    return "image/png" if data[:8] == b"\x89PNG\r\n\x1a\n" else "image/jpeg"


def fits(w, h, limits=LIMITS) -> bool:
    """Whether an engine reads a picture of this size as it is. Claude counts a picture in squares of 28 pixels
    (https://platform.claude.com/docs/en/build-with-claude/vision-coordinates) and refuses a computer's picture past
    its limits; a place in a picture it had made smaller would be a place somewhere else on the screen."""
    edge, squares, *short = limits
    cols, rows = -(-w // 28), -(-h // 28)
    return cols * 28 <= edge and rows * 28 <= edge and cols * rows <= squares and (not short or min(w, h) <= short[0])


def factor_for(output: dict, limits=LIMITS) -> float:
    """How many of the picture's pixels a logical pixel gets: one, or as many as the limits let it have."""
    w, h = output["width"], output["height"]
    if not w or not h:
        return 1.0
    best = min(1.0, output["scale"] or 1.0, WIDEST / w)
    while best > 0.05 and not fits(round(w * best), round(h * best), limits):
        best -= 0.01
    return max(0.05, round(best, 4))


def grim(*args) -> bytes:
    return subprocess.run(["grim", *args, "-t", "jpeg", "-q", str(QUALITY), "-"], capture_output=True, timeout=10, check=True).stdout


def shot(output: dict, limits=LIMITS) -> tuple:
    """grim's picture of one output, from its stdout. -> (JPEG bytes, its pixels per logical pixel)"""
    factor = factor_for(output, limits)
    data = grim("-o", output["name"], "-s", str(factor))
    w, _ = picture_size(data)
    return data, (w / output["width"] if w and output["width"] else factor)


def closer(box, limits=LIMITS) -> bytes:
    """A part of the last look's output, (x, y, w, h) in logical pixels of it, at the screen's own sharpness."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        return picture_now()
    o = _last.get("output") or next(x for x in outputs() if x["focused"])
    x, y, w, h = box
    x, y = min(max(0, x), o["width"] - 8), min(max(0, y), o["height"] - 8)
    w, h = max(8, min(w, o["width"] - x)), max(8, min(h, o["height"] - y))
    factor = o["scale"] or 1.0
    while factor > 0.1 and not fits(round(w * factor), round(h * factor), limits):
        factor -= 0.05
    return grim("-g", "%d,%d %dx%d" % (round(o["x"] + x), round(o["y"] + y), round(w), round(h)), "-s", str(round(factor, 4)))


def picture_now() -> bytes:
    """The last look's output as it is now, 320 pixels wide: enough to see whether a press changed it. Never sent."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        for name in ("now.jpg", "now.png", "look.jpg", "look.png"):
            try:
                with open(os.path.join(fake, name), "rb") as f:
                    return f.read()
            except OSError:
                continue
        return b""
    o = _last.get("output") or next(x for x in outputs() if x["focused"])
    try:
        return grim("-o", o["name"], "-s", str(round(320 / o["width"], 4)))
    except (OSError, subprocess.SubprocessError):
        return b""


# ---- AT-SPI -------------------------------------------------------------------------------------------------

_atspi = None


def atspi():
    """gi.repository.Atspi, initialised once; None where it cannot load."""
    global _atspi
    if _atspi is None:
        try:
            import gi
            gi.require_version("Atspi", "2.0")
            from gi.repository import Atspi
            Atspi.init()
            _atspi = Atspi
        except (ImportError, ValueError, RuntimeError):
            _atspi = False
    return _atspi or None


class AtspiNode:
    """One accessible, through the few calls the walk and act.Hands.part() need. Every call is a D-Bus round trip
    unless AT-SPI's cache already holds the answer; a failing one answers empty rather than raising."""

    def __init__(self, acc, A=None):
        self.acc = acc
        self.A = A or atspi()
        self.clip = None          # the scrolled container round it, set by flatten()

    def fresh(self):
        """Whatever libatspi holds of this node and everything under it, cleared, so the next reads ask the app
        itself. A local call (0.03 ms); the cache mask is left alone (see the top of this file). -> whether done"""
        try:
            self.acc.clear_cache()
            return True
        except Exception:
            return False

    def role(self):
        try:
            return self.acc.get_role_name() or ""
        except Exception:
            return ""

    def name(self):
        try:
            return self.acc.get_name() or self.acc.get_description() or ""
        except Exception:
            return ""

    def states(self):
        try:
            return [s.value_nick for s in self.acc.get_state_set().get_states()]
        except Exception:
            return []

    def extents(self):
        """Relative to the window: Wayland apps do not know where their window is on the screen."""
        try:
            r = self.acc.get_extents(self.A.CoordType.WINDOW)
            return (r.x, r.y, r.width, r.height)
        except Exception:
            return (0, 0, 0, 0)

    def children(self):
        try:
            n = min(self.acc.get_child_count(), WALK_CHILDREN)
            kids = (self.acc.get_child_at_index(i) for i in range(n))
            return [AtspiNode(k, self.A) for k in kids if k is not None]
        except Exception:
            return []

    def n_actions(self):
        try:
            a = self.acc.get_action_iface()
            return a.get_n_actions() if a else 0
        except Exception:
            return 0

    def editable(self):
        try:
            return self.acc.get_editable_text_iface() is not None
        except Exception:
            return False

    def text(self):
        if self.role() == "password text":
            return ""                     # never read back
        try:
            t = self.acc.get_text_iface()
            if not t:
                return ""
            # By its class: an Accessible has an older get_text() of its own, which takes no places and hides this one.
            return self.A.Text.get_text(t, 0, min(self.A.Text.get_character_count(t), 200)) or ""
        except Exception:
            return ""

    # -- acts, for act.Hands.part() --
    PRESS = ("click", "press", "activate", "jump", "toggle", "open", "select", "expand or contract")

    def press(self):
        a = self.acc.get_action_iface()
        n = a.get_n_actions() if a else 0
        if not n:
            return False
        names = [(a.get_action_name(i) or "").lower() for i in range(n)]
        pick = next((names.index(p) for p in self.PRESS if p in names), 0)
        return bool(_timeout_ok(lambda: a.do_action(pick)))

    def focus(self):
        c = self.acc.get_component_iface()
        return bool(c and c.grab_focus())

    def scroll_to(self):
        """Scrolled into view by its own toolkit (Component.ScrollTo); False where the toolkit does not (GTK 3)."""
        c = self.acc.get_component_iface()
        return bool(c and c.scroll_to(self.A.ScrollType.ANYWHERE))

    def fill(self, text):
        e = self.acc.get_editable_text_iface()
        return bool(e and e.set_text_contents(text or ""))

    def choose(self, text=None):
        """Choose the item named text inside this part (a list, a combo box), or this part when text is None: by
        its own action where it has one (a GTK combo box's items change the choice only so), else through its
        list's Selection."""
        target = self.acc if not text else self._find(text)
        if target is None:
            return False
        item = AtspiNode(target, self.A)
        if item.n_actions() and item.press():
            return True
        parent = target.get_parent()
        sel = parent.get_selection_iface() if parent is not None else None
        if sel is not None:
            try:
                if sel.select_child(target.get_index_in_parent()):
                    return True
            except Exception:
                pass
        return False

    def _find(self, text, limit=400):
        want = text.casefold().strip()
        todo, seen = [(self.acc, 0)], 0
        while todo and seen < limit:
            node, depth = todo.pop(0)
            seen += 1
            if node is not self.acc and (node.get_name() or "").casefold().strip() == want:
                return node
            if depth < 4:
                n = min(node.get_child_count(), WALK_CHILDREN)
                kids = (node.get_child_at_index(i) for i in range(n))
                todo.extend((k, depth + 1) for k in kids if k is not None)
        return None


def _timeout_ok(call):
    """An action that opens a modal dialog can keep the app from answering until the call times out; the act was
    delivered all the same."""
    try:
        return call()
    except Exception as e:
        if "Timeout" in str(e) or "timed out" in str(e).lower() or "NoReply" in str(e):
            return True
        raise


class FixtureNode:
    """A recorded tree (see record()) standing in for AT-SPI, for tests."""

    def __init__(self, d):
        self.d = d
        self.clip = None

    def fresh(self):
        self.d["fresh"] = True
        return True

    def role(self): return self.d.get("role", "")
    def name(self): return self.d.get("name", "")
    def states(self): return list(self.d.get("states", []))
    def extents(self): return tuple(self.d.get("extents", (0, 0, 0, 0)))
    def children(self): return [FixtureNode(c) for c in self.d.get("children", [])]
    def n_actions(self): return len(self.d.get("actions", []))
    def editable(self): return bool(self.d.get("editable"))
    def text(self): return "" if self.role() == "password text" else self.d.get("text", "")


def _shown(states):
    return "showing" in states or "visible" in states


def _holds_text(role, states):
    return "editable" in states or role in ("entry", "combo box", "spin button")


def classify(node, role, states):
    """'act' for a part a person presses, types into or chooses; 'info' for a named one worth reading; None."""
    if role in ACTIONABLE or "editable" in states:
        return "act"
    if role in CONTAINERS:
        return None
    if node.n_actions() > 0 or ("focusable" in states and role not in INFORMATIVE):
        return "act"
    if role in INFORMATIVE:
        return "info"
    return None


def flatten(root, ox=0, oy=0, width=None, height=None, limit=MAX_PARTS, nodes=WALK_NODES,
            seconds=WALK_SECONDS, depth=WALK_DEPTH, floor=WALK_FLOOR, clock=time.monotonic):
    """The visible, actionable parts under root, then named ones to read, at most limit, with logical-pixel
    extents moved by the window's place (ox, oy). -> (parts, live nodes by part id, {"visited", "ms", "cut"})"""
    start = clock()
    visited, cut = 0, False
    found = []                                      # (kind, node, role, name, states, extents)

    def consider(node, role, states, clip):
        kind = classify(node, role, states)
        if not kind:
            return
        name = node.name()
        if kind == "info" and not name:
            return
        x, y, w, h = node.extents()
        if w <= 0 or h <= 0:
            return
        cx, cy = x + w / 2, y + h / 2
        if width is not None and height is not None and not (0 <= cx <= width and 0 <= cy <= height):
            return                                  # scrolled out of the window
        node.clip = clip[1] if clip else None
        found.append((kind, node, role, name, states, (x, y, w, h), clip[0] if clip else None))

    # Depth first, in the window's order, never into a part that is not showing (a closed menu, a hidden pane, a
    # page's rows scrolled away): that keeps a big page's walk to what is on the screen. AT-SPI's Collection, which
    # would return the showing parts in one call, walks the whole tree inside the app instead, cannot be cut short,
    # and was slower than this walk on a 3000-button GTK 3 window (1.2 s against 0.33 s).
    # Each node carries the scrolled container nearest round it, (its box in the window's pixels, its node), so a
    # part beyond that box can be scrolled into view before it is pressed.
    stack = [(c, 1, None) for c in reversed(root.children())]
    while stack:
        node, d, clip = stack.pop()
        visited += 1
        if visited > nodes or (visited > floor and clock() - start > seconds):
            cut = True
            break
        states = node.states()
        if not _shown(states):
            continue                                # nothing inside a hidden part is visible either
        role = node.role()
        consider(node, role, states, clip)
        if d < depth and role not in LEAVES:
            inner = clip
            if role in CLIPS:
                box = node.extents()
                if box[2] > 0 and box[3] > 0:
                    inner = (_meet(box, clip[0]) if clip else tuple(box), node)
            stack.extend((c, d + 1, inner) for c in reversed(node.children()))
        elif d >= depth:
            cut = True

    acts = [f for f in found if f[0] == "act"]
    infos = []
    for f in found:
        if f[0] != "info":
            continue
        x, y, w, h = f[5]
        cx, cy = x + w / 2, y + h / 2
        # A label inside a button already named by it, or text inside a link, is said once.
        if any(a[5][0] <= cx <= a[5][0] + a[5][2] and a[5][1] <= cy <= a[5][1] + a[5][3] for a in acts):
            continue
        infos.append(f)
    parts, live = [], {}
    for i, (kind, node, role, name, states, (x, y, w, h), clip) in enumerate((acts + infos)[:limit], 1):
        pid = f"p{i}"
        text = node.text() if kind == "act" and _holds_text(role, states) else ""
        part = {"id": pid, "role": role, "name": name[:160],
                "x": round(ox + x), "y": round(oy + y), "w": round(w), "h": round(h),
                "states": sorted(s for s in states if s in SHOWN_STATES), "text": text[:200]}
        if clip and not _sees((x, y, w, h), clip):
            part["clipped"] = True                  # its middle is beyond the edge of the scrolled container round it
        parts.append(part)
        live[pid] = node
    if len(acts) + len(infos) > limit:
        cut = True
    return parts, live, {"visited": visited, "ms": round((clock() - start) * 1000), "cut": cut}


def _meet(a, b):
    """Where two boxes (x, y, w, h) overlap; an empty box where they do not."""
    x0, y0 = max(a[0], b[0]), max(a[1], b[1])
    x1, y1 = min(a[0] + a[2], b[0] + b[2]), min(a[1] + a[3], b[1] + b[3])
    return (x0, y0, max(0, x1 - x0), max(0, y1 - y0))


def _sees(box, clip):
    """Whether a box's middle shows inside clip: where a press on it would land on it."""
    cx, cy = box[0] + box[2] / 2, box[1] + box[3] / 2
    return clip[0] <= cx <= clip[0] + clip[2] and clip[1] <= cy <= clip[1] + clip[3]


def focused_root(win):
    """The AT-SPI window of niri's focused window: the application with its process id (else any) whose window
    is active, or is titled as niri says."""
    A = atspi()
    if A is None or not win:
        return None
    try:
        desk = A.get_desktop(0)
        AtspiNode(desk, A).fresh()                  # the apps as they are now, those started since too
        apps = [desk.get_child_at_index(i) for i in range(desk.get_child_count())]
    except Exception:
        return None
    apps = [a for a in apps if a is not None]

    def pid_of(a):
        try:
            return a.get_process_id()
        except Exception:
            return None

    mine = [a for a in apps if win.get("pid") and pid_of(a) == win.get("pid")]

    def pick(cands, strict):
        for app in cands:
            node = AtspiNode(app, A)
            kids = node.children()
            for k in kids:
                if "active" in k.states():
                    return k
            for k in kids:
                if win.get("title") and k.name() == win.get("title"):
                    return k
            if not strict and kids:
                return kids[0]
        return None
    # A sandboxed app's AT-SPI connection may come through a proxy with another process id.
    return pick(mine, False) or pick([a for a in apps if a not in mine], True)


def parts_of(win, outs):
    """The focused window's parts. -> (parts, live nodes, cost)"""
    root = focused_root(win)
    if root is None:
        return [], {}, {"visited": 0, "ms": 0, "cut": False, "fresh": False}
    fresh = root.fresh()
    ox, oy, bw, bh = placing(win, root.extents())
    _last["origin"], _last["bounds"] = (ox, oy), (bw, bh)
    parts, live, cost = flatten(root, ox, oy, bw, bh)
    # Keep window-relative boxes for rechecking the same accessible object.
    # They are never desktop coordinates. Inferred positions can guide but
    # must not turn a failed accessibility action into a guessed click.
    for part in parts:
        if win.get("x") is None or win.get("y") is None:
            part["local_only"] = True
        if win.get("inferred"):
            part["inferred"] = True
    cost["fresh"] = fresh
    return parts, live, cost


def placing(win, frame):
    """Where the window's own coordinates start on the layout, and how far they reach: (ox, oy, width, height).
    An app that draws its own shadow (GTK 3 and 4 when floating) counts from the shadow's corner, while niri's
    place and size are of the window inside it; the shadow is taken as even all round, which may be a few pixels
    off at the top and bottom."""
    ox, oy, w, h = (win.get("x") or 0), (win.get("y") or 0), win.get("w"), win.get("h")
    fw, fh = frame[2], frame[3]
    if w and h and w < fw < w + 200 and h < fh < h + 200:
        return ox - (fw - w) / 2, oy - (fh - h) / 2, fw, fh
    return ox, oy, w, h


def accessibility(on=None):
    """The AT-SPI bus's IsEnabled (org.a11y.Status on org.a11y.Bus), set first when on is given. Chromium and
    Electron read it once, when they start, and only then show their parts; GTK 4 shows them always and Qt
    follows it live. at-spi-bus-launcher keeps it as org.gnome.desktop.interface toolkit-accessibility."""
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    props = ("org.a11y.Bus", "/org/a11y/bus", "org.freedesktop.DBus.Properties")
    if on is not None:
        bus.call_sync(*props, "Set", GLib.Variant("(ssv)", ("org.a11y.Status", "IsEnabled", GLib.Variant("b", bool(on)))),
                      None, Gio.DBusCallFlags.NONE, 2000, None)
    r = bus.call_sync(*props, "Get", GLib.Variant("(ss)", ("org.a11y.Status", "IsEnabled")),
                      GLib.VariantType("(v)"), Gio.DBusCallFlags.NONE, 2000, None)
    return bool(r.unpack()[0])


# ---- the look -------------------------------------------------------------------------------------------------

def _fake(where):
    with open(os.path.join(where, "look.json"), encoding="utf-8") as f:
        seen = json.load(f)
    _last["fake_look"] = json.loads(json.dumps(seen))
    seen["picture"] = b""
    for name in ("look.jpg", "look.png"):
        try:
            with open(os.path.join(where, name), "rb") as f:
                seen["picture"] = f.read()
            break
        except OSError:
            continue
    seen.setdefault("taken", time.time())
    _last["parts"] = {p["id"]: p for p in seen.get("parts", [])}
    _last["nodes"] = {}
    return seen


def look(output: str | None = None, limits=LIMITS, picture: bool = True) -> dict:
    """What the screen shows now: one output's picture (none with picture=False: names alone), the windows, the
    focused window's parts."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        return _fake(fake)
    outs = outputs()
    if not outs:
        raise RuntimeError("niri answered with no outputs")
    o = next((x for x in outs if x["name"] == output), None) or next(x for x in outs if x["focused"])
    data, scale = shot(o, limits) if picture else (b"", 1.0)
    wins = windows(outs)
    fw = next((w for w in wins if w["focused"]), None)
    parts, live, cost = parts_of(fw, outs) if fw else ([], {}, {"visited": 0, "ms": 0, "cut": False, "fresh": False})
    _last["parts"] = {p["id"]: p for p in parts}
    _last["nodes"] = live
    _last["outs"], _last["output"] = outs, o
    return {"output": o["name"], "x": o["x"], "y": o["y"], "width": o["width"], "height": o["height"],
            "picture": data, "scale": scale,
            "windows": wins,
            "focused": {"id": fw["id"], "app_id": fw["app_id"], "title": fw["title"], "pid": fw["pid"]} if fw else None,
            "parts": parts, "parts_ms": cost["ms"], "parts_cut": cost["cut"], "parts_fresh": cost.get("fresh", False),
            "taken": time.time()}


def last_part(part_id):
    return _last["parts"].get(part_id)


# ---- just before an act ---------------------------------------------------------------------------------------

def _fake_now(where):
    """The screen "now", under test: the last look, with now.json laid over it, then glances.jsonl's first line."""
    seen = json.loads(json.dumps(_last.get("fake_look") or {}))
    try:
        with open(os.path.join(where, "now.json"), encoding="utf-8") as f:
            seen.update(json.load(f))
    except (OSError, ValueError):
        pass
    path = os.path.join(where, "glances.jsonl")
    try:
        with open(path, encoding="utf-8") as f:
            lines = [l for l in f.read().splitlines() if l.strip()]
    except OSError:
        lines = []
    if lines:
        seen.update(json.loads(lines[0]))
        with open(path, "w", encoding="utf-8") as f:
            f.write("".join(l + "\n" for l in lines[1:]))
    return seen


def glance():
    """The windows as niri has them now, placed with the last look's outputs: no picture, no parts. None when niri
    does not answer."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        return {"windows": _fake_now(fake).get("windows") or []}
    data = _niri("windows", failed=FAILED)
    if data is FAILED:
        return None
    return {"windows": windows(_last["outs"] or outputs(), data)}


def focus_now():
    """The focused window now: {"id"}, {"id": None} when none is, None when niri does not answer. One call."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        w = next((w for w in _fake_now(fake).get("windows") or [] if w.get("focused")), None)
        return {"id": w.get("id") if w else None}
    w = _niri("focused-window", failed=FAILED)
    if w is FAILED:
        return None
    return {"id": (w or {}).get("id")}


def _same(a, b, slack=0):
    return all(abs((a.get(k) or 0) - (b.get(k) or 0)) <= slack for k in ("x", "y", "w", "h"))


def _enabled(states):
    return "enabled" in states or "sensitive" in states


def recheck(part_id):
    """Is the last look's part still the one Hands planned on: the same object, showing and enabled, with the same
    role and name, where it was or moved only a little? -> {"why", "part"}, why one of "" (it is), "gone",
    "hidden", "disabled", "changed" (another role or name; part says which) or "moved". While the object is still
    there the last look's copy takes its new place, so act.Hands.part() goes to its new centre. One call each for
    its states, role, name and extents; nothing at all where there is no live node (a fake, no AT-SPI)."""
    p = _last["parts"].get(part_id)
    if p is None:
        return {"why": "gone", "part": None}
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        now = next((q for q in _fake_now(fake).get("parts") or [] if q.get("id") == part_id), None)
        if now is None:
            return {"why": "gone", "part": None}
        states, role, name = list(now.get("states") or []), now.get("role", ""), now.get("name", "")
        text = now.get("text", "")
        if now.get("hidden"):
            states = []
        box = {k: now.get(k, 0) for k in ("x", "y", "w", "h")}
        shown = not now.get("hidden")
    else:
        node = _last["nodes"].get(part_id)
        if node is None:
            return {"why": "", "part": p}
        if hasattr(node, "acc"):
            node.fresh()
        states = node.states()
        if not states or "defunct" in states:
            return {"why": "gone", "part": None}
        role, name = node.role(), node.name()[:160]
        x, y, w, h = node.extents()
        ox, oy = _last["origin"]
        box = {"x": round(ox + x), "y": round(oy + y), "w": round(w), "h": round(h)}
        shown = _shown(states) and w > 0 and h > 0
        text = node.text()[:200] if shown and _holds_text(role, states) else ""
    if not shown:
        return {"why": "hidden", "part": None}
    fresh = dict(p, role=role, name=name, text=text, **box)
    fresh["states"] = sorted(s for s in states if s in SHOWN_STATES) if not fake else states
    if _enabled(p.get("states") or []) and not _enabled(states):
        return {"why": "disabled", "part": fresh}
    if role != p.get("role") or name != p.get("name"):
        why = "changed"
    else:
        cx, cy = p["x"] + p["w"] / 2, p["y"] + p["h"] / 2
        nx, ny = box["x"] + box["w"] / 2, box["y"] + box["h"] / 2
        inside = box["x"] <= cx <= box["x"] + box["w"] and box["y"] <= cy <= box["y"] + box["h"]
        why = "" if inside or ((nx - cx) ** 2 + (ny - cy) ** 2) ** 0.5 <= SLACK else "moved"
    if why != "moved":
        p.update(box)
    return {"why": why, "part": fresh}


def follow(part_id, box):
    """A part that moved, and was then shown to the person in its new place: that is where it is planned on now."""
    p = _last["parts"].get(part_id)
    if p is not None:
        p.update({k: box[k] for k in ("x", "y", "w", "h")})


def bring_into_view(part_id):
    """A part whose middle is beyond the edge of the scrolled container round it is scrolled into view before it
    is pressed: by its toolkit's Component.ScrollTo where it has one (GTK 4, Qt, Chromium, Firefox), else by focusing
    it when it can take focus (GTK 3 scrolls to the focused child), then its extents read again. The last look's
    copy takes its new place, with "scrolled": True. Where neither brings it into view, it is left as it was."""
    p = _last["parts"].get(part_id)
    node = _last["nodes"].get(part_id)
    clip_node = getattr(node, "clip", None)
    if p is None or node is None or clip_node is None:
        return p
    ox, oy = _last["origin"]
    bw, bh = _last["bounds"]

    def clip_now():
        box = tuple(clip_node.extents())
        return _meet(box, (0, 0, bw, bh)) if bw and bh else box

    def box_now():
        return tuple(node.extents())

    if _sees(box_now(), clip_now()):
        return p
    ways = [getattr(node, "scroll_to", None)]
    if "focusable" in (p.get("states") or []) or "focusable" in node.states():
        ways.append(getattr(node, "focus", None))
    for way in filter(None, ways):
        try:
            if not way():
                continue
        except Exception:
            continue
        for _ in range(10):                         # a toolkit may scroll on its next frame
            box = box_now()
            if box[2] > 0 and _sees(box, clip_now()):
                p.update({"x": round(ox + box[0]), "y": round(oy + box[1]), "w": round(box[2]), "h": round(box[3]),
                          "scrolled": True})
                p.pop("clipped", None)
                return p
            time.sleep(0.02)
    return p


def last_node(part_id):
    return _last["nodes"].get(part_id)


def record(node, depth=0, limit=None):
    """A live tree as test fixtures hold it: role, name, states, extents, actions, editable, text, children."""
    limit = limit if limit is not None else [WALK_NODES]
    limit[0] -= 1
    d = {"role": node.role(), "name": node.name(), "states": node.states(), "extents": list(node.extents())}
    if node.n_actions():
        d["actions"] = ["action"] * node.n_actions()
    if node.editable():
        d["editable"] = True
    if node.text():
        d["text"] = node.text()
    if depth < WALK_DEPTH and limit[0] > 0:
        kids = [record(c, depth + 1, limit) for c in node.children() if limit[0] > 0]
        if kids:
            d["children"] = kids
    return d


def main(argv):
    if argv[:1] == ["--a11y"]:
        print("on" if accessibility({"on": True, "off": False}.get(argv[1]) if len(argv) > 1 else None) else "off")
        return 0
    outs = outputs()
    wins = windows(outs)
    fw = next((w for w in wins if w["focused"]), None)
    if argv[:1] == ["--record"]:
        root = focused_root(fw)
        print(json.dumps(record(root) if root else None, indent=1))
        return 0
    t = time.monotonic()
    seen = look(argv[0] if argv else None)
    seen["picture"] = f"{len(seen['picture'])} bytes, {picture_size(seen['picture'])}"
    seen["look_ms"] = round((time.monotonic() - t) * 1000)
    print(json.dumps(seen, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
