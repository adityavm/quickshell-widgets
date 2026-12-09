import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// The meetings badge, moved into the notch while a meeting is up next
// (MeetingsBackend.upNext: within 15 minutes, and not in one already). The
// notch grows a black wing out to its left, holding a calendar glyph and the
// minutes to the meeting, in orange. The menu-bar badge
// (Meetings) steps aside, and the left stack moves out by `wingWidth`
// (shell.qml) to make room.
//
// Notched displays only; elsewhere the badge stays in the menu bar. Nothing
// of its own runs: it reads MeetingsBackend's 1-minute tick, and the window
// shrinks to 1x1 while there is no wing.
Scope {
    id: root

    // Hide while something else owns the notch (Glance, when open). The left
    // stack keeps its room, so it doesn't jump.
    property bool hidden: false
    // Shows it whatever the time, for laying it out.
    property bool preview: false

    // The wing's width, out from the notch's left edge.
    property real wingWidth: 50
    // How far the wing runs in under the notch, so the two join seamlessly.
    property real overlap: 14
    property real radius: 10
    property real ear: 8
    property int growMs: 200

    // Whether the wing is out (or wants to be): the left stack makes room on this.
    readonly property bool active: preview || MeetingsBackend.upNext
    readonly property bool shown: active && !hidden
    readonly property var pal: Theme.darkPalette
    readonly property color ink: pal.gold

    readonly property int mins: preview && !MeetingsBackend.upNext ? 12 : MeetingsBackend.outlookMinsToNext

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: win

            readonly property var notch: Screens.notch(modelData)

            property real progress: root.shown && notch ? 1 : 0
            Behavior on progress {
                NumberAnimation {
                    duration: root.growMs
                    easing.type: Easing.OutCubic
                }
            }

            deskLayer: WlrLayer.Overlay
            animate: false
            // Kept mapped, at 1x1 while away (as Glance): a released window
            // comes back as a new one, drawn a few points down at first.
            visible: insetsKnown && notch !== null
            readonly property bool out: root.shown || progress > 0

            top: 0
            // Right edge pinned inside the notch; the wing grows leftwards.
            left: notch ? Math.round(notch.left - root.wingWidth - root.ear) : 0
            implicitWidth: notch && out ? root.ear + root.wingWidth + root.overlap : 1
            implicitHeight: notch && out ? notch.height : 1

            Item {
                id: wing
                readonly property real full: root.wingWidth + root.overlap
                width: full * win.progress
                height: parent.height
                // Right edge fixed `overlap` points inside the notch.
                x: root.ear + full - width

                // A concave fillet where it meets the top, a rounded bottom-left
                // corner, and a square end hidden under the notch.
                Shape {
                    id: shape
                    x: -root.ear
                    width: wing.width + root.ear
                    height: wing.height
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real e: Math.min(root.ear, wing.width / 2)
                    readonly property real r: Math.min(root.radius, wing.height / 2, wing.width / 2)
                    readonly property real w: wing.width
                    readonly property real h: wing.height

                    ShapePath {
                        fillColor: "black"
                        strokeColor: "transparent"
                        startX: root.ear - shape.e
                        startY: 0
                        PathArc {
                            x: root.ear
                            y: shape.e
                            radiusX: shape.e
                            radiusY: shape.e
                        }
                        PathLine {
                            x: root.ear
                            y: shape.h - shape.r
                        }
                        PathArc {
                            x: root.ear + shape.r
                            y: shape.h
                            radiusX: shape.r
                            radiusY: shape.r
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: root.ear + shape.w
                            y: shape.h
                        }
                        PathLine {
                            x: root.ear + shape.w
                            y: 0
                        }
                        PathLine {
                            x: root.ear - shape.e
                            y: 0
                        }
                    }
                }

                // Clipped, so the row is uncovered as the wing grows.
                Item {
                    anchors.fill: parent
                    clip: true

                    RowLayout {
                        // Pinned to the wing's right end, so it slides out with it.
                        x: wing.width - wing.full
                        width: root.wingWidth
                        height: parent.height
                        spacing: 6
                        opacity: win.progress

                        Item {
                            Layout.preferredWidth: 6
                        }
                        PixelIcon {
                            Layout.alignment: Qt.AlignVCenter
                            bitmap: [".X.X.", "XXXXX", "X...X", "X...X", "XXXXX"]
                            tint: root.ink
                        }
                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            // Centres the figures on the glyph: Pixel Operator's sit low in the line.
                            Layout.bottomMargin: 4
                            text: root.mins < 1 ? "<1m" : root.mins + "m"
                            renderType: Text.NativeRendering
                            font.family: Theme.numeral
                            font.pixelSize: 16
                            font.features: { "tnum": 1 }
                            color: root.ink
                        }
                        Item {
                            Layout.preferredWidth: 4
                        }
                    }
                }
            }
        }
    }
}
