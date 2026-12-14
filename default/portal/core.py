#!/usr/bin/env python3
# Takumi's portal backend for the requests the Core answers: an app asking to share the screen
# (org.freedesktop.impl.portal.ScreenCast), and an app asking for the camera, your location, screenshots, the
# background or to run in the background (org.freedesktop.impl.portal.Access: a yes or no in the Core, which
# xdg-desktop-portal keeps in its permission store; takumi privacy lists and takes those back), and an app
# asking which app should open a file or a link (org.freedesktop.impl.portal.AppChooser: the apps it offers, in
# the Core, the last one you chose first). Screenshots, a colour from the screen and a picture for the sky are
# Takumi's own tools (org.freedesktop.impl.portal.Screenshot and Wallpaper): takumi screen shot, where niri draws
# the selection, niri's colour picker, and takumi theme sky, after a yes in the Core when the app wants a preview. xdg-desktop-portal hands the request here (takumi-core.portal and
# niri-portals.conf); the Core shows the screens and windows (shell/Core/SharePick.qml) through a private FIFO,
# as takumi approve askpass does; the choice is recorded through niri's screencast service, which speaks
# Mutter's org.gnome.Mutter.ScreenCast, and the PipeWire streams go back to the app. Nothing is recorded before
# the choice, and nothing but the choice. The portal's backend interface:
# https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.ScreenCast.html
# https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Access.html
# https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.AppChooser.html
# https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Screenshot.html
# https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Wallpaper.html
# TAKUMI_PORTAL_ASK names another asker (the tests), TAKUMI_PORTAL_MUTTER another screencast service.
import json
import os
import subprocess
import tempfile
import threading

from gi.repository import Gio, GLib

NAME = "org.freedesktop.impl.portal.desktop.takumi.core"
PATH = "/org/freedesktop/portal/desktop"
CAST = "org.freedesktop.impl.portal.ScreenCast"
ACCESS = "org.freedesktop.impl.portal.Access"
CHOOSER = "org.freedesktop.impl.portal.AppChooser"
SHOT = "org.freedesktop.impl.portal.Screenshot"
WALLPAPER = "org.freedesktop.impl.portal.Wallpaper"
TAKUMI = os.environ.get("TAKUMI_PORTAL_TAKUMI") or "takumi"   # the tests' stand-ins for takumi and niri
NIRI = os.environ.get("TAKUMI_PORTAL_NIRI") or "niri"
GTK = os.environ.get("TAKUMI_PORTAL_GTK") or "org.freedesktop.impl.portal.desktop.gtk"
REQUEST = "org.freedesktop.impl.portal.Request"
SESSION = "org.freedesktop.impl.portal.Session"
MUTTER = "org.gnome.Mutter.ScreenCast"                       # the interface niri speaks
SERVICE = os.environ.get("TAKUMI_PORTAL_MUTTER") or MUTTER     # and the name it owns
MUTTER_PATH = "/org/gnome/Mutter/ScreenCast"
SHELL = os.environ.get("TAKUMI_PORTAL_SHELL") or "org.gnome.Shell"  # niri's window list, as GNOME Shell's
ASK = os.environ.get("TAKUMI_PORTAL_ASK") or ""
MONITOR, WINDOW = 1, 2
CURSOR = {1: 0, 2: 1, 4: 2}  # the portal's hidden, embedded, metadata, as Mutter numbers them
RESULT = "(ua{sv})"
# The mark on the card, by the icon xdg-desktop-portal names for the request; anything else is a shield.
GLYPHS = {"camera-web-symbolic": "video", "find-location-symbolic": "pin", "applets-screenshooter-symbolic": "shot",
          "preferences-desktop-wallpaper-symbolic": "picture"}

