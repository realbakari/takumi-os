// One frame for Takumi apps. Only this window opts out of platform decorations.
// Browsers and other clients keep their own toolbars and menus.
// The bar is the page's header, one 46 px band, the height of a GTK header: the page's name (heading) and a
// sentence of what it shows now ("12 items · 182 KB") with, at their right, the page's actions (its one primary
// action, a toggle or two); or a toolbar of the page's own (its tabs), then the window's controls. A page never
// prints its name again below it.
import QtQuick
import QtQuick.Window
import Quickshell.Io
import "../Look"
import "../Parts"

Window {
    id: frame
    property int preferredWidth: Style.space(720)
    property int preferredHeight: Style.space(640)
    property size minimumSize: Qt.size(Style.space(300), Style.space(240))
    property Component toolbar: null           // the whole band left of the controls: the heading is not drawn
    property Component actions: null           // beside the heading and sentence, at the band's right
    property string heading: Words.tr(title)   // the page's name in the bar; a page may name where it is
    property string sentence: ""               // what the page shows now, dim beside the heading
    property bool sentenceFailed: false        // the sentence says something failed: it is red (Theme.dangerText)
    default property alias pages: body.data
    flags: Qt.Window | Qt.FramelessWindowHint
    // Never narrower than the bar needs: its tabs (a toolbar says its implicitWidth), or the name (up to
    // 120 px of it, the rest elides) beside the page's actions, then the window's controls.
    readonly property int barNeeds: Math.ceil(controls.width + Style.stepItem + (frame.toolbar
        ? (toolbarSlot.item ? toolbarSlot.item.implicitWidth : 0)
        : Style.stepBlock + Math.min(headingLabel.implicitWidth, Style.space(120))
          + (actionsSlot.item && actionsSlot.item.visible ? Style.stepItem + actionsSlot.width + Style.stepGroup : 0)))
    minimumWidth: Math.max(minimumSize.width, barNeeds)
    minimumHeight: minimumSize.height
    Component.onCompleted: { width = preferredWidth; height = preferredHeight; }
    visible: true

    // Keep the app's existing close path, including draft saves and recorder cleanup.
    onClosing: event => { event.accepted = false; hide(); }
    function zoom() {
        if (visibility === Window.Maximized) showNormal();
        else showMaximized();
    }

    // Minimise to the Strip's holding workspace. Verify the focused process
    // belongs to this app before dispatching, even if focus changed on press.
    property Process minimise: Process {
        command: ["sh", "-c",
            'id=$(niri msg --json focused-window | jq -r --argjson pid "$PPID" \'select(.pid == $pid) | .id // empty\') || exit 1; ' +
            '[ -n "$id" ] && exec takumi window act minimise "$id"']
        onExited: code => { if (code !== 0 && frame.active) frame.showMinimized(); }
    }

    property Item layout: Item {
        parent: frame.contentItem
        anchors.fill: parent
        Rectangle {
            id: bar
            width: parent.width
            height: Style.barHeight
            color: Theme.surface
            MouseArea {
                anchors.fill: parent
                property point origin
                onPressed: mouse => origin = Qt.point(mouse.x, mouse.y)
                onPositionChanged: mouse => {
                    if (pressed && Math.hypot(mouse.x - origin.x, mouse.y - origin.y) >= Qt.styleHints.startDragDistance)
                        frame.startSystemMove();
                }
                onDoubleClicked: frame.zoom()
            }
            Loader {
                id: toolbarSlot
                anchors { left: parent.left; right: controls.left; top: parent.top; bottom: parent.bottom }
                sourceComponent: frame.toolbar
                active: !!frame.toolbar
            }
            Loader {
                id: actionsSlot
                anchors { right: controls.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                sourceComponent: frame.actions
                active: !frame.toolbar && !!frame.actions
            }
            Row {
                visible: !frame.toolbar
                anchors { left: parent.left; leftMargin: Style.stepBlock; right: actionsSlot.item && actionsSlot.item.visible ? actionsSlot.left : controls.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                spacing: Style.stepItem
                Label {
                    id: headingLabel
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width)
                    elide: Text.ElideRight
                    text: frame.heading
                    font.weight: Font.DemiBold
                    dim: frame.active ? 1 : Style.textDim
                }
                Label {
                    visible: frame.sentence !== "" && width > Style.space(40)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - headingLabel.width - parent.spacing)
                    elide: Text.ElideRight
                    text: frame.sentence
                    color: frame.sentenceFailed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }
            Row {
                id: controls
                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                spacing: Style.stepHair
                AppAction {
                    flat: true
                    width: Style.space(30); height: width
                    accessibleName: Words.tr("Minimise")
                    onClicked: frame.minimise.running = true
                    Icon { anchors.centerIn: parent; name: "minus"; size: Style.iconSmall; color: Theme.foreground }
                }
                AppAction {
                    flat: true
                    width: Style.space(30); height: width
                    readonly property bool zoomed: frame.visibility === Window.Maximized
                    accessibleName: zoomed ? Words.tr("Back to its size") : Words.tr("Fill the screen")
                    onClicked: frame.zoom()
                    Rectangle {
                        anchors.centerIn: parent
                        width: Style.space(11); height: width
                        radius: Style.stepHair
                        color: "transparent"
                        border.width: Style.hairline
                        border.color: Theme.foreground
                        Rectangle {
                            visible: parent.parent.zoomed
                            x: -Style.stepHair; y: Style.stepHair
                            width: parent.width; height: width; radius: parent.radius
                            color: Theme.surface; border.width: Style.hairline; border.color: Theme.foreground
                        }
                    }
                }
                AppAction {
                    id: closeButton
                    flat: true
                    width: Style.space(30); height: width
                    accessibleName: Words.tr("Close window")
                    // Closing loses nothing (drafts are kept), so it is not red: red is for what fails or destroys.
                    onClicked: frame.close()
                    Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.foreground }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        }
        Item {
            id: body
            anchors { left: parent.left; right: parent.right; top: bar.bottom; bottom: parent.bottom }
            clip: true
        }
        // Thin handles leave header buttons and the apps' scrollbars reachable.
        Repeater {
            model: [Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge,
                    Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge | Qt.RightEdge,
                    Qt.BottomEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge]
            delegate: MouseArea {
                required property int modelData
                required property int index
                visible: frame.visibility === Window.Windowed
                width: index >= 4 ? Style.stepItem : index < 2 ? Style.stepTight : parent.width
                height: index >= 4 ? Style.stepItem : index < 2 ? parent.height : Style.stepTight
                x: modelData & Qt.RightEdge ? parent.width - width : 0
                y: modelData & Qt.BottomEdge ? parent.height - height : 0
                cursorShape: index < 2 ? Qt.SizeHorCursor : index < 4 ? Qt.SizeVerCursor
                    : index === 4 || index === 7 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                onPressed: frame.startSystemResize(modelData)
            }
        }
    }
}
