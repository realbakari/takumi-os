"""Offscreen frame and keyboard regressions. Only Quickshell services are simulated."""
import os
from pathlib import Path
from shutil import copyfile, copytree
from tempfile import TemporaryDirectory

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import Qt, QUrl
from PySide6.QtGui import QGuiApplication, QImage, QWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest


def stage(folder):
    for name in ("Look", "Parts", "Core", "Sky", "Files", "Ask", "Shared", "Quickshell/Io", "Quickshell/Widgets"):
        (folder / name).mkdir(parents=True)
    for name in ("Look/Style.qml Look/Theme.qml Look/qmldir Look/Sky.js Look/Icons.js "
                 "Core/AppGrid.qml Core/ThemeGrid.qml Sky/SkyCanvas.qml").split():
        copyfile(Path("shell") / name, folder / name)
    copytree("shell/Parts", folder / "Parts", dirs_exist_ok=True)
    copytree("shell/apps/Files", folder / "Files", dirs_exist_ok=True)
    copyfile("test/files-window.qml", folder / "FilesTest.qml")
    for name in ("Ask/qmldir", "Ask/AskStyle.qml", "Ask/Header.qml", "Shared/AppWindow.qml"):
        copyfile(Path("shell/apps") / name, folder / name)
    copyfile("test/appwindow.qml", folder / "AppWindowTest.qml")
    copyfile("test/selection.qml", folder / "Selection.qml")
    for part in ("Words.qml", "Words.js", "shadow-near.png", "shadow-far.png"):
        copyfile(Path("shell/Look") / part, folder / "Look" / part)
    mocks = {
        "Singleton": "Item {}",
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
            property QtObject stderr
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


def check_window(folder):
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(folder))
    engine.load(QUrl.fromLocalFile(str(folder / "AppWindowTest.qml")))
    window, = engine.rootObjects()
    window.requestActivate()
    QTest.qWait(100)
    assert window.isVisible() and window.flags() & Qt.FramelessWindowHint

    def controls(item):
        if not item.isVisible():
            return
        name = item.property("accessibleName")
        if name or item.property("text") == "Claude Code":
            yield name or "Claude Code", item.mapRectToScene(item.boundingRect())
        for child in item.childItems():
            yield from controls(child)

    def click(name):
        rect = dict(controls(window.contentItem()))[name]
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, rect.center().toPoint())
        QTest.qWait(50)

    for pixels in (13, 17):
        window.setFontSize(pixels)
        for width in (1100, window.minimumWidth()):
            window.resize(width, 480)
            QTest.qWait(100)
            assert window.width() == width and window.property("bodyWidth") == width
            targets = dict(controls(window.contentItem()))
            if width == 1100:
                assert "Claude Code" in targets
            previous = 0
            for name, rect in sorted(targets.items(), key=lambda pair: pair[1].left()):
                assert previous <= rect.left() < rect.right() <= width, (name, targets)
                previous = rect.right()
            for page in ("Routines", "Models", "Ask"):
                click(page)
                assert window.property("page") == page.lower()

    click("Fill the screen")
    assert window.visibility() == QWindow.Visibility.Maximized
    click("Back to its size")
    assert window.visibility() == QWindow.Visibility.Windowed
    click("Minimise")
    assert window.property("minimising")
    window.failMinimise()
    QTest.qWait(50)
    assert window.visibility() == QWindow.Visibility.Minimized and window.isVisible()
    window.showNormal()
    QTest.qWait(50)
    click("Close window")
    assert not window.isVisible()
    print("App frame resizing, narrow Ask tabs, maximise, minimise fallback and close passed")


def check_files(folder):
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    view.setSource(QUrl.fromLocalFile(str(folder / "FilesTest.qml")))
    root = view.rootObject()
    assert root, view.errors()
    view.show()
    view.requestActivate()
    root.trash()
    assert root.property("feedback")
    root.videos()
    assert not root.property("feedback")
    root.setY(36)  # Position the page below the title bar.

    def labels(item):
        if item.isVisible():
            if item.property("text") == root.property("filename"):
                yield item
            for child in item.childItems():
                yield from labels(child)

    for narrow in (False, True):
        if narrow:
            root.narrow()
        QTest.qWait(150)
        # Locate the two-line grid label, then measure the size in the same cell.
        name = next(item for item in labels(root) if item.property("maximumLineCount") == 2)
        cell = name.parentItem()
        size = next(item for item in cell.childItems() if item.property("text") == root.property("sizeLabel"))
        assert name.y() + name.height() <= size.y()
        assert size.y() + size.height() < cell.height()
        assert root.property("cursor") == root.property("filename")
        point = name.mapRectToScene(name.boundingRect()).center().toPoint()
        QTest.mouseClick(view, Qt.RightButton, Qt.NoModifier, point)
        QTest.qWait(40)
        menu = next(child for child in root.childItems() if child.property("atY") is not None)
        assert menu.property("open") and abs(menu.property("atY") + root.y() - point.y()) <= 1
        QTest.keyClick(view, Qt.Key_Escape)
        assert not menu.property("open")
    QTest.keyClick(view, Qt.Key_End)
    QTest.qWait(50)
    selected = root.property("cursor")
    assert selected == "Walking in the mountains at sunset.mp4"
    for key, lens in ((Qt.Key_2, "list"), (Qt.Key_1, "grid")):
        QTest.keyClick(view, key, Qt.ControlModifier)
        QTest.qWait(50)
        assert root.property("lensName") == lens and root.property("cursor") == selected
    view.close()
    print("Files feedback, two-line tile sizes and keyboard selection passed")


if __name__ == "__main__":
    app = QGuiApplication([])
    with TemporaryDirectory() as temp:
        stage(Path(temp))
        check(Path(temp))
        check_window(Path(temp))
        check_files(Path(temp))
