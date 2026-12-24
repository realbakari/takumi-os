"""Offscreen frame and keyboard regressions. Only Quickshell services are simulated."""
import json
import os
import subprocess
import sys
from pathlib import Path
from shutil import copyfile, copytree
from tempfile import TemporaryDirectory

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPoint, Qt, QUrl
from PySide6.QtGui import QGuiApplication, QImage, QWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

import standins


def stage(folder):
    for name in ("Core", "Sky"):
        (folder / name).mkdir(parents=True)
    for name in ("Core/AppGrid.qml", "Core/ThemeGrid.qml", "Core/PanelRefresh.qml", "Sky/SkyCanvas.qml"):
        copyfile(Path("shell") / name, folder / name)
    copytree("shell/Look", folder / "Look")
    copytree("shell/Parts", folder / "Parts")
    copytree("shell/apps/Files", folder / "Files")
    copyfile("test/chooser.qml", folder / "ChooserTest.qml")
    copyfile("test/files-window.qml", folder / "FilesTest.qml")
    copytree("shell/apps/Ask", folder / "Ask")
    copytree("shell/apps/Shared", folder / "Shared")
    copyfile("test/ask-window.qml", folder / "AskTest.qml")
    copyfile("test/appwindow.qml", folder / "AppWindowTest.qml")
    copyfile("test/selection.qml", folder / "Selection.qml")
    standins.write(folder)


