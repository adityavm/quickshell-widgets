import QtQuick

// A row of workspace numbers: the selected one bright and underlined, the
// rest muted. The underline slides to a newly selected workspace.
Item {
    id: view

    // Workspaces as OmniWM.qml keeps them ({id, number, displayName, rawName}),
    // in order, and the selected one (or null).
    property var workspaces: []
    property var selected: null

    property color selectedColor: "white"
    property color mutedColor: "gray"
    property color underlineColor: "red"

    property string fontFamily: "Baskerville"
    property int fontSize: 16
    property real spacing: 12
    // Thickness of the underline, and its gap below the numbers' baseline.
    property real underline: 1.5
    property real underlineGap: 3

    readonly property int selectedIndex: selected ? workspaces.findIndex(w => w.id === selected.id) : -1
    readonly property Item selectedItem: numbers.count > 0 && selectedIndex >= 0 ? numbers.itemAt(selectedIndex) : null

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight + underlineGap + underline

    Row {
        id: row
        spacing: view.spacing

        Repeater {
            id: numbers
            model: view.workspaces

            Text {
                required property var modelData
                required property int index
                readonly property bool isSelected: index === view.selectedIndex

                // A renamed workspace shows its name.
                text: modelData.displayName || modelData.rawName || String(modelData.number)
                renderType: Text.NativeRendering
                font.family: view.fontFamily
                font.pixelSize: view.fontSize
                // Lining figures: Baskerville's default old-style ones drop 3, 4,
                // 5, 7 and 9 below the baseline, through the underline.
                font.features: ({
                        lnum: 1
                    })
                color: isSelected ? view.selectedColor : view.mutedColor

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }
        }
    }

    Rectangle {
        id: mark
        visible: view.selectedItem !== null
        x: view.selectedItem ? view.selectedItem.x : 0
        y: view.selectedItem ? view.selectedItem.y + view.selectedItem.baselineOffset + view.underlineGap : 0
        width: view.selectedItem ? view.selectedItem.width : 0
        height: view.underline
        radius: height / 2
        color: view.underlineColor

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