ARGS = '<arg type="o"/><arg type="o"/><arg type="s"/>'
OUT = '<arg type="u" direction="out"/><arg type="a{sv}" direction="out"/>'
XML = f"""<node>
<interface name="{CAST}">
  <method name="CreateSession">{ARGS}<arg type="a{{sv}}"/>{OUT}</method>
  <method name="SelectSources">{ARGS}<arg type="a{{sv}}"/>{OUT}</method>
  <method name="Start">{ARGS}<arg type="s"/><arg type="a{{sv}}"/>{OUT}</method>
  <property name="AvailableSourceTypes" type="u" access="read"/>
  <property name="AvailableCursorModes" type="u" access="read"/>
  <property name="version" type="u" access="read"/>
</interface>
<interface name="{ACCESS}">
  <method name="AccessDialog"><arg type="o"/><arg type="s"/><arg type="s"/><arg type="s"/><arg type="s"/><arg type="s"/>
    <arg type="a{{sv}}"/>{OUT}</method>
</interface>
<interface name="{CHOOSER}">
  <method name="ChooseApplication"><arg type="o"/><arg type="s"/><arg type="s"/><arg type="as"/><arg type="a{{sv}}"/>{OUT}</method>
  <method name="UpdateChoices"><arg type="o"/><arg type="as"/></method>
</interface>
<interface name="{SHOT}">
  <method name="Screenshot"><arg type="o"/><arg type="s"/><arg type="s"/><arg type="a{{sv}}"/>{OUT}</method>
  <method name="PickColor"><arg type="o"/><arg type="s"/><arg type="s"/><arg type="a{{sv}}"/>{OUT}</method>
  <property name="version" type="u" access="read"/>
</interface>
<interface name="{WALLPAPER}">
  <method name="SetWallpaperURI"><arg type="o"/><arg type="s"/><arg type="s"/><arg type="s"/><arg type="a{{sv}}"/>
    <arg type="u" direction="out"/></method>
</interface>
<interface name="{REQUEST}"><method name="Close"/></interface>
<interface name="{SESSION}"><method name="Close"/><signal name="Closed"/>
  <property name="version" type="u" access="read"/></interface>
</node>"""
NODE = Gio.DBusNodeInfo.new_for_xml(XML)
IFACES = {i.name: i for i in NODE.interfaces}


def run(cmd, timeout=60):
    """A command's output, or "" when it failed, is missing or took too long."""
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def app_name(app_id):
    """The app's own name from its desktop entry, else nothing (the Core then says "An app")."""
    try:
        info = Gio.DesktopAppInfo.new(app_id + ".desktop") if app_id else None
    except TypeError:
        info = None
    return info.get_name() if info else ""


def dynamic_target(bus):
    """niri's Dynamic Cast Target: a window in its list that starts empty and shows what you pick later
    (takumi screen share), or "" when niri lists none."""
    try:
        windows = bus.call_sync(SHELL, "/org/gnome/Shell/Introspect", "org.gnome.Shell.Introspect", "GetWindows",
                                None, GLib.VariantType("(a{ta{sv}})"), Gio.DBusCallFlags.NO_AUTO_START, 2000, None)[0]
    except GLib.Error:
        return ""
    for wid, props in windows.items():
        if props.get("app-id") == "rs.bxt.niri.desktop":
            return str(wid)
    return ""


def parse(answer, types, multiple):
    """The Core's answer as (kind, value) pairs, or None when it is not one the request allowed."""
    picked = []
    for word in answer.split():
        kind, _, value = word.partition(":")
        if kind == "monitor" and types & MONITOR and value and "/" not in value:
            picked.append((MONITOR, value))
        elif kind == "window" and types & WINDOW and value.isdigit():
            picked.append((WINDOW, int(value)))
        else:
            return None
    if not picked or (len(picked) > 1 and not multiple):
        return None
    return picked


