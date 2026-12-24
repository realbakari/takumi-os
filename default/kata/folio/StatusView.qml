import QtQuick
import "Takumi/Look"
import "Takumi/Kata"

Item {
    id: status

    property string phase: "loading"
    property string message: ""
    property real bodySize: 18

    signal retryRequested()

    function fade(alpha) {
        return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, alpha);
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(status.width - Style.space(48), status.bodySize * 26)
        spacing: Style.stepBlock

        Text {
            id: loadingText
            width: parent.width
            visible: status.phase !== "error"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Opening the King James text…"
            font.family: "serif"
            font.italic: true
            font.pixelSize: Math.round(status.bodySize * 1.2)
            color: status.fade(0.7)
            Accessible.role: Accessible.StaticText
            Accessible.name: text

            SequentialAnimation on opacity {
                running: Style.continuousMotion && status.visible && status.phase !== "error"
                loops: Animation.Infinite
                NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            }
        }

        Text {
            width: parent.width
            visible: status.phase === "error"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "The text could not be opened"
            font.family: "serif"
            font.pixelSize: Math.round(status.bodySize * 1.3)
            color: Theme.foreground
        }

        Text {
            width: parent.width
            visible: status.phase === "error" && status.message !== ""
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: status.message
            textFormat: Text.PlainText
            font.pixelSize: Math.round(status.bodySize * 0.8)
            color: status.fade(0.6)
        }

        Verb {
            visible: status.phase === "error"
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Try again"
            primary: true
            onClicked: status.retryRequested()
        }
    }
}
