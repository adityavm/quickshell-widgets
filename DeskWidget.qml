import QtQuick
import Quickshell
import Quickshell.Wayland

// An Übersicht-style widget: a window at desktop level (behind every other
// window), click-through, placed with CSS-like `top`/`right`/`bottom`/`left`
// offsets measured from the screen's full frame. Leave an offset unset (NaN)
// to leave that edge free. Size it with implicitWidth/implicitHeight.
PanelWindow {
    id: root

    property real top: NaN
    property real right: NaN
    property real bottom: NaN
    property real left: NaN
    // Übersicht widgets ignore the mouse unless told otherwise; so do these.
    property bool interactive: false
    // Desktop level by default; WlrLayer.Top puts a widget above windows.
    property int deskLayer: WlrLayer.Background

    readonly property var inset: Screens.insets(screen)
    property Region clickThrough: Region {}

    // Set by Variants { model: Quickshell.screens }: one widget per display,
    // each on its own. Outside one, the widget goes on the primary display.
    property var modelData: null

    screen: modelData ?? Quickshell.screens[0]
    color: "transparent"
    mask: interactive ? null : clickThrough

    WlrLayershell.layer: deskLayer
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "desk"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: !isNaN(root.top)
        right: !isNaN(root.right)
        bottom: !isNaN(root.bottom)
        left: !isNaN(root.left)
    }
    margins {
        top: isNaN(root.top) ? 0 : root.top - root.inset.top
        right: isNaN(root.right) ? 0 : root.right - root.inset.right
        bottom: isNaN(root.bottom) ? 0 : root.bottom - root.inset.bottom
        left: isNaN(root.left) ? 0 : root.left - root.inset.left
    }
}
