import QtQuick
import QtQuick.Layouts

// A row of widgets along the top of the screen, stacked away from one corner:
// from the left edge rightwards (`side: "left"`), or from the right edge
// leftwards (`side: "right"`). The first one listed sits in the corner. A
// widget that hides (visible: false) takes no space, so the ones after it
// close up, and the window shrinks to fit. LeftStack and RightStack are this
// with the side set.
//
// `spacing` is the gap between every pair of widgets. One widget can ask for
// more (or less, with a negative value) on either side of it with
// Layout.leftMargin / Layout.rightMargin; a hidden widget's margins go with it.
//
// One window for the lot, rather than one per widget at fixed offsets.
DeskWidget {
    id: root

    property string side: "right"
    // Distance from the corner's edge, in points.
    property real inset: 4
    property real spacing: 16
    default property alias widgets: row.data

    top: 0
    left: side === "left" ? inset : NaN
    right: side === "right" ? inset : NaN
    // Never hidden on its own account: an item only counts as visible while its
    // window is, so hiding the window when the row is empty made the row's
    // width depend on itself (a binding loop). With nothing in it, the window
    // is a single transparent, click-through point.
    implicitWidth: Math.max(1, row.implicitWidth)
    implicitHeight: 28

    RowLayout {
        id: row
        // Pinned to the corner's side, so the row grows away from it.
        anchors.left: root.side === "left" ? parent.left : undefined
        anchors.right: root.side === "right" ? parent.right : undefined
        height: parent.height
        layoutDirection: root.side === "right" ? Qt.RightToLeft : Qt.LeftToRight
        spacing: root.spacing
    }
}
