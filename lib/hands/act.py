#!/usr/bin/env python3
"""Hands' hands (docs/hands.md): its pointer, keys and typing, and the app's own named parts.

    h = Hands(on_act=lambda kind, detail: ...)
    h.move(x, y); h.press(x, y); h.drag(x1, y1, x2, y2); h.scroll(0, 3); h.keys("ctrl+l"); h.type_text("hi")
    h.part("p12", "press" | "focus" | "fill" | "choose", text=None) -> bool
    h.where() -> (x, y)

Positions are logical pixels of niri's global layout. A named part is pressed, focused, filled or chosen through
AT-SPI, and your pointer stays where you left it; only a part its app will not act on is pressed at its centre. For
that, and for a place with no name, there is Hands' own virtual pointer (vpointer.py). It goes there in one step: what
you see coming is drawn by the shell (docs/hands.md, "What it shows you"), and a pointer crossing the screen would
light up every row on its way. Only a drag travels, as the app under it follows the way. Keys and text go through
wtype, text on its stdin, never on a command line. Parts are the last see.look()'s.

on_act(kind, detail) is called just before each act (every step of a drag too, and every batch of keys or typed text:
at most KEY_BATCH chords or TYPE_BATCH characters go to wtype at once), so the engine can check that the window in
front is still the one the keys were meant for and that you have not taken over; raising from it stops the act before
anything more is sent, and a drag let go of half way goes back to where it began before the button comes up. Every act
appends "<epoch_ms> <kind>" to $XDG_RUNTIME_DIR/takumi/hands/own, so the Core can tell Hands' input from yours and
Takumi's own commands know who pressed them (lib/hands-own.sh). A part acted on by name injects no input, so its line
("part") hides nothing you did.

TAKUMI_HANDS_FAKE_ACT=<file> makes every act append a JSON line there instead of injecting (one line an act, or a
batch of keys or text; a drag's steps are not each written), without waiting between steps. on_act and `own` behave as
for real.
"""
from __future__ import annotations

import json
import math
import os
import re
import subprocess
import time

try:
    from . import see
    from . import vpointer
except ImportError:            # run with lib/hands on sys.path, as the engine does
    import see
    import vpointer

DRAG_PX = 1400.0              # logical px a second while something is carried
STEP_HZ = 60                  # steps a second then
MIN_DRAG = 0.18               # seconds: an app needs some steps to see a drag at all
MAX_DRAG = 0.8                # and a long one does not keep you waiting
CLICK_GAP = 0.06              # between the clicks of a double click
OWN_KEEP = 400                # lines `own` keeps
KEY_BATCH = 8                 # chords sent to wtype at once; the window in front is checked before each batch
TYPE_BATCH = 32               # characters typed at once, likewise

MODIFIERS = {"ctrl": "ctrl", "control": "ctrl", "shift": "shift", "alt": "alt", "option": "alt",
             "altgr": "altgr", "super": "logo", "logo": "logo", "meta": "logo", "win": "logo", "cmd": "logo",
             "mod4": "logo", "capslock": "capslock"}
KEYS = {"enter": "Return", "return": "Return", "esc": "Escape", "escape": "Escape", "tab": "Tab",
        "space": "space", "backspace": "BackSpace", "delete": "Delete", "del": "Delete", "insert": "Insert",
        "home": "Home", "end": "End", "pageup": "Page_Up", "page_up": "Page_Up", "pgup": "Page_Up",
        "pagedown": "Page_Down", "page_down": "Page_Down", "pgdn": "Page_Down", "up": "Up", "down": "Down",
        "left": "Left", "right": "Right", "plus": "plus", "minus": "minus", "menu": "Menu", "print": "Print",
        "comma": "comma", "period": "period", "slash": "slash"}


class Unavailable(RuntimeError):
    """This act cannot be done here (no pointer device, no wtype); the words say why."""


def parse_combo(combo: str) -> list:
    """"ctrl+shift+t" -> wtype arguments: -M ctrl -M shift -k t -m shift -m ctrl. Several combos separated by
    spaces are pressed one after another ("ctrl+a Delete")."""
    args = []
    for chord in combo.split():
        if chord.endswith("++"):          # ctrl++ is ctrl and the plus key
            chord = chord[:-2] + "+plus"
        bits = [b for b in chord.split("+") if b] or ["plus"]
        *mods, key = bits
        held = []
        for m in mods:
            name = MODIFIERS.get(m.lower())
            if not name:
                raise ValueError(f"not a modifier: {m}")
            held.append(name)
        if key.lower() in MODIFIERS and not held:        # a modifier pressed alone: tap it
            args += ["-M", MODIFIERS[key.lower()], "-m", MODIFIERS[key.lower()]]
            continue
        if key.lower() in KEYS:
            key = KEYS[key.lower()]
        elif re.fullmatch(r"[Ff]([1-9]|1[0-9]|2[0-4])", key):
            key = key.upper()
        elif len(key) == 1 and held:
            key = key.lower()                            # ctrl+L is ctrl and the l key
        for m in held:
            args += ["-M", m]
        args += ["-k", key]
        for m in reversed(held):
            args += ["-m", m]
    if not args:
        raise ValueError("no keys")
    return args


