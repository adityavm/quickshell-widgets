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
    // True once real insets for this screen are known. The default `visible`
    // binding below is gated on it so the layer surface isn't created with
    // the fallback zero inset — quickshell-macos locks a panel's geometry
    // in at creation and a later inset arrival doesn't move it, which lands
    // widgets one menu bar too low. Callers that set `visible` explicitly
    // should AND this in too.
    //
    // Not a binding: a binding on Screens.ready(screen) loops because
    // PanelWindow re-evaluates `screen` when `visible` toggles. Instead, we
    // watch OmniWM.insets and the probe's output and flip this once.
    //
    // Also gated on a 2 s settle timer: when a display is attached, Cocoa
    // (and so OmniWM / the osascript probe) see the new screen before Qt's
    // QScreen registry does. If we reveal before Qt agrees the screen
    // exists, Qt logs `Window position ... outside any known screen, using
    // primary screen` and pins the panel to the primary for good (same
    // geometry-locked-at-creation trap as the menu-bar case). 2 s is enough
    // for Qt to catch up in every attach path seen so far (hot-plug, DP
    // alt-mode, sleep/wake).
    property bool insetsKnown: false
    property bool _settled: false
    function _checkInsets() {
        if (!_settled)
            return;
        if (!insetsKnown && Screens.ready(modelData ?? Quickshell.screens[0]))
            insetsKnown = true;
    }
    Connections {
        target: OmniWM
        function onInsetsChanged() { root._checkInsets(); }
    }
    Connections {
        target: Screens
        function onByGeometryChanged() { root._checkInsets(); }
    }
    Timer {
        id: settleTimer
        interval: 2000
        repeat: false
        onTriggered: {
            root._settled = true;
            root._checkInsets();
        }
    }
    Component.onCompleted: settleTimer.start()
    property Region clickThrough: Region {}

    // Set by Variants { model: Quickshell.screens }: one widget per display,
    // each on its own. Outside one, the widget goes on the primary display.
    property var modelData: null

    screen: modelData ?? Quickshell.screens[0]
    visible: root.insetsKnown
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
