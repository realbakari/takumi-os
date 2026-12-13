"""Offscreen frame and keyboard regressions. Only Quickshell services are simulated."""
import os
from pathlib import Path
from shutil import copyfile
from tempfile import TemporaryDirectory

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import Qt, QUrl
from PySide6.QtGui import QGuiApplication, QImage
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest


def stage(folder):
    for name in ("Look", "Parts", "Core", "Sky", "Files", "Quickshell/Io", "Quickshell/Widgets"):
        (folder / name).mkdir(parents=True)
    for name in ("Look/Style.qml Look/Theme.qml Look/qmldir Look/Sky.js Look/Icons.js "
                 "Core/AppGrid.qml Core/ThemeGrid.qml Sky/SkyCanvas.qml Parts/AppIcon.qml "
                 "Parts/Pressable.qml Parts/Label.qml Parts/Bevel.qml Parts/Icon.qml Parts/GlassEdge.qml").split():
        copyfile(Path("shell") / name, folder / name)
    for part in ("AppAction", "ProfilePhoto"):
        copyfile(f"shell/Parts/{part}.qml", folder / f"Parts/{part}.qml")
    copyfile("shell/apps/Files/PhotoBar.qml", folder / "Files/PhotoBar.qml")
    copyfile("test/selection.qml", folder / "Selection.qml")
    (folder / "Look/Words.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject { function tr(s) { return s } }")
    mocks = {
        "Singleton": "QtObject {}",
        "Quickshell": 'QtObject { function env(s) { return "" } }',
        "Io/FileView": """QtObject {
            property string path
            property bool printErrors
            property bool watchChanges
            property bool blockLoading
            signal fileChanged()
            signal loaded()
            signal loadFailed()
            function reload() {}
        }""",
        "Io/Process": """QtObject {
            property bool running
            property var command
            property QtObject stdout
            signal started()
            signal exited(int code)
        }""",
        "Io/SplitParser": "QtObject { signal read(string line) }",
        "Io/StdioCollector": "QtObject { property string text; signal streamFinished() }",
        "Widgets/ClippingRectangle": "Rectangle { clip: true }",
    }
    for name, source in mocks.items():
        path = folder / "Quickshell" / (name + ".qml")
        singleton = name == "Quickshell"
        path.write_text(("pragma Singleton\n" if singleton else "") + "import QtQuick\n" + source)
        with (path.parent / "qmldir").open("a") as types:
            types.write(("singleton " if singleton else "") + f"{path.stem} 1.0 {path.name}\n")


def check(folder):
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    view.setSource(QUrl.fromLocalFile(str(folder / "Selection.qml")))
    root = view.rootObject()
    assert root, view.errors()
    view.show()
    view.requestActivate()
    root.forceActiveFocus()
    QTest.qWait(300)
    photo = str(folder / "sky.png")
    image = QImage(640, 400, QImage.Format_RGB32)
    image.fill(Qt.green)
    assert image.save(photo)
    root.setProperty("iconFile", photo)

    def sample():
        QTest.qWait(16)
        frame = view.grabWindow()
        assert not frame.isNull()
        color = frame.pixelColor(frame.width() // 2, frame.height() // 2).name()
        assert color != "#ff00ff", "Sky exposed the empty surface"
        return color

    for large in (False, True):
        root.setProperty("mode", 0)
        if large:
            root.large()
        for path in (photo, "", photo, "", photo):
            root.selectPhoto(path)
            for _ in range(9):
                sample()
        assert any(sample() == "#00ff00" for _ in range(120)), "Wallpaper did not arrive"
        root.selectPhoto("")
        assert any(sample() != "#00ff00" for _ in range(120)), "Painting did not return"

    stale = root.request("old")
    current = root.request("new")
    root.finish(current, photo)
    root.finish(stale, "")
    assert root.property("wallpaper") == photo
    root.finish(root.phasePreview(), photo)
    assert root.property("phase") == "night"
    root.finish(root.leavePhase(), photo)
    assert root.property("phase") == "day"
    assert root.property("icons") == 0

    root.setProperty("mode", 1)
    for key in [Qt.Key_Right, Qt.Key_Down, Qt.Key_PageDown, Qt.Key_PageDown]:
        QTest.keyClick(view, key)
        QTest.qWait(20)
    QTest.qWait(450)
    assert root.property("preview") == "t16", root.property("preview")
    assert root.property("previews") == 1 and root.highlighted()
    root.filter()
    QTest.qWait(450)
    assert root.property("preview") == "filtered"
    root.setProperty("mode", 2)
    QTest.qWait(250)
    for key, index in [(Qt.Key_Right, 1), (Qt.Key_PageDown, 19), (Qt.Key_PageDown, 37),
                       (Qt.Key_PageDown, 52), (Qt.Key_PageUp, 34)]:
        QTest.keyClick(view, key)
        QTest.qWait(40)
        assert root.property("appIndex") == index, root.property("appIndex")
    root.setProperty("mode", 3)
    QTest.qWait(300)
    root.usePhoto()
    assert root.property("saved") == photo
    root.removePhoto()
    assert root.property("saved") == photo
    root.removePhoto()
    assert root.property("saved") == "clear"
    view.close()
    print("Sky frame continuity, preview ordering, gallery filtering, paging and photo selection passed")


if __name__ == "__main__":
    app = QGuiApplication([])
    with TemporaryDirectory() as temp:
        stage(Path(temp))
        check(Path(temp))
