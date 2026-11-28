import QtQuick
import Quickshell
import Quickshell.Wayland

// The dithered ring of light around the focused window, ported from
// seg6/dotfiles (folio/Ring.qml). One per display: it draws the part of the
// ring that falls there, on a grid of dots, behind the windows, in the gaps
// between them. The dots in flight between windows cross over the windows, so
// they get a layer of their own above them, shown only while they move.
// Both are click-through. State and animation live in FocusState.
Scope {
    id: root

    // Dots across a screen; their size follows from the screen's width.
    property int cols: 900
    // Corner radius of the windows, in points.
    property real corner: 10
    // Whether dots in flight cross over the windows (seg6's way) or stay behind them.
    property bool flyAbove: false
    // The dots' colour: the theme's love (red) in any skhd mode but the default.
    // 1 in any mode but the default, where the ring glows. Eased between the two.
    readonly property bool moded: SkhdMode.name !== "" && SkhdMode.name !== "default"
    property real glow: moded ? 1 : 0
    Behavior on glow {
        NumberAnimation {
            duration: 300
        }
    }
    readonly property color ink: SkhdMode.name !== "" && SkhdMode.name !== "default" ? Theme.palette.red : Theme.palette.fg

    Variants {
        model: Quickshell.screens

        Scope {
            id: display
            required property var modelData

            readonly property real dot: display.modelData.width / root.cols
            readonly property int rows: Math.max(1, Math.round(root.cols * display.modelData.height / Math.max(1, display.modelData.width)))

            function here(r: rect): vector4d {
                return Qt.vector4d(r.x - display.modelData.x, r.y - display.modelData.y, r.width, r.height);
            }

            DeskWidget {
                modelData: display.modelData
                top: 0
                left: 0
                right: 0
                bottom: 0
                // Nothing to draw: let the port release the surface.
                visible: FocusState.lit

                ShaderEffect {
                    anchors.fill: parent
                    property real time: FocusState.time
                    property real cell: display.dot
                    property real nowGain: FocusState.nowGain
                    property real wasGain: FocusState.wasGain
                    property real corner: root.corner
                    property real glow: root.glow
                    property size size: Qt.size(width, height)
                    property vector4d now: display.here(FocusState.now)
                    property vector4d was: display.here(FocusState.was)
                    property color ink: root.ink
                    fragmentShader: Qt.resolvedUrl("shaders/Focus.frag.qsb")
                }
            }

            DeskWidget {
                modelData: display.modelData
                deskLayer: root.flyAbove ? WlrLayer.Top : WlrLayer.Background
                top: 0
                left: 0
                right: 0
                bottom: 0
                visible: FocusState.flying

                // One pixel each, on a canvas as coarse as the grid.
                Canvas {
                    id: flock
                    width: root.cols
                    height: display.rows
                    transformOrigin: Item.TopLeft
                    scale: display.dot
                    smooth: false
                    Connections {
                        target: FocusState
                        function onTravelChanged() {
                            flock.requestPaint();
                        }
                        function onBirdsChanged() {
                            flock.requestPaint();
                        }
                    }
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (!FocusState.flying)
                            return;
                        ctx.fillStyle = root.ink;
                        const k = FocusState.travel, dot = display.dot, ox = display.modelData.x, oy = display.modelData.y;
                        const settling = FocusState.doing === "flock" ? 0.72 : 0.5;
                        for (const bird of FocusState.birds) {
                            const f = FocusState.ramp(bird.delay, bird.delay + bird.span, k);
                            if (f <= 0) {
                                // Before it leaves, a dot is one of the few lit in the band it belongs to.
                                if (!bird.waits || bird.seed > FocusState.ease(FocusState.ramp(0, 0.3, k)) * 0.55)
                                    continue;
                            } else if (f >= 1 && bird.seed > 1 - FocusState.ease(FocusState.ramp(settling, 1, k))) {
                                // Once landed it gives way to the band that lights up under it.
                                continue;
                            }
                            const e = FocusState.ease(f);
                            const dx = bird.to[0] - bird.from[0], dy = bird.to[1] - bird.from[1];
                            const len = Math.hypot(dx, dy) || 1, arc = Math.sin(e * Math.PI) * bird.bend;
                            const x = bird.from[0] + dx * e - dy / len * arc - ox, y = bird.from[1] + dy * e + dx / len * arc - oy;
                            ctx.fillRect(Math.floor(x / dot), Math.floor(y / dot), 1, 1);
                        }
                    }
                }
            }
        }
    }
}
