// Blurring faces and numbers in a screenshot, asked before anything is saved. takumi studio blur find names the
// parts (faces when the face finder is installed; numbers, email addresses and card numbers from the words), and
// each shows hidden exactly as it will be saved. A press turns one off or on; dragging over the picture hides
// anything else. Saving writes "<name> (blurred).png" beside the picture, which is never changed.
import QtQuick
import "../Look/Local.js" as Local
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

Item {
    id: sheet
    property var library
    property string path: ""
    property bool finding: false
    property bool facesLooked: true
    property bool wordsLooked: true
    property string hidden: ""
    property string failed: ""   // why takumi studio blur find could not look (ImageMagick missing, not a picture)
    property int hot: -1
    readonly property ListModel regions: ListModel {}
    property int hidingCount: 0
    signal done()

    function count() { let n = 0; for (let i = 0; i < regions.count; i++) if (regions.get(i).hiding) n++; hidingCount = n; }
    function start(p) {
        path = p; regions.clear(); hidden = ""; hot = -1; hidingCount = 0;
        look();
        previewer.command = ["takumi", "studio", "blur", "preview", p];
        previewer.running = true;
    }
    function look() {
        finding = true; failed = "";
        for (let i = regions.count - 1; i >= 0; i--) if (regions.get(i).kind !== "yours") regions.remove(i);
        finder.command = ["takumi", "studio", "blur", "find", path];
        finder.running = true;
    }
    function toggle(i) { if (i >= 0 && i < regions.count) { regions.setProperty(i, "hiding", !regions.get(i).hiding); count(); } }
    function word(kind) {
        return { face: Words.tr("Face"), number: Words.tr("Number"), email: Words.tr("Email address"), card: Words.tr("Card number"),
                 yours: Words.tr("Your box") }[kind] ?? Words.tr("Part");
    }
    function summary() {
        if (finding) return Words.tr("Looking for faces and numbers…");
        if (failed) return failed;
        const n = {};
        for (let i = 0; i < regions.count; i++) { const k = regions.get(i).kind; n[k] = (n[k] ?? 0) + 1; }
        const counted = {
            face: c => Words.n(c, "{n} face", "{n} faces"),
            number: c => Words.n(c, "{n} number", "{n} numbers"),
            card: c => Words.n(c, "{n} card number", "{n} card numbers"),
            email: c => Words.n(c, "{n} email address", "{n} email addresses"),
            yours: c => Words.n(c, "{n} box of yours", "{n} boxes of yours")
        };
        const said = ["face", "number", "card", "email", "yours"].filter(k => n[k]).map(k => counted[k](n[k]));
        if (!said.length) return Words.tr("Nothing found to hide. Drag over the picture to hide anything.");
        const list = said.length > 1 ? Words.tr("{list} and {last}", { list: said.slice(0, -1).join(", "), last: said[said.length - 1] }) : said[0];
        return Words.tr("Found {list}. Press one to leave it showing.", { list: list });
    }
    function save() {
        if (!hidingCount || library.busy) return;
        const boxes = [];
        for (let i = 0; i < regions.count; i++) {
            const r = regions.get(i);
            if (r.hiding) boxes.push([Math.round(r.rx), Math.round(r.ry), Math.max(1, Math.round(r.rw)), Math.max(1, Math.round(r.rh))].join(","));
        }
        library.run(Words.tr("Saving a blurred copy…"), ["takumi", "studio", "blur", "save", path].concat(boxes), (code, out, err) => {
            const got = out.filter(l => l.startsWith("/")).pop();
            if (code === 0 && got) {
                library.wanted = got;
                library.say(Words.tr("Saved a blurred copy beside the original. The original is unchanged"));
                library.refresh();
                sheet.done();
            } else library.say(library.told(code, out, err, Words.tr("The blurred copy could not be saved")), true);
        });
    }

    Process {
        id: finder
        property var lines: []
        property string why: ""
        onStarted: { lines = []; why = ""; }
        stdout: SplitParser { onRead: line => finder.lines.push(line) }
        stderr: SplitParser { onRead: line => { if (line.trim()) finder.why = line.trim(); } }
        onExited: (code, status) => {
            sheet.finding = false;
            // A look that could not be made is said, never shown as "nothing found".
            if (code !== 0) sheet.failed = finder.why ? Words.tr(finder.why) : Words.tr("The picture could not be looked at. Drag over it to hide anything.");
            for (const l of finder.lines) {
                const f = l.split("\t");
                if (f[0] === "#") {
                    if (f[1] === "faces") sheet.facesLooked = f[2] === "yes";
                    if (f[1] === "words") sheet.wordsLooked = f[2] === "yes";
                    continue;
                }
                if (f.length < 5) continue;
                sheet.regions.append({ kind: f[0], rx: Number(f[1]) || 0, ry: Number(f[2]) || 0, rw: Number(f[3]) || 1, rh: Number(f[4]) || 1,
                                       words: f[5] ?? "", hiding: true });
            }
            sheet.count();
        }
    }
    Process {
        id: previewer
        stdout: SplitParser { onRead: line => { if (line.startsWith("/")) sheet.hidden = line; } }
    }

    // --- The picture, with its parts ---

    Item {
        id: stage
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: side.left; rightMargin: Style.stepRegionWide }
        Image {
            id: photo
            anchors.fill: parent
            source: sheet.path ? Local.fileUrl(sheet.path) : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
            smooth: true
            mipmap: true
        }
        readonly property real k: photo.implicitWidth > 0 ? photo.paintedWidth / photo.implicitWidth : 1
        readonly property real ox: (width - photo.paintedWidth) / 2
        readonly property real oy: (height - photo.paintedHeight) / 2

        // Drag over the picture: a part of your own to hide.
        MouseArea {
            id: draw
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            property real sx: 0
            property real sy: 0
            property bool drawing: false
            onPressed: mouse => { sx = mouse.x; sy = mouse.y; drawing = true; band.x = sx; band.y = sy; band.width = 0; band.height = 0; }
            onPositionChanged: mouse => {
                if (!drawing) return;
                band.x = Math.min(sx, mouse.x); band.y = Math.min(sy, mouse.y);
                band.width = Math.abs(mouse.x - sx); band.height = Math.abs(mouse.y - sy);
            }
            onReleased: {
                drawing = false;
                if (band.width < Style.stepItem || band.height < Style.stepItem || stage.k <= 0) return;
                const x0 = Math.max(0, (band.x - stage.ox) / stage.k), y0 = Math.max(0, (band.y - stage.oy) / stage.k);
                const x1 = Math.min(photo.implicitWidth, (band.x + band.width - stage.ox) / stage.k);
                const y1 = Math.min(photo.implicitHeight, (band.y + band.height - stage.oy) / stage.k);
                if (x1 - x0 < 2 || y1 - y0 < 2) return;
                sheet.regions.append({ kind: "yours", rx: x0, ry: y0, rw: x1 - x0, rh: y1 - y0, words: "", hiding: true });
                sheet.count();
            }
        }
        Repeater {
            model: sheet.regions
            delegate: BlurBox {
                k: stage.k; ox: stage.ox; oy: stage.oy
                pw: photo.paintedWidth; ph: photo.paintedHeight
                hidden: sheet.hidden
                hot: sheet.hot === index
                onToggled: sheet.toggle(index)
                onHovered: inside => sheet.hot = inside ? index : (sheet.hot === index ? -1 : sheet.hot)
            }
        }
        Rectangle {
            id: band
            visible: draw.drawing
            color: Theme.accentTint(Style.fillSelected)
            border.width: Sizes.boxLine
            border.color: Theme.accent
            radius: Style.stepTight
        }
    }

    // --- What was found, and saving ---

    Item {
        id: side
        width: Sizes.pane
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }

        Column {
            id: head
            anchors { left: parent.left; right: parent.right; top: parent.top }
            spacing: Style.stepSnug
            Label {
                width: parent.width
                text: Words.tr("Blur faces and numbers")
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                font.pixelSize: Style.heading; font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                text: { void sheet.hidingCount; void sheet.regions.count; void sheet.finding; void sheet.failed; return sheet.summary(); }
                font.pixelSize: Style.body
                color: sheet.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                width: parent.width
                visible: !sheet.finding && !sheet.facesLooked
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                text: Words.tr("Faces are not looked for until the face finder is installed. Drag over a face to hide it now.")
                dim: Style.textDim; font.pixelSize: Style.caption
            }
            Label {
                width: parent.width
                visible: !sheet.finding && !sheet.wordsLooked
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                text: Words.tr("Numbers are not looked for: reading words needs tesseract.")
                dim: Style.textDim; font.pixelSize: Style.caption
            }
            Column {
                width: parent.width
                spacing: Style.rowGap
                visible: !sheet.finding && !sheet.facesLooked
                Verb {
                    glyph: "person"; text: Words.tr("Get the face finder")
                    onClicked: sheet.library.detached(["takumi", "studio", "faces"])
                }
                Verb { glyph: "search"; text: Words.tr("Look again"); onClicked: sheet.look() }
            }
        }

        ListView {
            id: found
            anchors { left: parent.left; right: parent.right; top: head.bottom; topMargin: Style.stepBlock; bottom: foot.top; bottomMargin: Style.stepBlock }
            clip: true
            spacing: Style.rowGap
            model: sheet.regions
            boundsBehavior: Flickable.StopAtBounds
            Follow { view: found }
            Fades { view: found }
            delegate: Pressable {
                id: row
                keyboard: true
                onActiveFocusChanged: if (activeFocus) sheet.hot = index
                required property int index
                required property string kind
                required property string words
                required property bool hiding
                width: found.width
                height: Sizes.regionRow
                selected: sheet.hot === index
                accessibleName: hiding ? Words.tr("{name}, hidden", { name: sheet.word(kind) + (words ? ", " + words : "") }) : Words.tr("{name}, showing", { name: sheet.word(kind) + (words ? ", " + words : "") })
                onClicked: sheet.toggle(index)
                onHoveredChanged: sheet.hot = hovered ? index : (sheet.hot === index ? -1 : sheet.hot)
                // The shell's one check box: grey, so a picture with many parts hidden is not a column of colour.
                CheckBox {
                    id: tick
                    anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    checked: row.hiding
                    hot: row.hovered
                }
                Label {
                    id: what
                    anchors { left: tick.right; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    text: sheet.word(row.kind)
                    font.pixelSize: Style.body
                }
                Label {
                    anchors { left: what.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    text: row.words
                    dim: Style.textFaint; font.pixelSize: Style.caption
                    font.family: Style.monoFamily
                }
            }
        }

        Column {
            id: foot
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: Style.stepItem
            Label {
                width: parent.width
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                text: sheet.hidingCount ? Words.tr("The copy goes beside the original, which stays as it is.")
                    : sheet.finding ? "" : Words.tr("Turn on a part, or drag over one, to save a copy.")
                dim: Style.textFaint; font.pixelSize: Style.caption
            }
            Verb {
                width: parent.width
                primary: true
                enabled: sheet.hidingCount > 0 && !sheet.library.busy
                opacity: enabled ? 1 : Style.textFaint
                text: sheet.library.busy ? sheet.library.busy : Words.tr("Save a blurred copy")
                onClicked: sheet.save()
            }
            Verb { width: parent.width; glyph: "cross"; text: Words.tr("Cancel"); keys: "Esc"; onClicked: sheet.done() }   // words: keys, as printed on them
        }
    }
}
