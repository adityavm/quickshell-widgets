import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland

// A row of widgets along the top of the screen, pinned near the screen's
// horizontal centre and growing outwards: leftwards (`side: "left"`) or
// rightwards (`side: "right"`). The first one listed sits innermost (nearest
// the centre); later widgets stack outwards. A widget that hides
// (visible: false) takes no space, so the ones outside it close up, and the
// window shrinks to fit. LeftStack and RightStack are this with the side set.
//
// The stack fills the menu-bar strip (the display's top inset, ~32pt on a
// notched MacBook) so it reads as a replacement for the system menu bar.
// Widgets sit vertically centred within it. OmniWM's own top outer gap keeps
// a tiled window far enough below the stack for the FocusRing to fit under
// it without eating into the strip; `fallbackHeight` covers displays whose
// menu bar auto-hides (inset.top == 0).
//
// On a display with a notch (detected from the top inset being taller than a
// plain menu bar) the stack's inner edge sits `notchHalfGap` points off
// centre, leaving the notch clear. On other displays the inner edge sits at
// the centre line itself.
//
// `spacing` is the gap between every pair of widgets. One widget can ask for
// more (or less, with a negative value) on either side of it with
// Layout.leftMargin / Layout.rightMargin; a hidden widget's margins go with it.
//
// One window for the lot, rather than one per widget at fixed offsets.
//
// Click-through at desktop level unless `clickable`: then it takes clicks,
// and sits just above the desktop's icons (still below every window), since
// Finder's icon layer covers the whole desktop and would take them instead.
DeskWidget {
    id: root

    property string side: "right"
    // Distance, in points, from the screen's horizontal centre to the stack's
    // inner edge: one value for notched displays (just clears the notch
    // strip), another for every other display (a comfortable visual gap
    // between the two stacks).
    property real notchHalfGap: 120
    property real plainHalfGap: 40
    // Top inset above this value marks a notched display. Plain menu bars are
    // ~24pt; a MacBook's safe-area top is ~32-38pt.
    property real notchInsetThreshold: 30
    property real spacing: 16
    property bool clickable: false
    // Outward thickness of the FocusRing around a focused window, in points.
    // Matches the shader's `3 * cell` with cell = FocusRing.dotSize (1.68).
    // Used only as a safety check below; see `safeBorder`.
    property real focusBorder: 3 * 1.68
    // When the display's menu bar auto-hides (inset.top == 0), fall back to
    // this many points so the widgets have somewhere to live.
    property real fallbackHeight: 24
    default property alias widgets: row.data

    readonly property bool notched: inset.top > notchInsetThreshold
    readonly property real centerGap: notched ? notchHalfGap : plainHalfGap
    // OmniWM's own top gap above a tiled window on this display. 0 until the
    // first display-changed event; DeskWidget's insetsKnown gate hides the
    // window until insets (and, in the same event, outer gaps) have landed.
    readonly property real outerGapTop: {
        const key = modelData ? `${modelData.x},${modelData.y},${modelData.width},${modelData.height}` : "";
        return (OmniWM.outerGaps[key] ?? {}).top ?? 0;
    }
    // The stack fills the menu-bar strip itself; where none shows we need a
    // fallback. The focus ring sits below the strip inside OmniWM's outer
    // gap, which has to be at least `focusBorder` points for the ring to
    // clear the strip (OmniWM's default 28pt is comfortably above the
    // ~5pt border).
    readonly property real bandHeight: inset.top > 0 ? inset.top : fallbackHeight

    interactive: clickable
    // Always above the desktop level, so the named-mode backdrop (Planets) lies under it.
    deskLayer: WlrLayer.Bottom

    // Width of the display this stack lives on. Read from modelData, not
    // `screen`, because the latter re-evaluates when a PanelWindow's
    // anchors/margins change and that becomes a binding loop once `right`
    // (or `left`) depends on it.
    readonly property real screenWidth: modelData ? modelData.width : 0

    top: 0
    // Pin the stack's inner edge at screen-centre ± centerGap by anchoring
    // only the opposite side of the window. The window's width (implicitWidth)
    // grows outwards from that edge.
    left: side === "right" ? screenWidth / 2 + centerGap : NaN
    right: side === "left" ? screenWidth / 2 + centerGap : NaN
    // Never hidden on its own account: an item only counts as visible while its
    // window is, so hiding the window when the row is empty made the row's
    // width depend on itself (a binding loop). With nothing in it, the window
    // is a single transparent, click-through point.
    implicitWidth: Math.max(1, row.implicitWidth)
    implicitHeight: bandHeight

    RowLayout {
        id: row
        // Pinned to the inner (centre-facing) edge, so the row grows away
        // from the centre. For a left stack the window's right edge is the
        // inner one; for a right stack it's the left edge.
        anchors.left: root.side === "right" ? parent.left : undefined
        anchors.right: root.side === "left" ? parent.right : undefined
        height: parent.height
        // Lay widgets out from the inner edge outwards, so the first widget
        // listed is nearest the centre.
        layoutDirection: root.side === "left" ? Qt.RightToLeft : Qt.LeftToRight
        spacing: root.spacing
    }
}
