"""Exercise the click-through Hands overlay at its real size with offscreen Qt."""
import json
import os
from pathlib import Path
from shutil import copyfile, copytree
from tempfile import TemporaryDirectory

from selection import QGuiApplication, QQuickView, QTest, QUrl, standins


def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)


os.environ.setdefault("QT_SCALE_FACTOR", "2")
app = QGuiApplication([])
with TemporaryDirectory() as tmp:
    root = Path(tmp)
    for name in ("Look", "Parts"):
        copytree(Path("shell") / name, root / name)
    (root / "Hands").mkdir()
    copyfile("shell/Hands/Drawing.qml", root / "Hands/Drawing.qml")
    standins.write(root)
    fixture = root / "Guide.qml"
    fixture.write_text("""import QtQuick
import "Hands"
import "Look"
import "Look/Horizon.js" as H
Drawing {
    width: 340; height: 310
    function frame(data, top) {
        Style.fontBase = 17
        Style.coreTop = top
        items = JSON.parse(data)
    }
    function reduce() { Style.reduceMotion = true; }
    function contrast(role, backdrop) {
        Theme.solid = false
        Theme.highContrast = false
        if (role === "red") {
            Theme.surface = "#32302f"
            Theme.foreground = "#ebdbb2"
            Theme.dangerText = "#f76c52"
        } else {
            Theme.surface = "#e7eef5"
            Theme.foreground = "#1f2a36"
            Theme.accentText = "#2c6eb2"
        }
        const ink = colorFor(role)
        const bg = Qt.tint(backdrop, ground)
        return H.contrast(H.light(ink.r, ink.g, ink.b), H.light(bg.r, bg.g, bg.b))
    }
}""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    view.setSource(QUrl.fromLocalFile(str(fixture)))
    drawing = view.rootObject()
    assert drawing, view.errors()
    view.show()

    def show(items, top=False):
        drawing.frame(json.dumps(items), top)
        QTest.qWait(350)
        assert not view.grabWindow().isNull()
        found = {}
        for item in descendants(drawing):
            if not item.isVisible() or not item.property("text"):
                continue
            rect = item.mapRectToScene(item.boundingRect())
            assert rect.left() >= 0 and rect.right() <= drawing.width(), rect
            assert rect.top() >= drawing.property("topEdge") and rect.bottom() <= drawing.property("bottomEdge"), rect
            found[item.property("text")] = rect
        return found

    # The same guide follows a new target without covering the next click.
    hint = "Select the headphones"
    for top, x, y in [(False, 20, 60), (True, 320, 245)]:
        bounds = show([dict(id="w", kind="words", text=hint),
                       dict(id="t", kind="ring", x=x, y=y, r=28)], top)[hint]
        assert bounds.bottom() < y - 28 if top else bounds.top() > y + 28

    # A guide that is removed from the live data must stay attached to
    # its last target until it fades out, even with a short viewport.
    show([dict(id="w", kind="words", text="Select Bold to emphasize the highlighted words."),
          dict(id="t", kind="ring", x=170, y=100, rx=69, ry=27)])
    guide = next(item for item in descendants(drawing) if item.property("byCore"))
    assert guide.property("size") < guide.property("requestedSize")
    before = (guide.x(), guide.y(), guide.width(), guide.height())
    drawing.frame("[]", False)
    assert guide.opacity() > 0
    assert before == (guide.x(), guide.y(), guide.width(), guide.height())

    name = "file_without_breaks_" * 6
    assert name in show([dict(id="label", kind="label", text=name, x=4, y=4)])
    steps = [dict(text=f"Step {i}", done=i < 10) for i in range(12)]
    visible = show([dict(id="list", kind="list", title="Check sound", rows=steps)])
    assert "Step 10" in visible and "10 / 12" in visible, visible

    # The tick can disappear when rendered in a separate software layer.
    tick = next(item for item in descendants(drawing) if item.property("name") == "check" and item.opacity() > .9)
    frame = view.grabWindow()
    region = tick.mapRectToScene(tick.boundingRect()).adjusted(2, 2, -2, -2)
    scale = frame.width() / drawing.width()
    assert any(frame.pixelColor(x, y).lightnessF() < 0.25
               for x in range(round(region.left() * scale), round(region.right() * scale))
               for y in range(round(region.top() * scale), round(region.bottom() * scale)))

    # A moving pointer must not indefinitely postpone retiring a dismissed card.
    drawing.reduce()
    for x in range(30):
        drawing.frame(json.dumps([dict(id="p", kind="pointer", x=x, y=30)]), False)
        if x == 5:
            pointer = next(item for item in descendants(drawing) if item.property("tx") is not None)
            assert not pointer.isVisible()
        QTest.qWait(20)
    assert not any(item.property("text") == "Check sound" for item in descendants(drawing))
    QTest.qWait(210)
    assert pointer.isVisible() and pointer.x() == 29
    show([])
    assert not drawing.property("busy")
    # Gruvbox at dusk over white and Yuki by day over black: the
    # palette's solid-surface colours alone fall below the threshold.
    assert drawing.contrast("red", "#ffffff") >= 4.5
    assert drawing.contrast("accent", "#000000") >= 4.5
    view.close()
    print("Hands keeps instructions and current steps on screen, leaves targets clear and retires old cards")
