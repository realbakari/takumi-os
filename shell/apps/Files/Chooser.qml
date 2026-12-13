// A destination is only returned after an explicit action. No file is written here.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: picker
    required property var store
    property string mode: "save"
    property string heading: ""
    property string caller: ""
    property alias filename: field.text
    property var formats: []
    property int formatIndex: 0
    property bool confirming: false
    readonly property bool saving: mode === "save"
    readonly property bool folders: mode === "folder"
    readonly property bool wide: width >= Style.space(610)
    readonly property int pad: Style.stepBlock
    readonly property int row: Math.max(Style.space(32), Style.body + Style.stepGroup)
    readonly property string verb: saving ? Words.tr("Save") : folders ? Words.tr("Choose") : Words.tr("Open")
    readonly property bool valid: store.loaded && !store.problem && (saving
        ? store.writable && filename.trim() !== "" && filename !== "." && filename !== ".." && !filename.includes("/")
        : folders || (store.currentItem !== null && store.currentItem.kind !== "folder"))
    signal cancelled()
    signal accepted(var answer)
    focus: true

    function activate(item) {
        if (item.kind === "folder") store.go(store.pathOf(item), "");
        else if (saving) { filename = item.name; field.forceActiveFocus(); }
        else { store.pick(item.name); submit(); }
    }
    function submit() {
        if (!valid) return;
        const existing = saving && store.items.find(i => i.name === filename);
        if (existing && existing.kind === "folder") { activate(existing); filename = ""; return; }
        if (existing && !confirming) { confirming = true; cancel.forceActiveFocus(); return; }
        accepted({ folder: store.folder, name: saving ? filename : folders && !store.currentItem ? "" : store.cursorName,
                   filter: formatIndex, replace: !!existing && confirming });
    }
    function dismiss() {
        if (confirming) { confirming = false; field.forceActiveFocus(); }
        else cancelled();
    }
    onFilenameChanged: confirming = false
    Connections {
        target: picker.store
        function onFolderChanged() { picker.confirming = false; }
    }
    Keys.onEscapePressed: dismiss()
    Keys.onPressed: event => {
        if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Up) {
            store.up(); event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_H) {
            store.showHidden = !store.showHidden; event.accepted = true;
        }
    }
    component Button: AppAction {
        id: button
        property string text: ""
        accessibleName: text
        width: Math.max(picker.row, caption.implicitWidth + Style.stepGroup * 2)
        height: picker.row
        Label {
            id: caption
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - Style.stepItem * 2)
            text: button.text
            color: button.ink
            font.weight: button.labelWeight
        }
    }

    Rectangle {
        id: side
        visible: picker.wide
        width: visible ? Style.space(184) : 0
        anchors { left: parent.left; top: parent.top; bottom: footer.top; margins: visible ? Style.stepItem : 0 }
        radius: Style.tileRadius
        color: Theme.tint(Style.fillTile)
        ListView {
            anchors { fill: parent; margins: Style.stepItem }
            clip: true
            spacing: Style.stepHair
            model: picker.store.places?.places ?? []
            delegate: Pressable {
                id: place
                required property var modelData
                accessibleName: modelData.name
                width: ListView.view.width
                height: picker.row
                selected: picker.store.folder === modelData.path
                onClicked: picker.store.go(modelData.path, "")
                Icon {
                    id: glyph
                    anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    size: Style.iconSmall
                    name: picker.store.placeGlyph(place.modelData.kind) || "folder"
                    color: place.selected ? Theme.accent : Theme.foreground
                }
                Label {
                    anchors { left: glyph.right; right: parent.right; margins: Style.stepItem; verticalCenter: parent.verticalCenter }
                    text: place.modelData.kind === "home" ? Words.tr("Home") : place.modelData.name
                    font.weight: place.selected ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
    Column {
        id: header
        anchors { top: parent.top; left: side.right; right: parent.right; margins: picker.pad }
        spacing: Style.stepItem
        Label {
            width: parent.width
            text: (picker.heading || picker.verb) + (picker.caller ? " · " + picker.caller : "")
            font.pixelSize: Style.space(16)
            font.weight: Font.DemiBold
        }
        Rectangle {
            visible: picker.saving
            width: parent.width
            height: picker.row + Style.stepTight
            color: Theme.tint(Style.fillTile)
            radius: Style.rowRadius
            border.color: field.activeFocus ? Theme.accent : Theme.tint(Style.lineHair)
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup }
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                selectByMouse: true
                activeFocusOnTab: true
                focus: picker.saving
                color: Theme.foreground
                selectionColor: Theme.accent
                selectedTextColor: Theme.background
                font.family: Style.uiFamily
                font.pixelSize: Style.body
                Accessible.name: Words.tr("File name")
                Component.onCompleted: select(0, text.lastIndexOf(".") > 0 ? text.lastIndexOf(".") : text.length)
                onAccepted: if (!picker.confirming) picker.submit()
            }
        }
        Item {
            width: parent.width
            height: picker.row
            Button {
                id: up
                width: picker.row
                flat: true
                enabled: picker.store.parentFolder !== ""
                accessibleName: Words.tr("Parent folder")
                onClicked: picker.store.up()
                Icon { anchors.centerIn: parent; name: "chevron"; rotation: -90; size: Style.icon; color: Theme.foreground }
            }
            Label {
                anchors { left: up.right; leftMargin: Style.stepTight; right: parent.right; verticalCenter: parent.verticalCenter }
                text: picker.store.said(picker.store.folder)
                elide: Text.ElideLeft
            }
        }
    }
    ListView {
        id: entries
        anchors { left: header.left; right: header.right; top: header.bottom; bottom: footer.top; bottomMargin: Style.stepItem }
        clip: true
        focus: !picker.saving
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        model: picker.folders ? picker.store.view.filter(i => i.kind === "folder") : picker.store.view
        currentIndex: picker.folders ? model.findIndex(item => item.name === picker.store.cursorName) : picker.store.current
        function move(delta) {
            if (count > 0) picker.store.pick(model[Math.max(0, Math.min(count - 1, currentIndex + delta))].name);
        }
        keyNavigationEnabled: false
        Keys.onDownPressed: move(1)
        Keys.onUpPressed: move(-1)
        Keys.onReturnPressed: if (currentItem) picker.activate(currentItem.modelData)
        Keys.onEnterPressed: if (currentItem) picker.activate(currentItem.modelData)
        Label {
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: !entries.count
            dim: Style.textDim
            text: picker.store.problem || (picker.store.loaded ? Words.tr("Empty folder") : "")
        }
        delegate: Rectangle {
            id: entry
            required property var modelData
            required property int index
            width: ListView.view.width
            height: picker.row
            radius: Style.slotRadius
            color: picker.store.cursorName === modelData.name ? Theme.accentTint(Style.fillSelected)
                 : pointer.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            Accessible.name: modelData.name
            Accessible.role: Accessible.ListItem
            Accessible.onPressAction: picker.activate(modelData)
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    entries.forceActiveFocus();
                    picker.store.pick(entry.modelData.name);
                    if (picker.saving && entry.modelData.kind !== "folder") picker.filename = entry.modelData.name;
                }
                onDoubleClicked: picker.activate(entry.modelData)
            }
            Kind {
                id: mark
                anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                item: entry.modelData
                side: Style.icon
                small: true
            }
            Label {
                anchors { left: mark.right; right: amount.left; margins: Style.stepItem; verticalCenter: parent.verticalCenter }
                text: entry.modelData.name
                font.weight: Font.Normal
                elide: Text.ElideMiddle
            }
            Label {
                id: amount
                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                text: entry.modelData.kind === "folder" ? "" : picker.store.size(entry.modelData.size)
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
        }
    }
    Item {
        id: footer
        width: parent.width
        anchors.bottom: parent.bottom
        height: picker.row + picker.pad * 2 + (picker.confirming ? warning.implicitHeight + Style.stepItem : 0)
        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Label {
            id: warning
            visible: picker.confirming
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: picker.pad }
            maximumLineCount: 2
            wrapMode: Text.Wrap
            text: Words.tr("Replace “{name}”? The existing file will be lost.", { name: picker.filename })
        }
        Button {
            id: formatButton
            visible: picker.formats.length > 0 && !picker.confirming
            anchors { left: parent.left; leftMargin: picker.pad; verticalCenter: accept.verticalCenter }
            text: (picker.formats[picker.formatIndex] || "") + (picker.formats.length > 1 ? "  ›" : "")
            width: Math.min(implicitLabelWidth, cancel.x - x - Style.stepItem)
            readonly property real implicitLabelWidth: metrics.advanceWidth + Style.stepBlock * 2
            TextMetrics { id: metrics; text: formatButton.text; font.pixelSize: Style.body }
            enabled: picker.formats.length > 1
            flat: true
            onClicked: picker.formatIndex = (picker.formatIndex + 1) % picker.formats.length
        }
        Button {
            id: cancel
            anchors { right: accept.left; rightMargin: Style.stepItem; verticalCenter: accept.verticalCenter }
            text: Words.tr("Cancel")
            onClicked: picker.dismiss()
        }
        Button {
            id: accept
            anchors { right: parent.right; bottom: parent.bottom; margins: picker.pad }
            text: picker.confirming ? Words.tr("Replace") : picker.verb
            primary: true
            enabled: picker.valid
            onClicked: picker.submit()
        }
    }
}
