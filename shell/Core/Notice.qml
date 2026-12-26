// A notice: the Core widens to say one thing and settles back. Takumi's own (volume, brightness, a theme, a
// command that ran; `takumi notice` over IPC) and messages from apps share it: an app's icon with the number
// of its messages waiting, a picture (a screenshot), a colour (an icon written as "#5ad7ff"), a meter, a
// one-time code to copy, the app's own buttons, and "3 more" when others wait behind it. The time, the song and what else
// was at rest stay at its end (Beside.qml). The pointer resting on it keeps it. A press acts on it (opens what it is about, or the app's default action), the right button
// puts it away, and so does a flick sideways (a drag, or two fingers on a touchpad); "3 more" brings the next one.
// See docs/notifications.md.
import QtQuick
import QtQuick.Window
import Quickshell
import "../Look"
import "../Look/Apart.js" as Apart
import "../Parts"

Item {
    id: notice
    required property var core
    property var owner: null           // the Core at rest, whose time and song stay beside the words (Beside.qml)
    signal todayRequested()
    readonly property bool swatch: /^#[0-9a-fA-F]{6}$/.test(core.noticeIcon)
    readonly property var actions: core.noticeActions ?? []
    // Something failed (Takumi's own notices say so with the warn mark): the mark in the danger ink and a red
    // hairline round the Core, so a failure never reads as one more piece of news. Red text plus a hairline.
    readonly property bool failed: core.noticeIcon === "warn"
    // Links in an app's message (the notification spec's <a href="…">, or an address written out) open in the
    // browser. Only web and mail links: a message never opens a file or runs anything. The line on show draws
    // them in the accent; a link elsewhere in the message gets an "Open link" button.
    readonly property string body: core.noticeSource ? String(core.noticeSource.body ?? "") : ""
    readonly property var links: linksIn(body)
    readonly property string detailMarkup: linked(core.noticeDetail, links)
    readonly property string hiddenLink: links.length && detailMarkup.indexOf("<a ") < 0 ? links[0].href : ""
    function safe(href) { return /^(https?:\/\/|mailto:)/i.test(href); }
    function linksIn(text) {
        const out = [], re = /<a\s[^>]*href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
        let m;
        while ((m = re.exec(text)) !== null) {
            const href = core.plain(m[1]).trim();
            if (safe(href)) out.push({ text: core.plain(m[2]).trim(), href: href });
        }
        const bare = /\bhttps?:\/\/[^\s<>"']+/gi, plain = core.plain(text.replace(/<a\s[\s\S]*?<\/a>/gi, " "));
        while ((m = bare.exec(plain)) !== null) {
            // Keep balanced punctuation in paths and IPv6 hosts. Only
            // discard an unmatched closing bracket at the end of a link.
            const href = m[0], last = { ")": "(", "]": "[", "}": "{" };
            const depth = { "(": 0, "[": 0, "{": 0 };
            let end = 0;
            for (let i = 0; i < href.length; i++) {
                const c = href[i];
                if (c in depth) depth[c]++;
                if (c in last) {
                    if (!depth[last[c]]) continue;
                    depth[last[c]]--;
                }
                if (!".,;:!?".includes(c)) end = i + 1;
            }
            const link = href.slice(0, end);
            if (/^https?:\/\/.+/i.test(link)) out.push({ text: link, href: link });
        }
        return out;
    }
    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;"); }
    // The line, escaped, with each link's words (or the address itself) made a link, first come first.
    function linked(line, ls) {
        if (!line) return "";
        const spans = [];
        for (const l of ls) {
            const at = l.text ? line.indexOf(l.text) : -1;
            if (at < 0 || spans.some(s => at < s.end && at + l.text.length > s.start)) continue;
            spans.push({ start: at, end: at + l.text.length, href: l.href });
        }
        spans.sort((a, b) => a.start - b.start);
        let out = "", from = 0;
        for (const s of spans) {
            out += esc(line.slice(from, s.start)) + '<a href="' + esc(s.href) + '">' + esc(line.slice(s.start, s.end)) + "</a>";
            from = s.end;
        }
        return out + esc(line.slice(from));
    }
    function openLink(href) {
        if (!safe(href)) return;
        Quickshell.execDetached(Apart.argv(["gio", "open", href]));
        core.dismissNotice();
    }
    // Measure against the output, never the capsule while it is animating.
    readonly property int inset: Style.corePadLeft + Style.corePadRight + Style.stepTight
    readonly property int whole: Math.max(1, (notice.Window.width || Style.space(1280)) - Style.gap * 2 - inset)
    readonly property int kept: beside.any ? Math.ceil(beside.implicitWidth) + Style.stepGroup : 0
    readonly property int room: Math.max(1, whole - kept)
    readonly property int controlsWidth: {
        let width = 0;
        for (const chip of controls.children) {
            if (chip.visible && chip.width > 0)
                width += chip.width + (width > 0 ? controls.spacing : 0);
        }
        return Math.ceil(width);
    }
    readonly property int fixedWidth: slot.width + row.spacing
        + (meter.visible ? meter.width + row.spacing : 0)
        + (valueText.visible ? valueText.width + row.spacing : 0)
    // The words' own widths on one line, measured on labels nobody sees, which have no width of their own: one that is
    // cut short goes on giving the width it was cut to, so a notice that took another's place kept that one's ("Update
    // finished" in the room for "Volume").
    Label { id: titleMeasure; visible: false; elide: Text.ElideNone; text: titleLabel.text; font.weight: titleLabel.font.weight }
    Label { id: detailMeasure; visible: false; elide: Text.ElideNone; text: detailLabel.text; textFormat: detailLabel.textFormat }
    readonly property int titleWidth: Math.ceil(titleMeasure.implicitWidth)
    readonly property int detailWidth: Math.ceil(detailMeasure.implicitWidth)
    // The most one line holds, about half the smallest laptop's screen. More words than that are not cut: the title
    // stands over the detail, each on two or three lines of about one length. An app's message is a preview, two
    // lines of it; what Takumi says is said whole.
    readonly property int oneLine: Style.space(620)
    readonly property int lines: core.noticeSource ? 2 : 3
    readonly property bool wordy: titleWidth + repeats + (detailWidth > 0 ? row.spacing + detailWidth : 0) > oneLine
    function evened(w) {
        const most = Style.space(520);
        return !wordy || w <= most ? w : Math.max(Style.space(360), Math.min(most, Math.ceil(w * 0.58)));
    }
    // The same words as they wrap: a line hardly ever fills the width it was given, and the Core is cut to the widest
    // one, so it has as much room after the words as before them.
    Label { id: titleSet; visible: false; text: titleLabel.text; font.weight: titleLabel.font.weight; wrapMode: Text.Wrap; maximumLineCount: notice.lines
            width: Math.min(notice.evened(notice.titleWidth), notice.titleRoom) }
    Label { id: detailSet; visible: false; text: detailLabel.text; textFormat: detailLabel.textFormat; wrapMode: Text.Wrap; maximumLineCount: notice.lines
            width: Math.min(notice.evened(notice.detailWidth), notice.textRoom) }
    readonly property int repeats: timesLabel.visible ? Math.ceil(timesLabel.width) + row.spacing : 0
    readonly property bool stacked: controlsWidth > 0 && controlsWidth + row.spacing + fixedWidth + repeats
        + Math.min(titleWidth, Style.space(176)) + (detailWidth ? row.spacing + Math.min(detailWidth, Style.space(100)) : 0) > room
    readonly property int textRoom: Math.max(0, room - fixedWidth - (!stacked && controlsWidth ? controlsWidth + row.spacing : 0))
    readonly property int titleRoom: Math.max(0, textRoom - repeats)
    readonly property bool splitText: detailWidth > 0 && (wordy || titleWidth + row.spacing + detailWidth > titleRoom)
    // The column a title and the detail under it share, no wider than the longer of them needs.
    readonly property int column: Math.min(textRoom, Math.max(Math.ceil(titleSet.contentWidth) + repeats, Math.ceil(detailSet.contentWidth)))
    implicitWidth: inset + kept + Math.min(room, stacked ? Math.max(Math.ceil(row.implicitWidth), controlsWidth)
        : Math.ceil(row.implicitWidth) + (controlsWidth ? controlsWidth + row.spacing : 0))
    implicitHeight: row.height + (stacked ? controls.implicitHeight + Style.stepGroup : 0)
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.AlertMessage
    Accessible.name: [core.noticeTitle, core.noticeTimes > 1 ? Words.tr("{n} times", { n: core.noticeTimes }) : "", core.noticeDetail, core.noticeGroup > 1 ? Words.n(core.noticeGroup, "{n} message", "{n} messages") : "",
                      core.noticeMore > 0 ? Words.tr("{n} more", { n: core.noticeMore }) : ""].filter(s => s !== "").join(", ")
    // A screen reader says each new notice (Qt's announcements, from Qt 6.8; before that it says nothing more).
    function speak() {
        say(notice.Accessible.name);
    }
    function say(words) {
        if (!words || !notice.visible) return;
        try { if (typeof notice.Accessible.announce === "function") notice.Accessible.announce(words); } catch (e) {}
    }
    onVisibleChanged: if (visible) speak()
    Connections { target: notice.core; function onNoticeSerialChanged() { flickOut.stop(); settle.stop(); notice.flick = 0; notice.speak(); }
                  function onCodeCopiedChanged() { if (notice.core.codeCopied) notice.say(Words.tr("Copied")); } }

    // Flicked away. A drag sideways (a finger, or the pointer held down) or two fingers swiped on a touchpad carry
    // the notice with the hand, fading as it goes; let go past a third of its width, or with a quick throw, and it
    // leaves the way it was thrown and is put away; short of that it settles back. The Core's capsule clips it, so
    // it slides out of the Core, never over the bar. With Reduce Motion it does not travel: it only fades with the
    // hand, and goes or comes back at once.
    property real flick: 0
    readonly property real shift: Style.reduceMotion ? 0 : flick
    readonly property real fade: 1 - 0.85 * Math.min(1, Math.abs(flick) / Math.max(1, width * 0.5))
    readonly property real throwSpeed: Style.space(900)   // px a second: a quick throw goes whatever the distance
    function letGo(velocity) {
        const far = Math.abs(flick) > width / 3;
        const thrown = Math.abs(velocity) > throwSpeed && Math.sign(velocity) === Math.sign(flick);
        if (flick !== 0 && (far || thrown)) {
            flickOut.to = (flick < 0 ? -1 : 1) * width;
            flickOut.start();
        } else {
            settle.start();
            notice.core.holdNotice(hoverArea.containsMouse);
        }
    }
    NumberAnimation {
        id: flickOut
        target: notice; property: "flick"
        duration: Style.exit
        easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeExit
        onFinished: { notice.core.dismissNotice(); notice.flick = 0; }
    }
    NumberAnimation {
        id: settle
        target: notice; property: "flick"; to: 0
        duration: Style.enter
        easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove
    }
    // Two fingers sideways on a touchpad: the notice follows them, and when they rest (no movement for 140 ms) it
    // is let go as a drag is. An up or down swipe is left alone.
    WheelHandler {
        acceptedDevices: PointerDevice.TouchPad
        orientation: Qt.Horizontal
        target: null
        onWheel: event => {
            const dx = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.angleDelta.x / 8;
            if (dx === 0 || Math.abs(event.angleDelta.x) < Math.abs(event.angleDelta.y)) { event.accepted = false; return; }
            if (flickOut.running) return;
            settle.stop();
            if (!swipeRest.running) notice.core.holdNotice(true);
            notice.flick += dx;
            swipeRest.restart();
        }
    }
    Timer { id: swipeRest; interval: 140; onTriggered: notice.letGo(0) }

    Rectangle {
        visible: notice.failed
        anchors.fill: parent
        radius: Style.coreRadius
        color: "transparent"
        border.width: Style.hairline
        border.color: Theme.withAlpha(Theme.danger, 0.7)
    }

    // A press acts on the notice; the right or middle button puts it away, and so does a drag sideways.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property int serial
        onPressed: serial = notice.core.noticeSerial
        onClicked: mouse => {
            if (serial !== notice.core.noticeSerial) return;
            if (mouse.button === Qt.LeftButton) notice.core.activateNotice();
            else notice.core.dismissNotice();
        }
        // Here, not on the notice, so it sees the press before this area takes it, and a drag past the threshold
        // takes the press over: the drag never becomes a press on the notice.
        DragHandler {
            id: flickDrag
            target: null
            enabled: !grip.out   // its picture is on the way into an app
            yAxis.enabled: false
            acceptedButtons: Qt.LeftButton
            onActiveChanged: {
                if (active) { flickOut.stop(); settle.stop(); notice.core.holdNotice(true); }
                else notice.letGo(centroid.velocity.x);
            }
            onActiveTranslationChanged: if (active) notice.flick = activeTranslation.x
        }
    }

    // What stays put while a message is flicked away: it was there before the message and it is there after.
    Beside {
        id: beside
        owner: notice.owner
        room: notice.whole
        x: notice.width - Style.corePadRight - width
        y: Math.round((row.height - height) / 2)
        onTodayRequested: notice.todayRequested()
    }

    // The message itself, cut where that begins while it is carried sideways.
    Item {
    id: message
    width: notice.width - (notice.kept ? notice.kept + Style.corePadRight - Style.stepGroup : 0)
    height: notice.height
    clip: notice.flick !== 0 && notice.kept > 0
    Row {
        id: row
        x: Style.corePadLeft + Style.space(2)
        transform: Translate { x: notice.shift }
        opacity: notice.fade
        height: Math.max(Style.coreHeight, words.height + Style.stepGroup * 2)
        spacing: Style.stepGroup

        // The icon: a stroke icon, a colour, an app's icon with the number of its messages, or a screenshot.
        Item {
            id: slot
            anchors.verticalCenter: parent.verticalCenter
            width: notice.core.noticeThumb ? Style.space(48) : Style.space(20)
            height: notice.core.noticeThumb ? Style.space(30) : Style.space(20)
            Icon { anchors.centerIn: parent; visible: notice.core.noticeImage === "" && !notice.swatch; name: notice.core.noticeIcon; size: Style.iconSmall; color: notice.failed ? Theme.dangerText : Theme.foreground }
            Rectangle {
                visible: notice.swatch
                anchors.centerIn: parent
                width: Style.space(18); height: width; radius: width / 2
                color: notice.swatch ? notice.core.noticeIcon : "transparent"
                border.width: Style.hairline; border.color: Theme.tint(0.3)
            }
            Image {
                visible: notice.core.noticeImage !== "" && !notice.core.noticeThumb
                anchors.fill: parent
                source: notice.core.noticeThumb ? "" : notice.core.noticeImage
                sourceSize: Qt.size(width * 2, height * 2)
                asynchronous: true
            }
            // A screenshot, small, in the Core.
            Image {
                visible: notice.core.noticeThumb
                anchors.fill: parent
                source: notice.core.noticeThumb ? notice.core.noticeImage : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: Style.space(160)
                asynchronous: true
                clip: true
            }
            Rectangle { visible: notice.core.noticeThumb; anchors.fill: parent; color: "transparent"; radius: Style.space(3); border.width: Style.hairline; border.color: Theme.tint(0.22) }
            // The picture is the file: dragged from here it goes into any app or folder (Carry.qml). A press opens it, as
            // one anywhere on the notice does, and a finger flicks the notice.
            Pressable {
                id: grip
                visible: notice.core.noticeFile !== "" && notice.owner !== null
                anchors.fill: parent
                radius: Style.space(3)
                accessibleName: Words.tr("Open the picture, or drag it into an app")
                onClicked: notice.core.activateNotice()
                onRightClicked: notice.core.dismissNotice()
                haul: carried.item ? carried.item.hand : null
                property bool out: false
                onHaulingChanged: {
                    if (hauling) { out = true; notice.core.holdNotice(true); }
                    else if (!notice.owner.carryingOut) out = false;   // let go before it left
                }
                Image { visible: grip.hauling; anchors.fill: parent; source: notice.core.noticeImage; fillMode: Image.PreserveAspectCrop; sourceSize.width: Style.space(160) }
                Loader {
                    id: carried
                    active: grip.visible || grip.out   // the hand is held to the end, whatever notice comes meanwhile
                    sourceComponent: Carry { from: grip; owner: notice.owner; paths: [notice.core.noticeFile] }
                }
                // Dropped somewhere, it has done its work and the notice goes; dropped back on the Core it stays.
                Connections {
                    target: notice.owner
                    enabled: grip.out
                    property bool back: false
                    function onCarryBackChanged() { if (notice.owner.carryBack) back = true; }
                    function onCarryingOutChanged() {
                        if (notice.owner.carryingOut) return;
                        grip.out = false;
                        if (back) notice.core.holdNotice(false); else notice.core.dismissNotice();
                        back = false;
                    }
                }
            }
            // Several messages from this app: their number on its icon.
            Rectangle {
                visible: notice.core.noticeGroup > 1
                anchors { right: parent.right; top: parent.top; rightMargin: -Style.space(7); topMargin: -Style.space(6) }
                width: Math.max(height, groupCount.implicitWidth + Style.space(8)); height: Style.space(15); radius: height / 2
                color: Theme.accent
                Label { id: groupCount; anchors.centerIn: parent; text: String(notice.core.noticeGroup); color: Theme.surface; font.pixelSize: Style.micro; font.weight: Font.DemiBold }
            }
        }
        Item {
            id: words
            anchors.verticalCenter: parent.verticalCenter
            width: notice.splitText ? notice.column : titleLabel.width + notice.repeats
                + (detailLabel.width > 0 ? row.spacing + detailLabel.width : 0)
            height: titleLabel.height + (notice.splitText ? Style.stepTight + detailLabel.height : 0)
            Label {
                id: titleLabel
                text: notice.core.noticeTitle
                font.weight: Font.DemiBold
                width: notice.splitText ? Math.min(notice.titleWidth, notice.column - notice.repeats) : Math.ceil(titleSet.contentWidth)
                maximumLineCount: notice.lines
                wrapMode: Text.Wrap
            }
            Label {
                id: timesLabel
                visible: notice.core.noticeTimes > 1
                x: titleLabel.width + row.spacing
                y: Math.round((titleLabel.height - height) / 2)
                width: Math.min(implicitWidth, notice.room * 0.3)
                text: Words.tr("{n} times", { n: notice.core.noticeTimes })
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
            Label {
                id: detailLabel
                dim: Style.textDim
                visible: width > 0
                // Takumi's own notices stay plain text. App links are escaped above.
                textFormat: notice.core.noticeSource ? Text.StyledText : Text.PlainText
                text: notice.core.noticeSource ? notice.detailMarkup : notice.core.noticeDetail
                linkColor: Theme.accent
                onLinkActivated: link => notice.openLink(link)
                x: notice.splitText ? 0 : titleLabel.width + notice.repeats + row.spacing
                y: notice.splitText ? titleLabel.height + Style.stepTight : 0
                width: notice.splitText ? notice.column : notice.detailWidth
                maximumLineCount: notice.splitText ? notice.lines : 1
                wrapMode: Text.Wrap
            }
        }
        // The level as up to twenty segments that light one by one, the last lit one brightest. They change at once:
        // the volume and brightness keys are pressed many times an hour, and motion there reads as lag.
        Row {
            id: meter
            visible: notice.core.noticeValue >= 0
            anchors.verticalCenter: parent.verticalCenter
            readonly property int count: Math.min(20, Math.max(1, Math.floor(width / Style.space(5))))
            readonly property int lit: Math.ceil(Math.max(0, Math.min(100, notice.core.noticeValue)) / (100 / count))
            spacing: Style.space(2)
            width: Math.min(Style.space(120), Math.floor(notice.room * 0.34))
            Repeater {
                model: meter.count
                Rectangle {
                    required property int index
                    readonly property bool on: index < meter.lit
                    readonly property bool lead: index === meter.lit - 1
                    width: (meter.width - meter.spacing * (meter.count - 1)) / meter.count
                    height: Style.space(lead ? 10 : 7)
                    anchors.verticalCenter: parent.verticalCenter
                    radius: Style.space(1.5)
                    color: lead ? Qt.lighter(Theme.accent, 1.35) : on ? Theme.accent : Theme.tint(0.14)
                }
            }
        }
        Label {
            id: valueText
            visible: notice.core.noticeValue >= 0
            anchors.verticalCenter: parent.verticalCenter
            text: String(notice.core.noticeValue); dim: Style.textDim
            horizontalAlignment: Text.AlignRight
            TextMetrics { id: widest; font: valueText.font; text: "100" }
            width: widest.width
        }
    }

    component ActionChip: NoticeChip {
        serial: notice.core.noticeSerial
        limit: notice.room
    }

    Flow {
        id: controls
        spacing: Style.stepSnug
        transform: Translate { x: notice.shift }
        opacity: notice.fade
        x: notice.stacked ? row.x : row.x + Math.ceil(row.width) + row.spacing
        y: notice.stacked ? row.height : Math.round((row.height - implicitHeight) / 2)
        width: Math.min(notice.room, notice.controlsWidth)
        // "Your code is 482913": copy it without opening the app.
        CodeChip {
            id: codeChip
            serial: notice.core.noticeSerial
            limit: notice.room
            visible: notice.core.noticeCode !== ""
            code: notice.core.noticeCode
            at: notice.core.noticeCodeAt
            copied: visible && notice.core.codeCopied === notice.core.noticeCode
            onActivated: notice.core.copyCode()
        }
        // The app's own buttons ("Reply", "Mark as read", "See why"), at most three, or a screenshot's four. Only the first is in the
        // accent, and none when Copy is there: one action speaks.
        Repeater {
            model: notice.actions
            delegate: ActionChip {
                required property var modelData
                required property int index
                strong: index === 0 && !codeChip.visible
                text: modelData.text
                onActivated: notice.core.invokeNoticeAction(modelData.id)
            }
        }
        // A link further down the message than the line on show.
        ActionChip {
            visible: notice.hiddenLink !== ""
            strong: false
            text: Words.tr("Open link")
            onActivated: notice.openLink(notice.hiddenLink)
        }
        // Others waiting behind this one: a press brings the next.
        ActionChip {
            visible: notice.core.noticeMore > 0
            strong: false
            text: Words.tr("{n} more", { n: notice.core.noticeMore })
            onActivated: notice.core.nextNotice()
        }
    }
    }

    // The pointer resting anywhere on the notice keeps it. On top and taking no button, so presses reach the
    // notice and its buttons below.
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: notice.core.holdNotice(containsMouse || grip.out)
    }
}
