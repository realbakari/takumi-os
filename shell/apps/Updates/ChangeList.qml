// What an update changes, as takumi update changes --json says it: Takumi's own changes first, each a sentence
// beside a ledger line (its commits, written to be read), then your apps, the system and what is underneath,
// each package with its exact versions, from in faint ink and to in full, and how far it moves when that is
// news: major, or rebuilt (the same version built again). Underneath is folded until asked: libraries and
// tools a person rarely knows by name. See docs/updates.md, "What changes".
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property var changes: ({ count: 0, groups: [], takumi: null })
    property bool openUnderneath: false
    spacing: Style.stepRegion

    function heading(id) {
        return id === "takumi" ? Words.tr("Takumi itself") : id === "apps" ? Words.tr("Your apps")
             : id === "system" ? Words.tr("The system") : Words.tr("Underneath");
    }

    // Takumi itself: its own changes, newest first.
    Column {
        width: list.width
        visible: !!list.changes.takumi
        spacing: Style.stepItem
        readonly property var said: list.changes.takumi ? list.changes.takumi.changes || [] : []
        Item {
            width: parent.width; height: takumiHead.implicitHeight
            Label {
                id: takumiHead
                text: list.heading("takumi") + (parent.parent.said.length ? " · " + parent.parent.said.length : "")
                micro: true; tracked: true
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                anchors { right: parent.right; baseline: takumiHead.baseline }
                text: list.changes.takumi ? (list.changes.takumi.from || "").slice(0, 7) + " → " + (list.changes.takumi.to || "").slice(0, 7) : ""
                font.family: Style.monoFamily; font.pixelSize: Style.micro
                font.features: { "liga": 0, "calt": 0 }
                color: Theme.withAlpha(Theme.foreground, Style.textFaint)
            }
        }
        Repeater {
            model: parent.said.slice(0, Sizes.shownChanges)
            Item {
                required property string modelData
                width: list.width; height: sentence.implicitHeight + Style.stepTight
                Rectangle {
                    x: 0; y: Style.stepHair; width: Style.stepHair; height: sentence.implicitHeight - Style.stepTight
                    radius: width / 2
                    color: Theme.withAlpha(Theme.foreground, Sizes.ledger)
                }
                Label {
                    id: sentence
                    x: Style.stepGroup; width: parent.width - x
                    text: parent.modelData
                    wrapMode: Text.WordWrap
                }
            }
        }
        Label {
            visible: parent.said.length > Sizes.shownChanges
            x: Style.stepGroup
            text: Words.n(parent.said.length - Sizes.shownChanges, "and {n} more change", "and {n} more changes")
            font.pixelSize: Style.caption
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        Label {
            visible: parent.said.length === 0
            text: Words.tr("A new version of Takumi’s desktop and commands")
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
        }
    }

    // The packages, a group at a time.
    Repeater {
        model: list.changes.groups || []
        Column {
            id: group
            required property var modelData
            readonly property bool folded: modelData.id === "underneath" && !list.openUnderneath
            width: list.width
            spacing: Style.stepTight
            Item {
                width: parent.width
                height: head.visible || fold.visible ? Math.max(head.implicitHeight, fold.visible ? fold.height : 0) : 0
                Label {
                    id: head
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !(group.modelData.id === "takumi" && list.changes.takumi)
                    text: list.heading(group.modelData.id) + " · " + group.modelData.items.length
                    micro: true; tracked: true
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Act {
                    id: fold
                    visible: group.modelData.id === "underneath"
                    flat: true
                    pad: Style.stepItem
                    height: Sizes.act - Style.stepItem
                    anchors { right: parent.right; rightMargin: -pad; verticalCenter: parent.verticalCenter }   // its word on the versions' edge
                    words: list.openUnderneath ? Words.tr("Fold") : Words.tr("Show them")
                    onClicked: list.openUnderneath = !list.openUnderneath
                }
            }
            Label {
                visible: group.folded
                width: parent.width
                text: Words.tr("Libraries and tools the apps above stand on: {names}", {
                    names: group.modelData.items.slice(0, 6).map(i => i.name).join(", ") + (group.modelData.items.length > 6 ? "…" : "") })
                font.pixelSize: Style.caption
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                elide: Text.ElideRight
            }
            Repeater {
                model: group.folded ? [] : group.modelData.items
                Item {
                    id: pkg
                    required property var modelData
                    width: list.width; height: Sizes.row
                    Label {
                        id: pkgName
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(Sizes.nameWidth, parent.width * 0.4)
                        text: Words.tr(pkg.modelData.name)   // "Graphics drivers (Mesa)"; a package Takumi has no words for keeps its name
                        elide: Text.ElideRight
                    }
                    // Both versions and, at the far side, how far it moves. With no room for all, the version you have
                    // gives way: the one that comes is the news.
                    readonly property real stepRoom: major.visible ? major.width + Style.stepItem : rebuilt.visible ? rebuilt.implicitWidth + Style.stepItem : 0
                    readonly property bool both: pkgName.width + Style.stepGroup + Math.min(Sizes.versionWidth, fromWords.implicitWidth)
                        + arrow.implicitWidth + Math.min(Sizes.versionWidth, toWords.implicitWidth) + Style.stepItem * 2 + stepRoom <= width
                    Row {
                        anchors { left: pkgName.right; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        spacing: Style.stepItem
                        Label {
                            id: fromWords
                            visible: pkg.both
                            width: Math.min(Sizes.versionWidth, implicitWidth)
                            text: pkg.modelData.from
                            font.family: Style.monoFamily; font.pixelSize: Style.caption
                            font.features: { "liga": 0, "calt": 0 }
                            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                            elide: Text.ElideMiddle
                        }
                        Label { id: arrow; text: "→"; font.pixelSize: Style.caption; color: Theme.withAlpha(Theme.foreground, Style.textFaint) }
                        Label {
                            id: toWords
                            width: Math.min(Sizes.versionWidth, implicitWidth)
                            text: pkg.modelData.to
                            font.family: Style.monoFamily; font.pixelSize: Style.caption
                            font.features: { "liga": 0, "calt": 0 }
                            elide: Text.ElideMiddle
                        }
                    }
                    // How far it moves, when that is news.
                    Rectangle {
                        id: major
                        visible: pkg.modelData.step === "major"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: majorWord.implicitWidth + Style.stepItem * 2; height: majorWord.implicitHeight + Style.stepTight
                        radius: Style.stepTight
                        color: "transparent"
                        border.width: Style.hairline
                        border.color: Theme.tint(Style.lineHair * 2)
                        Label { id: majorWord; anchors.centerIn: parent; text: Words.tr("major"); font.pixelSize: Style.micro; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                    }
                    Label {
                        id: rebuilt
                        visible: pkg.modelData.step === "rebuild"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: Words.tr("rebuilt")
                        font.pixelSize: Style.micro
                        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                    }
                }
            }
        }
    }
}
