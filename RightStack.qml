import QtQuick
import QtQuick.Layouts

// The widgets along the top right, laid out right to left: the first one
// listed is rightmost. A widget that hides (visible: false) takes no space,
// so everything to its left closes up, and the window shrinks to fit.
//
// `spacing` is the gap between every pair of widgets. One widget can ask for
// more (or less, with a negative value) on either side of it with
// Layout.leftMargin / Layout.rightMargin; a hidden widget's margins go with it.
//
// One window for the lot, rather than one per widget at fixed offsets.
DeskWidget {
    id: root

    property real spacing: 16
    default property alias widgets: row.data

    top: 0
    right: 4
    implicitWidth: Math.max(1, row.implicitWidth)
    implicitHeight: 28
    // Nothing to show: no window at all.
    visible: row.implicitWidth > 0

    RowLayout {
        id: row
        anchors.right: parent.right
        height: parent.height
        layoutDirection: Qt.RightToLeft
        spacing: root.spacing
    }
}
