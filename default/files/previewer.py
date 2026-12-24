#!/usr/bin/env python3
# Quick preview for other apps: Nautilus, and GNOME apps that preview a file with Space, ask whoever owns
# org.gnome.NautilusPreviewer; GNOME's own is sushi. This owns that name instead (its activator is in
# /usr/local/share/dbus-1/services, read before sushi's) and shows the file in Takumi's preview window,
# shell/apps/peek.qml: the same Peek as Space in Takumi's Files, read by takumi files peek. Space or Esc closes
# it; the arrows tell the app to move its selection (SelectionEvent), and the app asks again with the next file,
# which the open window follows. The interface is sushi's (org.gnome.NautilusPreviewer2, and the first version's
# ShowFile for older callers); renaming and trashing from the preview are not offered.
# TAKUMI_PEEK_QS stands in for qs (the tests).
import os
import signal
import subprocess
import tempfile

from gi.repository import Gio, GLib

try:   # GLib 2.80 moved it; older PyGObject has only the first
    from gi.repository import GLibUnix
    signal_add = GLibUnix.signal_add
except ImportError:
    signal_add = GLib.unix_signal_add

NAME = "org.gnome.NautilusPreviewer"
PATH = "/org/gnome/NautilusPreviewer"
V1, V2 = "org.gnome.NautilusPreviewer", "org.gnome.NautilusPreviewer2"
HERE = os.path.dirname(os.path.realpath(__file__))
QML = next((q for q in (os.path.join(HERE, "../../shell/apps/peek.qml"), "/usr/share/takumi/shell/apps/peek.qml")
            if os.path.isfile(q)), "/usr/share/takumi/shell/apps/peek.qml")
QS = os.environ.get("TAKUMI_PEEK_QS") or "qs"
XML = f"""<node>
<interface name="{V2}">
  <method name="ShowFile"><arg type="s" name="uri"/><arg type="s" name="windowHandle"/>
    <arg type="b" name="closeIfAlreadyShown"/><arg type="s" name="activationToken"/></method>
  <method name="Close"/>
  <property name="ParentHandle" type="s" access="read"/>
  <property name="Visible" type="b" access="read"/>
  <signal name="SelectionEvent"><arg type="u" name="direction"/></signal>
</interface>
<interface name="{V1}">
  <method name="ShowFile"><arg type="s" name="uri"/><arg type="i" name="xid"/><arg type="b" name="closeIfAlreadyShown"/></method>
  <method name="Close"/>
  <signal name="SelectionEvent"><arg type="u" name="direction"/></signal>
</interface>
</node>"""
# What the window writes for an arrow, as GTK's GtkDirectionType, which the caller moves its selection by.
DIRECTIONS = {"up": 2, "down": 3, "left": 4, "right": 5}
IDLE = 60 * 1000   # gone a minute after the last window closes; the bus starts it again when asked


def local(uri):
    """The local path of a file:// address (or a plain path), else None: a preview reads only what is here."""
    if uri.startswith("/"):
        return uri
    try:
        path, host = GLib.filename_from_uri(uri)
    except GLib.Error:
        return None
    if (host or "").lower() not in ("", "localhost") or "?" in uri or "#" in uri:
        return None
    return path if path and os.path.lexists(path) else None


