"""Takumi's desktop portal backend. Only the requesting app writes the download."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from gi.repository import Gio, GLib

NAME = "org.freedesktop.impl.portal.desktop.takumi"
GTK = "org.freedesktop.impl.portal.desktop.gtk"
PATH = "/org/freedesktop/portal/desktop"
IFACE = "org.freedesktop.impl.portal.FileChooser"
REQUEST = "org.freedesktop.impl.portal.Request"
RESULT = "(ua{sv})"
QML = "/usr/share/takumi/shell/apps/chooser.qml"


def initial(options):
    def address(key):
        data = bytes(options.get(key, []))
        return Path(data.rstrip(b"\0").decode("utf-8"))

    current = address("current_file")
    folder = address("current_folder")
    if not folder.is_absolute():
        folder = current.parent
    if not folder.is_absolute() or not folder.is_dir():
        folder = Path(GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DOWNLOAD) or Path.home())
    name = options.get("current_name") or current.name
    return str(folder if folder.is_dir() else Path.home()), os.path.basename(name)


def selection(method, options, result):
    folder = Path(result["folder"])
    name = result["name"]
    if not folder.is_absolute() or not folder.is_dir() or "/" in name or name in (".", ".."):
        raise ValueError("Invalid selection")
    path = folder / name
    if method == "SaveFile":
        if not name.strip() or not os.access(folder, os.W_OK):
            raise ValueError("Invalid destination")
        if os.path.lexists(path) and (not result.get("replace") or path.is_symlink() or not path.is_file()):
            raise ValueError("Destination changed")
    elif options.get("directory"):
        if not path.is_dir():
            raise ValueError("Choose a folder")
    elif options.get("multiple") and "names" in result:
        names = result["names"]
        if (type(names) is not list or not names
                or any(type(n) is not str or "/" in n or n in ("", ".", "..") or not (folder / n).is_file() for n in names)):
            raise ValueError("Choose files")
        return answer_for([folder / n for n in names], options, result)
    elif not path.is_file():
        raise ValueError("Choose a file")
    return answer_for([path], options, result)


def answer_for(paths, options, result):
    answer = {"uris": GLib.Variant("as", [p.as_uri() for p in paths])}
    if options.get("filters"):
        index = result["filter"]
        if type(index) is not int or not 0 <= index < len(options["filters"]):
            raise ValueError("Invalid file type")
        choice = options["filters"][index]
        answer["current_filter"] = GLib.Variant("(sa(us))", choice)
    return answer


class Dialog:
    def __init__(self, bus, sender, method, args, reply):
        self.bus, self.sender, self.method, self.reply = bus, sender, method, reply
        handle, app, _, title, self.options = args.unpack()
        self.child = None
        self.temp = None
        self.registration = bus.register_object(handle, close_spec.interfaces[0], self.close, None, None)
        try:
            options = self.options
            current = options.get("current_filter")
            # A filter without a list applies unconditionally.
            filters = options.get("filters") or ([current] if current else [])
            rules = [patterns for _, patterns in filters]
            labels = json.dumps([item[0] for item in filters])
            matches = json.dumps(rules) if method == "OpenFile" else ""
            # Preserve app-specific controls and multiple-selection semantics.
            # Several files to open are chosen here too; several folders are not.
            if (method == "SaveFiles" or options.get("choices")
                    or (options.get("multiple") and (method != "OpenFile" or options.get("directory")))
                    or (options.get("directory") and filters)
                    or any(not patterns or any(kind not in (0, 1) for kind, _ in patterns) for patterns in rules)
                    or len(labels) + len(matches) > 65536):
                bus.call(GTK, PATH, IFACE, method, args, GLib.VariantType.new(RESULT),
                         Gio.DBusCallFlags.NONE, 2147483647, None, self.forwarded)
                return
            options["filters"] = filters
            folder, name = initial(options)
            self.temp = tempfile.TemporaryDirectory(prefix="takumi-choose-", dir=os.environ["XDG_RUNTIME_DIR"])
            self.result = Path(self.temp.name) / "answer"
            mode = "save" if method == "SaveFile" else "folder" if options.get("directory") else "open"
            env = dict(os.environ, TAKUMI_FILES_START=folder, TAKUMI_CHOOSER_NAME=name,
                       TAKUMI_CHOOSER_MODE=mode, TAKUMI_CHOOSER_APP=app, TAKUMI_CHOOSER_TITLE=title,
                       TAKUMI_CHOOSER_FILTERS=labels, TAKUMI_CHOOSER_RULES=matches,
                       TAKUMI_CHOOSER_FILTER=str(filters.index(current) if current in filters else 0),
                       TAKUMI_CHOOSER_MULTIPLE="1" if options.get("multiple") else "",
                       TAKUMI_CHOOSER_RESULT=str(self.result))
            self.child = subprocess.Popen(["qs", "-p", QML], env=env)
            GLib.timeout_add(100, self.poll)
        except (KeyError, OSError, ValueError, TypeError):
            self.finish(2)

    def forwarded(self, bus, result):
        try:
            answer = bus.call_finish(result)
        except GLib.Error:
            self.finish(2)
        else:
            self.finish(0, forwarded=answer)

    def close(self, bus, sender, path, interface, method, args, reply):
        if sender != self.sender:
            reply.return_dbus_error(REQUEST + ".Denied", "Another request owns this dialog")
            return
        if self.child:
            if self.child.poll() is None:
                self.child.terminate()
        else:
            bus.call(GTK, path, REQUEST, "Close", None, None, Gio.DBusCallFlags.NONE, 2000, None, None)
        self.finish(1)
        reply.return_value(None)

    def poll(self):
        if self.child.poll() is None:
            return True
        if self.registration:
            try:
                result = json.loads(self.result.read_text())
                self.finish(0, selection(self.method, self.options, result))
            except FileNotFoundError:
                self.finish(1 if self.child.returncode == 0 else 2)
            except (KeyError, IndexError, TypeError, ValueError, OSError):
                self.finish(2)
        return False

    def finish(self, status, values=None, forwarded=None):
        if not self.registration:
            return
        self.bus.unregister_object(self.registration)
        self.registration = None
        if self.temp:
            self.temp.cleanup()
        self.reply.return_value(forwarded if forwarded is not None else GLib.Variant(RESULT, (status, values or {})))


def choose(bus, sender, path, interface, method, args, reply):
    Dialog(bus, sender, method, args, reply)


if __name__ == "__main__":
    signature = ('<arg type="o"/><arg type="s"/><arg type="s"/><arg type="s"/><arg type="a{sv}"/>'
                 '<arg type="u" direction="out"/><arg type="a{sv}" direction="out"/>')
    methods = "".join(f'<method name="{name}">{signature}</method>' for name in ("OpenFile", "SaveFile", "SaveFiles"))
    spec = Gio.DBusNodeInfo.new_for_xml(f'<node><interface name="{IFACE}">{methods}</interface></node>')
    close_spec = Gio.DBusNodeInfo.new_for_xml(f'<node><interface name="{REQUEST}"><method name="Close"/></interface></node>')
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    bus.register_object(PATH, spec.interfaces[0], choose, None, None)
    loop = GLib.MainLoop()
    Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE, None, lambda *_: loop.quit())
    loop.run()
