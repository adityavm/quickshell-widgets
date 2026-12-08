import QtQuick
import Quickshell
import Quickshell.Wayland

// In named mode: each showing window's number (WindowNumbers) in a small
// badge at its top right, straddling the top edge, half in and half out.
// Press the number to focus the window (named-number.sh).
//
// One full-screen, click-through surface per display, above every window, and
// only while the badges show: hidden (and free) once they have faded out.
Scope {
    id: root

    // Gap between the badge and the window's right edge, clear of its rounded corner.
    property real inset: 16
    property real fontSize: 16
    property real padding: 7
    property real badgeHeight: 22
    property real radius: 6
    property int fadeIn: 120
    property int fadeOut: 180

    readonly property bool on: WindowNumbers.active && WindowNumbers.count > 0
    // The other appearance's colours: a dark plate in light mode, a light one in dark.
    readonly property var palette: Theme.inversePalette

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: layer

            // This screen's windows, by where their badge lands: {number, right,
            // top}, the window's top-right corner on this screen.
            readonly property var here: {
                const s = modelData;
                if (!s)
                    return [];
                return WindowNumbers.windows.filter(w => {
                    const bx = w.x + w.width - root.inset, by = w.y;
                    return bx > s.x && bx <= s.x + s.width && by >= s.y && by < s.y + s.height;
                }).map(w => ({
                            number: w.number,
                            right: w.x + w.width - s.x,
                            top: w.y - s.y
                        }));
            }

            deskLayer: WlrLayer.Overlay
            animate: false
            top: 0
            left: 0
            right: 0
            bottom: 0
            visible: insetsKnown && here.length > 0 && (root.on || plate.opacity > 0)

            Item {
                id: plate
                anchors.fill: parent
                opacity: root.on ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.on ? root.fadeIn : root.fadeOut
                        easing.type: Easing.OutQuad
                    }
                }

                Repeater {
                    model: layer.here

                    Rectangle {
                        id: badge
                        required property var modelData

                        width: Math.max(height, label.implicitWidth + root.padding * 2)
                        height: root.badgeHeight
                        radius: root.radius
                        color: root.palette.bg
                        x: Math.round(modelData.right - root.inset - width)
                        y: Math.max(0, Math.round(modelData.top - height / 2))

                        scale: root.on ? 1 : 0.85
                        Behavior on scale {
                            NumberAnimation {
                                duration: root.fadeIn
                                easing.type: Easing.OutBack
                            }
                        }

                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: badge.modelData.number
                            color: root.palette.fg
                            font.family: Theme.numeral
                            font.pixelSize: root.fontSize
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
