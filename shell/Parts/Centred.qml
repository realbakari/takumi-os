// Words in the middle of a page, over as many lines as they need and each line about as long as the next: never a
// last line of one word, in any language or size. It keeps the width it is given, and narrows what it writes in it
// to the least that takes no more lines. It is measured once for each text, width and font: the ruler's own size
// changes as it measures, so nothing listens to that.
import QtQuick
import "../Look"

Label {
    id: words
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    elide: Text.ElideNone
    property real spare: 0                   // left empty at each side
    leftPadding: spare
    rightPadding: spare

    Text {
        id: ruler
        visible: false
        text: words.text
        font: words.font
        textFormat: words.textFormat
        renderType: words.renderType
        wrapMode: Text.WordWrap              // a word is never broken to make the lines even
    }
    property string levelled: ""             // what was measured last
    function level() {
        const now = [width, font.pixelSize, font.weight, font.letterSpacing, font.family, text].join("\n");
        if (now === levelled) return;
        levelled = now;
        ruler.width = width;
        const lines = ruler.lineCount;
        let least = width / 2, most = width;
        if (lines > 1 && ruler.contentWidth <= width) {
            while (most - least > 2) {
                const mid = (least + most) / 2;
                ruler.width = mid;
                if (ruler.lineCount > lines || ruler.contentWidth > mid + 1) least = mid; else most = mid;
            }
        }
        spare = Math.max(0, Math.floor((width - most) / 2) - 1);
    }
    onWidthChanged: Qt.callLater(level)
    onTextChanged: Qt.callLater(level)
    onFontChanged: Qt.callLater(level)
}
