// A whole disk holds one folder per account: whose files to bring.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "whose"
    title: Words.tr("Whose files are these?")
    detail: move.placeLabel !== "" ? Words.tr("{place} has more than one account.", { place: move.placeLabel }) : Words.tr("The old computer has more than one account.")
    property string picked: ""
    readonly property var chosenHome: move.homes.find(h => h.path === picked) ?? null
    next: Words.tr("Continue")
    canGo: chosenHome !== null && !move.looking
    reason: chosenHome === null ? Words.tr("Choose one") : ""
    onGoBack: { move.cancel(); move.page = "where"; }
    onGo: move.chooseHome(chosenHome)

    Column {
        width: parent.width
        spacing: Style.stepTight
        Repeater {
            model: move.homes
            delegate: ChoiceRow {
                keyboard: true
                required property var modelData
                icon: "person"
                title: modelData.name
                detail: modelData.os === "windows" ? Words.tr("A Windows account") : modelData.os === "mac" ? Words.tr("A Mac account") : ""
                chosen: page.picked === modelData.path
                onClicked: page.picked = modelData.path
            }
        }
    }
}
