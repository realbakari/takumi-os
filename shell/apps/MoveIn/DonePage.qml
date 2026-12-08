// The end: what came, where it is, what was here already, the files that came under a new name, and, in red,
// any that could not be read on the old computer, with the list of them. Open Files is the way on.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "done"
    readonly property var sum: move.summary || ({})
    readonly property var parts: sum.kinds || []
    readonly property int files: parts.reduce((s, k) => s + k.files, 0)
    readonly property int already: parts.reduce((s, k) => s + k.already, 0)
    title: files === 0 && already > 0 ? Words.tr("Everything was here already") : Words.tr("Your files are here")
    readonly property string from: move.home.name || move.placeLabel || ""
    detail: files === 0 ? ""
        : from !== "" ? Words.n(files, "{n} file came from {place}.", "{n} files came from {place}.", { n: move.count(files), place: from })
        : Words.n(files, "{n} file came from the old computer.", "{n} files came from the old computer.", { n: move.count(files) })
    next: Words.tr("Open Files")
    back: Words.tr("Back")
    other: Words.tr("Close")
    onGoOther: Qt.quit()
    onGoBack: move.page = "what"
    onGo: move.openFiles()
    readonly property var labels: ({ documents: Words.tr("Documents"), desktop: Words.tr("Desktop"), pictures: Words.tr("Pictures"), music: Words.tr("Music"), videos: Words.tr("Videos"),
                                     downloads: Words.tr("Downloads"), everything: Words.tr("Everything") })

    Column {
        width: parent.width
        spacing: Style.stepHair
        Repeater {
            model: page.parts
            delegate: Choice {
                required property var modelData
                readonly property var h: move.human(modelData.bytes)
                icon: "folder"
                title: page.labels[modelData.kind] || modelData.kind
                detail: modelData.dest.replace(/^\/home\/[^\/]+/, "~") + (modelData.already > 0 ? "  ·  " + Words.tr("{n} were here already", { n: move.count(modelData.already) }) : "")
                tag: Words.n(modelData.files, "{n} file · {size}", "{n} files · {size}", { n: move.count(modelData.files), size: h[0] + " " + h[1] })
                onClicked: move.openFile(modelData.dest)
            }
        }
        Item { width: 1; height: Style.stepBlock }
        Label {
            visible: (page.sum.clashes || 0) > 0
            width: parent.width
            text: Words.n(page.sum.clashes || 0, "{n} file had a name already taken here. It came as “name (from old computer)”, beside yours.",
                          "{n} files had a name already taken here. They came as “name (from old computer)”, beside yours.", { n: move.count(page.sum.clashes || 0) })
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        Label {
            visible: (page.sum.wallpaper || "") !== ""
            width: parent.width
            text: Words.tr("Your wallpaper is in Pictures, and the Core shows a theme made from it: Enter there keeps it.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        Item { width: 1; height: Style.stepItem; visible: (page.sum.failed || 0) > 0 }
        Row {
            visible: (page.sum.failed || 0) > 0
            width: parent.width
            spacing: Style.stepItem
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - showWhich.width - Style.stepItem
                text: Words.n(page.sum.failed || 0, "{n} file could not be read on the old computer", "{n} files could not be read on the old computer", { n: move.count(page.sum.failed || 0) })
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                color: Theme.danger
                font.pixelSize: Style.body
            }
            Button { id: showWhich; small: true; text: Words.tr("Show which"); onClicked: move.openFile(page.sum.failedList) }
        }
    }
}
