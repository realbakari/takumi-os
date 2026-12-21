"""Clock's keyboard, pointer and storage round trip with only the shell services mocked."""
import json
from pathlib import Path
from shutil import copytree
import subprocess
from tempfile import TemporaryDirectory

from selection import QGuiApplication, QQuickView, QTest, Qt, QUrl, stage
from PySide6.QtQuick import QQuickItem


def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)


app = QGuiApplication([])
with TemporaryDirectory() as tmp:
    folder = Path(tmp)
    stage(folder)
    copytree("shell/apps/Clock", folder / "Clock")
    copytree("shell/Look", folder / "Look", dirs_exist_ok=True)
    fixture = folder / "World.qml"
    fixture.write_text("""import QtQuick
import "Clock"
ClockPage {
    width: 340
    height: 552
    store: ClockModel {
        todayCities: [{city: "Tokyo", zone: "Asia/Tokyo"},
                      {city: "Amsterdam", zone: "Europe/Amsterdam"},
                      {city: "Buenos Aires", zone: "America/Argentina/Buenos_Aires"}]
    }
    function tick() { store.nowMs += 60000; }
    function load() { store.cityRequest("load", "", ""); }
    function request() { return JSON.stringify(store.cityProc.command); }
    function reply(text) {
        store.cityProc.stdout.text = text;
        store.cityProc.stdout.streamFinished();
        store.cityProc.running = false;
        store.cityProc.exited(0);
    }
}""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    view.setSource(QUrl.fromLocalFile(str(fixture)))
    root = view.rootObject()
    assert root, view.errors()
    view.show()
    view.requestActivate()
    city_list = root.findChild(QQuickItem, "worldClocks")
    city_file = folder / "world-clocks.json"

    def finish(args):
        command = json.loads(root.request())
        assert command[-3:] == args, command
        command[2] = str(city_file)
        root.reply(subprocess.check_output(command, text=True))
        QTest.qWait(60)
        return [c["city"] for c in json.loads(city_file.read_text())]

    root.load()
    original = finish(["load", "", ""])
    city_list.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Down)
    assert city_list.property("currentIndex") == 1
    root.tick()
    QTest.keyClick(view, Qt.Key_Up, Qt.AltModifier)
    assert finish(["move", "Amsterdam", "-1"]) == ["Amsterdam", "Tokyo", "Buenos Aires"]
    assert city_list.hasActiveFocus() and city_list.property("currentIndex") == 0
    root.load()
    assert finish(["load", "", ""])[0] == "Amsterdam"
    row = city_list.property("currentItem")
    down = next(c for c in descendants(row) if c.property("modelData") == 1)
    pos = down.mapToScene(down.boundingRect().center()).toPoint()
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, pos)
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, root.boundingRect().center().toPoint())
    assert json.loads(root.request())[-3:] == ["load", "", ""]
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, pos)
    root.tick()
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, pos)
    QTest.qWait(300)   # the rows glide (Style.swap), then the new place is saved
    assert finish(["place", "Amsterdam", "1"]) == original
    assert city_list.property("currentIndex") == 1
    root.setProperty("addingCity", True)
    root.setProperty("cityQuery", "New York")
    QTest.keyClick(view, Qt.Key_Escape)
    assert not root.property("addingCity") and not root.property("cityQuery")
    assert [c["city"] for c in json.loads(city_file.read_text())] == original
    print("Clock keeps focus and city order across a minute tick, keyboard move, reload and pointer press")

    # The lock clock chooser is separate from both the city selection and the
    # 12/24-hour preference. A failed save leaves the choices available.
    from PySide6.QtCore import QObject
    button = root.findChild(QQuickItem, "lockClockButton")
    writer = root.findChild(QObject, "saveClockFace")
    button.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Return)
    QTest.qWait(50)
    assert root.property("choosingFace")
    QTest.keyClick(view, Qt.Key_Right)
    QTest.keyClick(view, Qt.Key_Return)
    assert writer.property("command").toVariant() == ["takumi", "clock", "face", "bold"]
    writer.setProperty("running", False)
    writer.exited.emit(1)
    assert root.property("choosingFace")
    QTest.keyClick(view, Qt.Key_Right)
    QTest.keyClick(view, Qt.Key_Return)
    assert writer.property("command").toVariant()[-1] == "digital"
    writer.setProperty("running", False)
    writer.exited.emit(0)
    assert not root.property("choosingFace") and button.hasActiveFocus()
    QTest.keyClick(view, Qt.Key_Return)
    QTest.keyClick(view, Qt.Key_Escape)
    assert not root.property("choosingFace") and not writer.property("running")
    print("Lock clock keyboard choice, save failure, retry and cancellation passed")
