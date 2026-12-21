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

    function switchPage(target) {
        askId = "";
        store.hide();
        form = null;
        addingCode = false;
        mode = target;
        if (search.visible) search.take();
    }
    function writeLogin(login, password) {
        store.hide();
        form = login ? { id: login.id, code: login.code === true } : { id: "", code: false };
        dropCode = false;
        nameField.text = login ? login.name : "";
        userField.text = login ? login.username : "";
        passField.text = password || "";
        passField.plain = (password || "") !== "";
        urlField.text = login ? login.url : "";
        seedField.text = "";
        notesField.text = login ? login.notes : "";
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
        if (askId !== "") { askId = ""; return true; }
        if (form !== null) { form = null; passField.text = ""; seedField.text = ""; return true; }
        if (addingCode) { addingCode = false; codeText.text = ""; return true; }
        if (query !== "") { search.text = ""; return true; }
        if (openId !== "") { openId = ""; store.hide(); return true; }
        if (mode === "copy" && store.shownId === "key") { store.hide(); return true; }
        return false;
    }

    Connections {
        target: page.store
        function onSaved(id) {
            if (page.form !== null) { page.form = null; passField.text = ""; seedField.text = ""; page.openId = id; page.store.say(Words.tr("Kept in Vault")); }
            if (page.addingCode) { page.addingCode = false; codeText.text = ""; codeSite.text = ""; codeAccount.text = ""; page.store.say(Words.tr("The code is in Vault")); }
        }
    }
    onModeChanged: { askId = ""; store.hide(); if (mode !== "make" && mode !== "copy" && form === null && !addingCode) search.take(); }
    Component.onCompleted: search.take()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { if (!page.back()) page.closeRequested(); event.accepted = true; }
        else if (event.modifiers & Qt.ControlModifier) {
            const to = { [Qt.Key_1]: "logins", [Qt.Key_2]: "codes", [Qt.Key_3]: "make", [Qt.Key_4]: "copy" }[event.key];
            if (to) { page.switchPage(to); event.accepted = true; }
            else if (event.key === Qt.Key_N) { if (page.mode === "codes") { page.addingCode = true; codeText.take(); } else page.writeLogin(null, ""); event.accepted = true; }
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

    // A line to type on, with what belongs there said faintly until you do. secret: dots, and a Show. find: the
    // line that looks through a list, drawn as every app's find field is (a faint capsule with a lens). The accent
    // marks the line only while it has the keys in the window you are in.
    component Field: Item {
        id: field
        property alias text: input.text
        property string hint: ""
        property bool secret: false
        onVisibleChanged: if (!visible && secret) { input.text = ""; plain = false; }
        onTextChanged: if (secret && !text) plain = false
        Window.onActiveChanged: if (!Window.active && secret) plain = false
        property bool plain: false
        property bool mono: false
        property bool find: false
        readonly property bool typing: input.activeFocus && Window.active
        readonly property int inset: find ? Style.stepGroup + Style.icon + Style.stepItem : 0
        signal accepted()
        function take() { input.forceActiveFocus(); }
        implicitHeight: Sizes.fieldHeight
        Rectangle {
            visible: field.find
            anchors.fill: parent
            radius: Math.min(height / 2, Style.fieldRadius)
            color: Theme.tint(field.typing ? Style.fillSelected : Style.fillHover)
            border.width: Style.hairline
            border.color: field.typing ? Theme.accent : Theme.tint(Style.lineHair)
            Behavior on border.color { ColorAnimation { duration: Style.recolor } }
            Icon {
                anchors.left: parent.left; anchors.leftMargin: Style.stepGroup
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: Style.icon
            }
        }
        Text {
            anchors.left: parent.left; anchors.leftMargin: field.inset
            anchors.right: input.right; anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: field.hint
            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
            elide: Text.ElideRight
            font.family: Style.uiFamily
            font.pixelSize: Style.body
        }
        TextInput {
            id: input
            anchors.left: parent.left; anchors.leftMargin: field.inset
            anchors.right: peek.visible ? peek.left : parent.right; anchors.rightMargin: field.find ? Style.stepGroup : 0
            anchors.verticalCenter: parent.verticalCenter
            enabled: field.visible
            Accessible.name: field.hint
            inputMethodHints: field.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase : Qt.ImhNone
            clip: true
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            echoMode: field.secret && !field.plain ? TextInput.Password : TextInput.Normal
            font.family: field.mono || (field.secret && field.plain) ? Style.monoFamily : Style.uiFamily
            font.pixelSize: Style.body
            onAccepted: field.accepted()
        }
        Act {
            id: peek
            visible: field.secret && input.text !== ""
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            text: field.plain ? Words.tr("Hide") : Words.tr("Show")
            onClicked: field.plain = !field.plain
        }
        Rectangle {
            visible: !field.find
            anchors.bottom: parent.bottom
            width: parent.width; height: Style.hairline
            color: field.typing ? Theme.accent : Theme.tint(Style.lineHair)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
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
            color: Theme.muted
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
                height: Sizes.fieldHeight
                Field {
                    id: search
                    find: true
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
                visible: page.mode === "logins" && page.form === null
                anchors.top: bar.bottom; anchors.topMargin: Style.stepItem
                anchors.bottom: parent.bottom
                width: parent.width
                clip: true
                model: page.foundLogins
                delegate: Column {
                    id: login
                    required property var modelData
                    readonly property bool open: page.openId === modelData.id
                    readonly property bool asked: page.askId === modelData.id
                    readonly property bool seen: page.store.shownId === modelData.id
                    width: loginList.width

                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                    Pressable {
                        width: parent.width
                        height: Sizes.rowHeight
                        accessibleName: login.modelData.name
                        keyboard: true
                        onClicked: { page.askId = ""; page.store.hide(); page.openId = login.open ? "" : login.modelData.id; }
                        Rectangle {
                            id: loginTile
                            anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Sizes.tile; height: Sizes.tile; radius: Style.stepTight
                            color: Theme.accentTint(0.12)
                            Text {
                                anchors.centerIn: parent
                                text: (login.modelData.name).trim().charAt(0).toUpperCase()
                                color: Theme.accent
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
                                text: login.modelData.username
                                horizontalAlignment: Text.AlignLeft
                                color: Theme.muted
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
                            color: Theme.muted
                        }
                    }
                    Rectangle {
                        visible: login.open
                        width: parent.width
                        height: opened.height
                        radius: Style.fieldRadius
                        color: Theme.tint(0.04)
                    Column {
                        id: opened
                        x: Style.stepGroup
                        width: parent.width - Style.stepGroup * 2
                        topPadding: Style.stepSnug
                        bottomPadding: Style.stepSnug

                        Line {
                            visible: login.modelData.username !== ""
                            label: Words.tr("Name")
                            value: login.modelData.username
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
                            value: page.store.spaced(page.store.code(login.modelData.id)) || (page.store.codesFailed ? Words.tr("Could not make the code") : "…")
                            Ring {
                                anchors.verticalCenter: parent.verticalCenter
                                period: login.modelData.period || 30
                                remaining: page.store.left(login.modelData.id)
                            }
                            Act { text: Words.tr("Copy"); onClicked: page.store.copy(login.modelData.id, "code") }
                        }
                        Line { visible: login.modelData.url !== ""; label: Words.tr("Address"); value: login.modelData.url }
                        Text {
                            visible: login.modelData.notes !== ""
                            width: parent.width
                            topPadding: Style.stepSnug; bottomPadding: Style.stepSnug
                            wrapMode: Text.Wrap
                            text: login.modelData.notes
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
                color: Theme.muted
                font.family: Style.uiFamily
                font.pixelSize: Style.body
            }

            // Writing a login, new or changed
            Column {
                visible: page.mode === "logins" && page.form !== null
                width: parent.width
                spacing: Style.stepTight
                Field { id: nameField; width: parent.width; hint: Words.tr("What it is for: GitHub, the bank"); onAccepted: userField.take() }
                Field { id: userField; width: parent.width; hint: Words.tr("Who you are there: a name or an email address"); onAccepted: passField.take() }
                Item {
                    width: parent.width
                    height: Sizes.fieldHeight
                    Field {
                        id: passField
                        anchors.left: parent.left; anchors.right: makeOne.left; anchors.rightMargin: Style.stepItem
                        secret: true
                        hint: page.form !== null && page.form.id !== "" ? Words.tr("New password (optional)") : Words.tr("Password")
                        onAccepted: urlField.take()
                    }
                    Act {
                        id: makeOne
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: Words.tr("Make one")
                        onClicked: { passField.text = page.store.made; passField.plain = true; page.store.make(); }
                    }
                }
                Field { id: urlField; width: parent.width; hint: Words.tr("Its address, if you like"); onAccepted: seedField.take() }
                Field {
                    id: seedField
                    secret: true
                    width: parent.width
                    mono: true
                    hint: page.form !== null && page.form.code && !page.dropCode ? Words.tr("New sign-in code key (optional)")
                        : Words.tr("Sign-in key under the QR code (optional)")
                    onAccepted: notesField.take()
                }
                Field { id: notesField; width: parent.width; hint: Words.tr("A note"); onAccepted: page.keepLogin() }
                Row {
                    topPadding: Style.stepGroup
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
            Column {
                id: codeForm
                visible: page.mode === "codes" && page.addingCode
                width: parent.width
                spacing: Style.stepTight
                Field { id: codeText; secret: true; width: parent.width; mono: true; hint: Words.tr("The key the site shows, or its otpauth:// address"); onAccepted: page.keepCode() }
                Field { id: codeSite; width: parent.width; hint: Words.tr("The site: GitHub"); onAccepted: page.keepCode() }
                Field { id: codeAccount; width: parent.width; hint: Words.tr("Your account there"); onAccepted: page.keepCode() }
                Row {
                    topPadding: Style.stepGroup
                    spacing: Style.stepItem
                    Act { text: Words.tr("Keep"); strong: true; onClicked: page.keepCode() }
                    Act { text: Words.tr("Read its QR code on the screen"); onClicked: { page.addingCode = false; page.store.scan(); } }
                    Act { text: Words.tr("Cancel"); onClicked: page.back() }
                }
            }
            ListView {
                id: codeList
                visible: page.mode === "codes" && !page.addingCode
                anchors.top: bar.bottom; anchors.topMargin: Style.stepItem
                anchors.bottom: parent.bottom
                width: parent.width
                clip: true
                model: page.foundCodes
                delegate: Column {
                    id: entry
                    required property var modelData
                    readonly property bool asked: page.askId === modelData.id
                    readonly property string title: [modelData.issuer, modelData.account].filter(t => t !== "").join(" · ") || Words.tr("A sign-in code")
                    width: codeList.width

                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                    Pressable {
                        width: parent.width
                        height: Sizes.rowHeight
                        accessibleName: Words.tr("Copy the code for {title}", { title: entry.title })
                        keyboard: true
                        onClicked: page.store.copy(entry.modelData.id, "code")
                        Rectangle {
                            id: codeTile
                            anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Sizes.tile; height: Sizes.tile; radius: Style.stepTight
                            color: Theme.accentTint(0.12)
                            Text {
                                anchors.centerIn: parent
                                text: (entry.modelData.issuer || entry.modelData.account || "#").trim().charAt(0).toUpperCase()
                                color: Theme.accent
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
                                color: Theme.muted
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                            }
                        }
                        Text {
                            id: digits
                            anchors.right: ring.left; anchors.rightMargin: Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            text: page.store.spaced(page.store.code(entry.modelData.id)) || (page.store.codesFailed ? Words.tr("Could not make the code") : "…")
                            color: ring.remaining <= 5 && ring.remaining > 0 ? Theme.waitingText : Theme.foreground
                            font.family: Style.monoFamily
                            font.pixelSize: Style.heading
                        }
                        Ring {
                            id: ring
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
                            accessibleName: Words.tr("Take {title} out", { title: entry.title })
                            onClicked: page.askId = entry.asked ? "" : entry.modelData.id
                            Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.muted }
                        }
                    }
                    // Asked first: the question wraps to the row's width, and its two answers sit under it.
                    Column {
                        visible: entry.asked
                        x: Style.stepItem
                        width: parent.width - Style.stepItem * 2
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
                color: Theme.muted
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
                    text: page.store.made
                    color: Theme.foreground
                    font.family: Style.monoFamily
                    font.pixelSize: Style.heading
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Words.tr("{n} characters, each drawn at random: {bits} bits, which is 2 to the power {bits} guesses.", { n: page.store.length, bits: page.store.madeBits })
                    color: Theme.muted
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                }
                Row {
                    spacing: Style.stepItem
                    Act { text: Words.tr("Shorter"); onClicked: { page.store.length = Math.max(8, page.store.length - 4); page.store.make(); } }
                    Act { text: Words.tr("Longer"); onClicked: { page.store.length = Math.min(64, page.store.length + 4); page.store.make(); } }
                    Act { text: page.store.symbols ? Words.tr("Without signs") : Words.tr("With signs"); onClicked: { page.store.symbols = !page.store.symbols; page.store.make(); } }
                    Act { text: Words.tr("Another"); onClicked: page.store.make() }
                }
                Row {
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
                    color: Theme.muted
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
                    color: Theme.muted
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                }
                Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                Field { id: copyFile; width: parent.width; hint: Words.tr("Path to a sealed copy (.age)"); onAccepted: copyKeyField.take() }
                Field { id: copyKeyField; width: parent.width; secret: true; hint: Words.tr("Its key, if the copy was made on another computer"); onAccepted: bring.clicked() }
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

        // More above or below: the page fades into the window's ground there, rather than ending on a cut line.
        Rectangle {
            anchors { left: backup.left; right: backup.right; top: backup.top }
            height: Style.fadeEdge
            visible: backup.visible && backup.contentY > 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.background }
                GradientStop { position: 1.0; color: Theme.withAlpha(Theme.background, 0) }
            }
        }
        Rectangle {
            anchors { left: backup.left; right: backup.right; bottom: backup.bottom }
            height: Style.fadeEdge
            visible: backup.visible && backup.contentY < backup.contentHeight - backup.height - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.withAlpha(Theme.background, 0) }
                GradientStop { position: 1.0; color: Theme.background }
            }
        }

        // Where the secrets are
        Text {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            wrapMode: Text.Wrap
            // A window too short for the search and a few lines under it keeps them, and this steps aside.
            visible: page.store.store !== ""
                && frame.height - implicitHeight - Style.stepItem >= Sizes.fieldHeight + Style.stepItem + 4 * Math.ceil(captionLine.height)
            text: page.store.store === "keyring" ? Words.tr("Passwords and code keys are in your login keyring, locked with your password.")
                : Words.tr("No keyring answered, so passwords and code keys are in files only you can read.")
            color: page.store.store === "keyring" ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.waitingText
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }
    }
}
