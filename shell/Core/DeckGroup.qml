// The rows of one kind in a panel (the Wi-Fi networks, the paired devices, the outputs), one under another on the
// panel itself, as the Palette's are: no box round them.
import QtQuick
import "../Look"

Column {
    width: parent ? parent.width : 0
    spacing: Style.rowGap
}
