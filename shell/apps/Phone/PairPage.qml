// No phone paired yet: what pairing gives, the three steps, and one prominent Pair a phone. It runs takumi phone pair
// as a conversation here (Phone/Talk.qml): the first time it installs KDE Connect (the password is asked in the Core),
// then waits for the phone, and shows the code both screens must show as the one large number, in tabular figures.
// The whole page sits in the middle of the window, on a comfortable line.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property var q: talk.question
    // The code the pairing asks about, from its own question ("Does Pixel 8 show 1A2B3C4D? Tap Accept there"); in
    // another language the question is translated, so a word of six or more letters and digits, with a digit, is it.
    readonly property string code: {
        const m = q && q.kind === "confirm" ? (q.prompt.match(/show ([0-9A-Za-z]{6,})\b/) || q.prompt.match(/\b((?=[0-9A-Za-z]*[0-9])[0-9A-Za-z]{6,})\b/)) : null;
        return m ? m[1].toUpperCase() : "";
    }
    readonly property string spaced: code.length === 8 ? code.slice(0, 4) + " " + code.slice(4) : code
    readonly property bool failed: talk.ended && talk.code === 1 && /did not (install|start)/.test(talk.said)

    function key(event) {
        if (event.key === Qt.Key_Escape && talk.live) { talk.stop(); return true; }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (q && q.kind === "confirm") talk.reply("yes");
            else if (!talk.live) pair();
            return true;
        }
        return false;
    }
    function pair() { talk.start(["takumi", "phone", "pair"]); }

    Talk {
        id: talk
        onFinished: c => { if (c === 0 && page.ps) page.ps.refresh(); }
    }

    // Centred when it fits; in a short window it starts at the top and scrolls.
    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, body.height + Style.stepRegionWide * 2)
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            x: Math.round((flick.width - width) / 2)
            y: Math.max(Style.stepRegionWide, Math.round((flick.height - height) / 2))
            width: Math.min(flick.width - Style.stepRegionWide * 2, Sizes.line + Style.space(60))
            spacing: Style.stepRegionWide

            Column {
                width: parent.width
                spacing: Style.stepItem
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "phone"; size: Style.icon }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Words.tr("Your phone, beside you")
                    font.pixelSize: Style.heading
                    font.weight: Font.DemiBold
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: Words.tr("Its texts, notifications and photos here, files and the clipboard both ways, and a ring when it is lost. Through KDE Connect, on your own network, with nothing in between.")
                    dim: Style.textDim
                    font.pixelSize: Style.body
                    lineHeight: 1.15
                }
            }

            // The steps, while nothing is being asked.
            Column {
                visible: !page.q
                width: parent.width
                spacing: Style.stepBlock
                Repeater {
                    model: [
                        { title: Words.tr("Install KDE Connect on your phone"), detail: Words.tr("From Google Play or F-Droid on Android, or the App Store on an iPhone. Open it.") },
                        { title: Words.tr("Put it on the same Wi-Fi as this computer"), detail: Words.tr("The phone shows up here within seconds.") },
                        { title: Words.tr("Check the code, then tap Accept on the phone"), detail: Words.tr("Both screens show the same code, so you know it is your phone and no one else’s.") }
                    ]
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: Math.max(Sizes.step, words.implicitHeight)
                        Rectangle {
                            id: number
                            width: Sizes.step; height: width; radius: width / 2
                            color: Theme.tint(Style.fillField)
                            Label { anchors.centerIn: parent; text: String(index + 1); font.pixelSize: Style.body; dim: Style.textDim }
                        }
                        Column {
                            id: words
                            anchors.left: number.right
                            anchors.leftMargin: Style.stepGroup
                            anchors.right: parent.right
                            spacing: Style.stepHair
                            Label { width: parent.width; text: modelData.title; font.pixelSize: Style.subtitle; topPadding: Style.stepTight }
                            Label { width: parent.width; text: modelData.detail; dim: Style.textFaint; font.pixelSize: Style.body; wrapMode: Text.Wrap }
                        }
                    }
                }
            }

            // The question the pairing asks: the code, big; a yes or no with verbs; or which phone.
            Column {
                visible: !!page.q
                width: parent.width
                spacing: Style.stepBlock
                Label {
                    visible: page.code !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.spaced
                    font.family: Style.monoFamily
                    font.pixelSize: Sizes.code
                    font.weight: Font.DemiBold
                    tracked: false; font.letterSpacing: Sizes.code * 0.06
                    Accessible.name: Words.tr("The code: {code}", { code: page.code.split("").join(" ") })
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: !page.q ? "" : page.code !== "" ? page.q.prompt.replace(new RegExp(page.code, "i"), Words.tr("this code")) : page.q.prompt
                    font.pixelSize: Style.title
                }
                Field {
                    id: which
                    visible: !!page.q && page.q.kind === "ask"
                    width: parent.width
                    hint: Words.tr("The phone’s name, or its first letters")
                    onSubmitted: words => { talk.reply(words); which.value = ""; }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Style.stepItem
                    Button {
                        big: true
                        primary: true
                        text: !page.q ? "" : page.q.kind === "ask" ? Words.tr("Pair with it")
                        : page.code !== "" ? Words.tr("The codes match")
                        : /^Install|Install it\?/.test(page.q.prompt) ? Words.tr("Install") : /Accept/.test(page.q.prompt) ? Words.tr("I tapped Accept") : Words.tr("Go ahead")
                        onClicked: {
                            if (page.q.kind === "ask") { talk.reply(which.value); which.value = ""; }
                            else talk.reply("yes");
                        }
                    }
                    Button {
                        big: true
                        text: page.code !== "" ? Words.tr("They differ") : Words.tr("Not now")
                        onClicked: page.q && page.q.kind === "confirm" ? talk.reply("no") : talk.stop()
                    }
                }
            }

            // Working, or how it ended, and the one verb.
            Column {
                visible: !page.q
                width: parent.width
                spacing: Style.stepBlock
                Label {
                    width: parent.width
                    visible: text !== ""
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: talk.live ? talk.note : talk.ended ? talk.said : ""
                    color: page.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.body
                }
                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !talk.live
                    big: true
                    primary: true
                    glyph: "phone"
                    text: talk.ended && talk.code !== 0 ? Words.tr("Try again") : Words.tr("Pair a phone")
                    onClicked: page.pair()
                }
                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: talk.live
                    text: Words.tr("Stop")
                    onClicked: talk.stop()
                }
            }
        }
    }
}
