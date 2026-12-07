// The end: what came, where it is, what was here already, the files that came under a new name, and, in red,
// any that could not be read on the old computer, with the list of them. Open Files is the way on.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "done"
    readonly property var sum: move.summary || ({})
    readonly property var parts: sum.kinds || []
    readonly property int files: parts.reduce((s, k) => s + k.files, 0)
    readonly property int already: parts.reduce((s, k) => s + k.already, 0)
    title: files === 0 && already > 0 ? "Everything was here already" : "Your files are here"
    detail: files > 0 ? move.count(files) + (files === 1 ? " file" : " files") + " came from " + (move.home.name || move.placeLabel || "the old computer") + "." : ""
    next: "Open Files"
    back: "Back"
    other: "Close"
    onGoOther: Qt.quit()
    onGoBack: move.page = "what"
    onGo: move.openFiles()
    readonly property var labels: ({ documents: "Documents", desktop: "Desktop", pictures: "Pictures", music: "Music", videos: "Videos", downloads: "Downloads", everything: "Everything" })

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
                detail: modelData.dest.replace(/^\/home\/[^\/]+/, "~") + (modelData.already > 0 ? "  ·  " + move.count(modelData.already) + " were here already" : "")
                tag: move.count(modelData.files) + (modelData.files === 1 ? " file · " : " files · ") + h[0] + " " + h[1]
                onClicked: move.openFile(modelData.dest)
            }
        }
        Item { width: 1; height: Style.stepBlock }
        Label {
            visible: (page.sum.clashes || 0) > 0
            width: parent.width
            text: move.count(page.sum.clashes) + (page.sum.clashes === 1 ? " file had a name already taken here. It came as “name (from old computer)”, beside yours."
                : " files had a name already taken here. They came as “name (from old computer)”, beside yours.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        Label {
            visible: (page.sum.wallpaper || "") !== ""
            width: parent.width
            text: "Your wallpaper is in Pictures, and the Core shows a theme made from it: Enter there keeps it."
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
                text: move.count(page.sum.failed || 0) + ((page.sum.failed || 0) === 1 ? " file could not be read on the old computer" : " files could not be read on the old computer")
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                color: Theme.danger
                font.pixelSize: Style.body
            }
            Button { id: showWhich; small: true; text: "Show which"; onClicked: move.openFile(page.sum.failedList) }
        }
    }
}
