// A notice: the Core widens to say one thing and settles back. Takumi's own (volume, brightness, a theme, a
// command that ran; `takumi notice` over IPC) and messages from apps share it: an app's icon with the number
// of its messages waiting, a picture (a screenshot), a colour (an icon written as "#5ad7ff"), a meter, a
// one-time code to copy, the app's own buttons, and "3 more" when others wait behind it. The pointer resting
// on it keeps it. A press acts on it (opens what it is about, or the app's default action), the right button
// puts it away, "3 more" brings the next one. See docs/notifications.md.
import QtQuick
import QtQuick.Window
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: notice
    required property var core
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
        const bare = /\b(https?:\/\/[^\s<>"']+[^\s<>"'.,;:!?)])/gi, plain = core.plain(text.replace(/<a\s[\s\S]*?<\/a>/gi, " "));
        while ((m = bare.exec(plain)) !== null) out.push({ text: m[1], href: m[1] });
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
        Quickshell.execDetached(["gio", "open", href]);
        core.dismissNotice();
    }
    // Measure against the output, never the capsule while it is animating.
    readonly property int inset: Style.corePadLeft + Style.corePadRight + Style.stepTight
    readonly property int room: Math.max(1, (notice.Window.width || Style.space(1280)) - Style.gap * 2 - inset)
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
    readonly property int titleWidth: Math.ceil(Math.min(titleLabel.implicitWidth, Style.space(360)))
    readonly property int detailWidth: Math.ceil(Math.min(detailLabel.implicitWidth, Style.space(520)))
    readonly property int repeats: timesLabel.visible ? Math.ceil(timesLabel.width) + row.spacing : 0
    readonly property bool stacked: controlsWidth > 0 && controlsWidth + row.spacing + fixedWidth + repeats
        + Math.min(titleWidth, Style.space(176)) + (detailWidth ? row.spacing + Math.min(detailWidth, Style.space(100)) : 0) > room
    readonly property int textRoom: Math.max(0, room - fixedWidth - (!stacked && controlsWidth ? controlsWidth + row.spacing : 0))
    readonly property int titleRoom: Math.max(0, textRoom - repeats)
    readonly property bool splitText: detailWidth > 0 && titleWidth + row.spacing + Math.min(detailWidth, Style.space(100)) > titleRoom
    implicitWidth: inset + (stacked ? room : Math.min(room, Math.ceil(row.implicitWidth) + (controlsWidth ? controlsWidth + row.spacing : 0)))
    implicitHeight: row.height + (stacked ? controls.implicitHeight + Style.stepGroup : 0)
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.AlertMessage
    Accessible.name: [core.noticeTitle, core.noticeTimes > 1 ? Words.tr("{n} times", { n: core.noticeTimes }) : "", core.noticeDetail, core.noticeGroup > 1 ? Words.n(core.noticeGroup, "{n} message", "{n} messages") : "",
                      core.noticeMore > 0 ? Words.tr("{n} more", { n: core.noticeMore }) : ""].filter(s => s !== "").join(", ")
    // A screen reader says each new notice (Qt's announcements, from Qt 6.8; before that it says nothing more).
    function speak() {
        const words = notice.Accessible.name;
        if (!words || !notice.visible) return;
        try { if (typeof notice.Accessible.announce === "function") notice.Accessible.announce(words); } catch (e) {}
    }
    onVisibleChanged: if (visible) speak()
    Connections { target: notice.core; function onNoticeSerialChanged() { notice.speak(); } }

    Rectangle {
        visible: notice.failed
        anchors.fill: parent
        radius: Style.coreRadius
        color: "transparent"
        border.width: Style.hairline
        border.color: Theme.withAlpha(Theme.danger, 0.7)
    }

    // A press acts on the notice; the right or middle button puts it away.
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
    }

    Row {
        id: row
        x: Style.corePadLeft + Style.space(2)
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
            width: notice.splitText ? notice.textRoom : titleLabel.width + notice.repeats
                + (detailLabel.width > 0 ? row.spacing + detailLabel.width : 0)
            height: titleLabel.height + (notice.splitText ? Style.stepTight + detailLabel.height : 0)
            Label {
                id: titleLabel
                text: notice.core.noticeTitle
                font.weight: Font.DemiBold
                width: Math.min(notice.titleWidth, notice.titleRoom)
                maximumLineCount: notice.splitText || notice.stacked ? 2 : 1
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
                width: notice.splitText ? notice.textRoom : Math.max(0, Math.min(notice.detailWidth, notice.titleRoom - titleLabel.width - row.spacing))
                maximumLineCount: notice.splitText ? 2 : 1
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
        x: notice.stacked ? row.x : row.x + Math.ceil(row.width) + row.spacing
        y: notice.stacked ? row.height : Math.round((row.height - implicitHeight) / 2)
        width: notice.stacked ? notice.room : notice.controlsWidth
        // "Your code is 482913": copy it without opening the app.
        ActionChip {
            id: codeChip
            visible: notice.core.noticeCode !== ""
            text: Words.tr("Copy {code}", { code: notice.core.noticeCode })
            onActivated: notice.core.copyCode()
        }
        // The app's own buttons ("Reply", "Mark as read", "See why"), at most three. Only the first is in the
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

    // The pointer resting anywhere on the notice keeps it. On top and taking no button, so presses reach the
    // notice and its buttons below.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: notice.core.holdNotice(containsMouse)
    }
}
