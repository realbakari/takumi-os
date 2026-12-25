// A destination is only returned after an explicit action. No file is written here. What is asked (heading, or the
// verb) and who asks (caller) are said in the window's bar (chooser.qml), not again on the page.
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
    // Opening several files at once (Drop, Phone): Ctrl or Space adds one, Shift a run, Ctrl+A every one shown.
    property bool multiple: false
    property bool confirming: false
    readonly property bool saving: mode === "save"
    readonly property bool folders: mode === "folder"
    readonly property bool several: multiple && mode === "open"
    readonly property bool wide: width >= Style.space(610)
    readonly property int pad: Style.stepBlock
    readonly property int row: Math.max(Style.space(32), Style.body + Style.stepGroup)
    readonly property string verb: saving ? Words.tr("Save") : folders ? Words.tr("Choose") : Words.tr("Open")
    // In folder mode the verb names what it gives: the folder under the keys, or the one open (submit()).
    readonly property string folderChosen: !folders ? "" : visibleIndex >= 0 && visibleItems[visibleIndex].kind === "folder"
        ? visibleItems[visibleIndex].name : store.placeName(store.folder)
    readonly property var visibleItems: store.view.filter(item => item.kind === "folder" ||
        (!folders && item.kind !== "link" && (saving || !formats.length || item.filters?.includes(formatIndex))))
    readonly property int visibleIndex: visibleItems.findIndex(item => item.name === store.cursorName)
    readonly property var marked: several ? visibleItems.filter(item => item.kind !== "folder" && store.chosen[item.name] === true) : []
    readonly property bool valid: store.loaded && !store.problem && (saving
        ? store.writable && filename.trim() !== "" && filename !== "." && filename !== ".." && !filename.includes("/")
        : folders || marked.length > 0 || (visibleIndex >= 0 && visibleItems[visibleIndex].kind !== "folder"))
    signal cancelled()
    signal accepted(var answer)
    focus: true

    function activate(item) {
        if (item.kind === "folder") store.go(store.pathOf(item), "");
        else if (saving) { filename = item.name; field.forceActiveFocus(); }
        else { if (!several || !marked.length) store.pick(item.name); submit(); }  // Enter opens what is chosen
    }
    function chooseFiles() {  // every file shown; folders are gone into, never opened
        const c = Object.create(null);
        for (const item of visibleItems) if (item.kind !== "folder") c[item.name] = true;
        store.chosen = c;
        // Enter follows the cursor. Never let Select All send it into a
        // folder or a file that is hidden by the current type filter.
        if (marked.length && !c[store.cursorName]) store.cursorName = marked[0].name;
        store.anchorName = store.cursorName;
    }
    function mark(name, how) {  // a click with the keys held: Ctrl adds or takes away one, Shift a run
        const at = store.positions[name];
        if (at === undefined) return;
        if (how === "one") store.toggle(at); else store.moveTo(at, true);
    }
    function submit() {
        if (!valid) return;
        const existing = saving && store.items.find(i => i.name === filename);
        if (existing && existing.kind === "folder") { activate(existing); filename = ""; return; }
        if (existing && !confirming) { confirming = true; cancel.forceActiveFocus(); return; }
        const answer = { folder: store.folder, name: saving ? filename : folders && visibleIndex < 0 ? "" : store.cursorName,
                         filter: formatIndex, replace: !!existing && confirming };
        if (several) answer.names = marked.length ? marked.map(item => item.name) : [store.cursorName];
        accepted(answer);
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
        if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Down && formatButton.visible && formatButton.enabled) {
            menu.open(); event.accepted = true;
        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Up) {
            store.up(); event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_H) {
            store.showHidden = !store.showHidden; event.accepted = true;
        } else if (several && (event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_A) {
            chooseFiles(); event.accepted = true;
        }
    }
    component Button: AppAction {
        id: button
        property string text: ""
        property int trailing: 0
        readonly property real naturalWidth: Math.max(picker.row, caption.implicitWidth + Style.stepGroup * 2 + trailing)
        accessibleName: text
        width: naturalWidth
        height: picker.row
        Label {
            id: caption
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -button.trailing / 2
            width: Math.max(0, Math.min(implicitWidth, parent.width - Style.stepItem * 2 - button.trailing))
            visible: width > 0
            text: button.text
            color: button.ink
            font.weight: button.labelWeight
        }
    }

    // The places, drawn as Files draws them (Places.qml): the window's own ground, and the rail on the one it is in.
    Rectangle {
        id: side
        visible: picker.wide
        width: visible ? Sizes.sideNarrow : 0
        anchors { left: parent.left; top: parent.top; bottom: footer.top }
        color: Theme.withAlpha(Theme.surface, Style.glassFill)
        Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Style.hairline; color: Theme.tint(Style.lineHair) }
        ListView {
            id: placeList
            Follow { view: placeList }
            Fades { view: placeList; ground: Qt.tint(Theme.background, Theme.withAlpha(Theme.surface, Style.glassFill)) }
            anchors { fill: parent; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
            topMargin: Style.stepBlock
            bottomMargin: Style.stepBlock
            clip: true
            spacing: Style.rowGap
            boundsBehavior: Flickable.StopAtBounds
            model: picker.store.places?.places ?? []
            delegate: Pressable {
                id: place
                keyboard: true
                required property var modelData
                accessibleName: name.text
                width: ListView.view.width
                height: Sizes.sideRow
                selected: picker.store.folder === modelData.path
                onClicked: picker.store.go(modelData.path, "")
                Rectangle {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    visible: place.selected
                    width: Sizes.gauge; height: parent.height - Style.stepBlock; radius: width / 2
                    color: Theme.accent
                }
                Icon {
                    id: glyph
                    anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    size: Style.icon
                    name: picker.store.placeGlyph(place.modelData.kind) || "folder"
                    color: place.selected ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Label {
                    id: name
                    anchors { left: glyph.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                    text: place.modelData.kind === "home" ? Words.tr("Home") : place.modelData.name
                    font.weight: place.selected ? Font.DemiBold : Font.Medium
                    dim: place.selected ? 1 : Style.textDim
                }
            }
        }
    }
    Column {
        id: header
        anchors { top: parent.top; left: side.right; right: parent.right; margins: picker.pad }
        spacing: Style.stepItem
        TypeBox {
            id: field
            visible: picker.saving
            width: parent.width
            focus: picker.saving
            named: Words.tr("File name")
            Component.onCompleted: input.select(0, text.lastIndexOf(".") > 0 ? text.lastIndexOf(".") : text.length)
            onAccepted: if (!picker.confirming) picker.submit()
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
                anchors { left: up.right; leftMargin: Style.stepTight; right: shortcuts.left; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                text: picker.store.said(picker.store.folder)
                elide: Text.ElideLeft
            }
            // Keep the same destinations as the sidebar, including a relocated Downloads folder.
            Row {
                id: shortcuts
                anchors.right: parent.right
                spacing: Style.stepTight
                Repeater {
                    model: picker.wide ? [] : (picker.store.places?.places ?? []).filter(p => p.kind === "home" || p.kind === "downloads")
                    delegate: AppAction {
                        id: shortcut
                        required property var modelData
                        width: picker.row
                        height: picker.row
                        flat: true
                        accessibleName: modelData.kind === "home" ? Words.tr("Home") : modelData.name
                        selected: picker.store.folder === modelData.path
                        onClicked: picker.store.go(modelData.path, "")
                        Icon {
                            anchors.centerIn: parent
                            name: picker.store.placeGlyph(shortcut.modelData.kind)
                            size: Style.icon
                            color: shortcut.selected ? Theme.accent : shortcut.ink
                        }
                    }
                }
            }
        }
    }
    ListView {
        id: entries
        anchors { left: header.left; right: header.right; top: header.bottom; bottom: footer.top }
        clip: true
        snapMode: ListView.SnapToItem
        focus: !picker.saving
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        model: picker.visibleItems
        currentIndex: picker.visibleIndex
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: entryFollow.row(currentIndex)
        Follow { id: entryFollow; view: entries }
        Fades { view: entries }
        function move(delta, extend) {
            if (count <= 0) return;
            const name = model[Math.max(0, Math.min(count - 1, picker.visibleIndex + delta))].name;
            if (extend && picker.several) picker.mark(name, "run"); else picker.store.pick(name);
        }
        keyNavigationEnabled: false
        Keys.onDownPressed: event => { if (event.modifiers & Qt.AltModifier) event.accepted = false; else move(1, event.modifiers & Qt.ShiftModifier); }
        Keys.onUpPressed: event => { if (event.modifiers & Qt.AltModifier) event.accepted = false; else move(-1, event.modifiers & Qt.ShiftModifier); }
        Keys.onSpacePressed: event => { if (picker.several && picker.visibleIndex >= 0) picker.mark(model[picker.visibleIndex].name, "one"); else event.accepted = false; }
        // As in Files: Home, End, a page at a time, and letters find the first name that starts with them.
        property string finding: ""
        Timer { id: findTimer; interval: Sizes.findHold; onTriggered: entries.finding = "" }
        function find(letters) {
            finding += letters; findTimer.restart();
            const f = finding.toLowerCase(), names = model.map(i => i.name.toLowerCase());
            let at = names.findIndex(n => n.startsWith(f));
            if (at < 0) at = names.findIndex(n => n.includes(f));
            if (at >= 0) picker.store.pick(model[at].name);
        }
        Keys.onPressed: event => {
            const page = Math.max(1, Math.floor(height / Math.max(1, contentHeight / Math.max(1, count))) - 1), shift = event.modifiers & Qt.ShiftModifier;
            if (event.key === Qt.Key_Home) move(-count, shift);
            else if (event.key === Qt.Key_End) move(count, shift);
            else if (event.key === Qt.Key_PageDown) move(page, shift);
            else if (event.key === Qt.Key_PageUp) move(-page, shift);
            else if (event.key === Qt.Key_Backspace && finding !== "") { finding = finding.slice(0, -1); findTimer.restart(); }
            else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && event.text.length && event.text.charCodeAt(0) > 32 && event.text.charCodeAt(0) !== 127) find(event.text);
            else return;
            event.accepted = true;
        }
        Keys.onReturnPressed: if (picker.visibleIndex >= 0) picker.activate(model[picker.visibleIndex])
        Keys.onEnterPressed: if (picker.visibleIndex >= 0) picker.activate(model[picker.visibleIndex])
        Label {
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: !entries.count
            dim: Style.textDim
            text: picker.store.problem || (!picker.store.loaded ? "" : picker.store.view.length
                ? (picker.folders ? Words.tr("No folders") : Words.tr("No matching files")) : Words.tr("Empty folder"))
        }
        delegate: Rectangle {
            id: entry
            required property var modelData
            required property int index
            width: ListView.view.width
            height: picker.row
            radius: Style.slotRadius
            // Several: each file chosen is lit, and the cursor, when it is on something not chosen, is hovered.
            readonly property bool lit: picker.several ? modelData.kind !== "folder" && picker.store.chosen[modelData.name] === true
                                                       : picker.store.cursorName === modelData.name
            color: lit ? Theme.accentTint(Style.fillSelected)
                 : pointer.containsMouse || (picker.several && picker.store.cursorName === modelData.name) ? Theme.tint(Style.fillHover) : "transparent"
            Accessible.name: modelData.name
            Accessible.role: Accessible.ListItem
            Accessible.onPressAction: picker.activate(modelData)
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: mouse => {
                    entries.forceActiveFocus();
                    if (picker.several && (mouse.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) { picker.mark(entry.modelData.name, "one"); return; }
                    if (picker.several && (mouse.modifiers & Qt.ShiftModifier)) { picker.mark(entry.modelData.name, "run"); return; }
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
                horizontalAlignment: Text.AlignLeft     // an Arabic name stays beside its mark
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
            visible: picker.formats.length > 1 && !picker.confirming
            anchors { left: parent.left; leftMargin: picker.pad; verticalCenter: accept.verticalCenter }
            text: picker.formats[picker.formatIndex] || Words.tr("File type")
            trailing: Style.iconSmall + Style.stepTight
            width: Math.max(0, Math.min(naturalWidth, cancel.x - x - Style.stepItem))
            Icon {
                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                size: Style.iconSmall
                name: "chevron"
                rotation: 90
                visible: parent.width >= size + Style.stepItem
            }
            // A control, not a caption: the fill at rest and the hairline every secondary button has.
            onClicked: menu.open()
        }
        Label {
            visible: picker.formats.length === 1 && !picker.confirming
            anchors { left: parent.left; leftMargin: picker.pad; right: cancel.left; rightMargin: Style.stepItem; verticalCenter: accept.verticalCenter }
            text: picker.formats[0] || ""
            dim: Style.textDim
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
            text: picker.confirming ? Words.tr("Replace")
                : picker.marked.length > 1 ? Words.n(picker.marked.length, "Open {n} file", "Open {n} files")
                : picker.folders && picker.folderChosen !== "" ? Words.tr("Choose “{name}”", { name: picker.folderChosen }) : picker.verb
            // A long folder name gives way (its words cut short) before Cancel and the file type are pushed off.
            width: Math.min(naturalWidth, Math.round(footer.width / 2))
            primary: true
            danger: picker.confirming      // replacing loses the file that is there
            enabled: picker.valid
            onClicked: picker.submit()
        }
    }
    Item {
        id: menu
        anchors.fill: parent
        visible: false
        function open() {
            visible = true;
            types.currentIndex = picker.formatIndex;
            types.forceActiveFocus();
            typeFollow.row(types.currentIndex);
        }
        function close(index) {
            visible = false;
            if (index < 0) { formatButton.forceActiveFocus(); return; }
            picker.formatIndex = index;
            if (picker.visibleIndex < 0) picker.store.clearSelection();
            if (picker.saving) field.forceActiveFocus();
            else entries.forceActiveFocus();
        }
        MouseArea { anchors.fill: parent; onClicked: menu.close(-1) }
        Rectangle {
            x: picker.pad
            anchors.bottom: parent.bottom
            anchors.bottomMargin: picker.pad + picker.row + Style.stepItem
            width: Math.min(Style.space(320), menu.width - 2 * picker.pad)
            height: Math.min(menu.height - anchors.bottomMargin - picker.pad, picker.row * picker.formats.length + 2 * Style.stepItem)
            color: Theme.surface
            radius: Style.tileRadius
            border.width: Style.hairline
            border.color: Theme.tint(Style.rimMid)
            ListView {
                id: types
                highlightFollowsCurrentItem: false
                onCurrentIndexChanged: typeFollow.row(currentIndex)
                Follow { id: typeFollow; view: types }
                Fades { view: types; ground: Theme.surface }
                anchors { fill: parent; margins: Style.stepItem }
                clip: true
                model: picker.formats
                boundsBehavior: Flickable.StopAtBounds
                Keys.onReturnPressed: menu.close(currentIndex)
                Keys.onEnterPressed: menu.close(currentIndex)
                Keys.onSpacePressed: menu.close(currentIndex)
                Keys.onEscapePressed: menu.close(-1)
                Keys.onTabPressed: menu.close(-1)
                Keys.onBacktabPressed: menu.close(-1)
                delegate: Pressable {   // keys: the arrows, then Enter
                    id: option
                    required property string modelData
                    required property int index
                    width: ListView.view.width
                    height: picker.row
                    selected: ListView.isCurrentItem
                    accessibleName: modelData || Words.tr("File type")
                    Accessible.role: Accessible.ListItem
                    Accessible.selected: index === picker.formatIndex
                    onClicked: menu.close(index)
                    Label {
                        anchors { left: parent.left; leftMargin: Style.stepGroup; right: check.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: option.accessibleName
                        font.weight: option.index === picker.formatIndex ? Font.DemiBold : Font.Normal
                    }
                    Icon {
                        id: check
                        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        visible: option.index === picker.formatIndex
                        opacity: !visible || GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
                        name: "check"
                        size: Style.iconSmall
                        color: Theme.accent
                    }
                }
            }
        }
    }
}
