import QtQuick
import QtQuick.Effects

// The five-pip meter from battery.jsx, drawn the same way: pips fill from the
// right, the rightmost is always lit, and the leftmost lit pip (the "head") is
// a ring. While charging, lit pips glow.
Row {
    id: meter

    property int percent: 0
    property bool charging: false
    // On mains power, charging or not (e.g. full); shows the head's outline.
    property bool pluggedIn: false
    property color lit: "white"
    property color unlit: "gray"
    // When set, the head (the leftmost lit pip) is drawn in lowColor.
    property bool low: false
    property color lowColor: "red"

    readonly property real charge: percent / 10
    // The tenths of charge that light each pip, rightmost first (meterMap2).
    readonly property var thresholds: [[0, 1, 2], [3, 4], [5, 6], [7, 8], [9, 10]]

    function isLit(index: int): bool {
        const values = thresholds[index];
        return values ? values.some(value => value <= charge) : false;
    }

    spacing: 2

    Repeater {
        // Leftmost first, as range(0, 5).reverse() rendered them.
        model: [4, 3, 2, 1, 0]

        Item {
            id: pip

            required property int modelData
            readonly property bool on: meter.isLit(modelData)
            readonly property bool head: on && !meter.isLit(modelData + 1)
            readonly property color tint: !on ? meter.unlit : (head && meter.low ? meter.lowColor : meter.lit)
            // 0..1 size of the outline; eased so it grows from, and shrinks
            // back into, the pip's centre.
            property real ringGrowth: head && meter.pluggedIn ? 1 : 0
            Behavior on ringGrowth {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            // 8×12 box; the head also had 2px margins either side.
            width: head ? 12 : 8
            height: 12

            // Dotted outline around the active (head) pip, drawn in the same
            // style as the active-workspace underline: shaders/Dots.frag's
            // 1 px checkerboard, masked to a ring so it reads as a border.
            // Only shown while on power; unloaded once it has shrunk away.
            Loader {
                anchors.centerIn: parent
                active: pip.ringGrowth > 0
                sourceComponent: Item {
                    id: ring
                    // Resized rather than scaled, so the 1 px dots and 2 px
                    // ring stay crisp; even sizes keep it pixel-centred.
                    width: 2 * Math.round(7 * pip.ringGrowth)
                    height: width

                    // The checker pattern, filling the box; only visible
                    // through the ring mask below.
                    Item {
                        id: pattern
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false
                        ShaderEffect {
                            anchors.fill: parent
                            property size size: Qt.size(width, height)
                            property color color: Theme.palette.rose
                            property real dot: 1
                            fragmentShader: Qt.resolvedUrl("shaders/Dots.frag.qsb")
                        }
                    }

                    // Ring-shaped alpha: a circle with a transparent fill.
                    Item {
                        id: ringMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: 2
                            border.color: "white"
                            antialiasing: true
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: pattern
                        maskEnabled: true
                        maskSource: ringMask
                    }
                }
            }

            // box-shadow: 0 0 5px. CSS never paints an outer shadow inside the
            // element's own box, so the glow is cut out where the dot is; without
            // that it would fill the head's hole.
            Loader {
                anchors.centerIn: parent
                active: pip.on && meter.charging
                sourceComponent: Item {
                    width: dot.width + 24
                    height: width

                    Item {
                        id: glow
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false

                        RectangularShadow {
                            anchors.centerIn: parent
                            width: dot.width
                            height: dot.height
                            radius: dot.radius
                            blur: 5
                            color: pip.tint
                        }
                    }

                    Item {
                        id: cutout
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false

                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.width
                            height: dot.height
                            radius: dot.radius
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: glow
                        maskEnabled: true
                        maskSource: cutout
                        maskInverted: true
                    }
                }
            }

            Rectangle {
                id: dot
                anchors.centerIn: parent
                // 4px dot; the head is a 4px hole inside a 2px ring.
                width: pip.head ? 8 : 4
                height: width
                radius: width / 2
                color: pip.head ? "transparent" : pip.tint
                border.width: pip.head ? 2 : 0
                border.color: pip.tint
            }
        }
    }
}
