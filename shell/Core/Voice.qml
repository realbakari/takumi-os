// The Core talking with you (docs/voice.md): the face at the left opened into a wave, and the words beside it,
// what it heard and then what it answers, with a line under them (what to do, the step Intent is on). While it
// listens and writes down it has the keyboard: Esc puts it away unsent.
// Sources/Companion.qml holds the state; Core.qml shows this in place of the capsule at rest.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: voice
    required property var companion
    property real screenWidth: Style.space(1280)
    readonly property int room: Math.min(Style.space(560), screenWidth - Style.gap * 2)
    readonly property string said: companion.words
    implicitWidth: Math.min(room, row.implicitWidth + Style.corePadLeft + Style.corePadRight + Style.space(6))
    implicitHeight: Math.max(Style.coreHeight, row.implicitHeight + Style.space(20))
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.AlertMessage
    Accessible.name: [companion.words, companion.detail].filter(s => s !== "").join(", ")

    function focusKeys() { keys.forceActiveFocus(); }
    Item {
        id: keys
        focus: true
        // Super (Alt in the VM) let go, or any other key: the hold is over. Esc: put away, nothing sent.
        Keys.onReleased: event => { voice.companion.keySeen(); event.accepted = true; }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) voice.companion.hearing || voice.companion.mode === "writing" ? voice.companion.cancel() : voice.companion.quiet();
            else if (event.key !== Qt.Key_Space && !event.isAutoRepeat) voice.companion.keySeen();
            event.accepted = true;
        }
    }

    Row {
        id: row
        x: Style.corePadLeft
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(12)

        Face {
            id: face
            anchors.verticalCenter: parent.verticalCenter
            size: Style.emblemCore
            open: voice.companion.mode === "listening" || voice.companion.mode === "speaking"
                  || voice.companion.mode === "writing" ? 1 : 0
            level: voice.companion.level
            busy: voice.companion.mode === "writing" || voice.companion.mode === "asking"
            mood: voice.companion.mood
            moodSerial: voice.companion.moodSerial
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)
            readonly property int widest: voice.room - face.width - row.spacing - Style.corePadLeft - Style.corePadRight - Style.space(6)
            Label {
                id: wordsLabel
                visible: text !== ""
                // What you said is quoted; the answer is plain.
                text: voice.said === "" ? "" : (voice.companion.mode === "speaking" ? voice.said : "“" + voice.said + "”")
                font.pixelSize: Style.restText
                font.weight: Font.DemiBold
                // An answer has three lines; a longer one is offered whole in Ask once it has been said (Companion.qml).
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                width: Math.min(Math.ceil(sizing.advanceWidth) + 1, parent.widest)
                TextMetrics { id: sizing; font: wordsLabel.font; text: wordsLabel.text }
            }
            Label {
                visible: text !== ""
                text: voice.companion.detail
                font.pixelSize: wordsLabel.visible ? Style.caption : Style.restText
                dim: wordsLabel.visible ? Style.textDim : 1
                elide: Text.ElideRight
                width: Math.min(implicitWidth, parent.widest)
            }
        }
    }
}
