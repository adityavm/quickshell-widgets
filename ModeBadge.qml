import QtQuick
import QtQuick.Shapes

// What mode.jsx drew for an skhd mode: a small rounded tile (a `rim` ring
// round a `fill`) holding the mode's icon. The icons are the Übersicht
// widgets' own (lib/icons.js: Lucide-style outlines and Raycast's logo),
// drawn from their SVG path data on the GPU, so they stay sharp and take
// the theme's colours.
Item {
    id: badge

    // An skhd mode's name (from ~/.skhdrc): move, named, raycast, resize,
    // layout, display or moveworkspace. Any other draws an empty tile.
    property string mode: ""

    property color rim: "gray"
    property color fill: "black"
    property color iconColor: "white"
    // Raycast's logo is filled, in this colour.
    property color raycastColor: "red"

    property real size: 26
    property real radius: 5
    // Width of the rim: the fill is inset by it on every side.
    property real rimWidth: 2
    // The icons are 24 units square, shown at this scale.
    property real iconScale: 0.6
    // How far below centre the icon sits. In mode.jsx the icon is an inline
    // SVG on a 14px line's baseline, which centres it ~1.75pt high, then
    // nudged down 3px (`top: 3px`): it ends up ~1.25pt low.
    property real iconOffset: 1.25

    implicitWidth: size
    implicitHeight: size

    function roundedRect(x: real, y: real, w: real, h: real, r: real): string {
        return `M${x + r} ${y}H${x + w - r}A${r} ${r} 0 0 1 ${x + w} ${y + r}V${y + h - r}A${r} ${r} 0 0 1 ${x + w - r} ${y + h}H${x + r}A${r} ${r} 0 0 1 ${x} ${y + h - r}V${y + r}A${r} ${r} 0 0 1 ${x + r} ${y}Z`;
    }

    // Each icon as one SVG path, every element of the original a sub-path.
    readonly property var strokes: ({
            move: "M5 9L2 12L5 15M9 5L12 2L15 5M15 19L12 22L9 19M19 9L22 12L19 15M2 12L22 12M12 2L12 22",
            layout: roundedRect(3, 3, 7, 9, 1) + roundedRect(14, 3, 7, 5, 1) + roundedRect(14, 12, 7, 9, 1) + roundedRect(3, 16, 7, 5, 1),
            resize: "M12 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7M14 15H9v-5M16 3h5v5M21 3L9 15",
            display: "M16 6a3 3 0 1 0 6 0a3 3 0 1 0 -6 0M22 12v3a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h9M12 17v4M8 21h8",
            // A display with an arrow across it.
            moveworkspace: roundedRect(2, 3, 20, 14, 2) + "M12 17v4M8 21h8M7 10h10M14 7l3 3l-3 3",
            named: roundedRect(2, 4, 20, 16, 2) + "M10 4v4M2 8h20M6 4v4"
        })
    readonly property string raycast: "M6.004 15.492v2.504L0 11.992l1.258-1.249Zm2.504 2.504H6.004L12.008 24l1.253-1.253zm14.24-4.747L24 11.997 12.003 0 10.75 1.251 15.491 6h-2.865L9.317 2.692 8.065 3.944l2.06 2.06H8.691v9.31H18v-1.432l2.06 2.06 1.252-1.252-3.312-3.32V8.506ZM6.63 5.372 5.38 6.625l1.342 1.343 1.251-1.253Zm10.655 10.655-1.247 1.251 1.342 1.343 1.253-1.251zM3.944 8.059 2.692 9.31l3.312 3.314v-2.506zm9.936 9.937h-2.504l3.314 3.312 1.25-1.252z"

    readonly property bool filled: mode === "raycast"
    readonly property string path: filled ? raycast : (strokes[mode] ?? "")

    // The rim, then the fill inset within it, as the original's :before.
    Rectangle {
        anchors.fill: parent
        radius: badge.radius
        color: badge.rim
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: badge.rimWidth
        radius: badge.radius
        color: badge.fill
    }

    // Whether the badge is showing. The icon is built afresh each time it
    // does: its window is hidden between modes, and the port drops its
    // graphics then; a Shape kept through that came back blank.
    property bool live: true

    Loader {
        anchors.fill: parent
        active: badge.live
        sourceComponent: Component {
            Shape {
                visible: badge.path !== ""
                anchors.centerIn: parent
                anchors.verticalCenterOffset: badge.iconOffset
                width: 24
                height: 24
                scale: badge.iconScale
                // Curves straight from the path on the GPU: sharp at any scale.
                preferredRendererType: Shape.CurveRenderer
    
                ShapePath {
                    strokeColor: badge.filled ? "transparent" : badge.iconColor
                    strokeWidth: badge.filled ? 0 : 2
                    fillColor: badge.filled ? badge.raycastColor : "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
    
                    PathSvg {
                        path: badge.path
                    }
            }
        }
        }
    }
}
