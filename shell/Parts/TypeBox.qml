// The line every page types on: a faint well with its hint inside until something is typed, its name above it when it
// has one, and the accent's rim only while it has the keys in the window you are in. Style.fieldHeight on a page,
// Style.fieldCompact beside other controls (compact), Style.fieldTall for the one line a page is for (a larger size).
//
//   mark     an icon at its left               unit    what a number counts ("min"), dimmer, at its right
//   clears   a cross that empties it           secret  dots, and Show; it forgets what was typed once it is put away
//   wrong    a red hairline until it is typed in again (reject() empties it and sets it)
//   upTo     a whole number up to this, and nothing else
//
// Up, Down, Return and Escape come up to the box, so a page says what they do on the box itself (Keys); Return says
// accepted too, once, however long it is held.
import QtQuick
import QtQuick.Window
import "../Look"

FocusScope {
    id: box
    property alias text: input.text
    property alias input: input              // the line itself, for a page that selects in it or hears it edited
    property string label: ""
    property string hint: ""
    property string named: label !== "" ? label : hint   // what a screen reader calls it
    property string mark: ""
    property string unit: ""
    property bool compact: false
    property bool mono: false
    property bool centred: false
    property bool clears: false
    property bool secret: false
    property bool shown: false               // a secret, in letters
    property bool wrong: false
    property int size: compact ? Style.caption : Style.body
    property int most: 32767                 // letters; a page that has a limit says it
    property int upTo: 0
    property bool tabs: true                 // false: the Tab key is the page's own (it completes a path)
    property real spared: 0                  // room kept at its right for a word of the page's own ("3 found")
    readonly property bool active: input.activeFocus
    readonly property bool typing: active && Window.active
    readonly property real tall: compact ? Style.fieldCompact : size > Style.body ? Style.fieldTall : Style.fieldHeight
    readonly property real inset: compact ? Style.stepItem + Style.stepHair : Style.stepGroup + Style.stepHair
    signal accepted()
    signal edited()                          // typed by hand, not set by the page
    signal corrected()                       // what was wrong is being typed again
    function take() { input.forceActiveFocus(); }
    function clear() { input.clear(); shown = false; wrong = false; }
    function selectAll() { input.selectAll(); }
    function reject() { clear(); wrong = true; take(); }
    implicitHeight: well.y + tall
    implicitWidth: Style.space(240)
    onVisibleChanged: if (!visible && secret) { input.clear(); shown = false; }
    onTextChanged: if (secret && text === "") shown = false
    Window.onActiveChanged: if (!Window.active) box.shown = false

    Label {
        id: cap
        visible: box.label !== ""
        width: parent.width
        micro: true
        text: box.label
    }
    Rectangle {
        id: well
        y: cap.visible ? cap.implicitHeight + Style.stepSnug : 0
        width: parent.width
        height: box.height - y
        radius: box.compact ? Style.buttonRadius : Style.fieldRadius
        color: Theme.tint(Style.fillField)
        border.width: Style.hairline
        border.color: box.wrong ? Theme.danger : box.typing ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }

        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: box.take() }
        Icon {
            id: glyph
            anchors { left: parent.left; leftMargin: box.compact ? Style.stepItem : Style.stepGroup; verticalCenter: parent.verticalCenter }
            visible: box.mark !== ""
            name: box.mark
            size: box.compact ? Style.iconSmall : Style.icon
        }
        // The line is clipped a little outside where its words start, so a figure that reaches left of its own box
        // (a 1 in tabular figures) is drawn whole, in line with the label and the hint.
        TextInput {
            id: input
            focus: true
            enabled: box.visible             // put away, it takes no keys
            anchors {
                left: glyph.visible ? glyph.right : parent.left
                leftMargin: (glyph.visible ? Style.stepItem : box.inset) - Style.stepTight
                right: parent.right
                rightMargin: box.spared + (wipe.visible ? wipe.width + wipe.gap + Style.stepTight : peek.visible ? peek.width + peek.gap + Style.stepTight
                                         : unitWord.visible ? unitWord.width + box.inset + Style.stepSnug : box.inset)
                verticalCenter: parent.verticalCenter
            }
            leftPadding: Style.stepTight
            horizontalAlignment: box.centred ? TextInput.AlignHCenter : TextInput.AlignLeft
            clip: true
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: box.tabs
            maximumLength: box.most
            echoMode: box.secret && !box.shown ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            inputMethodHints: box.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase : box.upTo > 0 ? Qt.ImhDigitsOnly : Qt.ImhNone
            font.family: box.mono || (box.secret && box.shown) ? Style.monoFamily : Style.uiFamily
            font.pixelSize: box.size
            font.features: { "tnum": 1 }
            cursorDelegate: Rectangle { width: Style.stepHair; color: Theme.accent; visible: input.cursorVisible }
            Accessible.role: Accessible.EditableText
            Accessible.name: box.named
            Accessible.passwordEdit: box.secret
            Keys.onPressed: event => { if (event.isAutoRepeat && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) event.accepted = true; }
            onAccepted: box.accepted()
            onTextEdited: { if (box.wrong) { box.wrong = false; box.corrected(); } box.edited(); }
            onTextChanged: {
                if (box.upTo > 0) {
                    const digits = text.replace(/[^0-9]/g, ""), number = digits === "" ? "" : String(Math.min(Number(digits), box.upTo));
                    if (number !== text) text = number;
                }
                // Without the keys it shows the start of what it holds, not the end of a line too long for it.
                if (!activeFocus) cursorPosition = 0;
            }
            // The keys come to the end of what is there, ready to add to it; a press puts the caret where it fell.
            property bool held: false
            PointHandler { acceptedButtons: Qt.AllButtons; onActiveChanged: input.held = active }
            onActiveFocusChanged: { if (!activeFocus) { deselect(); cursorPosition = 0; } else if (!held) cursorPosition = length; }
        }
        Label {
            // Past where the caret stands, so the caret never crosses its first letter
            anchors { left: input.left; leftMargin: box.centred ? 0 : Style.stepTight + Style.stepHair; right: input.right; verticalCenter: parent.verticalCenter }
            visible: input.text === "" && input.preeditText === ""
            horizontalAlignment: box.centred ? Text.AlignHCenter : Text.AlignLeft
            text: box.hint
            font.pixelSize: box.size
            dim: Style.textFaint
        }
        Label {
            id: unitWord
            anchors { right: parent.right; rightMargin: box.inset; verticalCenter: parent.verticalCenter }
            visible: box.unit !== ""
            text: box.unit
            font.pixelSize: Style.caption
            dim: Style.textDim
        }
        Pressable {
            id: wipe
            readonly property real gap: (well.height - height) / 2
            anchors { right: parent.right; rightMargin: gap; verticalCenter: parent.verticalCenter }
            visible: box.clears && input.text !== ""
            width: height; height: well.height - Style.stepItem - Style.stepHair
            radius: box.compact ? Style.stepSnug : Style.slotRadius
            accessibleName: Words.tr("Clear")
            onClicked: { input.clear(); box.take(); }
            Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall }
        }
        Pressable {
            id: peek
            keyboard: true
            readonly property real gap: (well.height - height) / 2
            anchors { right: parent.right; rightMargin: gap; verticalCenter: parent.verticalCenter }
            visible: box.secret && input.text !== ""
            width: peekWord.implicitWidth + Style.stepItem * 2
            height: well.height - Style.stepItem - Style.stepHair
            radius: Style.slotRadius
            accessibleName: box.shown ? Words.tr("Hide the password") : Words.tr("Show the password")
            onClicked: box.shown = !box.shown
            Label { id: peekWord; anchors.centerIn: parent; text: box.shown ? Words.tr("Hide") : Words.tr("Show"); font.pixelSize: Style.caption; dim: Style.textDim }
        }
    }
}
