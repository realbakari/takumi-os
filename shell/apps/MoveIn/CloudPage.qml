// A cloud folder set up on this computer (takumi drive cloud): what the old computer kept in OneDrive, Google
// Drive or Dropbox is in it already, streamed as it is opened. Moving it in copies it into the home, so it is
// here offline too. With none set up, the Palette's cloud rows set one up.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "cloud"
    title: Words.tr("Choose the cloud folder")
    detail: Words.tr("Files the old computer kept in OneDrive, Google Drive or Dropbox are in its folder here already. Moving them in copies them into your home, so they are on this computer even offline.")
    property string picked: ""
    readonly property var cloud: move.clouds.find(c => c.id === picked) ?? null
    next: move.looking ? Words.tr("Opening") : Words.tr("Continue")
    canGo: cloud !== null && !move.looking
    reason: move.reachError !== "" ? move.reachError : cloud === null ? (move.clouds.length ? Words.tr("Choose the folder") : Words.tr("Set up a cloud folder first")) : ""
    other: move.placesRead && move.clouds.length === 0 ? Words.tr("Set one up") : ""
    onGoOther: move.search("cloud")
    onGoBack: { move.reachError = ""; move.page = "where"; }
    onGo: move.reach(cloud, "", "")
    onShown: { move.reachError = ""; picked = move.clouds.length === 1 ? move.clouds[0].id : picked; }

    Column {
        width: parent.width
        spacing: Style.stepTight
        Label {
            visible: move.placesRead && move.clouds.length === 0
            width: parent.width
            text: Words.tr("No cloud folder is set up on this computer yet. Set one up opens the Core on OneDrive, Google Drive and Dropbox; you sign in in your browser.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            dim: Style.textFaint
            font.pixelSize: Style.body
            font.weight: Font.Normal
        }
        Repeater {
            model: move.clouds
            delegate: ChoiceRow {
                keyboard: true
                required property var modelData
                icon: "folder"
                title: modelData.label
                detail: modelData.path
                chosen: page.picked === modelData.id
                onClicked: page.picked = modelData.id
            }
        }
    }
}
