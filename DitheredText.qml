import QtQuick

// Text drawn as a grid of dithered square dots (shaders/Dither.frag).
//
// Sized to the glyphs' ink, not the font's line box: set `glyphHeight` and
// the font size is worked out from it, so a "4" is that tall whatever the
// font. Static once drawn; it redraws only when its inputs change.
Item {
    id: root

    property string text: ""
    property string fontFamily: "Baskerville"
    property int fontWeight: Font.Normal
    // Height of the ink, in points.
    property real glyphHeight: 400
    property color color: "white"

    // Size of one dot, in points.
    property real dot: 2
    // Tone lost towards the bottom (0..1), and strength of the mottling (0..1).
    property real fade: 0.45
    property real grain: 0.55
    property real seed: 0

    // Font size giving `glyphHeight` of ink, measured at a reference size.
    TextMetrics {
        id: reference
        font.family: root.fontFamily
        font.weight: root.fontWeight
        font.pixelSize: 100
        text: root.text
    }
    readonly property real fontSize: reference.tightBoundingRect.height > 0 ? 100 * root.glyphHeight / reference.tightBoundingRect.height : 100

    TextMetrics {
        id: metrics
        font.family: root.fontFamily
        font.weight: root.fontWeight
        font.pixelSize: root.fontSize
        text: root.text
    }

    implicitWidth: Math.ceil(metrics.tightBoundingRect.width)
    implicitHeight: Math.ceil(metrics.tightBoundingRect.height)

    // The shape at full size, only ever seen through the mask below.
    Item {
        id: shape
        width: root.width
        height: root.height

        Text {
            // tightBoundingRect is relative to the baseline origin.
            x: -metrics.tightBoundingRect.x
            y: -metrics.tightBoundingRect.y - baselineOffset
            text: root.text
            color: "white"
            font.family: root.fontFamily
            font.weight: root.fontWeight
            font.pixelSize: root.fontSize
        }
    }

    ShaderEffect {
        id: effect
        anchors.fill: parent

        readonly property size cells: Qt.size(Math.max(1, Math.round(root.width / root.dot)), Math.max(1, Math.round(root.height / root.dot)))
        // One texel per dot: the shape rendered small, edges antialiased.
        property var mask: ShaderEffectSource {
            sourceItem: shape
            hideSource: true
            smooth: false
            textureSize: effect.cells
        }
        property color color: root.color
        property real fade: root.fade
        property real grain: root.grain
        property real seed: root.seed

        fragmentShader: Qt.resolvedUrl("shaders/Dither.frag.qsb")
    }
}
