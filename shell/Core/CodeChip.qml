// The button a notice with a one-time code carries: the digits large enough to read across the desk, and Copy. Pressed,
// it says Copied in the same place and at the same width, then the notice leaves (Sources/CoreState.qml).
import QtQuick
import "../Look"

NoticeChip {
    id: chip
    property string code: ""
    property double at: 0
    property bool copied: false
    text: copied ? Words.tr("Copied") : Words.tr("Copy")
    widest: Words.tr("Copied")
    spoken: copied ? Words.tr("Copied") : Words.tr("Copy {code}", { code: chip.code })
    lead: digits.implicitWidth + Style.stepGroup
    least: digits.implicitHeight + Style.stepItem
    base: digits.y + Math.round(digits.baselineOffset)   // Copy stands on the same line as the digits
    CodeDigits {
        id: digits
        x: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        code: chip.code; at: chip.at; copied: chip.copied
    }
}
