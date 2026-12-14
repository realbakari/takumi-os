// Vault: your logins, the sign-in codes a second step asks for, new passwords, and a sealed copy of it all.
// A Quickshell window of its own (qs -p, started by takumi vault open, which may name the page to open on).
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Vault"

ShellRoot {
    id: root

    VaultModel { id: vaultModel }

    IpcHandler {
        target: "vault"
        function front(): void {
            win.visible = true;
            vaultModel.refresh();
        }
    }

    AppWindow {
        id: win
        title: "Vault"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        onActiveChanged: if (!active) vaultModel.hide()
        // The four pages (Ctrl+1 to 4 from the keys); what just happened has its own line on the page, under the bar
        toolbar: Item {
            clip: true
            Row {
                id: tabs
                anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                spacing: Style.stepGroup
                Repeater {
                    model: [{ id: "logins", label: Words.tr("Logins") }, { id: "codes", label: Words.tr("Codes") }, { id: "make", label: Words.tr("New password") }, { id: "copy", label: Words.tr("Backup") }]
                    delegate: Item {
                        id: tab
                        required property var modelData
                        readonly property bool chosen: page.mode === modelData.id
                        width: tabText.implicitWidth
                        height: Style.barHeight
                        Text {
                            id: tabText
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.label
                            color: tab.chosen || tabArea.containsMouse ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                            font.weight: tab.chosen ? 600 : 400
                        }
                        Rectangle {
                            visible: tab.chosen
                            anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepSnug
                            width: parent.width; height: 2; radius: 1
                            color: Theme.accent
                        }
                        MouseArea {
                            id: tabArea
                            anchors.fill: parent; anchors.margins: -Style.stepTight
                            hoverEnabled: true
                            onClicked: page.switchPage(tab.modelData.id)
                        }
                    }
                }
            }
        }

        VaultPage {
            id: page
            anchors.fill: parent
            store: vaultModel
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: {
        const at = Quickshell.env("TAKUMI_VAULT_PAGE") || "";
        if (["codes", "make", "copy"].indexOf(at) >= 0) page.mode = at;
        page.forceActiveFocus();
    }
}
