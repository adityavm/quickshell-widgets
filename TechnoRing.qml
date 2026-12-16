import QtQuick
import Quickshell
import Quickshell.Wayland

// EXPERIMENT: a "techno" focus marker, standing in for FocusRing while it is
// tried out. A + at each corner of the focused window; when focus moves they
// grow out from the new window's centre to its corners, the quad between them
// hatched. Each surface is kept directly below the focused window, at its
// level, so the window and anything above it (Raycast, a floating panel) cover
// it; it moves under the next window before the grow starts. Once landed the
// window is cut out of the hatch too (for translucent windows), then a small
// bounce. One surface per display, released while nothing is focused. Nothing
// runs at rest: no timers, no polling of its own.
Scope {
    id: root

    // Half the length of a +'s arm, and its thickness, in points.
    property real arm: 4
    property real stroke: 1
    // How much bigger than the window the quad is, on each side.
    property real outset: 4
    // The windows' corner radius, for the cut-out (measured on a Rex window).
    property real corner: 14
    property int growMs: 220
    // After landing (cut out, behind the window): out by this much, and back.
    property real bounce: 1.012
    property int bounceMs: 240
    // Whether the focused window is cut out of the hatch yet.
    property bool cut: true
    // The hatch's strength right now: faded out while growing, back to
    // hatchOpacity for the bounce and at rest (never brighter, so no flash).
    property real hatchLevel: hatchOpacity
    // The animation replaces the binding, so follow a theme switch by hand.
    onHatchOpacityChanged: if (!intro.running)
        hatchLevel = hatchOpacity
    // Hatch line gap and thickness (points), and its strength.
    property real hatchSpacing: 4
    property real hatchThickness: 1
    // Stronger in light mode, where the ink is dark on a light desk.
    property real hatchOpacity: Theme.dark ? 0.45 : 1

    readonly property bool moded: SkhdMode.name !== "" && SkhdMode.name !== "default"
    readonly property color ink: moded ? Theme.palette.red : Theme.palette.fg

    // The focused window, in Qt's global coordinates.
    readonly property var seen: OmniWM.focusWindow
    property string shownId: ""
    // The CGWindowID the surfaces sit under; set before the grow starts.
    property int under: 0
    property rect target: Qt.rect(0, 0, 0, 0)
    property real grow: 1
    property real shown: 0
    Behavior on shown {
        NumberAnimation {
            duration: 200
        }
    }

    function onScreen(w: var): real {
        let area = 0;
        for (const screen of Quickshell.screens) {
            const across = Math.min(w.x + w.width, screen.x + screen.width) - Math.max(w.x, screen.x);
            const down = Math.min(w.y + w.height, screen.y + screen.height) - Math.max(w.y, screen.y);
            if (across > 0 && down > 0)
                area += across * down;
        }
        return area / Math.max(1, w.width * w.height);
    }
    function follow(): void {
        // Still sliding in from off screen: wait for it.
        if (seen && onScreen(seen) <= 0.3)
            return;
        const id = seen ? seen.id : "";
        if (!seen) {
            shownId = "";
            shown = 0;
            return;
        }
        target = Qt.rect(seen.x, seen.y, seen.width, seen.height);
        shown = 1;
        if (id === shownId)
            return; // same window moved or resized: the marks just follow
        shownId = id;
        under = seen.number;
        intro.restart();
    }
    onSeenChanged: follow()
    Component.onCompleted: follow()

    // Random blinks at rest: a + (0 to 3) drops out or turns to an x briefly,
    // or the hatch (4) dims, sometimes twice. One timer, rescheduled at random, while landed.
    property int blinkWhich: -1
    property real blinkLevel: 1
    property Timer blinker: Timer {
        interval: 1200
        running: root.shown > 0 && !root.intro.running
        repeat: true
        onTriggered: {
            interval = 400 + Math.random() * 2000;
            root.blinkWhich = Math.random() < 0.25 ? 4 : Math.floor(Math.random() * 4);
            root.blinkTwice = Math.random() < 0.35;
            // Half the time a + turns to an x for the blink instead of dropping out.
            root.blinkCross = root.blinkWhich < 4 && Math.random() < 0.5;
            root.blink.restart();
        }
    }
    property bool blinkTwice: false
    property bool blinkCross: false
    // The corner showing an x right now, or -1.
    readonly property int crossCorner: blinkCross && blinkLevel < 1 ? blinkWhich : -1
    property SequentialAnimation blink: SequentialAnimation {
        PropertyAction {
            target: root
            property: "blinkLevel"
            value: root.blinkWhich === 4 ? 0.3 : 0
        }
        PauseAnimation {
            duration: 60 + Math.random() * 60
        }
        PropertyAction {
            target: root
            property: "blinkLevel"
            value: 1
        }
        PauseAnimation {
            duration: root.blinkTwice ? 70 : 0
        }
        PropertyAction {
            target: root
            property: "blinkLevel"
            value: root.blinkTwice ? (root.blinkWhich === 4 ? 0.3 : 0) : 1
        }
        PauseAnimation {
            duration: root.blinkTwice ? 50 : 0
        }
        PropertyAction {
            target: root
            property: "blinkLevel"
            value: 1
        }
    }

    // Grow to the window uncut, cut it out, then bounce behind it.
    property SequentialAnimation intro: SequentialAnimation {
        PropertyAction {
            target: root
            property: "cut"
            value: false
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "grow"
                from: 0
                to: 1
                duration: root.growMs
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "hatchLevel"
                from: root.hatchOpacity
                to: 0
                duration: root.growMs
                easing.type: Easing.OutCubic
            }
        }
        PropertyAction {
            target: root
            property: "cut"
            value: true
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "grow"
                from: 1
                to: root.bounce
                duration: root.bounceMs * 0.4
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root
                property: "hatchLevel"
                from: 0
                to: root.hatchOpacity
                duration: root.bounceMs * 0.4
                easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "grow"
                from: root.bounce
                to: 1
                duration: root.bounceMs * 0.6
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
            NumberAnimation {
                target: root
                property: "hatchLevel"
                from: root.hatchOpacity
                to: root.hatchOpacity
                duration: root.bounceMs * 0.6
                easing.type: Easing.InOutQuad
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: display
            required property var modelData

            // The marks' quad on this screen: the window, pushed out by `outset`,
            // scaled about its centre by `grow`.
            readonly property real cx: root.target.x + root.target.width / 2 - modelData.x
            readonly property real cy: root.target.y + root.target.height / 2 - modelData.y
            readonly property real hw: (root.target.width / 2 + root.outset) * root.grow
            readonly property real hh: (root.target.height / 2 + root.outset) * root.grow
            // Rounded once, so the hatch and the + marks share the same corners.
            readonly property real qx: Math.round(cx - hw)
            readonly property real qy: Math.round(cy - hh)
            readonly property real qw: Math.round(hw * 2)
            readonly property real qh: Math.round(hh * 2)
            readonly property bool touches: root.target.width > 0 && cx + hw + root.arm > 0 && cy + hh + root.arm > 0 && cx - hw - root.arm < modelData.width && cy - hh - root.arm < modelData.height

            DeskWidget {
                modelData: display.modelData
                // Directly under the focused window; above every window if
                // its number is unknown.
                deskLayer: WlrLayer.Top
                belowWindow: root.under
                top: 0
                left: 0
                right: 0
                bottom: 0
                visible: insetsKnown && display.touches && (root.shown > 0 || root.intro.running)

                Item {
                    anchors.fill: parent
                    opacity: root.shown

                    ShaderEffect {
                        x: display.qx
                        y: display.qy
                        width: display.qw
                        height: display.qh
                        visible: width > 0 && height > 0
                        opacity: root.hatchLevel * (root.blinkWhich === 4 ? root.blinkLevel : 1)
                        property size size: Qt.size(width, height)
                        property point origin: Qt.point(x, y)
                        property real spacing: root.hatchSpacing
                        property real thickness: root.hatchThickness
                        property color ink: root.ink
                        property vector4d hole: Qt.vector4d(root.target.x - display.modelData.x - x, root.target.y - display.modelData.y - y, root.target.width, root.target.height)
                        property real holeRadius: root.corner
                        // Uncut while growing; cut out once landed, bounce included.
                        property real holeGain: root.cut ? 0 : 1
                        property real arm: root.arm
                        property real stroke: root.stroke
                        property real crossCorner: root.crossCorner
                        fragmentShader: Qt.resolvedUrl("shaders/Hatch.frag.qsb")
                    }

                    Repeater {
                        model: [[-1, -1], [1, -1], [1, 1], [-1, 1]]

                        Item {
                            required property var modelData
                            required property int index
                            // The hatch's colour: the same ink at the same strength.
                            opacity: root.hatchOpacity * (index === root.blinkWhich && !root.blinkCross ? root.blinkLevel : 1)
                            rotation: index === root.crossCorner ? 45 : 0
                            x: display.qx + (modelData[0] > 0 ? display.qw : 0)
                            y: display.qy + (modelData[1] > 0 ? display.qh : 0)

                            Rectangle {
                                x: -root.arm
                                y: -root.stroke / 2
                                width: root.arm * 2
                                height: root.stroke
                                color: root.ink
                                antialiasing: false
                            }
                            // The vertical arm in two halves, clear of the
                            // crossing, so no pixel is drawn twice and brighter.
                            Rectangle {
                                x: -root.stroke / 2
                                y: -root.arm
                                width: root.stroke
                                height: root.arm - root.stroke / 2
                                color: root.ink
                                antialiasing: false
                            }
                            Rectangle {
                                x: -root.stroke / 2
                                y: root.stroke / 2
                                width: root.stroke
                                height: root.arm - root.stroke / 2
                                color: root.ink
                                antialiasing: false
                            }
                        }
                    }
                }
            }
        }
    }
}
