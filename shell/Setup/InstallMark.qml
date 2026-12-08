// The Core at rest, while looking around on the setup disc: a small, quiet Words.tr("Install") that leads back to setup
// (the Palette's "Install Takumi" row: takumi setup rows, then takumi setup resume). It shows only where
// /etc/takumi/live is, so never on an installed computer. Core/Rest.qml places it, drawn as its segments are
// (Core/Segment.qml); see docs/iso.md.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"

Pressable {
    id: mark
    property bool live: false
    property string hint: Words.tr("Install Takumi on this computer")
    accessibleName: hint
    visible: live
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: inner.implicitWidth + Style.space(10) * 2
    height: Style.coreHeight - Style.space(12)
    radius: height / 2
    FileView { path: "/etc/takumi/live"; printErrors: false; onLoaded: mark.live = true }
    Row {
        id: inner
        anchors.centerIn: parent
        spacing: Style.space(6)
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "down"; size: Style.restIcon }
        Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: Words.tr("Install"); dim: Style.textDim }
    }
}
