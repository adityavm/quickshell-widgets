import QtQuick
import Quickshell
import Quickshell.Wayland

// In named mode, on a display whose desk is empty (where EmptyDesk would show
// its numeral): every open app as a dithered planet (the apps in named mode's
// key bindings, then the rest, which get a number to press), each on its own dotted orbit around the centre, drifting very
// slowly. Each is labelled with its key and its window count. Hover lights one
// up in orange; clicking it switches to that app.
//
// Full screen below the top bar, above everything (the desk is empty, and it
// takes clicks). The bar's widgets sit at desktop level, so the overlay leaves
// them uncovered.
Scope {
    id: root

    readonly property bool inMode: SkhdMode.isActive("named")

    property real dot: 2
    property string font: Theme.mono
    property int fontSize: 10
    // Planet diameter, as a share of the screen's width, before perspective.
    // Colour of the opaque plate behind each planet's label. Falls back to
    // the theme background until the wallpaper probe answers.
    property real planetSize: 0.04
    // Largest a planet grows, as a multiple of a one-window planet's diameter.
    property real maxWeight: 2.5
    // The innermost and outermost orbits' half-widths, as shares of the width.
    property real innerOrbit: 0.08712
    property real outerOrbit: 0.23232
    // Orbit height as a share of its width.
    property real tilt: 0.42
    // Seconds for the innermost orbit's lap; each further one takes longer.
    property real lap: 420
    // Height of the top bar left clear, in points.
    property real barHeight: 28
    property int fadeIn: 200
    property int fadeOut: 200

    // Seconds, ticking while anything shows.
    property real clock: 0
    readonly property double epoch: Date.now()

    // Every app with windows open: first the named ones, in the order of the key
    // bindings, then the rest by name. Those the keys do not reach carry the
    // temporary number they were given in named mode (if any are left).
    readonly property var open: NamedApps.apps.map(app => Object.assign({
                count: NamedApps.windowsOf(app, OmniWM.appCounts)
            }, app)).filter(app => app.count > 0).concat(NamedNumbers.others.map(app => ({
                    key: NamedNumbers.numberOf(app.name),
                    name: app.name,
                    target: app.name,
                    count: app.count
                })))

    // No top-bar backdrop: the desktop wallpaper shows through the whole
    // Planets area, including the strip under the top-bar widgets.

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: sky

            readonly property var workspace: OmniWM.workspaceOn(modelData)
            readonly property bool empty: OmniWM.ready && workspace !== null && OmniWM.windowsOn(workspace) === 0
            // Opaque plate colour behind each planet's label, matching the
            // wallpaper on this screen (Theme.palette.bg until the probe runs).
            readonly property color plate: Wallpaper.colorFor(modelData)
            readonly property real cx: width / 2
            readonly property real cy: modelData.height / 2 - root.barHeight

            deskLayer: WlrLayer.Top
            interactive: true
            animate: false
            visible: insetsKnown && view.opacity > 0

            // Edge to edge so the stars cover the top bar strip too; no
            // background means the top widgets still show over them.
            left: 0
            right: 0
            top: 0
            bottom: 0

            Item {
                id: view
                anchors.fill: parent
                opacity: root.inMode && sky.empty ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.inMode ? root.fadeIn : root.fadeOut
                        easing.type: Easing.OutQuad
                    }
                }

                // No background: the desktop wallpaper shows through.

                ShaderEffect {
                    anchors.fill: parent
                    readonly property size cells: Qt.size(Math.round(width / root.dot), Math.round(height / root.dot))
                    property color color: Theme.palette.fg
                    property real density: 0.0006
                    property real seed: 3.7
                    fragmentShader: Qt.resolvedUrl("shaders/Stars.frag.qsb")
                }

                // The centre.
                ShaderEffect {
                    readonly property real size: Math.round(sky.width * 0.0064 / root.dot) * root.dot
                    width: size
                    height: size
                    x: sky.cx - size / 2
                    y: sky.cy - size / 2
                    readonly property size cells: Qt.size(size / root.dot, size / root.dot)
                    property color color: Theme.palette.fg
                    property real seed: 1
                    fragmentShader: Qt.resolvedUrl("shaders/Planet.frag.qsb")
                }

                // Every orbit ring, below all planet plates, so late planets
                // don't let earlier orbits' lines leak through their labels.
                Item {
                    anchors.fill: parent
                    z: 0

                    Repeater {
                        model: root.open

                        ShaderEffect {
                            required property var modelData
                            required property int index
                            readonly property int total: root.open.length
                            readonly property real rx: sky.width * (total > 1 ? root.innerOrbit + (root.outerOrbit - root.innerOrbit) * index / (total - 1) : (root.innerOrbit + root.outerOrbit) / 2)
                            readonly property real ry: rx * root.tilt
                            readonly property real w: Math.round(rx * 2 / root.dot) * root.dot
                            readonly property real h: Math.round(ry * 2 / root.dot) * root.dot
                            width: w
                            height: h
                            x: sky.cx - w / 2
                            y: sky.cy - h / 2
                            readonly property size cells: Qt.size(w / root.dot, h / root.dot)
                            property color color: Theme.palette.fg
                            opacity: 0.55
                            property real seed: index * 5.3
                            fragmentShader: Qt.resolvedUrl("shaders/Orbit.frag.qsb")
                        }
                    }
                }

                Repeater {
                    model: root.open

                    Item {
                        id: orbit
                        required property var modelData
                        required property int index

                        readonly property int total: root.open.length
                        readonly property real rx: sky.width * (total > 1 ? root.innerOrbit + (root.outerOrbit - root.innerOrbit) * index / (total - 1) : (root.innerOrbit + root.outerOrbit) / 2)
                        readonly property real ry: rx * root.tilt
                        // Spread round the sky; each lap longer than the last.
                        readonly property real angle: index * 2.4 + 0.6 + root.clock * 2 * Math.PI / (root.lap * (1 + 0.35 * index))
                        readonly property real depth: Math.sin(angle)
                        // Area follows the window count: one window is the base size.
                        readonly property real weight: Math.min(root.maxWeight, Math.sqrt(modelData.count))

                        anchors.fill: parent
                        z: 1

                        // The planet, nearer ones bigger and in front.
                        Item {
                            id: planet
                            readonly property real size: Math.round(sky.width * root.planetSize * orbit.weight * (1 + 0.4 * orbit.depth) / root.dot) * root.dot
                            readonly property bool east: x + size / 2 >= sky.cx
                            readonly property bool hovered: mouse.containsMouse

                            width: size
                            height: size
                            x: Math.round((sky.cx + orbit.rx * Math.cos(orbit.angle) - size / 2) / root.dot) * root.dot
                            y: Math.round((sky.cy + orbit.ry * orbit.depth - size / 2) / root.dot) * root.dot
                            z: orbit.depth + 1

                            ShaderEffect {
                                anchors.fill: parent
                                readonly property size cells: Qt.size(planet.size / root.dot, planet.size / root.dot)
                                property color color: Theme.palette.fg
                                property real seed: orbit.index * 11.7
                                fragmentShader: Qt.resolvedUrl("shaders/Planet.frag.qsb")
                            }

                            // The hover outline: a dithered ring in the theme's rose.
                            ShaderEffect {
                                readonly property real ring: Math.round((planet.size + 16) / root.dot) * root.dot
                                width: ring
                                height: ring
                                anchors.centerIn: parent
                                visible: planet.hovered
                                readonly property size cells: Qt.size(ring / root.dot, ring / root.dot)
                                property color color: Theme.palette.rose
                                property real thickness: 3
                                fragmentShader: Qt.resolvedUrl("shaders/Ring.frag.qsb")
                            }

                            // Opaque plate behind the label so neither the
                            // stars nor the orbit show through. Uses `plate`,
                            // which the shell sets to match the wallpaper.
                            Rectangle {
                                x: label.x - 6
                                y: label.y - 4
                                width: label.width + 12
                                height: label.height + 8
                                color: sky.plate
                                radius: 3
                            }

                            Column {
                                id: label
                                spacing: 3
                                x: planet.east ? planet.size + 16 : -16 - width
                                y: (planet.size - height) / 2

                                Row {
                                    spacing: 3
                                                                        anchors.right: planet.east ? undefined : parent.right

                                    Text {
                                        text: orbit.modelData.key
                                        font.family: root.font
                                        font.pixelSize: root.fontSize - 3
                                        font.capitalization: Font.AllUppercase
                                        color: Theme.palette.fg1
                                        renderType: Text.NativeRendering
                                        anchors.top: parent.top
                                        anchors.topMargin: -2
                                    }
                                    Text {
                                        text: orbit.modelData.name
                                        font.family: root.font
                                        font.pixelSize: root.fontSize
                                        font.letterSpacing: 1
                                        font.capitalization: Font.AllUppercase
                                        color: Theme.palette.fg
                                        renderType: Text.NativeRendering
                                    }
                                }
                                Text {
                                    anchors.right: planet.east ? undefined : parent.right
                                    text: orbit.modelData.count + (orbit.modelData.count === 1 ? " window" : " windows")
                                    font.family: root.font
                                    font.pixelSize: root.fontSize
                                    font.letterSpacing: 1
                                    font.capitalization: Font.AllUppercase
                                    color: planet.hovered ? Theme.palette.rose : Theme.palette.muted
                                    renderType: Text.NativeRendering
                                }
                            }

                            // The planet and its label, with some margin.
                            MouseArea {
                                id: mouse
                                x: planet.east ? -8 : label.x - 8
                                y: -8
                                width: planet.size + 16 + 16 + label.width + 8 + (planet.east ? 0 : 0)
                                height: planet.size + 16
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NamedApps.open(orbit.modelData)
                            }
                        }
                    }
                }
            }

            Timer {
                running: sky.visible
                repeat: true
                interval: 100
                onTriggered: root.clock = (Date.now() - root.epoch) / 1000
            }
        }
    }
}
