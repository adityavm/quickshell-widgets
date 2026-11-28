import QtQuick

// A row of workspace numbers, all centred on the same middle line: the
// selected one large and bright, the rest small and muted. Sizes and colours ease across on a
// switch. Optionally on a soft backdrop, for reading over windows.
Item {
    id: view

    // Workspaces as OmniWM.qml keeps them, in order, and the selected one.
    property var workspaces: []
    property var selected: null

    property string fontFamily: "Baskerville"
    property real selectedSize: 72
    property real otherSize: 30
    property real spacing: 28

    property color selectedColor: "white"
    property color mutedColor: "gray"

    property bool backdrop: true
    property color backdropColor: "black"
    property real backdropOpacity: 0.85
    property real padding: 28
    property real radius: 16

    // The digits' ink at the large size: lining figures stand on the baseline
    // with nothing below it, so the panel is sized to them rather than to the
    // font's full ascent and descent, which left it bottom-heavy.
    TextMetrics {
        id: digits
        text: "0123456789"
        font.family: view.fontFamily
        font.pointSize: view.selectedSize
        font.features: ({
                lnum: 1
            })
    }
    // Height of the digits' ink above the baseline, at the large size. Lining
    // figures have nothing below it, so a number of any size is centred by
    // putting its baseline half its own ink height below the middle.
    readonly property real inkAtSelected: -digits.tightBoundingRect.y

    implicitWidth: row.implicitWidth + 2 * padding
    implicitHeight: digits.tightBoundingRect.height + 2 * padding

    Rectangle {
        anchors.fill: parent
        visible: view.backdrop
        color: view.backdropColor
        opacity: view.backdropOpacity
        radius: view.radius
    }

    Row {
        id: row
        x: view.padding
        spacing: view.spacing

        Repeater {
            model: view.workspaces

            // A slot as wide as its number, so the row closes up round the
            // small ones; the number is centred on the middle line.
            Item {
                id: slot
                required property var modelData
                readonly property bool isSelected: view.selected?.id === modelData.id

                width: number.implicitWidth
                height: view.height

                Text {
                    id: number
                    // A renamed workspace shows its name.
                    text: slot.modelData.displayName || slot.modelData.rawName || String(slot.modelData.number)
                    // From the size it is at this moment, so it stays centred
                    // while the size eases.
                    y: view.height / 2 + view.inkAtSelected * font.pointSize / view.selectedSize / 2 - baselineOffset
                    renderType: Text.NativeRendering
                    font.family: view.fontFamily
                    // Points, not pixels: a real, so the size can ease smoothly.
                    font.pointSize: slot.isSelected ? view.selectedSize : view.otherSize
                    // Lining figures: Baskerville's old-style ones drop 3, 4, 5,
                    // 7 and 9 below the baseline.
                    font.features: ({
                            lnum: 1
                        })
                    color: slot.isSelected ? view.selectedColor : view.mutedColor

                    Behavior on font.pointSize {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation {
                            duration: 200
                        }
                    }
                }
            }
        }
    }
}
