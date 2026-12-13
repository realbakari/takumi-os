"""Handle the desktop's Show in Folder requests, including browser downloads."""
import subprocess
from urllib.parse import unquote, urlsplit

NAME = "org.freedesktop.FileManager1"
PATH = "/org/freedesktop/FileManager1"
ACTIONS = {"ShowItems": "--reveal", "ShowFolders": "--folders", "ShowItemProperties": "--properties"}


def local_path(uri):
    url = urlsplit(uri)
    if url.scheme != "file" or url.netloc.lower() not in ("", "localhost") or url.query or url.fragment:
        raise ValueError("Files needs a local file address")
    path = unquote(url.path, errors="strict")
    if not path.startswith("/") or "\0" in path or path.endswith("\n"):
        raise ValueError("Invalid file address")
    return path


def launch(method, uris):
    paths = [local_path(uri) for uri in uris]
    if not paths:
        raise ValueError("Choose a folder or file")
    # A single Files window can select several siblings at once.
    subprocess.run(["takumi", "files", ACTIONS[method], *paths],
                   check=True, timeout=8, stdout=subprocess.DEVNULL)


def show(bus, sender, path, interface, method, args, reply):
    try:
        launch(method, args.unpack()[0])
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        reply.return_dbus_error(NAME + ".Error", str(error))
    else:
        reply.return_value(None)


if __name__ == "__main__":
    from gi.repository import Gio, GLib

    methods = "".join(f'<method name="{name}"><arg type="as"/><arg type="s"/></method>'
                      for name in ACTIONS)
    spec = Gio.DBusNodeInfo.new_for_xml(f'<node><interface name="{NAME}">{methods}</interface></node>')
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    bus.register_object(PATH, spec.interfaces[0], show, None, None)
    loop = GLib.MainLoop()
    Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE,
                                   None, lambda *_: loop.quit())
    loop.run()
