// Finding an app for a kind to open: a line to type its name into, and the first six that match, each added
// with a press. Apps already in the kind are left out.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: picker
    property var apps: []                    // [{id, name}]: every app (takumi focus kind apps)
    property var taken: []                   // ids already chosen
    signal picked(var app)
    readonly property var matches: {
        const q = search.text.trim().toLowerCase();
        return apps.filter(a => !taken.includes(a.id) && (q === "" || a.name.toLowerCase().includes(q))).slice(0, 6);
    }
    function take() { search.take(); }
    spacing: Style.stepTight

    FindBox {
        id: search
        width: parent.width
        hint: picker.apps.length ? Words.tr("Find an app by its name") : Words.tr("Reading your apps…")
        onAccepted: if (picker.matches.length) { picker.picked(picker.matches[0]); search.clear(); }
    }
    Repeater {
        model: picker.matches
        delegate: Pressable {
            keyboard: true
            required property var modelData
            width: picker.width
            height: Sizes.appRow
            accessibleName: Words.tr("Add {app}", { app: modelData.name })
            onClicked: { picker.picked(modelData); search.clear(); }
            AppIcon {
                id: face
                anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                size: Sizes.appIcon
                name: modelData.name
                source: Faces.iconOf(modelData.id, Faces.entryOf(modelData.id))
            }
            Label {
                anchors.left: face.right
                anchors.leftMargin: Style.stepGroup
                anchors.right: addWord.left
                anchors.rightMargin: Style.stepGroup
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
            }
            Label {
                id: addWord
                anchors.right: parent.right
                anchors.rightMargin: Style.space(14)
                anchors.verticalCenter: parent.verticalCenter
                text: Words.tr("Add")
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
        }
    }
}
