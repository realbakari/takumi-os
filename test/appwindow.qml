// Exercise the same toolbar slot and client area as Ask without starting any services.
import QtQuick
import "Look"
import "Ask"
import "Shared"

AppWindow {
    id: frame
    property string page: "ask"
    readonly property real bodyWidth: content.width
    readonly property bool minimising: minimise.running
    function setFontSize(pixels) { Style.fontBase = pixels; }
    function failMinimise() { minimise.running = false; minimise.exited(1); }
    toolbar: Header {
        page: frame.page
        engine: "Claude Code"
        waiting: 2
        onPick: page => frame.page = page
    }
    Item { id: content; anchors.fill: parent }
}
