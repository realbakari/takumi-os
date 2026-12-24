import QtQuick
import "Takumi/Look"
import "Takumi/Parts"

Item {
    id: verse

    property int number: 1
    property string content: ""
    property bool marked: false
    signal bookmarkRequested()
    property bool highlighted: false
    property real bodySize: 18
    property real gutter: 36
    property string family: "serif"

    readonly property real padX: Math.round(bodySize * 0.6)
    readonly property real padY: Math.round(bodySize * 0.3)

    implicitHeight: Math.max(body.implicitHeight, numberButton.height)

    Accessible.role: Accessible.StaticText
    Accessible.name: "Verse " + number + ". " + content

    function fade(alpha) {
        return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, alpha);
    }

    Rectangle {
        x: -verse.padX
        y: -verse.padY
        width: verse.width + verse.padX * 2
        height: verse.height + verse.padY * 2
        radius: Style.space(6)
        color: verse.highlighted ? Theme.accentTint(0.16) : Qt.rgba(0, 0, 0, 0)
        Behavior on color {
            ColorAnimation { duration: Style.quick }
        }
    }

    Rectangle {
        x: -verse.padX
        y: -verse.padY
        width: Style.space(3)
        height: verse.height + verse.padY * 2
        radius: width / 2
        color: Theme.accentText
        opacity: verse.highlighted ? 0.85 : 0
        Behavior on opacity {
            NumberAnimation { duration: Style.quick }
        }
    }

    Pressable {
        id: numberButton
        width: Math.max(0, verse.gutter - Style.stepTight)
        height: Math.max(Style.space(28), Math.round(verse.bodySize * 1.5))
        accessibleName: (verse.marked ? "Remove bookmark from verse " : "Bookmark verse ") + verse.number
        keyboard: true
        selected: verse.marked
        onClicked: verse.bookmarkRequested()
        Rectangle {
            visible: verse.marked
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            width: parent.width / 2
            height: Style.space(3)
            color: Theme.accentText
            radius: height / 2
        }
    }

    Text {
        id: numeral
        width: numberButton.width
        anchors.verticalCenter: numberButton.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        text: verse.number
        textFormat: Text.PlainText
        font.family: verse.family
        font.pixelSize: Math.max(Style.micro, Math.round(verse.bodySize * 0.64))
        font.weight: verse.marked ? Font.Bold : Font.Normal
        color: verse.highlighted || verse.marked ? Theme.accentText : verse.fade(0.64)
        Accessible.ignored: true
    }

    Text {
        id: body
        x: verse.gutter
        width: Math.max(0, verse.width - verse.gutter)
        text: verse.content
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        font.family: verse.family
        font.pixelSize: verse.bodySize
        lineHeight: 1.5
        color: Theme.foreground
        Accessible.ignored: true
    }
}
