import QtQuick

// A row of workspace numbers: the selected one bright and underlined, the
// rest muted. The underline slides to a newly selected workspace. Beside each
// number, a dot for every app with windows on that workspace (`apps`),
// centred on the digits.
//
// The view is as tall as the numbers alone: the underline hangs below it,
// outside the layout, so centring the view centres the numbers (and they line
// up with the clock, which is centred the same way).
Item {
    id: view

    // Workspaces as OmniWM.qml keeps them ({id, number, displayName, rawName}),
    // in order, and the selected one (or null).
    property var workspaces: []
    property var selected: null

    property color selectedColor: "white"
    property color mutedColor: "gray"
    property color underlineColor: "red"

    // Lights the selected workspace up: its number (and dots) on a pill in
    // `litColor`, drawn in `litTextColor`, in place of the underline. For
    // moveworkspace mode, to show which workspace is about to move.
    property bool lit: false
    property color litColor: "white"
    property color litTextColor: "black"
    property real litPadX: 4
    property real litPadY: 1

    property string fontFamily: Theme.serif
    property int fontSize: 16
    property real spacing: 12
    // The underline is dithered: rows of square dots in a checkerboard. Its
    // dot size, how many rows, and its gap below the numbers' baseline. The
    // pixel font's ink runs half a point past the baseline, so 2.5 leaves 2pt
    // clear between the digits and the underline.
    property real underlineDot: 1
    property int underlineRows: 2
    property real underlineGap: 2.5
    readonly property real underline: underlineDot * underlineRows

    // Extra room around each number that still counts as clicking it.
    property real hitPad: 6

    // The app dots: size, the gap between them, the gap after the number, and
    // the most drawn for one workspace.
    property real dotSize: 3
    property real dotSpacing: 2
    property real dotGap: 4
    property int maxDots: 8

    // The digits' ink above the baseline, to centre the dots on them. Lining
    // figures have nothing below it.
    TextMetrics {
        id: digits
        text: "0123456789"
        font.family: view.fontFamily
        font.pixelSize: view.fontSize
        font.features: ({
                lnum: 1
            })
    }

    // A number was clicked.
    signal picked(var workspace)

    readonly property int selectedIndex: selected ? workspaces.findIndex(w => w.id === selected.id) : -1
    readonly property Item selectedItem: numbers.count > 0 && selectedIndex >= 0 ? numbers.itemAt(selectedIndex) : null

    implicitWidth: row.implicitWidth
    // The numbers only; the underline is drawn below, out of the layout.
    implicitHeight: row.implicitHeight

    Rectangle {
        id: pill
        visible: opacity > 0
        opacity: view.lit && view.selectedItem !== null ? 1 : 0
        x: view.selectedItem ? view.selectedItem.x - view.litPadX : 0
        y: (view.selectedItem ? view.selectedItem.y : 0) - view.litPadY
        width: (view.selectedItem ? view.selectedItem.width : 0) + 2 * view.litPadX
        height: row.implicitHeight + 2 * view.litPadY
        radius: 3
        color: view.litColor

        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }

    Row {
        id: row
        spacing: view.spacing

        Repeater {
            id: numbers
            model: view.workspaces

            // The number and its app dots.
            Item {
                id: slot
                required property var modelData
                required property int index
                readonly property bool isSelected: index === view.selectedIndex
                readonly property color tint: isSelected ? (view.lit ? view.litTextColor : view.selectedColor) : view.mutedColor
                readonly property int dotCount: Math.min(modelData.apps ?? 0, view.maxDots)
                // For the underline, which goes under the number alone.
                readonly property real numberWidth: number.width
                readonly property real numberBaseline: number.baselineOffset

                width: number.width + (dotCount > 0 ? view.dotGap + dots.width : 0)
                height: number.height

                Text {
                    id: number
                    // A renamed workspace shows its name.
                    text: slot.modelData.displayName || slot.modelData.rawName || String(slot.modelData.number)
                    renderType: Text.NativeRendering
                    font.family: view.fontFamily
                    font.pixelSize: view.fontSize
                    // Lining figures: Baskerville's default old-style ones drop
                    // 3, 4, 5, 7 and 9 below the baseline, through the underline.
                    font.features: ({
                            lnum: 1
                        })
                    color: slot.tint

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }
                }

                Row {
                    id: dots
                    visible: slot.dotCount > 0
                    x: number.width + view.dotGap
                    // Centred on the digits: half their ink above the baseline.
                    y: number.baselineOffset + digits.tightBoundingRect.y / 2 - view.dotSize / 2
                    spacing: view.dotSpacing

                    Repeater {
                        model: slot.dotCount

                        Rectangle {
                            width: view.dotSize
                            height: view.dotSize
                            radius: width / 2
                            color: slot.tint

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }
                            }
                        }
                    }
                }

                // The slot and half the gap either side, so the row has no dead
                // spots between numbers.
                MouseArea {
                    x: -view.spacing / 2
                    y: -view.hitPad
                    width: parent.width + view.spacing
                    height: parent.height + 2 * view.hitPad
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.picked(slot.modelData)
                }
            }
        }
    }

    Item {
        id: mark
        visible: view.selectedItem !== null && !view.lit
        x: view.selectedItem ? view.selectedItem.x : 0
        y: view.selectedItem ? view.selectedItem.y + view.selectedItem.numberBaseline + view.underlineGap : 0
        width: view.selectedItem ? view.selectedItem.numberWidth : 0
        height: view.underline

        ShaderEffect {
            anchors.fill: parent
            property size size: Qt.size(width, height)
            property color color: view.underlineColor
            property real dot: view.underlineDot
            fragmentShader: Qt.resolvedUrl("shaders/Dots.frag.qsb")
        }

        Behavior on x {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
    }
}
