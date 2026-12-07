// A whole disk holds one folder per account: whose files to bring.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "whose"
    title: "Whose files are these?"
    detail: move.placeLabel !== "" ? move.placeLabel + " has more than one account." : "The old computer has more than one account."
    property string picked: ""
    readonly property var chosenHome: move.homes.find(h => h.path === picked) ?? null
    next: "Continue"
    canGo: chosenHome !== null && !move.looking
    reason: chosenHome === null ? "Choose one" : ""
    onGoBack: move.page = "where"
    onGo: move.chooseHome(chosenHome)

    Column {
        width: parent.width
        spacing: Style.stepTight
        Repeater {
            model: move.homes
            delegate: Choice {
                required property var modelData
                icon: "person"
                title: modelData.name
                detail: modelData.os === "windows" ? "A Windows account" : modelData.os === "mac" ? "A Mac account" : ""
                chosen: page.picked === modelData.path
                onClicked: page.picked = modelData.path
            }
        }
    }
}