def ease(t: float) -> float:
    """Slow out, quick between, slow in (cubic in-out)."""
    return 4 * t * t * t if t < 0.5 else 1 - (-2 * t + 2) ** 3 / 2


def drag_seconds(x0, y0, x1, y1) -> float:
    return min(max(math.hypot(x1 - x0, y1 - y0) / DRAG_PX, MIN_DRAG), MAX_DRAG)


def drag_path(x0, y0, x1, y1):
    """The steps from (x0, y0) to (x1, y1): [(x, y), ...] ending exactly there, and the seconds between them."""
    if math.hypot(x1 - x0, y1 - y0) < 1:
        return [(x1, y1)], 0.0
    seconds = drag_seconds(x0, y0, x1, y1)
    n = max(2, math.ceil(seconds * STEP_HZ))
    pts = []
    for i in range(1, n + 1):
        e = ease(i / n)
        pts.append((round(x0 + (x1 - x0) * e, 1), round(y0 + (y1 - y0) * e, 1)))
    pts[-1] = (x1, y1)
    return pts, seconds / n


def runtime_dir() -> str:
    base = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    return os.path.join(base, "takumi", "hands")


class Hands:
    def __init__(self, on_act=None):
        self.on_act = on_act
        self.fake = os.environ.get("TAKUMI_HANDS_FAKE_ACT") or None
        self._pos = None
        self._vp = None
        self._vp_why = None
        self._extent = None

    # ---- bookkeeping ----

    def _own(self, kind):
        d = runtime_dir()
        os.makedirs(d, exist_ok=True)
        path = os.path.join(d, "own")
        with open(path, "a", encoding="utf-8") as f:
            f.write(f"{int(time.time() * 1000)} {kind}\n")
        try:
            if os.path.getsize(path) > OWN_KEEP * 40:          # keep the newest lines, replaced whole
                with open(path, encoding="utf-8") as f:
                    lines = f.readlines()[-OWN_KEEP // 2:]
                with open(path + ".new", "w", encoding="utf-8") as f:
                    f.writelines(lines)
                os.replace(path + ".new", path)
        except OSError:
            pass

    def _act(self, kind, detail, record=True):
        """Before every act: tell the engine, note it as Hands' own, and with the fake write it down."""
        if self.on_act:
            self.on_act(kind, detail)
        self._own(kind)
        if self.fake and record:
            with open(self.fake, "a", encoding="utf-8") as f:
                f.write(json.dumps({"t": int(time.time() * 1000), "kind": kind, **detail}) + "\n")

    def _sleep(self, s):
        if not self.fake and s > 0:
            time.sleep(s)

    # ---- the pointer device ----

    def pointer(self):
        """The virtual pointer, made the first time it is needed; Unavailable says why it cannot be."""
        if self.fake:
            return None
        if self._vp is None and self._vp_why is None:
            try:
                self._vp = vpointer.VirtualPointer()
            except vpointer.Unavailable as e:
                self._vp_why = str(e)
        if self._vp is None:
            raise Unavailable(f"Hands cannot use the pointer: {self._vp_why}")
        return self._vp

    def pointer_ok(self):
        """(True, "") where Hands can move and press, else (False, why)."""
        try:
            self.pointer()
            return True, ""
        except Unavailable as e:
            return False, str(e)

    def _layout(self):
        if self.fake:
            return (0, 0, 0, 0)
        self._extent = see.layout_extent(see.outputs())
        return self._extent

    def where(self):
        """Where Hands' own pointer is: it keeps count itself, as Wayland lets no client read the pointer. Before
        its first move, the middle of the focused output."""
        if self._pos is None:
            outs = [] if self.fake else see.outputs()
            o = next((x for x in outs if x["focused"]), None)
            self._pos = (o["x"] + o["width"] / 2, o["y"] + o["height"] / 2) if o else (0.0, 0.0)
        return self._pos

    # ---- acts ----

    def move(self, x, y):
        """Its pointer there, in one step."""
        vp = self.pointer()
        extent = self._layout()
        self._act("move", {"x": x, "y": y})
        if vp:
            vp.move_to(x, y, extent)
        self._pos = (x, y)

    def press(self, x=None, y=None, button="left", count=1):
        if button not in vpointer.BTN:
            raise ValueError(f"not a button: {button}")
        vp = self.pointer()
        if x is not None and y is not None:
            self.move(x, y)
        px, py = self.where()
        self._act("press", {"x": px, "y": py, "button": button, "count": count})
        if vp:
            for i in range(max(1, int(count))):
                if i:
                    self._sleep(CLICK_GAP)
                vp.button(button, True)
                vp.button(button, False)

    def drag(self, x1, y1, x2, y2):
        vp = self.pointer()
        self.move(x1, y1)
        extent = self._extent or self._layout()
        self._act("drag", {"x": x1, "y": y1, "x2": x2, "y2": y2})
        if vp:
            vp.button("left", True)
        pts, gap = drag_path(x1, y1, x2, y2)
        try:
            for i, (px, py) in enumerate(pts, 1):
                self._act("drag", {"x": px, "y": py, "step": i, "steps": len(pts)}, record=False)
                if vp:
                    vp.move_to(px, py, extent)
                self._pos = (px, py)
                if i < len(pts):
                    self._sleep(gap)
        except BaseException:
            # Let go of half way, what is carried would land on whatever is under it: it goes back first.
            if vp:
                vp.move_to(x1, y1, extent)
            self._pos = (x1, y1)
            raise
        finally:
            if vp:
                vp.button("left", False)

    def scroll(self, dx, dy):
        """dx, dy in wheel notches, right and down positive. Without a pointer device, arrow keys (three a notch)."""
        dx, dy = int(dx), int(dy)
        if not dx and not dy:
            return
        try:
            vp = self.pointer()
        except Unavailable:
            vp = False
        if vp is False:
            combo = " ".join((["Down"] if dy > 0 else ["Up"]) * 3 * abs(dy) +
                             (["Right"] if dx > 0 else ["Left"]) * 3 * abs(dx))
            self.keys(combo)
            return
        px, py = self.where()
        self._act("scroll", {"x": px, "y": py, "dx": dx, "dy": dy})
        if vp:
            vp.scroll(dx, dy)

    def keys(self, combo):
        """Several chords go in batches of KEY_BATCH, each its own act (on_act may stop the rest)."""
        parse_combo(combo)                       # a combo that cannot be pressed is refused before any key is sent
        chords = combo.split()
        for i in range(0, len(chords), KEY_BATCH):
            batch = " ".join(chords[i:i + KEY_BATCH])
            self._act("keys", {"combo": batch})
            if not self.fake:
                self._wtype(parse_combo(batch))

    def type_text(self, text):
        """Typed in pieces of TYPE_BATCH characters, each its own act (on_act may stop the rest)."""
        for i in range(0, len(text or ""), TYPE_BATCH):
            piece = text[i:i + TYPE_BATCH]
            self._act("type", {"text": piece, "chars": len(piece)})
            if not self.fake:
                self._wtype(["-"], piece)

    def _wtype(self, args, stdin=None):
        env = dict(os.environ, LC_ALL="C.UTF-8")   # wtype reads text as UTF-8 only under a UTF-8 locale
        try:
            subprocess.run(["wtype", *args], input=stdin.encode() if stdin is not None else None,
                           env=env, check=True, timeout=30, capture_output=True)
        except FileNotFoundError as e:
            raise Unavailable("wtype is not installed") from e
        except subprocess.CalledProcessError as e:
            raise Unavailable(f"wtype failed: {e.stderr.decode(errors='replace').strip()}") from e

    def part(self, part_id, action="press", text=None):
        """Act on a part of the last look: through AT-SPI, else by pressing its centre (and for fill, selecting what
        is there and typing; for choose, typing the choice and Return). -> whether it was done."""
        p = see.last_part(part_id)
        if p is None or action not in ("press", "focus", "fill", "choose"):
            return False
        p = see.bring_into_view(part_id) or p
        cx, cy = p["x"] + p["w"] / 2, p["y"] + p["h"] / 2
        detail = {"id": part_id, "action": action, "role": p.get("role", ""), "name": p.get("name", ""),
                  "x": cx, "y": cy}
        if text is not None:
            detail["text"] = text
        self._act("part", detail)
        if self.fake:
            return True
        node = see.last_node(part_id)
        if node is not None:
            try:
                done = {"press": node.press, "focus": node.focus,
                        "fill": lambda: node.fill(text), "choose": lambda: node.choose(text)}[action]()
                if done:
                    return True
            except Exception:
                pass
        if p.get("local_only") or p.get("inferred") or not self.pointer_ok()[0]:
            return False
        self.press(cx, cy)
        if action == "fill":
            self.keys("ctrl+a")
            if text:
                self.type_text(text)
            else:
                self.keys("Delete")
        elif action == "choose" and text:
            self.type_text(text)
            self.keys("Return")
        return True

    def close(self):
        if self._vp is not None:
            try:
                self._vp.close()
            finally:
                self._vp = None
