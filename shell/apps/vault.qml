//@ pragma NativeTextRendering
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
        function navigate(section: string, filter: string): string {
            win.visible = true;
            if (!page.navigate(section, filter.slice(1))) return "busy";
            vaultModel.refresh();
            return "ok";
        }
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
            implicitWidth: Style.stepBlock + tabRow.implicitWidth + Style.stepItem
            BarTabs {
                id: tabRow
                anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                spacing: Style.stepGroup
                tabs: [{ id: "logins", label: Words.tr("Logins") }, { id: "codes", label: Words.tr("Codes") }, { id: "make", label: Words.tr("New password") }, { id: "copy", label: Words.tr("Backup") }]
                current: page.mode
                onChosen: id => page.switchPage(id)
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
        page.forceActiveFocus();
        page.navigate(at || "logins", Quickshell.env("TAKUMI_VAULT_SITE") || "");
    }
}
