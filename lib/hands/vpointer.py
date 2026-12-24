#!/usr/bin/env python3
"""Hands' own pointer device: a virtual pointer niri moves and presses with, through the
wlr-virtual-pointer-unstable-v1 protocol (https://wayland.app/protocols/wlr-virtual-pointer-unstable-v1), from
Python with pywayland (https://pywayland.readthedocs.io).

pywayland cannot read a protocol's XML when it runs: its scanner turns XML into Python once. The XML comes from
Arch's wlr-protocols package (/usr/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml); the first
time, load_protocol() runs pywayland's scanner on it into ~/.cache/takumi/hands/takumi_wl/ (a package with a
`wayland` module that hands on pywayland's own wl_seat and wl_output, which the generated code imports
relatively, whichever layout this pywayland's scanner writes) and imports it from there. A stamp of the
pywayland version and the XML's size and time makes it again when either changes.
"""
from __future__ import annotations

import importlib
import os
import shutil
import sys
import tempfile
import time

PROTOCOL = "wlr_virtual_pointer_unstable_v1"
XML = "/usr/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml"
PACKAGE = "takumi_wl"

BTN = {"left": 0x110, "right": 0x111, "middle": 0x112}     # BTN_LEFT, BTN_RIGHT, BTN_MIDDLE (linux/input-event-codes.h)
PRESSED, RELEASED = 1, 0                                   # wl_pointer.button_state
VERTICAL, HORIZONTAL = 0, 1                                # wl_pointer.axis
WHEEL = 0                                                  # wl_pointer.axis_source.wheel
NOTCH = 15.0                                               # one wheel notch, in the axis' units, as libinput sends it

SHIM = '''"""Made by lib/hands/vpointer.py: the core protocol the generated code imports, from pywayland itself."""
from pywayland.protocol import wayland as _w
globals().update({k: v for k, v in vars(_w).items() if not k.startswith("_")})
'''


class Unavailable(RuntimeError):
    """The virtual pointer cannot be had here; the words say why."""


def cache_dir() -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    return os.path.join(base, "takumi", "hands")


def xml_path() -> str:
    return os.environ.get("TAKUMI_HANDS_PROTOCOL_XML") or XML


def load_protocol():
    """The manager class, ZwlrVirtualPointerManagerV1, generated once into the cache and imported from there."""
    try:
        import pywayland
        from pywayland.scanner import Protocol
    except ImportError as e:
        raise Unavailable("python-pywayland is not installed") from e
    xml = xml_path()
    try:
        st = os.stat(xml)
    except OSError as e:
        raise Unavailable(f"the virtual pointer protocol is missing: {xml} (wlr-protocols)") from e
    stamp_text = f"{getattr(pywayland, '__version__', '?')} {xml} {st.st_size} {int(st.st_mtime)}\n"
    base = cache_dir()
    pkg = os.path.join(base, PACKAGE)
    stamp = os.path.join(pkg, "STAMP")
    try:
        with open(stamp, encoding="utf-8") as f:
            fresh = f.read() == stamp_text
    except OSError:
        fresh = False
    if not fresh:
        os.makedirs(base, exist_ok=True)
        tmp = tempfile.mkdtemp(prefix=".gen-", dir=base)
        try:
            out = os.path.join(tmp, PACKAGE)
            os.mkdir(out)
            with open(os.path.join(out, "__init__.py"), "w", encoding="utf-8") as f:
                f.write("")
            with open(os.path.join(out, "wayland.py"), "w", encoding="utf-8") as f:
                f.write(SHIM)
            proto = Protocol.parse_file(xml)
            imports = {"wl_seat": "wayland", "wl_output": "wayland", "wl_surface": "wayland"}
            imports.update({i.name: proto.name for i in proto.interface})
            proto.output(out, imports)
            with open(os.path.join(out, "STAMP"), "w", encoding="utf-8") as f:
                f.write(stamp_text)
            if os.path.isdir(pkg):
                shutil.rmtree(pkg)
            os.rename(out, pkg)
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
        for name in [m for m in sys.modules if m == PACKAGE or m.startswith(PACKAGE + ".")]:
            del sys.modules[name]
        importlib.invalidate_caches()
    if base not in sys.path:
        sys.path.insert(0, base)
    mod = importlib.import_module(f"{PACKAGE}.{PROTOCOL}")
    return mod.ZwlrVirtualPointerManagerV1


def now_ms() -> int:
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


class VirtualPointer:
    """One virtual pointer on niri's first seat, kept for as long as Hands runs.

    Positions are logical pixels of the global layout: motion_absolute is sent against the box round every output
    (extent), which is the space niri maps a pointer's absolute motion onto when the device names no output."""

    def __init__(self, display=None):
        try:
            from pywayland.client import Display
            from pywayland.protocol.wayland import WlSeat
        except ImportError as e:
            raise Unavailable("python-pywayland is not installed") from e
        Manager = load_protocol()
        self.display = display or Display()
        try:
            self.display.connect()
        except Exception as e:
            raise Unavailable(f"no Wayland display to connect to: {e}") from e
        try:
            self._bind(Manager, WlSeat)
        except Exception:
            self.display.disconnect()
            raise

    def _bind(self, Manager, WlSeat):
        found = {}

        def on_global(registry, name, interface, version):
            if interface == "wl_seat" and "seat" not in found:
                found["seat"] = (name, version)
            elif interface == "zwlr_virtual_pointer_manager_v1":
                found["manager"] = (name, version)

        registry = self.display.get_registry()
        registry.dispatcher["global"] = on_global
        self.display.roundtrip()
        if "manager" not in found:
            raise Unavailable("the compositor offers no virtual pointer (zwlr_virtual_pointer_manager_v1)")
        seat = registry.bind(found["seat"][0], WlSeat, 1) if "seat" in found else None
        self.manager = registry.bind(found["manager"][0], Manager, min(found["manager"][1], 2))
        self.pointer = self.manager.create_virtual_pointer(seat)
        self.display.roundtrip()

    def _done(self):
        self.pointer.frame()
        self.display.flush()

    def move_to(self, x, y, extent):
        """x, y in logical pixels of the global layout; extent = (x0, y0, width, height) of that layout."""
        x0, y0, w, h = extent
        px = min(max(int(round(x - x0)), 0), max(int(w) - 1, 0))
        py = min(max(int(round(y - y0)), 0), max(int(h) - 1, 0))
        self.pointer.motion_absolute(now_ms(), px, py, int(w), int(h))
        self._done()

    def button(self, which, down):
        self.pointer.button(now_ms(), BTN[which], PRESSED if down else RELEASED)
        self._done()

    def scroll(self, dx, dy):
        """One frame per notch: a wheel's discrete steps, down and right positive."""
        for axis, n in ((VERTICAL, dy), (HORIZONTAL, dx)):
            step = 1 if n > 0 else -1
            for _ in range(abs(int(n))):
                self.pointer.axis_source(WHEEL)
                self.pointer.axis_discrete(now_ms(), axis, NOTCH * step, step)
                self._done()

    def close(self):
        try:
            self.pointer.destroy()
            self.display.roundtrip()
        finally:
            self.display.disconnect()
