// Vault's window: your logins, the sign-in codes a second step asks for, and a new password when you need
// one. A login opens in place to its name, its password (dots until you press Show) and its code; each has a
// Copy, and a copied password or code comes off the clipboard in 30 seconds. Taking anything out asks first.
// Everything it shows and does is `takumi vault` (VaultModel.qml); nothing secret is kept here. The four pages
// are named in the window's bar (vault.qml).
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: page
    required property var store
    signal closeRequested()

    property string mode: "logins"     // "logins" | "codes" | "make" | "copy"
    readonly property string query: search.text
    readonly property int reach: Style.stepItem + Style.focusGap + Style.focusWidth   // room past the page's edge for a row's light and its ring
    property string openId: ""         // the login open in place
    property string askId: ""          // what "Take it out?" is asking about
    property var form: null            // the login being written: { id, code } of the one changed, or { id: "" }
    property bool dropCode: false
    property bool addingCode: false

    function matches(words) {
        const q = query.trim().toLowerCase();
        return q === "" || words.some(w => (w || "").toLowerCase().indexOf(q) >= 0);
    }
    readonly property var foundLogins: (store.logins || []).filter(l => matches([l.name, l.username, l.url]))
    readonly property var foundCodes: (store.codes || []).filter(c => matches([c.issuer, c.account]))

    // The same editors are reused each time. Clear the account that went with a key as well as the key.
    function discardDraft() {
        if (addingCode) {
            codeText.clear();
            codeSite.clear();
            codeAccount.clear();
            addingCode = false;
        }
        if (form !== null) {
            for (const field of [nameField, userField, passField, urlField, seedField, notesField]) field.clear();
            dropCode = false;
            form = null;
        }
    }
    // Opening from another app never submits a field, discards a draft
    // or automatically picks a match. Only the person can copy a secret.
    function navigate(target, site) {
        if (form !== null || addingCode || !["logins", "codes", "make", "copy"].includes(target)) return false;
        if (mode === "copy" && (copyFile.text || copyKeyField.text)) return false;
        openId = "";
        switchPage(target);
        search.text = (target === "logins" || target === "codes") ? site : "";
        if (site) search.selectAll();
        loginList.positionViewAtBeginning();
        codeList.positionViewAtBeginning();
        return true;
    }
    function switchPage(target) {
        if (store.saving) return;
        askId = "";
        store.hide();
        discardDraft();
        mode = target;
        if (search.visible) search.take();
    }
    function writeLogin(login, password) {
        store.hide();
        form = login ? { id: login.id, code: login.code === true } : { id: "", code: false };
        dropCode = false;
        nameField.text = login ? login.name : "";
        userField.text = login?.username || "";
        passField.text = password || "";
        passField.shown = (password || "") !== "";
        urlField.text = login?.url || "";
        seedField.text = "";
        notesField.text = login?.notes || "";
        mode = "logins";
        nameField.take();
    }
    function keepLogin() {
        if (nameField.text.trim() === "") { store.say(Words.tr("A login needs a name")); nameField.take(); return; }
        const login = { id: form.id, name: nameField.text, username: userField.text, url: urlField.text, notes: notesField.text };
        if (passField.text !== "") login.password = passField.text;
        if (seedField.text.trim() !== "") login.seed = seedField.text; else if (dropCode) login.seed = "";
        store.save(login);
    }
    function keepCode() {
        if (codeText.text.trim() === "") { store.say(Words.tr("Paste the key the site shows first")); codeText.take(); return; }
        store.addCode(codeText.text, codeSite.text, codeAccount.text);
    }
    function back() {
        if (store.saving) return true;
        if (askId !== "") { askId = ""; return true; }
        if (form !== null || addingCode) { discardDraft(); return true; }
        if (query !== "") { search.text = ""; return true; }
        if (openId !== "") { openId = ""; store.hide(); return true; }
        if (mode === "copy" && store.shownId === "key") { store.hide(); return true; }
        return false;
    }

    Connections {
        target: page.store
        function onSaved(id) {
            if (page.form !== null) { page.discardDraft(); page.openId = id; page.store.say(Words.tr("Kept in Vault")); }
            if (page.addingCode) { page.discardDraft(); page.store.say(Words.tr("The code is in Vault")); }
        }
    }
    onModeChanged: { askId = ""; store.hide(); if (mode !== "make" && mode !== "copy" && form === null && !addingCode) search.take(); }
    Component.onCompleted: search.take()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { if (!page.back()) page.closeRequested(); event.accepted = true; }
        else if (event.modifiers & Qt.ControlModifier) {
            const to = { [Qt.Key_1]: "logins", [Qt.Key_2]: "codes", [Qt.Key_3]: "make", [Qt.Key_4]: "copy" }[event.key];
            if (to) { page.switchPage(to); event.accepted = true; }
            else if (event.key === Qt.Key_N) {
                if (page.form === null && !page.addingCode) {
                    if (page.mode === "codes") { page.addingCode = true; codeText.take(); }
                    else page.writeLogin(null, "");
                }
                event.accepted = true;
            }
            else if (event.key === Qt.Key_F && search.visible) { search.take(); event.accepted = true; }
        }
    }

    // A word you press (Parts/AppAction.qml): text buttons share one corner (Style.buttonRadius) and a faint fill at
    // rest, so they read as buttons. strong: the one thing this place is for, filled with the accent. danger: it
    // takes something away, red words and a red hairline. The Tab key reaches it; Space or Return presses it.
    component Act: AppAction {
        id: act
        property string text: ""
        property bool strong: false
        implicitWidth: actText.implicitWidth + Style.stepGroup * 2
        implicitHeight: Sizes.buttonHeight
        accessibleName: text
        primary: strong && !danger
        Text {
            id: actText
            anchors.centerIn: parent
            text: act.text
            color: act.ink
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            font.weight: act.labelWeight
        }
    }

    // Both forms can grow taller than the window when the fields stack.
    component Editor: Scroller {
        id: editor
        default property alias fields: stack.data
        anchors.fill: parent
        enabled: !page.store.saving
        onVisibleChanged: if (visible) toTop()
        Column {
            id: stack
            width: Math.min(editor.width, Sizes.form)
            spacing: Style.stepGroup
        }
    }

    // One line of an open login: what it is, its value, and what you can do with it.
    component Line: Item {
        id: line
        property string label: ""
        property string value: ""
        property bool mono: false
        default property alias acts: actRow.data
        width: parent ? parent.width : 0
        height: Sizes.lineHeight
        Text {
            id: lineLabel
            anchors.verticalCenter: parent.verticalCenter
            width: Sizes.labelWidth
            text: line.label
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: Style.uiFamily
            font.pixelSize: Style.micro
        }
        Text {
            anchors.left: lineLabel.right; anchors.right: actRow.left; anchors.rightMargin: Style.stepItem
            anchors.verticalCenter: parent.verticalCenter
            text: line.value
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: line.mono ? Style.monoFamily : Style.uiFamily
            font.pixelSize: Style.body
        }
        Row { id: actRow; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: Style.stepTight }
    }

    Item {
        id: frame
        // The window's margin on every side and the whole width between, as the other apps keep it.
        width: page.width - Sizes.pad * 2
        height: page.height - Sizes.pad * 2
        x: Sizes.pad
        y: Sizes.pad

        // What just happened, on a line of its own under the window's bar (the four pages are named in it), in the
        // window's top margin. Its place is kept when there is nothing to say, so the page never moves as a notice
        // comes and goes, and the page itself keeps the margin every app keeps.
        FontMetrics { id: captionLine; font.family: Style.uiFamily; font.pixelSize: Style.caption }
        Text {
            id: feedback
            width: parent.width
            anchors.bottom: parent.top; anchors.bottomMargin: Style.stepTight
            height: Math.ceil(captionLine.height)
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideMiddle
            text: page.store.notice
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }

        // The list could not be read: say so, and touch nothing
        Text {
            visible: page.store.problem !== ""
            anchors.top: parent.top
            width: parent.width
            wrapMode: Text.Wrap
            text: Words.tr("{problem}. Nothing has been changed.", { problem: page.store.problem })
            color: Theme.waitingText
            font.family: Style.uiFamily
            font.pixelSize: Style.body
        }

        Item {
            id: body
            visible: page.store.problem === ""
            anchors.top: parent.top
            anchors.bottom: foot.visible ? foot.top : parent.bottom; anchors.bottomMargin: foot.visible ? Style.stepItem : 0
            width: parent.width

            // Search, and adding, for the two lists
            Item {
                id: bar
                visible: page.mode !== "make" && page.mode !== "copy" && page.form === null && !page.addingCode
                width: parent.width
                height: Style.fieldHeight
                FindBox {
                    id: search
                    anchors.left: parent.left; anchors.right: addAct.left; anchors.rightMargin: Style.stepGroup
                    hint: page.mode === "codes" ? Words.tr("Find a code") : Words.tr("Find a login")
                    // Enter takes the first one found: a login opens, a code is copied
                    onAccepted: {
                        if (page.mode === "codes") { if (page.foundCodes.length > 0) page.store.copy(page.foundCodes[0].id, "code"); }
                        else if (page.foundLogins.length > 0) { page.store.hide(); page.openId = page.foundLogins[0].id; }
                    }
                }
                Act {
                    id: addAct
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    strong: true
                    text: page.mode === "codes" ? Words.tr("Add a code") : Words.tr("Add a login")
                    onClicked: { if (page.mode === "codes") { page.addingCode = true; codeText.take(); } else page.writeLogin(null, ""); }
                }
            }

            // ---- Logins
            ListView {
                id: loginList
                Follow { view: loginList }
                Fades { view: loginList }
                visible: page.mode === "logins" && page.form === null
                anchors.top: bar.bottom; anchors.topMargin: Style.stepItem
                anchors.bottom: parent.bottom
                x: -page.reach
                width: parent.width + page.reach * 2
                clip: true
                model: page.foundLogins
                delegate: Column {
                    id: login
                    required property var modelData
                    required property int index
                    readonly property bool open: page.openId === modelData.id
                    readonly property bool asked: page.askId === modelData.id
                    readonly property bool seen: page.store.shownId === modelData.id
                    width: loginList.width

                    Rectangle { visible: login.index > 0; x: page.reach; width: parent.width - page.reach * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                    Pressable {
                        x: page.reach - Style.stepItem
                        width: parent.width - x * 2
                        height: Sizes.rowHeight
                        accessibleName: login.modelData.name
                        keyboard: true
                        onClicked: { page.askId = ""; page.store.hide(); page.openId = login.open ? "" : login.modelData.id; }
                        Rectangle {
                            id: loginTile
                            anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Sizes.tile; height: Sizes.tile; radius: Style.slotRadius
                            color: Theme.tint(Style.fillTile)
                            Text {
                                anchors.centerIn: parent
                                text: (login.modelData.name).trim().charAt(0).toUpperCase()
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                font.family: Style.uiFamily
                                font.pixelSize: Style.subtitle
                                font.weight: 600
                            }
                        }
                        Column {
                            anchors.left: loginTile.right; anchors.leftMargin: Style.stepGroup
                            anchors.right: chev.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepHair
                            Text {
                                width: parent.width
                                text: login.modelData.name
                                horizontalAlignment: Text.AlignLeft
                                color: Theme.foreground
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.subtitle
                                font.weight: 500
                            }
                            Text {
                                width: parent.width
                                visible: text !== ""
                                text: login.modelData.username || ""
                                horizontalAlignment: Text.AlignLeft
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                            }
                        }
                        Icon {
                            id: chev
                            anchors.right: parent.right; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron"
                            size: Style.iconSmall
                            rotation: login.open ? 90 : 0
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                        }
                    }
                    Rectangle {
                        visible: login.open
                        x: page.reach
                        width: parent.width - page.reach * 2
                        height: opened.height
                        radius: Style.rowRadius
                        color: Theme.tint(Style.fillField)
                    Column {
                        id: opened
                        x: Style.stepGroup
                        width: parent.width - Style.stepGroup * 2
                        topPadding: Style.stepSnug
                        bottomPadding: Style.stepSnug

                        Line {
                            visible: !!login.modelData.username
                            label: Words.tr("Name")
                            value: login.modelData.username || ""
                            Act { text: Words.tr("Copy"); onClicked: page.store.copy(login.modelData.id, "username") }
                        }
                        Line {
                            label: Words.tr("Password")
                            mono: true
                            value: login.seen ? page.store.shown : "••••••••••••"
                            Act { text: login.seen ? Words.tr("Hide") : Words.tr("Show"); onClicked: login.seen ? page.store.hide() : page.store.show(login.modelData.id) }
                            Act { text: Words.tr("Copy"); onClicked: page.store.copy(login.modelData.id, "password") }
                        }
                        Line {
                            visible: login.modelData.code === true
                            label: Words.tr("Sign-in code")
                            mono: true
                            value: page.store.spaced(page.store.code(login.modelData.id)) || (page.store.codeless(login.modelData.id) ? Words.tr("Could not make the code") : "…")
                            Ring {
                                anchors.verticalCenter: parent.verticalCenter
                                period: login.modelData.period || 30
                                remaining: page.store.left(login.modelData.id)
                            }
                            Act { text: Words.tr("Copy"); onClicked: page.store.copy(login.modelData.id, "code") }
                        }
                        Line { visible: !!login.modelData.url; label: Words.tr("Address"); value: login.modelData.url || "" }
                        Text {
                            visible: !!login.modelData.notes
                            width: parent.width
                            topPadding: Style.stepSnug; bottomPadding: Style.stepSnug
                            wrapMode: Text.Wrap
                            text: login.modelData.notes || ""
                            textFormat: Text.PlainText
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                        Row {
                            visible: !login.asked
                            topPadding: Style.stepTight
                            spacing: Style.stepItem
                            Act { text: Words.tr("Change"); onClicked: page.writeLogin(login.modelData, "") }
                            Act { text: Words.tr("Take out"); danger: true; onClicked: page.askId = login.modelData.id }
                        }
                        // Asked first: the question wraps to the box, and its two answers sit under it.
                        Column {
                            visible: login.asked
                            width: parent.width
                            topPadding: Style.stepTight
                            spacing: Style.stepItem
                            Text {
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: Words.tr("Take {name} and its password out? This is not undone.", { name: login.modelData.name })
                                color: Theme.foreground
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                            }
                            Row {
                                spacing: Style.stepItem
                                Act { text: Words.tr("Take out"); danger: true; onClicked: { page.askId = ""; page.openId = ""; page.store.remove(login.modelData.id); } }
                                Act { text: Words.tr("Keep"); onClicked: page.askId = "" }
                            }
                        }
                    }
                    }
                    Item { visible: login.open; width: 1; height: Style.stepItem }
                }
            }
            Text {
                visible: loginList.visible && page.store.loaded && page.foundLogins.length === 0
                anchors.top: bar.bottom; anchors.topMargin: Style.stepRegion
                width: parent.width
                wrapMode: Text.Wrap
                text: page.query !== "" ? Words.tr("No login has “{query}” in its name.", { query: page.query.trim() })
                    : Words.tr("No logins yet. Add one, and its password is kept where your other keys are.")
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                font.family: Style.uiFamily
                font.pixelSize: Style.body
            }

            // Writing a login, new or changed: each field keeps its name above it
            Editor {
                visible: page.mode === "logins" && page.form !== null
                TypeBox { id: nameField; width: parent.width; label: Words.tr("Name"); hint: Words.tr("GitHub, the bank"); onAccepted: userField.take() }
                Grid {
                    id: pairs
                    width: parent.width
                    columns: width >= Sizes.formPair ? 2 : 1
                    spacing: Style.stepGroup
                    readonly property real cell: (width - spacing * (columns - 1)) / columns
                    TypeBox { id: userField; width: pairs.cell; label: Words.tr("User name or email"); onAccepted: passField.take() }
                    Item {
                        width: pairs.cell
                        height: passField.height
                        TypeBox {
                            id: passField
                            anchors.left: parent.left; anchors.right: makeOne.left; anchors.rightMargin: Style.stepItem
                            secret: true
                            label: page.form !== null && page.form.id !== "" ? Words.tr("New password (optional)") : Words.tr("Password")
                            onAccepted: urlField.take()
                        }
                        Act {
                            id: makeOne
                            anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.bottomMargin: (Style.fieldHeight - height) / 2
                            text: Words.tr("Make one")
                            enabled: page.store.made !== ""
                            onClicked: { passField.text = page.store.made; passField.shown = true; page.store.make(); }
                        }
                    }
                    TypeBox { id: urlField; width: pairs.cell; label: Words.tr("Address"); hint: "github.com"; onAccepted: seedField.take() }   // words: an address reads the same everywhere
                    TypeBox {
                        id: seedField
                        secret: true
                        width: pairs.cell
                        mono: true
                        label: page.form !== null && page.form.code && !page.dropCode ? Words.tr("New sign-in code key (optional)")
                            : Words.tr("Sign-in key under the QR code (optional)")
                        onAccepted: notesField.take()
                    }
                }
                TypeBox { id: notesField; width: parent.width; label: Words.tr("Note"); onAccepted: page.keepLogin() }
                Flow {
                    width: parent.width
                    topPadding: Style.stepItem
                    spacing: Style.stepItem
                    Act { text: Words.tr("Keep"); strong: true; onClicked: page.keepLogin() }
                    Act { text: Words.tr("Cancel"); onClicked: page.back() }
                    Act {
                        visible: page.form !== null && page.form.code
                        text: page.dropCode ? Words.tr("Its code will be taken off") : Words.tr("Take its code off")
                        onClicked: page.dropCode = !page.dropCode
                    }
                }
            }

            // ---- Codes
            Editor {
                visible: page.mode === "codes" && page.addingCode
                TypeBox { id: codeText; secret: true; width: parent.width; mono: true; label: Words.tr("The key the site shows, or its otpauth:// address"); onAccepted: page.keepCode() }
                Grid {
                    id: codePair
                    width: parent.width
                    columns: width >= Sizes.formPair ? 2 : 1
                    spacing: Style.stepGroup
                    readonly property real cell: (width - spacing * (columns - 1)) / columns
                    TypeBox { id: codeSite; width: codePair.cell; label: Words.tr("Site"); hint: "GitHub"; onAccepted: page.keepCode() }   // words: a site's own name
                    TypeBox { id: codeAccount; width: codePair.cell; label: Words.tr("Your account there"); onAccepted: page.keepCode() }
                }
                Flow {
                    width: parent.width
                    topPadding: Style.stepItem
                    spacing: Style.stepItem
                    Act { text: Words.tr("Keep"); strong: true; onClicked: page.keepCode() }
                    Act { text: Words.tr("Read its QR code on the screen"); onClicked: { page.discardDraft(); page.store.scan(); } }
                    Act { text: Words.tr("Cancel"); onClicked: page.back() }
                }
            }
            ListView {
                id: codeList
                Follow { view: codeList }
                Fades { view: codeList }
                visible: page.mode === "codes" && !page.addingCode
                anchors.top: bar.bottom; anchors.topMargin: Style.stepItem
                anchors.bottom: parent.bottom
                x: -page.reach
                width: parent.width + page.reach * 2
                clip: true
                model: page.foundCodes
                delegate: Column {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property bool asked: page.askId === modelData.id
                    readonly property string title: [modelData.issuer, modelData.account].filter(t => t !== "").join(" · ") || Words.tr("A sign-in code")
                    width: codeList.width

                    Rectangle { visible: entry.index > 0; x: page.reach; width: parent.width - page.reach * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                    Pressable {
                        id: line
                        x: page.reach - Style.stepItem
                        width: parent.width - x * 2
                        height: Sizes.rowHeight
                        accessibleName: Words.tr("Copy the code for {title}", { title: entry.title })
                        keyboard: true
                        onClicked: page.store.copy(entry.modelData.id, "code")
                        TapHandler { acceptedDevices: PointerDevice.TouchScreen; onTapped: line.forceActiveFocus() }
                        Rectangle {
                            id: codeTile
                            anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Sizes.tile; height: Sizes.tile; radius: Style.slotRadius
                            color: Theme.tint(Style.fillTile)
                            Text {
                                anchors.centerIn: parent
                                text: (entry.modelData.issuer || entry.modelData.account || "#").trim().charAt(0).toUpperCase()
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                font.family: Style.uiFamily
                                font.pixelSize: Style.subtitle
                                font.weight: 600
                            }
                        }
                        Column {
                            anchors.left: codeTile.right; anchors.leftMargin: Style.stepGroup
                            anchors.right: digits.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepHair
                            Text {
                                width: parent.width
                                text: entry.modelData.issuer || entry.modelData.account || Words.tr("A sign-in code")
                                color: Theme.foreground
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.subtitle
                                font.weight: 500
                            }
                            Text {
                                width: parent.width
                                visible: entry.modelData.issuer !== "" && entry.modelData.account !== ""
                                text: entry.modelData.account
                                horizontalAlignment: Text.AlignLeft
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                            }
                        }
                        Text {
                            id: digits
                            anchors.right: ring.left; anchors.rightMargin: Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property bool none: page.store.codeless(entry.modelData.id)
                            text: none ? Words.tr("Could not make the code") : page.store.spaced(page.store.code(entry.modelData.id)) || "…"
                            color: none ? Theme.withAlpha(Theme.foreground, Style.textDim) : ring.remaining <= 5 && ring.remaining > 0 ? Theme.waitingText : Theme.foreground
                            font.family: none ? Style.uiFamily : Style.monoFamily
                            font.pixelSize: none ? Style.caption : Style.heading
                        }
                        Ring {
                            id: ring
                            visible: !digits.none
                            anchors.right: out.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            period: entry.modelData.period || 30
                            remaining: page.store.left(entry.modelData.id)
                        }
                        Pressable {
                            id: out
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: Sizes.buttonHeight; height: Sizes.buttonHeight
                            // On the row in use, a finger's too; its room stays, so nothing moves
                            opacity: line.hovered || line.activeFocus || hovered || activeFocus || entry.asked ? 1 : 0
                            keyboard: true
                            accessibleName: Words.tr("Take {title} out", { title: entry.title })
                            onClicked: page.askId = entry.asked ? "" : entry.modelData.id
                            Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                        }
                    }
                    // Asked first: the question wraps to the row's width, and its two answers sit under it.
                    Column {
                        visible: entry.asked
                        x: page.reach
                        width: parent.width - page.reach * 2
                        spacing: Style.stepItem
                        bottomPadding: Style.stepGroup
                        Text {
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: Words.tr("Take this code out? The site will still ask for it.")
                            color: Theme.foreground
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                        Row {
                            spacing: Style.stepItem
                            Act { text: Words.tr("Take out"); danger: true; onClicked: { page.askId = ""; page.store.remove(entry.modelData.id); } }
                            Act { text: Words.tr("Keep"); onClicked: page.askId = "" }
                        }
                    }
                }
            }
            Text {
                visible: codeList.visible && page.store.loaded && page.foundCodes.length === 0
                anchors.top: bar.bottom; anchors.topMargin: Style.stepRegion
                width: parent.width
                wrapMode: Text.Wrap
                text: page.query !== "" ? Words.tr("No code is for “{query}”.", { query: page.query.trim() })
                    : Words.tr("No sign-in codes yet. When a site offers an authenticator app, add its key here, or read its QR code off the screen, and the six digits it asks for are a press away.")
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                font.family: Style.uiFamily
                font.pixelSize: Style.body
            }

            // ---- A new password
            Column {
                visible: page.mode === "make"
                width: parent.width
                spacing: Style.stepBlock
                Text {
                    width: parent.width
                    wrapMode: Text.WrapAnywhere
                    text: page.store.made || "…"
                    textFormat: Text.PlainText
                    color: Theme.foreground
                    font.family: Style.monoFamily
                    font.pixelSize: Style.heading
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    opacity: page.store.made === "" ? 0 : 1
                    text: Words.tr("{n} characters, each drawn at random: {bits} bits, which is 2 to the power {bits} guesses.", { n: page.store.length, bits: page.store.madeBits })
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    Act { text: Words.tr("Shorter"); enabled: page.store.length > 8; onClicked: { page.store.length -= 4; page.store.make(); } }
                    Act { text: Words.tr("Longer"); enabled: page.store.length < 64; onClicked: { page.store.length += 4; page.store.make(); } }
                    Act { text: page.store.symbols ? Words.tr("Without signs") : Words.tr("With signs"); onClicked: { page.store.symbols = !page.store.symbols; page.store.make(); } }
                    Act { text: Words.tr("Another"); onClicked: page.store.make() }
                }
                Flow {
                    width: parent.width
                    enabled: page.store.made !== ""
                    spacing: Style.stepItem
                    Act { text: Words.tr("Copy"); strong: true; onClicked: page.store.copyMade() }
                    Act { text: Words.tr("Keep it in a new login"); onClicked: { const made = page.store.made; page.store.make(); page.writeLogin(null, made); } }
                }
            }
        }

        // ---- A backup: one sealed file to keep or carry. Taller than a short window, so it scrolls between the
        // notice and the foot (a touchpad, a wheel, or dragging), and stops at its ends.
        Flickable {
            id: backup
            visible: page.mode === "copy" && page.store.problem === ""
            anchors.top: parent.top
            anchors.bottom: foot.visible ? foot.top : parent.bottom; anchors.bottomMargin: foot.visible ? Style.stepItem : 0
            width: parent.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Follow { view: backup }
            Fades { view: backup }
            flickableDirection: Flickable.VerticalFlick
            contentWidth: width
            contentHeight: backupColumn.height
            Column {
                id: backupColumn
                width: backup.width
                spacing: Style.stepGroup
                Text {
                    width: parent.width
                    text: Words.tr("One sealed file")
                    color: Theme.foreground
                    font.family: Style.uiFamily
                    font.pixelSize: Style.heading
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.25
                    text: Words.tr("Every login and code in one file, sealed to a key made on this computer. The key is post-quantum, so a copy taken today stays shut to the machines of later years. Keep the file anywhere; without the key it is noise.")
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.family: Style.uiFamily
                    font.pixelSize: Style.body
                }
                Row {
                    Act { text: Words.tr("Write a copy to Documents"); strong: true; onClicked: page.store.exportCopy() }
                }
                Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                Line {
                    label: Words.tr("Its key")
                    mono: true
                    value: page.store.shownId === "key" ? page.store.shown : "••••••••••••••••••••••••"
                    Act { text: page.store.shownId === "key" ? Words.tr("Hide") : Words.tr("Show"); onClicked: page.store.shownId === "key" ? page.store.hide() : page.store.showKey() }
                    Act { visible: page.store.shownId === "key"; text: Words.tr("Copy"); onClicked: page.store.copyKey() }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Words.tr("Write the key down, or keep it somewhere that is not this computer. Whoever has the file and the key has your Vault.")
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                }
                Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                TypeBox { id: copyFile; width: Math.min(parent.width, Sizes.form); label: Words.tr("Path to a sealed copy (.age)"); onAccepted: copyKeyField.take() }
                TypeBox { id: copyKeyField; width: Math.min(parent.width, Sizes.form); secret: true; label: Words.tr("Its key, if the copy was made on another computer"); onAccepted: bring.clicked() }
                Row {
                    Act {
                        id: bring
                        text: Words.tr("Bring it in")
                        onClicked: {
                            if (copyFile.text.trim() === "") { page.store.say(Words.tr("Say which file first")); copyFile.take(); return; }
                            page.store.importCopy(copyFile.text.trim(), copyKeyField.text.trim()); copyKeyField.text = "";
                        }
                    }
                }
            }
        }

        // Where the secrets are. Without a keyring they are less safe, so a small amber mark says to read it.
        Item {
            id: foot
            readonly property bool loose: page.store.store !== "keyring"
            anchors.bottom: parent.bottom
            width: parent.width
            implicitHeight: footWords.implicitHeight
            height: implicitHeight
            // A window too short for the search and a few lines under it keeps them, and this steps aside.
            visible: page.store.store !== ""
                && frame.height - implicitHeight - Style.stepItem >= Style.fieldHeight + Style.stepItem + 4 * Math.ceil(captionLine.height)
            Icon { id: footMark; visible: foot.loose; y: (Math.ceil(captionLine.height) - height) / 2; name: "warn"; size: Style.iconSmall; color: Theme.waiting }
            Text {
                id: footWords
                x: foot.loose ? footMark.width + Style.stepSnug : 0
                width: parent.width - x
                wrapMode: Text.Wrap
                text: foot.loose ? Words.tr("No keyring answered, so passwords and code keys are in files only you can read.")
                    : Words.tr("Passwords and code keys are in your login keyring, locked with your password.")
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                font.family: Style.uiFamily
                font.pixelSize: Style.caption
            }
        }
    }
}