class Asking:
    """One question in the Core, answered through a FIFO only you can open (the keyring's prompter has the
    same, default/keyring/prompter.py); stop() ends it from outside (the app gave up)."""

    def __init__(self):
        d = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
        self.fifo = os.path.join(d, "takumi-portal.%d.%d" % (os.getpid(), id(self)))
        self.stopped = False

    def run(self, args):
        try:
            os.unlink(self.fifo)
        except FileNotFoundError:
            pass
        os.mkfifo(self.fifo, 0o600)
        try:
            cmd = [ASK, *args[:1], self.fifo, *args[1:]] if ASK else \
                ["qs", "-c", "takumi", "ipc", "--any-display", "call", "approvals", args[0], self.fifo, *args[1:]]
            if self.stopped or subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0:
                return None
            with open(self.fifo) as f:
                line = f.readline().rstrip("\n")
            return None if self.stopped else line
        finally:
            try:
                os.unlink(self.fifo)
            except FileNotFoundError:
                pass

    def stop(self):
        self.stopped = True
        if not ASK:
            subprocess.run(["qs", "-c", "takumi", "ipc", "--any-display", "call", "approvals", "gone", self.fifo],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:  # the reader is waiting on the FIFO: an empty line lets it go
            fd = os.open(self.fifo, os.O_WRONLY | os.O_NONBLOCK)
            os.write(fd, b"\n")
            os.close(fd)
        except OSError:
            pass


class Session:
    """A screencast session: what the app may record, and, once chosen, niri's session recording it."""

    def __init__(self, portal, path, app_id):
        self.portal, self.path, self.app_id = portal, path, app_id
        self.types, self.multiple, self.cursor = MONITOR, False, CURSOR[1]
        self.started = False
        self.mutter = None          # niri's session, once recording
        self.watch = 0
        self.subs = []
        self.reg = portal.bus.register_object(path, IFACES[SESSION], self.call, self.get, None)

    def call(self, conn, sender, path, iface, method, params, inv):
        inv.return_value(None)
        self.close(signal=False)

    def get(self, conn, sender, path, iface, prop):
        return GLib.Variant("u", 1)

    def close(self, signal=True):
        if self.reg is None:
            return
        for sub in [self.watch, *self.subs]:
            if sub:
                self.portal.bus.signal_unsubscribe(sub)
        self.watch, self.subs = 0, []
        if self.mutter:
            self.portal.bus.call(SERVICE, self.mutter, MUTTER + ".Session", "Stop", None, None,
                                 Gio.DBusCallFlags.NO_AUTO_START, 2000, None, None)
        if signal:
            self.portal.bus.emit_signal(None, self.path, SESSION, "Closed", None)
        self.portal.bus.unregister_object(self.reg)
        self.reg = None
        self.portal.sessions.pop(self.path, None)

    def record(self, picked):
        """Records each choice in one niri session and returns the streams, or raises GLib.Error."""
        bus = self.portal.bus
        flags = Gio.DBusCallFlags.NO_AUTO_START
        self.mutter = bus.call_sync(SERVICE, MUTTER_PATH, MUTTER, "CreateSession",
                                    GLib.Variant("(a{sv})", ({},)), GLib.VariantType("(o)"), flags, 5000, None)[0]
        self.watch = bus.signal_subscribe(SERVICE, MUTTER + ".Session", "Closed", self.mutter, None,
                                          Gio.DBusSignalFlags.NONE, lambda *a: GLib.idle_add(self.close))
        nodes, ready = {}, threading.Event()
        streams = []
        for kind, value in picked:
            props = {"cursor-mode": GLib.Variant("u", self.cursor)}
            if kind == MONITOR:
                path = bus.call_sync(SERVICE, self.mutter, MUTTER + ".Session", "RecordMonitor",
                                     GLib.Variant("(sa{sv})", (value, props)), GLib.VariantType("(o)"), flags, 5000, None)[0]
            else:
                props["window-id"] = GLib.Variant("t", value)
                path = bus.call_sync(SERVICE, self.mutter, MUTTER + ".Session", "RecordWindow",
                                     GLib.Variant("(a{sv})", (props,)), GLib.VariantType("(o)"), flags, 5000, None)[0]
            streams.append((kind, path))

            def added(conn, sender, spath, iface, signal, params, _path=path):
                nodes[_path] = params.unpack()[0]
                if len(nodes) == len(picked):
                    ready.set()
            self.subs.append(bus.signal_subscribe(SERVICE, MUTTER + ".Stream", "PipeWireStreamAdded", path, None,
                                                  Gio.DBusSignalFlags.NONE, added))
        bus.call_sync(SERVICE, self.mutter, MUTTER + ".Session", "Start", None, None, flags, 5000, None)
        if not ready.wait(5):
            raise TimeoutError("niri started no stream")
        out = []
        for kind, path in streams:
            info = {"source_type": GLib.Variant("u", kind)}
            try:
                params = bus.call_sync(SERVICE, path, "org.freedesktop.DBus.Properties", "Get",
                                       GLib.Variant("(ss)", (MUTTER + ".Stream", "Parameters")),
                                       GLib.VariantType("(v)"), flags, 2000, None)[0]
                for key in ("position", "size"):
                    if key in params:
                        info[key] = GLib.Variant("(ii)", tuple(params[key]))
            except GLib.Error:
                pass
            out.append((nodes[path], info))
        return out


class Portal:
    def __init__(self, bus):
        self.bus = bus
        self.sessions = {}
        self.offered = {}   # the apps each open-with request may answer with

    def get(self, conn, sender, path, iface, prop):
        if iface == SHOT:
            return GLib.Variant("u", 2)
        return GLib.Variant("u", {"AvailableSourceTypes": MONITOR | WINDOW, "AvailableCursorModes": 1 | 2,
                                  "version": 4}[prop])

    def call(self, conn, sender, path, iface, method, params, inv):
        args = params.unpack()
        handle, session_path, app_id = args[0], args[1], args[2]
        options = args[-1]
        if method == "CreateSession":
            if session_path in self.sessions:
                inv.return_value(GLib.Variant(RESULT, (2, {})))
                return
            self.sessions[session_path] = Session(self, session_path, app_id)
            inv.return_value(GLib.Variant(RESULT, (0, {})))
            return
        s = self.sessions.get(session_path)
        if s is None:
            inv.return_value(GLib.Variant(RESULT, (2, {})))
            return
        if method == "SelectSources":
            types = int(options.get("types", MONITOR)) & (MONITOR | WINDOW)
            s.types = types or MONITOR
            s.multiple = bool(options.get("multiple", False))
            s.cursor = CURSOR.get(int(options.get("cursor_mode", 1)), 0)
            inv.return_value(GLib.Variant(RESULT, (0, {})))
        elif method == "Start":
            if s.started:
                inv.return_value(GLib.Variant(RESULT, (2, {})))
                return
            s.started = True
            self.start(s, handle, inv)

    def access(self, conn, sender, path, iface, method, params, inv):
        handle, app_id, _parent, title, subtitle, _body, options = params.unpack()
        if options.get("choices"):
            # Choices to pick among are GTK's to show; the Core asks only yes or no.
            def forwarded(bus, result):
                try:
                    inv.return_value(bus.call_finish(result))
                except GLib.Error:
                    inv.return_value(GLib.Variant(RESULT, (2, {})))
            self.bus.call(GTK, PATH, ACCESS, "AccessDialog", params, GLib.VariantType(RESULT),
                          Gio.DBusCallFlags.NONE, 2147483647, None, forwarded)
            return
        # The portal's own sentence says who wants what ("Firefox wants to access the camera"), in your language.
        what = (subtitle or title or "").strip()
        glyph = GLYPHS.get(options.get("icon", ""), "shield")
        self.question(handle, inv, ["access", glyph, what or app_name(app_id)],
                      lambda answer: (0, {}) if answer == "yes" else (1, {}))

    def choose(self, conn, sender, path, iface, method, params, inv):
        if method == "UpdateChoices":   # apps installed while you choose: they may be chosen too
            handle, more = params.unpack()
            self.offered.setdefault(handle, set()).update(more)
            inv.return_value(None)
            return
        handle, _app_id, _parent, choices, options = params.unpack()
        self.offered[handle] = set(choices)
        last = options.get("last_choice", "")
        # What is opened, for the card's words: a file's name, or a link's address.
        what = os.path.basename(options.get("filename", "") or "") or options.get("uri", "") or ""
        if what.startswith("file://"):
            what = os.path.basename(GLib.filename_from_uri(what)[0])
        apps = [c for c in choices if c and " " not in c]
        if last in apps:   # the last one chosen, first
            apps.remove(last)
            apps.insert(0, last)
        else:
            last = ""

        def result(answer):
            offered = self.offered.pop(handle, set())
            if not answer:
                return 1, {}
            if answer not in offered:
                return 2, {}
            return 0, {"choice": GLib.Variant("s", answer)}
        self.question(handle, inv, ["choose", what, last, " ".join(apps)], result)

    def shot(self, conn, sender, path, iface, method, params, inv):
        handle, app_id, _parent, options = params.unpack()
        if method == "PickColor":
            def pick():
                out = run([NIRI, "msg", "--json", "pick-color"])
                try:
                    rgb = [float(x) for x in json.loads(out)["rgb"]][:3]
                except (ValueError, KeyError, TypeError, IndexError):
                    return 1, {}
                if len(rgb) != 3 or not all(0 <= x <= 1 for x in rgb):
                    return 2, {}
                return 0, {"color": GLib.Variant("(ddd)", tuple(rgb))}
            self.job(handle, inv, pick)
            return
        # Asked to choose (interactive): niri draws the area, Esc takes nothing. Not asked: the whole screen, as
        # xdg-desktop-portal has already asked you once (Access) whether this app may.
        what = "area" if options.get("interactive", False) else "screen"

        def take():
            out = run([TAKUMI, "screen", "shot", what, "--wait"], timeout=150).strip()
            if not out.startswith("/") or not os.path.isfile(out):
                return 1, {}
            return 0, {"uri": GLib.Variant("s", GLib.filename_to_uri(out, None))}  # plain, waking no VFS daemon
        self.job(handle, inv, take)

    def wallpaper(self, conn, sender, path, iface, method, params, inv):
        handle, app_id, _parent, uri, options = params.unpack()
        try:
            picture = GLib.filename_from_uri(uri)[0] if uri.startswith("file://") else ""
        except GLib.Error:
            picture = ""
        if not picture or not os.path.isfile(picture):
            inv.return_value(GLib.Variant("(u)", (2,)))
            return
        name = app_name(app_id)

        def put(answer):
            if answer != "yes":
                return 1, {}
            # takumi theme sky copies the picture into your own skies, so the app's copy may go.
            ok = subprocess.run([TAKUMI, "theme", "sky", picture], stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL).returncode == 0
            return (0 if ok else 2), {}
        if options.get("show-preview", False):
            self.question(handle, None, ["sky", picture, name], put,
                          reply=lambda status, values: inv.return_value(GLib.Variant("(u)", (status,))))
        else:
            self.job(handle, None, lambda: put("yes"), reply=lambda status, values: inv.return_value(GLib.Variant("(u)", (status,))))

    def job(self, handle, inv, work, reply=None, stop=None):
        """Work for a request, away from the bus: its (status, results) go back, or 1 when the app closes the
        request first. reply, when given, answers in place of the usual (ua{sv})."""
        done = [False]

        def finish(status, values):
            if done[0]:
                return
            done[0] = True
            try:
                self.bus.unregister_object(reg)
            except Exception:
                pass
            if reply:
                reply(status, values)
            else:
                inv.return_value(GLib.Variant(RESULT, (status, values)))

        def closed(conn, sender, path, iface, method, params, cinv):
            cinv.return_value(None)
            if stop:
                stop()
            self.offered.pop(handle, None)
            finish(1, {})
        reg = self.bus.register_object(handle, IFACES[REQUEST], closed, None, None)

        def worker():
            try:
                status, values = work()
            except Exception:
                status, values = 2, {}
            GLib.idle_add(lambda: finish(status, values) and False)
        threading.Thread(target=worker, daemon=True).start()

    def question(self, handle, inv, args, result, reply=None):
        """One question in the Core for a request: its answer turned into the request's (status, results);
        the app closing the request stops the question and cancels."""
        asking = Asking()
        self.job(handle, inv, lambda: result(asking.run(args) or ""), reply=reply, stop=asking.stop)

    def start(self, s, handle, inv):
        asking = Asking()
        done = [False]

        def finish(status, results=None):
            if done[0]:
                return
            done[0] = True
            try:
                self.bus.unregister_object(reg)
            except Exception:
                pass
            inv.return_value(GLib.Variant(RESULT, (status, results or {})))
            if status != 0:
                s.close()

        def closed(conn, sender, path, iface, method, params, cinv):
            cinv.return_value(None)
            asking.stop()
            finish(1)
        reg = self.bus.register_object(handle, IFACES[REQUEST], closed, None, None)

        def work():
            dyn = dynamic_target(self.bus) if s.types & WINDOW else ""
            answer = asking.run(["share", app_name(s.app_id), str(s.types), "yes" if s.multiple else "no", dyn])
            if answer is None or answer == "":
                GLib.idle_add(lambda: finish(1) and False)
                return
            picked = parse(answer, s.types, s.multiple)
            if s.reg is None:   # the app closed the session while you chose
                GLib.idle_add(lambda: finish(1) and False)
                return
            if picked is None:
                GLib.idle_add(lambda: finish(2) and False)
                return
            try:
                streams = s.record(picked)
            except (GLib.Error, TimeoutError):
                GLib.idle_add(lambda: finish(2) and False)
                return
            GLib.idle_add(lambda: finish(0, {"streams": GLib.Variant("a(ua{sv})", streams)}) and False)
        threading.Thread(target=work, daemon=True).start()


def main():
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    portal = Portal(bus)
    bus.register_object(PATH, IFACES[CAST], portal.call, portal.get, None)
    bus.register_object(PATH, IFACES[ACCESS], portal.access, None, None)
    bus.register_object(PATH, IFACES[CHOOSER], portal.choose, None, None)
    bus.register_object(PATH, IFACES[SHOT], portal.shot, portal.get, None)
    bus.register_object(PATH, IFACES[WALLPAPER], portal.wallpaper, None, None)
    loop = GLib.MainLoop()
    Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE, None, lambda *a: loop.quit())
    loop.run()


if __name__ == "__main__":
    main()
