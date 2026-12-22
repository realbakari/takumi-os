// One of a few, in the field's own look (TypeBox.qml): its name above it, the one chosen in words, and a chevron. A
// press, Enter, Space or Down opens them all under it, the one chosen checked; the arrows walk them, a letter goes to
// the next that starts with it, Enter takes one, and Escape or a press outside leaves it as it was. For more choices
// than read at a glance in a row of words. Whoever asked sets value: it stays theirs to bind.
import QtQuick
import QtQuick.Window
import "../Look"

Item {
    id: box
    property string label: ""
    property var options: []                 // [{ value, label }]
    property string value: ""
    property bool compact: false
    property int size: compact ? Style.caption : Style.body
    property bool open: false
    property bool keyed: false               // opened from the keys: there at once
    property int at: -1                      // the one the keys are on
    readonly property bool active: well.activeFocus
    readonly property real inset: compact ? Style.stepItem + Style.stepHair : Style.stepGroup + Style.stepHair   // as TypeBox
    readonly property int chosen: options.findIndex(o => o.value === value)
    readonly property string words: chosen >= 0 ? options[chosen].label : ""
    signal picked(string value)
    function take() { well.forceActiveFocus(); }
    function show(fromKeys) { if (!options.length) return; keyed = fromKeys === true; at = keyed ? Math.max(0, chosen) : -1; open = true; well.forceActiveFocus(); chosenRow.row(at); }
    function shut() { open = false; }
    function choose(i) { const o = options[i]; shut(); if (o && o.value !== value) picked(o.value); }
    function walk(by) { at = at < 0 ? (by > 0 ? 0 : options.length - 1) : Math.max(0, Math.min(options.length - 1, at + by)); chosenRow.row(at); }
    // The next one that starts with this letter, round to the first again
    function seek(letter) {
        const from = open ? at : chosen;
        for (let k = 1; k <= options.length; k++) {
            const i = (Math.max(-1, from) + k) % options.length;
            if (options[i].label.toLocaleLowerCase().startsWith(letter.toLocaleLowerCase())) { if (!open) show(true); at = i; chosenRow.row(i); return; }
        }
    }
    implicitHeight: well.y + well.height
    implicitWidth: Style.space(240)
    onVisibleChanged: if (!visible) shut()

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
        height: box.compact ? Style.fieldCompact : Style.fieldHeight
        radius: box.compact ? Style.buttonRadius : Style.fieldRadius
        color: Theme.tint(Style.fillField + (area.pressed ? Style.fillPressed : area.containsMouse ? Style.fillHover : 0))
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        border.width: Style.hairline
        border.color: box.open ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
        activeFocusOnTab: true
        onActiveFocusChanged: if (!activeFocus) box.shut()
        FocusRing { shown: well.activeFocus && !box.open }
        Accessible.role: Accessible.ComboBox
        Accessible.name: (box.label !== "" ? box.label + ", " : "") + box.words
        Accessible.onPressAction: box.show(true)
        Keys.onPressed: event => {
            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space;
            if (enter && event.isAutoRepeat) { event.accepted = true; return; }
            if (box.open) {
                if (event.key === Qt.Key_Escape) box.shut();
                else if (enter) box.choose(box.at);
                else if (event.key === Qt.Key_Down) box.walk(1);
                else if (event.key === Qt.Key_Up) box.walk(-1);
                else if (event.key === Qt.Key_Home) { box.at = 0; box.walk(0); }
                else if (event.key === Qt.Key_End) { box.at = box.options.length - 1; box.walk(0); }
                else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { box.shut(); return; }
                else if (event.text.trim().length === 1) box.seek(event.text);
                else return;
            } else if (enter || event.key === Qt.Key_Down || event.key === Qt.Key_Up) box.show(true);
            else if (event.text.trim().length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) box.seek(event.text);
            else return;
            event.accepted = true;
        }
        Label {
            anchors { left: parent.left; leftMargin: box.inset; right: mark.left; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
            text: box.words
            font.pixelSize: box.size
            font.weight: Font.Normal
        }
        Icon {
            id: mark
            anchors { right: parent.right; rightMargin: box.inset; verticalCenter: parent.verticalCenter }
            name: "chevron"
            rotation: 90
            size: Style.iconSmall
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: box.open ? box.shut() : box.show(false)
        }
    }

    // The few, over the whole window: a page that scrolls or a pane that clips never cuts them.
    Item {
        id: over
        parent: box.Window.contentItem ?? box
        anchors.fill: parent
        z: 1000
        visible: box.open || card.visible
        MouseArea { anchors.fill: parent; enabled: box.open; acceptedButtons: Qt.AllButtons; onPressed: box.shut(); onWheel: box.shut() }
        Popover {
            id: card
            // Past the field on both sides, so its words stand right under the field's word and the check under the chevron
            readonly property real hang: Style.menuPad + Style.stepGroup - box.inset
            readonly property point place: box.open ? well.mapToItem(over, 0, 0) : Qt.point(kept.x, kept.y)
            property point kept: Qt.point(0, 0)
            onPlaceChanged: if (box.open) kept = place
            readonly property real tall: box.options.length * Style.rowHeightCompact + Style.menuPad * 2
            readonly property real under: over.height - place.y - well.height - Style.stepTight - Style.stepItem
            readonly property real above: place.y - Style.stepTight - Style.stepItem
            readonly property bool up: under < tall && above > under
            open: box.open
            instant: box.keyed
            x: Math.round(Math.max(Style.stepItem, Math.min(place.x - hang, over.width - width - Style.stepItem)))
            y: Math.round(up ? place.y - height - Style.stepTight : place.y + well.height + Style.stepTight)
            width: Math.min(over.width - Style.stepItem * 2, Math.max(well.width + hang * 2, Math.ceil(widest.width) + Style.menuPad * 2 + Style.stepGroup * 2 + Style.iconSlot))
            height: Math.min(tall, Math.max(Style.rowHeightCompact, up ? above : under))
            transformOrigin: up ? Item.BottomLeft : Item.TopLeft
            Column {
                id: widest
                visible: false
                Repeater { model: box.options; Label { required property var modelData; text: modelData.label; elide: Text.ElideNone } }
            }
            ListView {
                id: rows
                Follow { id: chosenRow; view: rows }
                Fades { view: rows; ground: Theme.surface }
                anchors { fill: parent; margins: Style.menuPad }
                model: box.options
                interactive: contentHeight > height
                clip: interactive
                boundsBehavior: Flickable.StopAtBounds
                delegate: Pressable {
                    id: row
                    required property var modelData
                    required property int index
                    width: rows.width
                    height: Style.rowHeightCompact
                    radius: Style.slotRadius
                    selected: box.at === index
                    accessibleName: modelData.label
                    onClicked: box.choose(index)
                    Label {
                        anchors { left: parent.left; leftMargin: Style.stepGroup; right: tick.left; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                        text: row.modelData.label
                    }
                    Icon {
                        id: tick
                        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        name: "check"
                        size: Style.iconSmall
                        color: Theme.accent
                        opacity: row.index === box.chosen ? 1 : 0
                    }
                }
            }
        }
    }
}
