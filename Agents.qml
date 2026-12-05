import QtQuick
import QtQuick.Layouts

// How many coding agents are running (AgentState: pi and claude in Rex), as a
// robot glyph and a count per group, each in its colour:
//
//   waiting  love    blocked on you, or stopped on an error
//   working  gold    in a turn (the theme's orange)
//   idle     muted   running, not working
//
// Only groups with agents in them are shown; the glyph takes the colour of the
// most urgent one. Hidden while no agent is running.
Item {
    id: root

    property string numberFont: Theme.numeral
    // 16px: Pixel Operator's own grid.
    property int fontSize: 16

    readonly property var groups: [
        { count: AgentState.waiting, color: Theme.palette.love },
        { count: AgentState.working, color: Theme.palette.gold },
        { count: AgentState.idle, color: Theme.palette.muted }
    ].filter(g => g.count > 0)

    visible: AgentState.count > 0
    implicitWidth: row.implicitWidth
    implicitHeight: 28

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        // A pixel robot, drawn like the Bluetooth glyphs (PixelIcon).
        PixelIcon {
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 1
            tint: root.groups.length > 0 ? root.groups[0].color : Theme.palette.muted
            bitmap: [
                "...X...",
                ".XXXXX.",
                "XX.X.XX",
                ".XXXXX.",
                ".X...X."
            ]
        }

        Repeater {
            model: root.groups

            Text {
                required property var modelData
                Layout.alignment: Qt.AlignVCenter
                // Pixel Operator's figures sit high; the same nudge as the clock.
                Layout.topMargin: 2
                text: String(modelData.count)
                renderType: Text.NativeRendering
                font.family: root.numberFont
                font.pixelSize: root.fontSize
                color: modelData.color
            }
        }
    }
}
