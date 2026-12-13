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

    FloatingWindow {
        id: win
        title: "Vault"  // words: desktop entry Name, so the Core names it
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        onVisibleChanged: if (!visible) Qt.quit()
        onActiveChanged: if (!active) vaultModel.hide()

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
