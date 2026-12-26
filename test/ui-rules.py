#!/usr/bin/env python3
"""Rules every screen keeps (test/qml), read from the QML itself. Each one was once broken somewhere and seen on the
running desktop; docs/shell.md says why."""
import re, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from qmltext import blank, files, things

bad = {}
def say(rule, f, line, what): bad.setdefault(rule, []).append(f"{f}:{line}: {what}")

WORDS = ("Label", "Text", "Centred", "TextInput", "TextEdit")
# Where a line is typed without Parts/TypeBox.qml, each for a reason of its own: the Core's three and Hands' row, the reply to a
# message, the setup screens' large field, Kata's multiline description, Ask's and Notes' pages, the Calculator's line, a name edited in its place, Grid's line, the unseen one under the Lock's dots, and the Guide's words, where nothing is typed: only a TextEdit says where a letter stands.
TYPED = {"shell/Parts/TypeBox.qml", "shell/Parts/LockFace.qml", "shell/apps/Kata/Description.qml", "shell/Core/Approval.qml", "shell/Core/HandsFace.qml", "shell/Core/Messages.qml", "shell/Core/Open.qml", "shell/Setup/Field.qml",
         "shell/apps/Ask/Composer.qml", "shell/apps/Ask/RunView.qml", "shell/apps/Calc/CalcPage.qml", "shell/apps/Files/Rename.qml",
         "shell/apps/People/NoteField.qml", "shell/apps/Notes/NotesPage.qml", "shell/apps/Sketch/Writing.qml", "shell/apps/Grid/Cells.qml", "shell/apps/Guide/Prose.qml"}
# Views that hold nothing the keyboard goes to: the text about to be pasted, the Calculator's keypads and Grid's cells (their line keeps the keys).
STILL = {"shell/apps/Terminal/PasteCheck.qml", "shell/apps/Calc/CalcPage.qml", "shell/apps/Grid/Cells.qml"}
# What moves with two fingers and is not a page: a message flicked away, the drawing board.
SCROLLS = {"shell/Parts/Travel.qml", "shell/Core/Notice.qml", "shell/apps/Sketch/Board.qml"}
MUTED = {"shell/Sky/SkyCanvas.qml", "shell/apps/Calendar/Sizes.qml"}     # the sky's paint, a calendar's own colour

# Decimals no one reads as words: the paths a line is drawn along, and the Calculator, whose numbers are typed with a point.
POINTS = {"shell/Look/Words.qml", "shell/Core/BatteryHistory.qml", "shell/Core/Fingerprint.qml", "shell/apps/Health/Trend.qml", "shell/apps/Calc/Graph.qml"}

SIGNS = {"shell/Core/Quick.qml"}      # a percent handed to a command
# Pages that travel and bring what is chosen into sight themselves: the calendar's grids, Radio's list, a note being written.
OWN_WAY = {"shell/apps/Calendar/YearGrid.qml", "shell/apps/Calendar/WeekGrid.qml", "shell/apps/Radio/RadioPage.qml", "shell/apps/Notes/NotesPage.qml", "shell/Parts/Scroller.qml"}

for f in sorted(p for p in Path("shell").rglob("*") if p.suffix in (".qml", ".js")):
    for n, line in enumerate(f.read_text(encoding="utf-8").split("\n"), 1):
        if re.search(r"\bnew Weak(Map|Set)\b", line): say("weak", f, n, "Qt 6.12's weak maps bring the shell down once what they knew is gone: keep it on the thing itself")