def check_scroller(folder):
    # Verify the very first frame. A second grab or moving focus can
    # accidentally repair an unpainted software layer.
    copytree("shell/apps/Focus", folder / "Focus")
    source = folder / "ScrollTest.qml"
    source.write_text("""import QtQuick
import "Look"
import "Focus"
Rectangle {
    width: 490; height: 340
    color: Theme.background
    Component.onCompleted: {
        Theme.background = "#f7f7f7"
        Theme.foreground = "#131313"
        Style.fontBase = 18
    }
    FocusModel {
        id: sessionModel
        session: ({state: "ended", started: 10, focused: 1200, assistant: "Agent"})
    }
    EndPage {
        anchors.fill: parent
        store: sessionModel
        Component.onCompleted: take()
    }
}""")
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    view.setSource(QUrl.fromLocalFile(str(source)))
    assert view.rootObject(), view.errors()
    view.show()
    view.requestActivate()
    QTest.qWait(250)
    first = view.grabWindow()
    assert first.pixelColor(12, first.height() // 2).name() == "#f7f7f7"
    view.close()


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
    photo = str(folder / "sky [1] #50%?.png")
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

    sample()  # no frame yet, even the first probe has not finished
    assert root.probeWallpaper(photo)
    assert any(sample() == "#00ff00" for _ in range(120)), "Startup wallpaper did not arrive"
    assert root.probeWallpaper("")
    assert any(sample() != "#00ff00" for _ in range(120)), "Missing wallpaper did not fall back"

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

    root.setProperty("panelOpen", True)
    QTest.qWait(75)
    assert root.property("reads") == 1
    root.setProperty("panelOpen", False)
    root.expireReading()  # an expiry during continuous navigation must not launch probes
    for _ in range(8):
        root.setProperty("panelOpen", True)
        QTest.qWait(10)
        root.setProperty("panelOpen", False)
    QTest.qWait(240)
    assert root.property("reads") == 1
    root.setProperty("panelOpen", True)
    QTest.qWait(240)
    assert root.property("reads") == 2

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
    root.fitted(root.request("fitted"), photo)
    late = root.request("late")
    assert root.property("rendering")
    root.request("fitted")
    root.finish(late, "")
    assert not root.property("rendering") and root.property("wallpaper") == photo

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
    # Restore the current theme among several choices. At 17px type and
    # a narrow width, it should be on screen without previewing its neighbour.
    root.appearance()
    QTest.qWait(450)
    assert root.property("themeIndex") == 1 and root.highlighted()
    assert root.property("themeColumns") == 2
    assert root.property("previews") == 2
    QTest.keyClick(view, Qt.Key_Left)
    QTest.qWait(450)
    assert root.property("preview") == "other"
    # Park on the first card, arrow to the second and move back within the old
    # half-second dead period. A real move in the same card should count.
    QTest.mouseMove(view, QPoint(60, 50))
    QTest.mouseMove(view, QPoint(65, 50))
    QTest.keyClick(view, Qt.Key_Right)
    QTest.qWait(40)
    assert root.property("themeIndex") == 1
    QTest.mouseMove(view, QPoint(75, 50))
    QTest.qWait(40)
    assert root.property("themeIndex") == 0
    # Leave before the dwell timer expires and reopen the same model.
    # The old hover must neither preview in the background nor win on return.
    previews = root.property("previews")
    root.setProperty("mode", 0)
    QTest.qWait(450)
    root.setProperty("mode", 1)
    QTest.qWait(450)
    assert root.property("themeIndex") == 1 and root.highlighted()
    assert root.property("previews") == previews
    root.setProperty("mode", 2)
    QTest.qWait(250)
    QTest.mouseMove(view, QPoint(35, 40))
    QTest.mouseMove(view, QPoint(45, 40))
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


def check_ask(folder):
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(folder))
    engine.load(QUrl.fromLocalFile(str(folder / "AskTest.qml")))
    window, = engine.rootObjects()
    window.requestActivate()
    records = [
        {"id": "first", "request": "Remove KDE Connect"},
        {"id": "first", "ran": "takumi phone status", "status": 0},
        {"id": "first", "said": "No phones paired."},
        {"id": "second", "request": "Which apps are running?"},
        {"id": "second", "said": "People is open."},
    ]
    transcript = "\n".join(json.dumps(row) for row in records)
    window.load(transcript, "{}", 13)
    # A window opens no wider than its screen, and the one here is a small one that is not there.
    window.resize(1366, 768)
    QTest.qWait(250)

    def find(item, name, role="accessibleName"):
        if not item.isVisible():
            return
        if item.property(role) == name:
            return item.mapRectToScene(item.boundingRect())
        for child in item.childItems():
            rect = find(child, name, role)
            if rect is not None:
                return rect

    def click(name):
        rect = find(window.contentItem(), name)
        assert rect and window.contentItem().boundingRect().contains(rect), (name, rect)
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, rect.center().toPoint())
        QTest.qWait(100)

    def key(code, modifiers=Qt.NoModifier):
        QTest.keyClick(window, code, modifiers)
        QTest.qWait(70)

    # A software layer can leave the whole conversation blank at 2× while
    # item geometry and keyboard commands still work. Check actual text ink.
    answer = find(window.contentItem(), "No phones paired.", "text")
    assert answer and window.contentItem().boundingRect().contains(answer)
    image = window.grabWindow()
    scale = image.width() / window.width()
    assert any(image.pixelColor(x, y).lightness() > 125
               for y in range(round(answer.top() * scale), round(answer.bottom() * scale))
               for x in range(round(answer.left() * scale), round(answer.right() * scale))), "Invisible Ask answer"
    assert window.property("historyOpen")
    click("Earlier")
    assert not window.property("historyOpen")
    # The stand-in delays Process.started indefinitely. A quick tap must
    # preserve the recording and Escape must withdraw it before startup.
    mic = find(window.contentItem(), "Hold to talk").center().toPoint()
    image = window.grabWindow()
    assert any(image.pixelColor(x, y).lightness() > 100
               for y in range(round((mic.y() - 8) * scale), round((mic.y() + 8) * scale))
               for x in range(round((mic.x() - 8) * scale), round((mic.x() + 8) * scale))), "Invisible microphone"
    QTest.mouseClick(window, Qt.RightButton, Qt.NoModifier, mic)
    assert not window.property("recording")
    QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, mic)
    assert window.property("recording") == "listening" and window.property("queued") == "until-quiet\n"
    assert find(window.contentItem(), "Hold to talk").center().toPoint() == mic
    QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, mic)
    assert window.property("recording") == "writing" and window.property("queued") == "stop\n"
    key(Qt.Key_Escape)
    assert not window.property("recording") and not window.property("queued")
    window.searchHistory()
    key(Qt.Key_K)
    key(Qt.Key_Return)
    assert window.property("selectedId") == "first"
    click("Copy")
    assert QGuiApplication.clipboard().text() == "No phones paired."

    # Selecting a suggestion prepares an editable draft. A menu opened over
    # that draft offers navigation instead, preserving every typed character.
    click("More actions")
    key(Qt.Key_Return)
    assert window.activeFocusItem().property("text") == "Which apps are running?"
    key(Qt.Key_Space, Qt.ControlModifier)
    key(Qt.Key_Down)
    key(Qt.Key_Return)
    assert window.property("destination") == "models"
    key(Qt.Key_A, Qt.ControlModifier)
    key(Qt.Key_Backspace)
    click("Edit request")
    key(Qt.Key_Exclam)
    draft = "Remove KDE Connect!"
    assert window.activeFocusItem().property("text") == draft

    # Reading width constrains both the conversation and the composer. A
    # narrower window must still fit either selection without losing a draft.
    assert window.property("measure") == 740
    click("Ask preferences")
    key(Qt.Key_Left)
    assert window.property("measure") == 560
    click("Conversation width · Wide")
    assert window.property("measure") == 940
    click("Motion · Reduced")
    assert window.property("reduced")
    window.systemMotion(True)
    click("Motion · System")
    assert window.property("reduced")
    window.systemMotion(False)
    assert not window.property("reduced")
    click("Motion · Reduced")
    key(Qt.Key_Escape)
    assert not window.property("inPreferences")
    assert window.activeFocusItem().property("text") == draft

    window.load(transcript, "{}", 17)
    window.resize(392, 660)
    QTest.qWait(150)
    assert 0 < window.property("measure") < window.width()
    key(Qt.Key_Comma, Qt.ControlModifier)
    assert window.property("inPreferences")
    click("Done")
    assert window.activeFocusItem().property("text") == draft
    click("Earlier")
    click("Delete · Remove KDE Connect")
    assert find(window.contentItem(), "Delete")
    key(Qt.Key_Escape)
    assert not find(window.contentItem(), "Delete")
    click("Clear history")
    assert find(window.contentItem(), "Delete all")
    click("Cancel")
    assert find(window.contentItem(), "Delete · Remove KDE Connect")
    key(Qt.Key_K)
    key(Qt.Key_Escape)
    assert window.property("historyOpen")
    key(Qt.Key_Escape)
    assert not window.property("historyOpen")
    assert window.activeFocusItem().property("text") == draft
    # Deleting a different conversation used to leave the drawer open
    # while moving keyboard focus to the disabled composer.
    window.searchHistory()
    click("Delete · Which apps are running")
    window.deleted("second")
    QTest.qWait(100)
    assert not window.property("historyOpen")
    assert window.activeFocusItem().property("text") == draft
    key(Qt.Key_A, Qt.ControlModifier)
    key(Qt.Key_Backspace)
    window.missingSpeechModel()
    QTest.qWait(100)
    click("Set up dictation")
    assert window.property("destination") == "takumi voice setup"
    assert not find(window.contentItem(), "Set up dictation")
    click("Edit request")
    key(Qt.Key_Exclam)
    assert window.activeFocusItem().property("text") == draft

    # An incoming decision must surface even while the search drawer owns
    # focus. Wait out the initial guard to test deliberate approval separately.
    window.searchHistory()
    key(Qt.Key_K)
    window.approval()
    QTest.qWait(700)
    assert not window.property("historyOpen")
    approve = find(window.contentItem(), "Approve")
    assert approve and window.contentItem().boundingRect().contains(approve)
    key(Qt.Key_Return)
    assert window.property("waiting")
    key(Qt.Key_Escape)
    assert window.property("declined") and not window.property("waiting")
    assert window.activeFocusItem().property("text") == draft
    window.close()
    # A second engine reads the saved choices from the isolated test folder.
    QTest.qWait(650)
    saved = (folder / "test-ask.ini").read_text()
    assert "readingWidth=wide" in saved and "reduced=true" in saved
    fresh = QQmlApplicationEngine()
    fresh.addImportPath(str(folder))
    fresh.load(QUrl.fromLocalFile(str(folder / "AskTest.qml")))
    window, = fresh.rootObjects()
    window.requestActivate()
    window.load(transcript, "{}", 13)
    window.resize(1366, 768)   # as above: it opened no wider than the pretend screen
    QTest.qWait(150)
    assert window.property("measure") == 940 and window.property("reduced")
    click("Ask preferences")
    window.approval()
    QTest.qWait(150)
    assert not window.property("inPreferences") and window.property("waiting")
    key(Qt.Key_Comma, Qt.ControlModifier)
    assert not window.property("inPreferences") and window.property("waiting")
    key(Qt.Key_Escape)
    assert window.property("declined")
    window.close()
    print("Ask preferences, search, copy, composer actions, draft and approval cancellation passed")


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
    assert root.downloaded()
    view.close()
    print("Files feedback, two-line tile sizes and keyboard selection passed")


