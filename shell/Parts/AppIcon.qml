// An app's icon, drawn the one way the shell draws any (docs/look.md, "Takumi's app icons"). Takumi's own apps
// wear the icon Takumi made for them, tile and all (default/app-faces, drawn into icons/Takumi by lib/theme.sh).
// Every other app keeps its maker's icon exactly as made: never tinted, recoloured, cropped or masked, its
// shape whole. What Takumi gives it is the plate it stands on: the same box, corner and lift as Takumi's own
// tiles, a quiet ground of the theme's surface with a faint wash of the accent and a hairline, so a grid of apps
// from many makers reads as one family while every logo stays itself. The logo's own canvas, margins included,
// is set inside the plate's safe area at one size for every app: the makers' own keylines then give each logo
// the same optical size. An app with no icon gets the plate with its name's first letter, so nothing drops out.
import QtQuick
import "../Look"
import "../Look/Icons.js" as Icons

Item {
    id: appIcon
    property string source: ""                  // a URL Quickshell resolved (file://, image://icon/...), or ""
    property string name: ""                    // the app's name, for its first letter when it has no icon
    property int size: Style.appIcon
    property bool lit: false                    // the current tile: its letter in the accent
    readonly property bool own: Icons.isOwnApp(source)
    readonly property bool lettered: source === "" || picture.status === Image.Error
    // The plate's box, corner and the logo's canvas inside it, as shares of the size (Style), on whole pixels.
    readonly property int pad: Math.round(size * Style.platePad)
    readonly property int inset: Math.round(size * (size < Style.plateSmall ? Style.plateInsetSmall : Style.plateInset))
    implicitWidth: size; implicitHeight: size
    width: size; height: size

    // The plate: lifted a little off the ground below and right, the light being above left, as Takumi's tiles are.
    Rectangle {
        id: lift
        visible: plate.visible
        x: plate.x; y: plate.y + Math.max(1, Math.round(appIcon.size / 64))
        width: plate.width; height: plate.height; radius: plate.radius
        color: Qt.rgba(0, 0, 0, 0.16)
    }
    Rectangle {
        id: plate
        visible: appIcon.lettered || (!appIcon.own && picture.status === Image.Ready)
        x: appIcon.pad; y: appIcon.pad
        width: appIcon.size - 2 * appIcon.pad; height: width
        radius: appIcon.size * Style.plateRadius
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.surface }
            GradientStop { position: 1; color: Theme.background }
        }
        border.width: Style.hairline; border.color: Theme.tint(0.16)
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.accentTint(0.1) }
                GradientStop { position: 0.6; color: Theme.accentTint(0) }
            }
        }
    }
    // The icon itself: Takumi's own fills the box (its tile is drawn in), another maker's sits in the safe area.
    // File icons are re-rendered in place on every theme change, so append Theme.revision to force Qt to reload them.
    readonly property string resolvedSource: appIcon.source.startsWith("file://")
        ? (appIcon.source + (appIcon.source.indexOf("?") >= 0 ? "&" : "?") + "r=" + Theme.revision)
        : appIcon.source
    Image {
        id: picture
        x: appIcon.own ? 0 : appIcon.inset; y: x
        width: appIcon.size - 2 * x; height: width
        visible: appIcon.source !== "" && status === Image.Ready
        source: appIcon.resolvedSource
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(width * 2, height * 2)
        // The revision above invalidates local icons when the theme changes.
        cache: true
        asynchronous: true
        smooth: true
        mipmap: true
    }
    Label {
        visible: appIcon.lettered
        anchors.centerIn: parent
        text: (Array.from(appIcon.name.trim())[0] || "?").toUpperCase()
        font.pixelSize: Math.max(Style.micro, Math.round(appIcon.size * 0.4))
        font.weight: Font.Medium
        color: appIcon.lit ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
    }
}
