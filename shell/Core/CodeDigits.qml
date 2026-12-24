// A one-time code as it is read, "482 913", over a line that runs down the time it stays in sight (Style.codeStay).
// In a notice (CodeChip.qml) and in the Core at rest (Rest.qml). See docs/notifications.md.
import QtQuick
import "../Look"
import "../Look/Messages.js" as Messages
import "../Parts"

Item {
    id: digits
    property string code: ""
    property double at: 0                  // when it came, in ms; 0 draws no line
    property bool copied: false
    property bool says: false              // it says Copied itself, in the digits' place (no button beside it does)
    property int size: Style.heading
    property double now: Date.now()
    readonly property real share: at > 0 ? Math.max(0, Math.min(1, 1 - (now - at) / Style.codeStay)) : 0
    implicitWidth: Math.max(row.implicitWidth, says ? Math.ceil(done.implicitWidth) : 0)
    implicitHeight: row.implicitHeight + Style.stepHair * 2
    baselineOffset: ruler.baselineOffset
    Label { id: ruler; visible: false; text: "0"; font.pixelSize: digits.size; font.weight: Font.DemiBold }
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: digits.visible && digits.at > 0 && !digits.copied; onTriggered: digits.now = Date.now() }
    Row {
        id: row
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.round(digits.size * 0.3)
        opacity: digits.copied && digits.says ? 0 : 1
        Repeater {
            model: Messages.codeParts(digits.code)
            Label { required property string modelData; text: modelData; font.pixelSize: digits.size; font.weight: Font.DemiBold
                    color: digits.copied ? Theme.accentText : Theme.foreground }
        }
    }
    Label { id: done; visible: digits.says && digits.copied; anchors.centerIn: row; text: Words.tr("Copied"); font.pixelSize: Style.restSmall; font.weight: Font.DemiBold; color: Theme.accentText }
    // The line steps once a second and never glides: it stands there for a minute, and each change draws the screen.
    Rectangle {
        visible: digits.at > 0
        anchors.bottom: parent.bottom
        width: parent.width; height: Style.stepHair; radius: height / 2
        color: Theme.tint(Style.lineHair)
        Rectangle { width: Math.round(parent.width * digits.share); height: parent.height; radius: height / 2; color: digits.copied ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textDim) }
    }
}
