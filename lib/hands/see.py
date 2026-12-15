#!/usr/bin/env python3
"""Hands' eyes (docs/hands.md): what is on the screen it works on, as one dict, taken again after every act.

    look(output=None) -> {"output", "x", "y", "width", "height", "png", "scale", "windows", "focused", "parts",
                          "parts_ms", "parts_cut", "taken"}     # x, y: the output's place on the layout
    outputs()         -> [{"name", "x", "y", "width", "height", "scale", "focused"}]

The screenshot is grim's, of one output, scaled by grim itself to at most 1280 pixels wide and read from its
stdout: no file is written. Outputs, workspaces and windows come from `niri msg -j`. The parts are the focused
window's named parts, read through AT-SPI (gi.repository.Atspi): visible and actionable first, at most 150, in
logical pixels of the global layout. Reading them is capped (nodes, depth, time) and timed: `parts_ms` says what
it cost and `parts_cut` whether the cap ended it.

TAKUMI_HANDS_FAKE_SEE=<dir> makes look() return <dir>/look.json (and <dir>/look.png as the picture), for tests.

Run by hand on a real session: `python3 lib/hands/see.py` prints a look without the picture and with what the
parts cost; `--record` prints the focused window's tree in the form test/hands-act reads; `--a11y on|off` sets
the AT-SPI bus's IsEnabled, which Chromium and Electron read when they start.
"""
from __future__ import annotations

import json
import os
import struct
import subprocess
import sys
import time

MAX_WIDTH = 1280      # the widest picture the engine is sent
MAX_PARTS = 150
WALK_NODES = 3000     # nodes read at most for one look
WALK_DEPTH = 48
WALK_SECONDS = 0.8    # and the time they may take,
WALK_FLOOR = 120      # once this many are read: one slow call (an app's first answer) does not leave a look bare
WALK_CHILDREN = 400   # children read of one node (a long list's first rows are the visible ones)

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
# Named roles worth reading when room is left after the actionable ones.
INFORMATIVE = {"heading", "label", "static", "image", "icon", "status bar", "alert", "notification",
               "paragraph", "caption", "title bar", "dialog", "table cell", "text", "description value"}
SHOWN_STATES = {"enabled", "sensitive", "focusable", "focused", "checked", "selected", "pressed", "expanded",
                "collapsed", "editable", "multi-line", "read-only", "required", "indeterminate", "checkable",
                "selectable", "invalid-entry", "has-popup", "modal"}

_last = {"parts": {}, "nodes": {}}   # the last look's parts and their live nodes, for act.Hands.part()


# ---- niri -------------------------------------------------------------------------------------------------

def _niri(*args):
    try:
        r = subprocess.run(["niri", "msg", "-j", *args], capture_output=True, timeout=3, check=True)
        return json.loads(r.stdout or b"null")
    except (OSError, subprocess.SubprocessError, ValueError):
        return None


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


def windows(outs: list) -> list:
    """`niri msg -j windows`, with each window's output and, where niri says (a visible window on an active
    workspace), its place in logical pixels of the global layout; None where it does not."""
    spaces = {w.get("id"): w for w in (_niri("workspaces") or [])}
    by_name = {o["name"]: o for o in outs}
    out = []
    for w in _niri("windows") or []:
        space = spaces.get(w.get("workspace_id")) or {}
        o = by_name.get(space.get("output"))
        lay = w.get("layout") or {}
        pos = lay.get("tile_pos_in_workspace_view")
        off = lay.get("window_offset_in_tile") or [0, 0]
        size = lay.get("window_size") or [None, None]
        x = y = None
        if pos is not None and o and space.get("is_active", True):
            x, y = round(o["x"] + pos[0] + off[0]), round(o["y"] + pos[1] + off[1])
        out.append({"id": w.get("id"), "app_id": w.get("app_id") or "", "title": w.get("title") or "",
                    "pid": w.get("pid"), "focused": bool(w.get("is_focused")),
                    "output": space.get("output"), "x": x, "y": y,
                    "w": round(size[0]) if size[0] is not None else None,
                    "h": round(size[1]) if size[1] is not None else None})
    return out


# ---- the picture --------------------------------------------------------------------------------------------

