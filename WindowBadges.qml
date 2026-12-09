import QtQuick
import Quickshell
import Quickshell.Wayland

// In named mode: each showing window's number (WindowNumbers) in a small
// badge at its top right, straddling the top edge, half in and half out; at
// its top left instead when the right edge runs off every display (a Niri
// column past the screen's edge).
// Press the number to focus the window (named-number.sh).
//
// One full-screen, click-through surface per display, above every window, and
// only while the badges show: hidden (and free) once they have faded out.
Scope {
    id: root

    // Gap between the badge and the window's edge, clear of its rounded corner.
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

    function onAnyScreen(x: real, y: real): bool {
        return Quickshell.screens.some(s => x > s.x && x <= s.x + s.width && y >= s.y && y < s.y + s.height);
    }

    // Where a window's badge goes: {x, y, left}, in global coordinates; x is the
    // badge's anchor edge (its right edge, or its left when left is true).
    function anchorOf(w): var {
        const right = w.x + w.width - inset;
        if (onAnyScreen(right, w.y))
            return { x: right, y: w.y, left: false };
        return { x: w.x + inset, y: w.y, left: true };
    }

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: layer

            // This screen's windows, by where their badge lands: {number, x,
            // top, left}, the badge's anchor on this screen.
            readonly property var here: {
                const s = modelData;
                if (!s)
                    return [];
                return WindowNumbers.windows.map(w => Object.assign({
                            number: w.number
                        }, root.anchorOf(w))).filter(a => (a.left ? a.x >= s.x && a.x < s.x + s.width : a.x > s.x && a.x <= s.x + s.width) && a.y >= s.y && a.y < s.y + s.height).map(a => ({
                            number: a.number,
                            x: a.x - s.x,
                            top: a.y - s.y,
                            left: a.left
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
                        x: Math.round(modelData.left ? modelData.x : modelData.x - width)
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
