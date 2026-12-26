//@ pragma NativeTextRendering
// The Guide: how to do things in Takumi, found by asking. A window of its own (qs -p, started by takumi guide open, its
// app entry default/applications/takumi-guide.desktop). The pages are guide/*.md; lib/guide.py reads them, and a page's
// buttons open the Palette with the words typed. See docs/writing-the-guide.md.
//
//   TAKUMI_GUIDE_PAGE    the page to open at ("sound", "sound#media-keys")
//   TAKUMI_GUIDE_WORDS   or what to look up
//   qs -p <this file> ipc call guide go <page> <words>   the open window goes there
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Guide"

ShellRoot {
    id: root
    GuideModel { id: store }

    IpcHandler {
        target: "guide"
        function go(to: string, words: string): void {
            win.visible = true;
            if (words !== "") page.look(words);
            else if (!store.loaded) store.wanted = to;
            else if (to !== "") { page.clear(); store.go(to); }
        }
    }
    AppWindow {
        id: win
        title: "Guide"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        minimumSize: Qt.size(Style.space(340), Style.space(400))
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        actions: Row {
            visible: store.behind.length > 0 || store.at !== ""
            spacing: Style.stepTight
            TextAct { icon: "prev"; text: Words.tr("Back"); enabled: store.behind.length > 0; onClicked: { page.clear(); store.back(); } }
            TextAct { text: Words.tr("All pages"); enabled: store.at !== ""; onClicked: { page.clear(); store.go(""); page.find(); } }
        }
        GuidePage {
            id: page
            anchors.fill: parent
            focus: true
            guide: store
            onCloseRequested: Qt.quit()
        }
    }
    Component.onCompleted: {
        const words = Quickshell.env("TAKUMI_GUIDE_WORDS") || "";
        if (words !== "") page.look(words); else page.find();
    }
}