def check_chooser(folder):
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    view.setSource(QUrl.fromLocalFile(str(folder / "ChooserTest.qml")))
    root = view.rootObject()
    assert root, view.errors()
    view.show()
    view.requestActivate()
    QTest.qWait(100)
    QTest.keyClick(view, Qt.Key_Return)
    assert root.property("confirming") and not root.property("response")
    QTest.keyClick(view, Qt.Key_Escape)
    assert not root.property("confirming") and not root.property("response")
    root.narrow()
    QTest.qWait(100)
    QTest.keyClick(view, Qt.Key_A, Qt.ControlModifier)
    QTest.keyClick(view, Qt.Key_X)
    QTest.keyClick(view, Qt.Key_Return)
    answer = json.loads(root.property("response"))
    assert answer == dict(folder="/Downloads", name="x", filter=0, replace=False)
    # Run the same folder reader as the watcher. Globs are case-sensitive.
    uploads = folder / "Uploads"
    uploads.mkdir()
    (uploads / "Subfolder").mkdir()
    for name in ("Light.JPG", "Report.pdf", "Upper.PDF", "notes.txt", "tablet.bin"):
        (uploads / name).touch()
    rules = [[[1, "image/*"]], [[0, "*.pdf"], [1, "text/plain"]], [[0, "*"]]]
    listing = subprocess.check_output(["bin/takumi", "files", "list", str(uploads)],
                                      env=dict(os.environ, TAKUMI_CHOOSER_RULES=json.dumps(rules)), text=True)
    root.upload(listing)
    QTest.qWait(80)
    assert root.property("visibleNames") == "Subfolder|notes.txt|Report.pdf", root.property("visibleNames")
    def types():
        QTest.keyClick(view, Qt.Key_Down, Qt.AltModifier)
        QTest.qWait(40)
    types()
    QTest.keyClick(view, Qt.Key_Up)
    QTest.keyClick(view, Qt.Key_Escape)
    assert root.property("selectedFormat") == 1 and not root.property("response")
    types()
    QTest.keyClick(view, Qt.Key_Up)
    QTest.keyClick(view, Qt.Key_Return)
    assert root.property("visibleNames") == "Subfolder|Light.JPG"
    QTest.keyClick(view, Qt.Key_Down)
    assert not root.property("valid")
    QTest.keyClick(view, Qt.Key_Down)
    assert root.property("valid")
    types()
    QTest.keyClick(view, Qt.Key_Down)
    QTest.keyClick(view, Qt.Key_Return)
    assert root.property("selectedFormat") == 1 and not root.property("valid")
    QTest.keyClick(view, Qt.Key_Down)
    QTest.keyClick(view, Qt.Key_Down)
    QTest.keyClick(view, Qt.Key_Return)
    assert json.loads(root.property("response")) == dict(folder=str(uploads), name="notes.txt", filter=1, replace=False)
    # Several files: Shift+Down a run, Space takes one back, Ctrl+A every file (never a folder), Enter opens them.
    root.several()
    QTest.qWait(80)
    for key, mods in ((Qt.Key_Down, Qt.NoModifier), (Qt.Key_Down, Qt.NoModifier), (Qt.Key_Down, Qt.ShiftModifier),
                      (Qt.Key_Down, Qt.ShiftModifier)):
        QTest.keyClick(view, key, mods)
    assert root.property("markedNames") == "a.png|b.pdf|c.mp4", root.property("markedNames")
    assert root.property("acceptText") == "Open 3 files", root.property("acceptText")
    QTest.keyClick(view, Qt.Key_Space)
    assert root.property("markedNames") == "a.png|b.pdf", root.property("markedNames")
    QTest.keyClick(view, Qt.Key_Return)
    answer = json.loads(root.property("response"))
    assert answer["names"] == ["a.png", "b.pdf"] and answer["folder"] == "/Pictures", answer
    root.several()
    QTest.qWait(80)
    QTest.keyClick(view, Qt.Key_Down)
    QTest.keyClick(view, Qt.Key_A, Qt.ControlModifier)
    assert root.property("markedNames") == "a.png|b.pdf|c.mp4", root.property("markedNames")
    QTest.keyClick(view, Qt.Key_Return)
    assert json.loads(root.property("response"))["names"] == ["a.png", "b.pdf", "c.mp4"]
    root.several()
    QTest.qWait(80)
    # The narrow chooser can leave an unrelated folder without climbing to the filesystem root.
    def shortcuts(item):
        if not item.isVisible():
            return
        name = item.property("accessibleName")
        if name in ("Home", "Downloads"):
            yield name, item.mapRectToScene(item.boundingRect())
        for child in item.childItems():
            yield from shortcuts(child)

    root.setProperty("response", "")
    for name in ("Home", "Downloads"):
        target = dict(shortcuts(root))[name]
        assert 0 <= target.left() < target.right() <= root.width()
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, target.center().toPoint())
        QTest.qWait(50)
        assert root.property("folder") == "/" + name
        assert not root.property("response") and not root.property("markedNames")
    view.close()
    print("Files chooser confirmation, Escape, keyboard save, MIME and glob changes, filtered upload and several files passed")


if __name__ == "__main__":
    app = QGuiApplication([])
    with TemporaryDirectory() as temp:
        stage(Path(temp))
        if "--ask-only" not in sys.argv:
            check_scroller(Path(temp))
            check(Path(temp))
            check_window(Path(temp))
            check_files(Path(temp))
            check_chooser(Path(temp))
        check_ask(Path(temp))
