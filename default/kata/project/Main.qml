// A starter project. Edit this view, change the rules in Logic.js or add your own components.
import QtQuick
import QtCore
import Quickshell
import "Takumi/Look"
import "Takumi/Parts"
import "Takumi/Shared"
import "Takumi/Kata"
import "Logic.js" as Logic

ShellRoot {
    Settings {
        id: saved
        location: Qt.resolvedUrl("progress.ini")
        property int count: 0
    }

    AppWindow {
        id: win
        title: Quickshell.env("TAKUMI_PROJECT_NAME")
        heading: title
        preferredWidth: Style.space(440)
        preferredHeight: Style.space(320)
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()

        Column {
            anchors.centerIn: parent
            width: Math.min(Style.space(320), parent.width - Style.stepRegion * 2)
            spacing: Style.stepRegion
            Label {
                width: parent.width
                text: saved.count + " / " + Logic.goal
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.title * 2
            }
            Rectangle {
                width: parent.width
                height: Style.space(8)
                color: Theme.surface
                radius: height / 2
                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    width: parent.width * Logic.fraction(saved.count)
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: Style.quick } }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepItem
                Verb { text: "−1"; enabled: saved.count > 0; onClicked: saved.count = Logic.move(saved.count, -1) }
                Verb { text: "+1"; primary: true; enabled: saved.count < Logic.goal; onClicked: saved.count = Logic.move(saved.count, 1) }
                Verb { text: Words.tr("Reset"); enabled: saved.count > 0; onClicked: saved.count = 0 }
            }
        }
    }
}
