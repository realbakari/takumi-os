"""Run with dbus-run-session -- /usr/bin/python3 test/files-desktop.py."""
from contextlib import contextmanager
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from gi.repository import Gio, GLib

ROOT = Path(__file__).resolve().parents[1]
MANAGER = "org.freedesktop.FileManager1"
CHOOSER = "org.freedesktop.impl.portal.desktop.takumi"
PORTAL = "/org/freedesktop/portal/desktop"
DBUS = "org.freedesktop.DBus"
bus = Gio.bus_get_sync(Gio.BusType.SESSION)


def call(name, path, interface, method, args):
    return bus.call_sync(name, path, interface, method, args, None,
                         Gio.DBusCallFlags.NO_AUTO_START, 10000, None).unpack()


@contextmanager
def service(script, name):
    def owned():
        return call(DBUS, "/org/freedesktop/DBus", DBUS, "NameHasOwner", GLib.Variant("(s)", (name,)))[0]

    assert not owned(), "Run this test under dbus-run-session"
    with subprocess.Popen([sys.executable, ROOT / "default/files" / script]) as child:
        try:
            for _ in range(200):
                if owned() or child.poll() is not None:
                    break
                time.sleep(0.025)
            assert owned(), f"{script} did not claim {name}"
            yield
        finally:
            child.terminate()


# Only replace the window. The bus, services, command router and path handling are real.
QS = """#!/usr/bin/env python3
import json, os
from pathlib import Path
env = os.environ
folder = env['TAKUMI_FILES_START']
if 'TAKUMI_CHOOSER_RESULT' in env:
    if not Path('cancel').exists():
        index = int(env["TAKUMI_CHOOSER_FILTER"])
        if Path("filter-switch").exists():
            assert json.loads(env["TAKUMI_CHOOSER_RULES"]) == [[[0, "*.pdf"]], [[1, "image/*"]]]
            assert index == 1
            index = int(Path("filter-switch").read_text())
        answer = dict(folder=folder, name=env['TAKUMI_CHOOSER_NAME'], filter=index, replace=False)
        if env.get("TAKUMI_CHOOSER_MULTIPLE") == "1":
            answer["names"] = json.loads(Path("several").read_text())
        Path(env['TAKUMI_CHOOSER_RESULT']).write_text(json.dumps(answer))
else:
    Path('launch.tmp').write_text(json.dumps([folder, json.loads(env['TAKUMI_FILES_NAMES']), env['TAKUMI_FILES_DETAILS']]))
    Path('launch.tmp').rename('launch')
"""


def show(method, *items):
    args = GLib.Variant("(ass)", (list(items), ""))
    call(MANAGER, "/org/freedesktop/FileManager1", MANAGER, method, args)
    launch = Path("launch")
    for _ in range(200):
        if launch.exists():
            break
        time.sleep(0.025)
    result = json.loads(launch.read_text())
    launch.unlink()
    return result


def choose(method, **options):
    args = GLib.Variant("(osssa{sv})", (PORTAL + "/request/test/dialog", "org.example.Browser", "", method, options))
    return call(CHOOSER, PORTAL, "org.freedesktop.impl.portal.FileChooser", method, args)


def save(target):
    return choose("SaveFile", current_folder=GLib.Variant("ay", bytes(target.parent) + b"\0"),
                  current_name=GLib.Variant("s", target.name),
                  filters=GLib.Variant("a(sa(us))", [("PDF", [(0, "*.pdf")])]))


with TemporaryDirectory() as tmp:
    home = Path(tmp).resolve()
    os.chdir(home)
    os.environ.update(HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"), XDG_RUNTIME_DIR=str(home),
                      XDG_DATA_HOME=str(home / ".local/share"), PATH=f"{home}:{ROOT}/bin:{os.environ['PATH']}")
    Path("qs").write_text(QS)
    Path("qs").chmod(0o755)
    downloads = home / "Downloads"
    downloads.mkdir()
    a, b = downloads / "Café #1.pdf", downloads / "-100%.pdf"
    a.write_text("original")
    b.touch()
    with service("manager.py", MANAGER):
        assert show("ShowItems", a.as_uri(), b.as_uri()) == [str(downloads), [a.name, b.name], "0"]
        assert show("ShowItemProperties", a.as_uri()) == [str(downloads), [a.name], "1"]
        assert show("ShowFolders", downloads.as_uri()) == [str(downloads), [], "0"]
        try:
            show("ShowItems", a.as_uri(), "file://remote/path")
        except GLib.Error as error:
            assert Gio.DBusError.get_remote_error(error) == MANAGER + ".Error"
        else:
            raise AssertionError("A remote address reached Files")
    with service("chooser.py", CHOOSER):
        assert choose("OpenFile", current_file=GLib.Variant("ay", bytes(a) + b"\0")) == (0, {"uris": [a.as_uri()]})
        pdf, image = ("Documents", [(0, "*.pdf")]), ("Pictures", [(1, "image/*")])
        upload = GLib.Variant("ay", bytes(a) + b"\0")
        filtered = dict(current_file=upload, filters=GLib.Variant("a(sa(us))", [pdf, image]),
                        current_filter=GLib.Variant("(sa(us))", image))
        Path("filter-switch").write_text("0")
        assert choose("OpenFile", **filtered) == (0, {"uris": [a.as_uri()], "current_filter": pdf})
        Path("filter-switch").write_text("-1")
        assert choose("OpenFile", **filtered) == (2, {})
        Path("filter-switch").unlink()
        assert choose("OpenFile", current_file=upload, current_filter=GLib.Variant("(sa(us))", pdf)) == (
            0, {"uris": [a.as_uri()], "current_filter": pdf})
        folder = GLib.Variant("ay", bytes(downloads) + b"\0")
        # Several files to upload: Takumi's window, every file in the answer; a name that is not a file there fails.
        Path("several").write_text(json.dumps([a.name, b.name]))
        many = dict(current_folder=folder, multiple=GLib.Variant("b", True))
        assert choose("OpenFile", **many) == (0, {"uris": [a.as_uri(), b.as_uri()]})
        Path("several").write_text(json.dumps([a.name, "../escape.pdf"]))
        assert choose("OpenFile", **many) == (2, {})
        Path("several").unlink()
        assert choose("OpenFile", current_folder=folder, directory=GLib.Variant("b", True)) == (0, {"uris": [downloads.as_uri()]})
        target = downloads / "New #1.pdf"
        assert save(target) == (0, {"uris": [target.as_uri()], "current_filter": ("PDF", [(0, "*.pdf")])})
        assert save(a) == (2, {})
        Path("cancel").touch()
        assert choose("OpenFile", **filtered) == (1, {})
        assert save(target) == (1, {})
        assert not target.exists() and a.read_text() == "original"
        assert not list(home.glob("takumi-choose-*"))
    os.chdir(ROOT)
    print("Files handled browser reveal, properties, filtered upload, several files, folder, save, conflict and cancel on D-Bus")