class Previewer:
    def __init__(self, bus, loop):
        self.bus, self.loop = bus, loop
        self.child = None
        self.shown = ""          # the path the window shows
        self.handle = ""         # the caller's window, as it named it
        self.dir = tempfile.mkdtemp(prefix="takumi-peek.", dir=os.environ.get("XDG_RUNTIME_DIR") or None)
        self.show_file = os.path.join(self.dir, "show")      # the path to show: the window watches it
        self.events_file = os.path.join(self.dir, "events")  # "<n> <arrow>": the window writes, we watch
        open(self.events_file, "w").close()
        self.seen = ""
        self.monitor = Gio.File.new_for_path(self.events_file).monitor_file(Gio.FileMonitorFlags.NONE, None)
        self.monitor.connect("changed", self.event)
        self.idle = GLib.timeout_add(IDLE, self.quit)

    @property
    def visible(self):
        return self.child is not None and self.child.poll() is None

    def call(self, conn, sender, path, iface, method, params, inv):
        if method == "Close":
            self.close()
            inv.return_value(None)
            return
        args = params.unpack()
        uri, close_if_shown = args[0], args[2]
        handle = args[1] if iface == V2 else ""
        token = args[3] if iface == V2 else ""
        inv.return_value(None)
        target = local(uri)
        if target is None:
            return
        if self.visible and close_if_shown and target == self.shown:
            self.close()
            return
        self.show(target, handle, token)

    def show(self, target, handle, token):
        self.shown, self.handle = target, handle
        with open(self.show_file + ".new", "w") as f:
            f.write(target)
        os.replace(self.show_file + ".new", self.show_file)
        if self.visible:
            return
        if self.idle:
            GLib.source_remove(self.idle)
            self.idle = 0
        env = dict(os.environ, TAKUMI_PEEK_SHOW=self.show_file, TAKUMI_PEEK_EVENTS=self.events_file,
                   TAKUMI_FILES_START=os.path.dirname(target) or "/")
        if token:
            env["XDG_ACTIVATION_TOKEN"] = token   # the window comes to the front, as the app asked
        try:
            self.child = subprocess.Popen([QS, "-p", QML], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            self.child = None
            return
        GLib.child_watch_add(GLib.PRIORITY_DEFAULT, self.child.pid, self.ended)
        self.changed()

    def close(self):
        if self.visible:
            self.child.send_signal(signal.SIGTERM)

    def ended(self, pid, status):
        if self.child is not None and self.child.pid == pid:
            self.child.wait()
            self.child, self.shown = None, ""
            self.changed()
            if not self.idle:
                self.idle = GLib.timeout_add(IDLE, self.quit)

    def event(self, monitor, file, other, kind):
        if kind not in (Gio.FileMonitorEvent.CHANGES_DONE_HINT, Gio.FileMonitorEvent.CREATED, Gio.FileMonitorEvent.CHANGED):
            return
        try:
            with open(self.events_file) as f:
                line = f.read().strip()
        except OSError:
            return
        if not line or line == self.seen:
            return
        self.seen = line
        word = line.split()[-1]
        if word in DIRECTIONS:
            for iface in (V2, V1):
                self.bus.emit_signal(None, PATH, iface, "SelectionEvent", GLib.Variant("(u)", (DIRECTIONS[word],)))

    def get(self, conn, sender, path, iface, prop):
        return GLib.Variant("b", self.visible) if prop == "Visible" else GLib.Variant("s", self.handle)

    def changed(self):
        self.bus.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                             GLib.Variant("(sa{sv}as)", (V2, {"Visible": GLib.Variant("b", self.visible),
                                                              "ParentHandle": GLib.Variant("s", self.handle)}, [])))

    def quit(self):
        self.idle = 0
        if not self.visible:
            self.loop.quit()
        return False

    def cleanup(self):
        self.close()
        for f in (self.show_file, self.show_file + ".new", self.events_file):
            try:
                os.unlink(f)
            except FileNotFoundError:
                pass
        try:
            os.rmdir(self.dir)
        except OSError:
            pass


if __name__ == "__main__":
    info = Gio.DBusNodeInfo.new_for_xml(XML)
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    loop = GLib.MainLoop()
    previewer = Previewer(bus, loop)
    for i in info.interfaces:
        bus.register_object(PATH, i, previewer.call, previewer.get if i.name == V2 else None, None)
    Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE, None, lambda *_: loop.quit())
    for sig in (signal.SIGTERM, signal.SIGINT):   # stopped: the window and the run folder go with it
        signal_add(GLib.PRIORITY_DEFAULT, sig, lambda: (loop.quit(), False)[1])
    try:
        loop.run()
    finally:
        previewer.cleanup()
