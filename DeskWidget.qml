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

    // Sticky mirror of modelData. Once Variants has handed us a real screen,
    // we keep it, even if Variants briefly nulls modelData during a model
    // reshuffle on display attach/detach — those transients would otherwise
    // yank `screen: modelData` to null and let quickshell-macos tear the
    // panel's native window down. If Variants really is destroying the
    // widget (the screen left for good), Component.onDestruction fires and
    // nothing lingers. For the Built-in display, which never leaves, the
    // mirror just matches reality from the first modelDataChanged onwards.
    property var _stickyModelData: null
    onModelDataChanged: {
        if (modelData !== null)
            _stickyModelData = modelData;
        _checkInsets();
    }

    // Keyed on `_stickyModelData`, not `screen`: `screen` would otherwise
    // fall back to the primary during construction, and a stale primary.inset
    // then leaks into the margin binding, pinning the panel off-screen.
    readonly property var inset: _stickyModelData ? Screens.insets(_stickyModelData) : ({ top: 0, bottom: 0, left: 0, right: 0 })

    // Menu-bar strip metrics, shared by every widget that places itself in
    // the top band (TopStack, Mode, etc). The strip is the screen's top
    // inset — `menuBarHeight` — which is ~24pt on a plain menu bar and
    // ~32-38pt on a MacBook's safe-area/notch. When the menu bar
    // auto-hides the inset is 0 and we fall back to `menuBarFallback` so
    // top-band widgets still have somewhere to live.
    property real menuBarFallback: 24
    // Top insets taller than this mark a notched display; plain menu bars
    // sit well under it.
    property real notchInsetThreshold: 30
    // Height of the strip macOS draws menu-bar text in, regardless of a
    // notch. On notched displays the full top inset is taller than this
    // (the extra is the notch safe-area above the text); the visible text
    // region hugs the bottom of the strip.
    property real menuBarTextHeight: 24
    readonly property real menuBarHeight: (inset.top > 0 ? inset.top : menuBarFallback) + 1
    readonly property bool menuBarNotched: inset.top > notchInsetThreshold
    // Vertical midline of the menu-bar text region in screen coordinates.
    // On a notched display that's the midline of the bottom `menuBarTextHeight`
    // points of the strip; otherwise it's just the strip's midline.
    readonly property real menuBarTextCenter: menuBarNotched ? menuBarHeight - menuBarTextHeight / 2 : menuBarHeight / 2
    // `top` value that vertically centres a child of height `h` on the
    // menu-bar text region's midline. Use this instead of hard-coding
    // offsets so notched and plain displays both line up with the clock.
    // Clamped to >= 0: a child taller than the strip (e.g. a 26pt badge in
    // a 24pt plain menu bar) would otherwise be pushed off the screen.
    function menuBarCenterTop(h: real): real {
        return Math.max(0, menuBarTextCenter - h / 2);
    }

    // True once real insets for this screen are known. The default `visible`
    // binding below is gated on it so the layer surface isn't created with
    // the fallback zero inset — the menu-bar metrics above (and the `top`
    // values widgets derive from them) would be wrong, and quickshell-macos
    // locks a panel's geometry in at creation, so a later inset arrival
    // doesn't move it. Callers that set `visible` explicitly should AND this
    // in too.
    //
    // Not a binding: a binding on Screens.ready(screen) loops because
    // PanelWindow re-evaluates `screen` when `visible` toggles. Instead, we
    // watch OmniWM.insets and the probe's output and flip this once.
    //
    // Gated on modelData being set and its inset being known. No fallback
    // to the primary: a DeskWidget without a real modelData stays hidden,
    // which avoids every placement bug that comes from a transient primary
    // screen on a widget meant for the secondary.
    property bool insetsKnown: false
    function _checkInsets() {
        if (!insetsKnown && _stickyModelData && Screens.ready(_stickyModelData))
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
    Component.onCompleted: _checkInsets()
    property Region clickThrough: Region {}

    // Set by Variants { model: Quickshell.screens }: one widget per display,
    // each on its own. Outside one, the widget goes on the primary display.
    property var modelData: null

    // Bound to the sticky mirror, not the live modelData: see _stickyModelData.
    screen: _stickyModelData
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
    // quickshell-macos anchors panels to the screen's full frame, so the
    // offsets go through as they are.
    margins {
        top: isNaN(root.top) ? 0 : root.top
        right: isNaN(root.right) ? 0 : root.right
        bottom: isNaN(root.bottom) ? 0 : root.bottom
        left: isNaN(root.left) ? 0 : root.left
    }
}