def png_size(data: bytes) -> tuple:
    if len(data) >= 24 and data[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", data[16:24])
    return (0, 0)


def shot(output: dict) -> tuple:
    """grim's picture of one output, at most MAX_WIDTH wide, from its stdout. -> (png bytes, png px per logical px)"""
    factor = min(output["scale"], MAX_WIDTH / output["width"]) if output["width"] else 1.0
    factor = max(0.05, round(factor, 4))
    r = subprocess.run(["grim", "-o", output["name"], "-s", str(factor), "-l", "3", "-"],
                       capture_output=True, timeout=10, check=True)
    w, _ = png_size(r.stdout)
    return r.stdout, (w / output["width"] if w and output["width"] else factor)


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
            return t.get_text(0, min(t.get_character_count(), 200)) or ""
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

    def consider(node, role, states):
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
        found.append((kind, node, role, name, states, (x, y, w, h)))

    # Depth first, in the window's order, never into a part that is not showing (a closed menu, a hidden pane, a
    # page's rows scrolled away): that keeps a big page's walk to what is on the screen. AT-SPI's Collection, which
    # would return the showing parts in one call, walks the whole tree inside the app instead, cannot be cut short,
    # and was slower than this walk on a 3000-button GTK 3 window (1.2 s against 0.33 s).
    stack = [(c, 1) for c in reversed(root.children())]
    while stack:
        node, d = stack.pop()
        visited += 1
        if visited > nodes or (visited > floor and clock() - start > seconds):
            cut = True
            break
        states = node.states()
        if not _shown(states):
            continue                                # nothing inside a hidden part is visible either
        role = node.role()
        consider(node, role, states)
        if d < depth and role not in LEAVES:
            stack.extend((c, d + 1) for c in reversed(node.children()))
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
    for i, (kind, node, role, name, states, (x, y, w, h)) in enumerate((acts + infos)[:limit], 1):
        pid = f"p{i}"
        text = node.text() if (kind == "act" and ("editable" in states or role in ("entry", "combo box",
                                                                                    "spin button"))) else ""
        parts.append({"id": pid, "role": role, "name": name[:160],
                      "x": round(ox + x), "y": round(oy + y), "w": round(w), "h": round(h),
                      "states": sorted(s for s in states if s in SHOWN_STATES), "text": text[:200]})
        live[pid] = node
    if len(acts) + len(infos) > limit:
        cut = True
    return parts, live, {"visited": visited, "ms": round((clock() - start) * 1000), "cut": cut}


def focused_root(win):
    """The AT-SPI window of niri's focused window: the application with its process id (else any) whose window
    is active, or is titled as niri says."""
    A = atspi()
    if A is None or not win:
        return None
    try:
        desk = A.get_desktop(0)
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
        return [], {}, {"visited": 0, "ms": 0, "cut": False}
    ox, oy, bw, bh = placing(win, root.extents())
    return flatten(root, ox, oy, bw, bh)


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
    try:
        with open(os.path.join(where, "look.png"), "rb") as f:
            seen["png"] = f.read()
    except OSError:
        seen.setdefault("png", b"")
    seen.setdefault("taken", time.time())
    _last["parts"] = {p["id"]: p for p in seen.get("parts", [])}
    _last["nodes"] = {}
    return seen


def look(output: str | None = None) -> dict:
    """What the screen shows now: one output's picture, the windows, the focused window's parts."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_SEE")
    if fake:
        return _fake(fake)
    outs = outputs()
    if not outs:
        raise RuntimeError("niri answered with no outputs")
    o = next((x for x in outs if x["name"] == output), None) or next(x for x in outs if x["focused"])
    png, scale = shot(o)
    wins = windows(outs)
    fw = next((w for w in wins if w["focused"]), None)
    parts, live, cost = parts_of(fw, outs) if fw else ([], {}, {"visited": 0, "ms": 0, "cut": False})
    _last["parts"] = {p["id"]: p for p in parts}
    _last["nodes"] = live
    return {"output": o["name"], "x": o["x"], "y": o["y"], "width": o["width"], "height": o["height"],
            "png": png, "scale": scale,
            "windows": wins,
            "focused": {"app_id": fw["app_id"], "title": fw["title"], "pid": fw["pid"]} if fw else None,
            "parts": parts, "parts_ms": cost["ms"], "parts_cut": cost["cut"], "taken": time.time()}


def last_part(part_id):
    return _last["parts"].get(part_id)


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
    seen["png"] = f"{len(seen['png'])} bytes, {png_size(seen['png'])}"
    seen["look_ms"] = round((time.monotonic() - t) * 1000)
    print(json.dumps(seen, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
