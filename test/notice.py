"""Render the actual Core notice with an isolated message source and no desktop session."""
from pathlib import Path
from shutil import copyfile
from tempfile import TemporaryDirectory

from selection import QGuiApplication, QQuickView, QTest, Qt, QUrl, stage
from PySide6.QtCore import QPoint
from PySide6.QtQuick import QQuickItem


def buttons(item):
    for child in item.childItems():
        if child.isVisible():
            if child.metaObject().indexOfSignal("activated()") >= 0:
                yield child
            yield from buttons(child)


def run(path):
    stage(path)
    (path / "Quickshell/Quickshell.qml").write_text(
        'pragma Singleton\nimport QtQuick\nQtObject { function env(s) { return "" } function execDetached(a) {} }')

    for name in ("Notice.qml", "NoticeChip.qml", "CodeChip.qml", "CodeDigits.qml", "Beside.qml", "Segment.qml"):
        copyfile(Path("shell/Core") / name, path / "Core" / name)
    (path / "Case.qml").write_text("""import QtQuick
import "Look"
import "Core"
Rectangle {
    id: source
    width: 390
    height: 360
    color: Theme.background
    property string noticeIcon: "bell"
    property string noticeTitle: "Numéro de vérification de votre compte personnel"
    property string noticeDetail: "Choisissez une option pour continuer"
    property var noticeSource: ({body: "https://example.org"})
    property var noticeActions: [
        {id: "read", text: "Marquer comme déjà lu"},
        {id: "keep", text: "Ajouter à mes favoris"},
        {id: "later", text: "Me le rappeler plus tard"}
    ]
    property int noticeGroup: 3
    property int noticeTimes: 2
    property int noticeMore: 4
    property int noticeValue: -1
    property int noticeSerial: 0
    property bool noticeThumb: false
    property string noticeImage: ""
    property string noticeCode: "482913"
    property double noticeCodeAt: Date.now()
    property string codeCopied: ""
    property string result: ""
    property bool held: false
    function plain(s) { return s; }
    function activateNotice() { result = "default"; }
    function dismissNotice() { result = "dismiss"; }
    function invokeNoticeAction(id) { result = id; }
    function nextNotice() { result = "next"; }
    function copyCode() { result = "copy"; }
    function holdNotice(v) { held = v; }
    function look(t, base) { Theme.apply(t, false); Style.fontBase = base; }
    function simple() {
        noticeSource = null; noticeIcon = "vol"; noticeTitle = "Volume"; noticeDetail = "";
        noticeTimes = 1; noticeValue = 94; noticeActions = [];
        noticeMore = 0; noticeCode = ""; noticeGroup = 1;
    }
    readonly property int normal: Style.coreHeight
    readonly property int limit: width - Style.gap * 2
    Rectangle {
        anchors.centerIn: parent
        width: card.implicitWidth
        height: card.implicitHeight
        radius: Style.coreRadius
        color: Theme.surface
        Notice { id: card; objectName: "card"; core: source }
    }
}
""")
    view = QQuickView()
    view.engine().addImportPath(str(path))
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(path / "Case.qml")))
    root = view.rootObject()
    assert root, view.errors()
    card = root.findChild(QQuickItem, "card")
    view.show()
    for theme, size, width in (("ion", 13, 390), ("kiln", 17, 320), ("ion", 13, 1600)):
        view.resize(width, 450)
        root.look(Path(f"themes/{theme}/theme.toml").read_text(), size)
        QTest.qWait(150)
        assert card.width() <= root.property("limit"), (width, card.width())
        assert card.height() <= root.height()
        if width < 400:
            assert card.height() > root.property("normal")
            card.setVisible(False)
            QTest.qWait(50)
            card.setVisible(True)
            QTest.qWait(100)
            assert card.width() <= root.property("limit")
        choices = list(buttons(card))
        assert len(choices) == 6
        for chip, result in zip(choices, ("copy", "read", "keep", "later", "dismiss", "next")):
            pos = chip.mapToItem(card, QPoint())
            assert 0 <= pos.x() and pos.x() + chip.width() <= card.width()
            assert 0 <= pos.y() and pos.y() + chip.height() <= card.height()
            p = chip.mapToScene(chip.boundingRect().center()).toPoint()
            p.setY(round(chip.mapToScene(QPoint()).y() + chip.height()) - 1)
            QTest.mouseMove(view, p)
            QTest.qWait(25)
            assert root.property("held")
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, p)
            assert root.property("result") == result, (result, root.property("result"))
        p = choices[1].mapToScene(choices[1].boundingRect().center()).toPoint()
        root.setProperty("result", "")
        QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, p)
        root.setProperty("noticeSerial", root.property("noticeSerial") + 1)
        QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, p)
        assert root.property("result") == ""
    # Pressing the message itself and releasing over the next one must not
    # trigger the new message's default action.
    p = card.mapToScene(QPoint(22, 24)).toPoint()
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, p)
    root.setProperty("noticeSerial", root.property("noticeSerial") + 1)
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, p)
    assert not root.property("result")
    QTest.mouseClick(view, Qt.RightButton, Qt.NoModifier, p)
    assert root.property("result") == "dismiss"
    # Flicked away: a drag sideways carries it and fades it; let go short of a third
    # of its width and it settles back, untouched; past it, it is put away. Neither
    # drag is a press on the notice.
    def drag(dx):
        root.setProperty("result", "")
        start = card.mapToScene(QPoint(22, 24)).toPoint()
        QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, start)
        for step in range(1, 11):
            QTest.mouseMove(view, start + QPoint(round(dx * step / 10), 0))
            QTest.qWait(30)
        moved = (card.property("flick"), card.property("fade"))
        QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, start + QPoint(dx, 0))
        QTest.qWait(400)
        return moved
    moved, faded = drag(40)
    assert moved > 20 and faded < 1, (moved, faded)
    assert root.property("result") == "" and card.property("flick") == 0, (root.property("result"), card.property("flick"))
    drag(-round(card.width() * 0.6))
    assert root.property("result") == "dismiss", root.property("result")
    assert card.property("flick") == 0
    view.resize(320, 200)
    root.simple()
    QTest.qWait(150)
    assert card.height() == root.property("normal")
    assert card.width() <= root.property("limit")
    assert not list(buttons(card))
    view.close()
    print("Notice layout, action targets, replacement cancellation and volume passed")


if __name__ == "__main__":
    app = QGuiApplication([])
    with TemporaryDirectory() as folder:
        run(Path(folder))
