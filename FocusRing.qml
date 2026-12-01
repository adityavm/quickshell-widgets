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

    // A dot's size in points, the same on every display (the built-in's 1512
    // points over 900 columns), so a wider screen gets more dots, not bigger ones.
    property real dotSize: 1.68
    // Corner radius of the windows, in points.
    property real corner: 10
    // Whether dots in flight cross over the windows (seg6's way) or stay behind them.
    property bool flyAbove: false
    // 1 in any mode but the default, where the ring glows. Eased between the two.
    readonly property bool moded: SkhdMode.name !== "" && SkhdMode.name !== "default"
    property real glow: moded ? 1 : 0
    Behavior on glow {
        NumberAnimation {
            duration: 300
        }
    }
    // Below this brightness behind a dot it is drawn light, above it dark.
    property real lightBelow: 0.5
    // Light and dark: the theme's text colours.
    readonly property color inkLight: (Theme.palettes[Theme.name] ?? Theme.palettes.rosepine).dark.fg
    readonly property color inkDark: (Theme.palettes[Theme.name] ?? Theme.palettes.rosepine).light.fg
    // The theme's love (red) in any skhd mode but the default.
    readonly property color modeInk: Theme.palette.red
    // A flying dot's colour at a point on a screen: the opposite of the wallpaper
    // there (Backdrop reads it), or the mode's.
    function inkAt(screen: var, x: real, y: real): color {
        if (moded)
            return modeInk;
        const behind = Backdrop.lumaAt(screen, x, y);
        if (behind === null)
            return Theme.palette.fg;
        return behind < lightBelow ? inkLight : inkDark;
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: display
            required property var modelData

            readonly property real dot: root.dotSize
            readonly property int cols: Math.max(1, Math.ceil(display.modelData.width / root.dotSize))
            readonly property int rows: Math.max(1, Math.ceil(display.modelData.height / root.dotSize))

            // The wallpaper here as a coarse map; the shader picks light or dark dot by dot.
            readonly property string behindMap: Backdrop.imageOf(display.modelData)

            function here(r: rect): vector4d {
                return Qt.vector4d(r.x - display.modelData.x, r.y - display.modelData.y, r.width, r.height);
            }

            DeskWidget {
                modelData: display.modelData
                // Sit above overlapping unfocused windows in steady state so
                // the ring shows in the gaps between them. During a focus
                // transition (flock / gather / out) drop to Background: the
                // new window's paint can trail OmniWM's focus frame by a
                // frame or two, and in that gap a Top-layer ring looks like
                // it is floating over the incoming window.
                deskLayer: FocusState.doing === "rest" ? WlrLayer.Top : WlrLayer.Background
                top: 0
                left: 0
                right: 0
                bottom: 0
                // Nothing to draw: let the port release the surface.
                visible: insetsKnown && FocusState.lit

                Image {
                    id: behindImage
                    source: display.behindMap
                    visible: false
                    smooth: true
                    cache: false
                }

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
                    property color ink: root.moded ? root.modeInk : Theme.palette.fg
                    property color inkLight: root.inkLight
                    property color inkDark: root.inkDark
                    property real adapt: !root.moded && display.behindMap !== "" ? 1 : 0
                    property real lightBelow: root.lightBelow
                    property var behind: behindImage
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
                visible: insetsKnown && FocusState.flying

                // One pixel each, on a canvas as coarse as the grid.
                Canvas {
                    id: flock
                    width: display.cols
                    height: display.rows
                    transformOrigin: Item.TopLeft
                    scale: display.dot
                    smooth: false
                    // Repainted at most about 30 times a second: the dots move a few
                    // points a frame, so more frames cost much and show little.
                    property double lastPaint: 0
                    Connections {
                        target: FocusState
                        function onTravelChanged() {
                            const now = Date.now();
                            if (now - flock.lastPaint >= 33) {
                                flock.lastPaint = now;
                                flock.requestPaint();
                            }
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
                        let last = "";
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
                            const ink = root.inkAt(display.modelData, x + ox, y + oy).toString();
                            if (ink !== last)
                                ctx.fillStyle = last = ink;
                            ctx.fillRect(Math.floor(x / dot), Math.floor(y / dot), 1, 1);
                        }
                    }
                }
            }
        }
    }
}
