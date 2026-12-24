import QtQuick
import "Takumi/Look"
import "Takumi/Kata"

Item {
    id: status

    property string phase: "loading"
    property string message: ""
    property real bodySize: 18

    signal retryRequested()

    Column {
        anchors.centerIn: parent
        width: Math.min(status.width - Style.space(48), status.bodySize * 26)
        spacing: Style.stepBlock

        Text {
            width: parent.width
            visible: status.phase !== "error"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Opening the King James text…"
            font.family: "serif"
            font.italic: true
            font.pixelSize: Math.round(status.bodySize * 1.2)
            color: Theme.tint(Style.textDim)
            Accessible.role: Accessible.StaticText
            Accessible.name: text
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
            color: Theme.tint(Style.textDim)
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
