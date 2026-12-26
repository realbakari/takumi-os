// Words of the guide as they are read: bold for what is on the screen, a key drawn as a key, what is typed in the code
// font, links in the accent. One text laid out by Qt; a key's cap is drawn behind its letters where they landed
// (positionToRectangle, which only a TextEdit has: nothing is typed here). A link is pressed with the pointer; what a
// page links to at its end is a row of its own for the keyboard (Part.qml).
import QtQuick
import "../Look"

Item {
    id: prose
    property var spans: []                   // lib/guide.py, spans()
    property int size: Sizes.reading
    property real dim: 1
    property int weight: Font.Normal
    signal followed(string link)

    readonly property string plain: spans.map(s => s.s).join("")
    implicitHeight: words.implicitHeight
    implicitWidth: words.implicitWidth
    Accessible.role: Accessible.Paragraph
    Accessible.name: plain

    // A key keeps a space inside its cap at each side; it is part of the text, so the text says where it is.
    readonly property string pad: "\u00a0"
    function escaped(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    readonly property string markup: spans.map(s => {
        const t = escaped(s.s);
        if (s.k === "b") return "<b>" + t + "</b>";
        if (s.k === "k") return "<span style=\"font-family:'" + Style.monoFamily + "'; font-size:" + Math.round(prose.size * 0.86) + "px;\">" + pad + t.replace(/ /g, "&nbsp;") + pad + "</span>";
        if (s.k === "c") return "<span style=\"font-family:'" + Style.monoFamily + "'; font-size:" + Math.round(prose.size * 0.92) + "px;\">" + t + "</span>";
        if (s.k === "a") return "<a href=\"" + escaped(s.h).replace(/"/g, "&quot;") + "\" style=\"color:" + Theme.hex(Theme.accentText) + "; text-decoration:none;\">" + t + "</a>";
        return t;
    }).join("")
    // Where each key's letters begin and end in the text.
    readonly property var keys: {
        const out = [];
        let at = 0;
        for (const s of spans) {
            const size = s.s.length + (s.k === "k" ? 2 : 0);
            if (s.k === "k") out.push({ from: at, to: at + size });
            at += size;
        }
        return out;
    }

    Repeater {
        model: prose.keys
        delegate: Item {
            id: cap
            required property var modelData
            // Laid out again: read the places again.
            readonly property var spots: {
                words.width; words.contentHeight; words.text; words.font.family;
                const a = words.positionToRectangle(modelData.from), b = words.positionToRectangle(modelData.to);
                if (Math.abs(a.y - b.y) < 2) return [Qt.rect(a.x, a.y, b.x - a.x, a.height)];
                // Cut by the end of a line: a cap on each.
                return [Qt.rect(a.x, a.y, Math.max(0, words.width - a.x), a.height), Qt.rect(0, b.y, b.x, b.height)];
            }
            Repeater {
                model: cap.spots
                delegate: Rectangle {
                    required property rect modelData
                    x: modelData.x; width: modelData.width
                    height: Math.round(prose.size * 1.3)
                    y: Math.round(modelData.y + (modelData.height - height) / 2)
                    visible: width > Style.stepSnug
                    radius: Style.space(5)
                    color: Theme.tint(Style.fillField)
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.rimMid)
                }
            }
        }
    }
    TextEdit {
        id: words
        width: prose.width
        readOnly: true
        activeFocusOnPress: false
        activeFocusOnTab: false
        selectByMouse: false
        textFormat: TextEdit.RichText
        wrapMode: TextEdit.Wrap
        text: "<div style=\"line-height:" + Math.round(Sizes.leading * 100) + "%;\">" + prose.markup + "</div>"
        color: Theme.withAlpha(Theme.foreground, prose.dim)
        font.family: Style.uiFamily
        font.pixelSize: prose.size
        font.weight: prose.weight
        font.letterSpacing: prose.size * Style.tracking(prose.size)
        renderType: TextEdit.NativeRendering
        onLinkActivated: link => prose.followed(link)
        HoverHandler { cursorShape: words.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
        Accessible.ignored: true
    }
}