for f in files():
    name, raw = str(f), f.read_text(encoding="utf-8")
    text = blank(raw); here = things(raw)
    lines = lambda rx: ((text.count("\n", 0, m.start()) + 1, m) for m in re.finditer(rx, text))

    if f.parent in (Path("shell"), Path("shell/apps")) and not re.search(r"(?m)^//@ pragma NativeTextRendering$", raw):
        say("text", f, 1, "no //@ pragma NativeTextRendering: its words are drawn another way than every other window's")
    if name not in TYPED:
        for n, m in lines(r"(?<!\w)(TextInput|TextEdit)\s*\{"): say("field", f, n, f"a {m[1]} of its own: Parts/TypeBox.qml is the line every page types on")
    for n, m in lines(r"\bselectionColor:\s*Theme\.accentTint\((?!Style\.fillSelection\))"): say("caret", f, n, "words chosen in a field are at Style.fillSelection of the accent, everywhere")
    if name not in SCROLLS:
        for n, m in lines(r"\bpixelDelta\b"): say("scroll", f, n, "scrolls by itself: Parts/Travel.qml moves a page for the wheel, the touchpad and a finger")
    if name not in MUTED:
        for n, m in lines(r"\bTheme\.muted\b"): say("ink", f, n, "Theme.muted is not a text colour: the foreground at Style.textDim is")
    for n, m in lines(r"enabled\s*\?\s*1\s*:\s*0?\.\d+"): say("off", f, n, "what is off is at Style.textFaint, everywhere")
    for n, m in lines(r"\bwithAlpha\(\s*\w+\.(strokeStyle|fillStyle)\b"): say("canvas", f, n, "a canvas hands its colour back as text, which has no red, green or blue: every fill comes out black. Name the colour first")
    if name not in POINTS:
        for n, m in lines(r"\.(toFixed|toPrecision)\(|\btoLocaleString\(\s*Qt\.locale\(\)"): say("figure", f, n, "a number written by hand has a point in every language: Words.figure, Words.count and Words.size know better")
    if name not in SIGNS:
        for m in re.finditer(r'\+\s*"%["· ]', raw): say("figure", f, raw.count("\n", 0, m.start()) + 1, "a percent joined on by hand: French and German set it apart, and Words.percent knows")
    window = name.startswith(("shell/apps/", "shell/Parts/"))
    if window and name != "shell/Parts/Follow.qml":
        for n, m in lines(r"\bpositionViewAtIndex\([^()]*(\([^()]*\)[^()]*)*(List|Grid)View\.Contain\)"): say("follow", f, n, "it stops at the very edge, half under the soft end: Follow's row(index) brings a row clear of it")
    if window and name != "shell/Parts/Fades.qml":
        for n, m in lines(r"\bEdgeShade\s*\{"): say("ends", f, n, "Parts/Fades.qml draws a page's soft ends, every page's the same")
    for m in re.finditer(r'"[^"\n]*  ·  [^"\n]*"', raw): say("dot", f, raw.count("\n", 0, m.start()) + 1, 'a separator is " · ", one space at each side')

    rounded = set()
    for o in here:
        color = o["color"]
        if o.kind in WORDS and re.search(r"\bTheme\.(danger|waiting)\b", color):
            say("ink", f, o.set["color"][0], "words in red or amber are Theme.dangerText and Theme.waitingText: the fill's own colour is too faint to read")
        # Lines cut short after a few (a name on a tile) end in an ellipsis and stay as they are.
        if o.kind in ("Label", "Text") and name != "shell/Parts/Centred.qml" and re.fullmatch(r"Text\.AlignHCenter", o["horizontalAlignment"]) \
                and re.search(r"Text\.(Wrap|WordWrap)", o["wrapMode"]) and "maximumLineCount" not in o.set:
            say("centred", f, o.line, "a paragraph in the middle of a page is a Centred: a Label leaves one word on its last line")
        if o.kind == "MouseArea" and "RightButton" in o["acceptedButtons"] and name not in ("shell/Parts/PressArea.qml", "shell/Parts/Pressable.qml", "shell/Core/Notice.qml") \
                and "onPressAndHold" not in o.set and "onAsked" not in o.set:
            say("finger", f, o.line, "only a right button asks here: a PressArea also hears a finger held still")
        if o.kind in ("TextInput", "TextEdit") and o["readOnly"] != "true" and not o["cursorDelegate"].startswith("Caret"):
            say("caret", f, o.line, "its caret is the system's, thin and blinking: cursorDelegate: Caret {} is every field's")
        if o.kind == "Flickable" and name not in STILL and not any(x.kind == "Follow" and x["view"] == o["id"] for x in here):
            say("follow", f, o.line, "Tab can reach a button that is out of sight here and nothing moves: Follow { view: … } brings it in")
        if o.kind == "Travel" and name not in OWN_WAY and not any(x.kind == "Follow" and x.inside is o.inside for x in here):
            say("follow", f, o.line, "Tab can reach a button that is out of sight here and nothing moves: Follow { inside: …; at: …; room: … } brings it in")
        # A page or a list that goes on says so at its edge: cut through a row, it looks like the end.
        if window and "// ends: " not in raw.split("\n")[o.line - 1] and (
                o.kind in ("Flickable", "ListView", "GridView") and not any(x.kind == "Fades" and x["view"] == o["id"] for x in here)
                or o.kind == "Travel" and not any(x.kind == "Fades" and x.inside is o.inside for x in here)):
            say("ends", f, o.line, "it ends on a hard cut while there is more: Fades { view: … } is its soft end, or // ends: says what else shows it goes on")
        # What an app draws to be pressed is reached with Tab too, or a word beside it says which keys do the same.
        if o.kind == "Pressable" and name.startswith("shell/apps/") and "keyboard" not in o.set and "activeFocusOnTab" not in o.set \
                and "// keys: " not in raw.split("\n")[o.line - 1]:
            say("keys", f, o.line, "only a pointer reaches this: keyboard: true makes it a Tab stop, or // keys: says which keys do the same")
        if o.kind == "ClippingRectangle" and o["id"]: rounded.add(o["id"])
    for o in here:
        if o["parent"] in rounded: say("curve", f, o.set["parent"][0], f"put on a ClippingRectangle by hand it is not cut to the curve: its place is {o['parent']}.contentItem")

    # The room an open panel has comes from the Core, which knows the screen: Style's own number is only what it asks for.
    if name.startswith("shell/Core/") and name not in ("shell/Core/Core.qml", "shell/Core/WindowMenu.qml"):
        for n, m in lines(r"\bStyle\.coreSurface\b"):
            if not re.search(r"property int most:\s*$", text[:m.start()][-40:]): say("room", f, n, "a panel is as tall as its `most`, which the Core gives it: Style.coreSurface can be more than the screen has")

    # Text size, fonts, the clock and the colours are there before the first frame, or every window opens in the default ones.
    if name in ("shell/Look/Style.qml", "shell/Look/Theme.qml"):
        for o in here:
            if o.kind == "FileView" and o["blockLoading"] == "true" and o["Component.onCompleted"] != "text()":
                say("first", f, o.line, "blockLoading alone reads it after the first frame: ask for it at once, Component.onCompleted: text()")

for rule in bad:
    for line in bad[rule]: print(line)
sys.exit(1 if bad else 0)
