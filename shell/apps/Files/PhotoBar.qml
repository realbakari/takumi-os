// Choose from the live Files selection without losing the folder, search or transfer queue.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: bar
    required property var model
    signal dismissed()
    property bool saving: false
    property bool confirming: false
    property string errorText: ""
    readonly property var item: !model.inTrash && model.chosenCount === 1 ? model.chosenItems[0] : null
    readonly property string candidate: item?.kind === "picture" ? model.pathOf(item) : ""
    readonly property bool narrow: width < Style.space(490)
    onCandidateChanged: reset()
    onVisibleChanged: reset()
    function reset() { confirming = false; errorText = ""; }
    function save(clear) {
        if (saving || (!clear && (!candidate || !photo.ready))) return;
        if (clear && !confirming) { confirming = true; return; }
        reset();
        saving = true;
        model.run(["takumi", "settings", "avatar", clear ? "clear" : candidate], (lines, code, err) => {
            saving = false;
            if (code !== 0) { errorText = err || Words.tr("Could not update your picture"); return; }
            model.words(clear ? Words.tr("Profile picture cleared") : Words.tr("Profile picture updated"));
            bar.dismissed();
        });
    }
    height: Math.max(Style.space(70), caption.implicitHeight + Style.stepGroup) + (narrow ? controls.height + Style.stepTight : 0)
    Rectangle { anchors.fill: parent; color: Theme.tint(Style.fillTile) }
    Item {
        id: thumb
        width: Style.space(48); height: width
        x: Style.stepGroup; y: Style.stepItem
        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.tint(Style.fillTile) }
        Icon { visible: !photo.ready; anchors.centerIn: parent; name: "person"; color: Theme.foreground }
        ProfilePhoto {
            id: photo
            anchors.fill: parent
            path: !bar.visible ? "" : bar.model.url(bar.candidate || (Quickshell.env("HOME") + "/.config/takumi/avatar"))
        }
    }
    Column {
        id: caption
        anchors { left: thumb.right; leftMargin: Style.stepItem; right: bar.narrow ? parent.right : controls.left; rightMargin: Style.stepGroup }
        y: Style.stepItem
        Label { width: parent.width; text: Words.tr("Profile picture"); font.weight: Font.DemiBold }
        Label {
            width: parent.width
            text: bar.errorText || (bar.confirming ? Words.tr("Remove your picture?") :
                !bar.candidate ? Words.tr("Select a picture for lock and login") :
                photo.failed ? Words.tr("Could not open this picture") : bar.item.name)
            color: bar.errorText ? Theme.danger : Theme.foreground
            font.pixelSize: Style.caption
            wrapMode: Text.Wrap
            maximumLineCount: 3
        }
    }
    Row {
        id: controls
        anchors { right: parent.right; rightMargin: Style.stepGroup }
        y: bar.narrow ? parent.height - height - Style.stepTight : (parent.height - height) / 2
        spacing: Style.stepTight
        AppAction {
            enabled: !bar.saving
            width: Style.space(34); height: width
            accessibleName: Words.tr("Cancel")
            onClicked: bar.dismissed()
            Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.foreground }
        }
        AppAction {
            enabled: !bar.saving
            width: Style.space(34); height: width
            accessibleName: Words.tr("Remove profile picture")
            onClicked: bar.save(true)
            Icon { anchors.centerIn: parent; name: "bin"; size: Style.iconSmall; color: Theme.foreground }   // the red Remove beside it says it once
        }
        AppAction {
            height: Style.space(34); width: saveLabel.implicitWidth + Style.stepGroup * 2
            enabled: !bar.saving && (bar.confirming || (!!bar.candidate && photo.ready))
            primary: true
            danger: bar.confirming          // removing the picture takes it away
            accessibleName: saveLabel.text
            onClicked: bar.save(bar.confirming)
            Label {
                id: saveLabel
                anchors.centerIn: parent
                text: bar.confirming ? Words.tr("Remove") : Words.tr("Use picture")
                color: parent.enabled ? Theme.background : Theme.foreground
            }
        }
    }
}
