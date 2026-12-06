import QtQuick
import QtQuick.Layouts

// How many coding agents are running (AgentState: pi and claude in Rex), as a
// robot glyph and a count per group, each in its colour:
//
//   waiting   love    blocked on you, or stopped on an error
//   working   gold    in a turn (the theme's orange)
//   finished  green   its turn just ended: held green, then faded to muted,
//                     after which it joins the idle count
//   idle      muted   running, not working
//
// Only groups with agents in them are shown; the glyph takes the colour of the
// most urgent one. Hidden while no agent is running.
Item {
    id: root

    // A finished count stays green this long, then fades to muted over the
    // rest of AgentState.finishedMs.
    property int holdMs: 2000

    visible: AgentState.count > 0
    implicitWidth: row.implicitWidth
    implicitHeight: 28

    // The counts are fixed slots (AgentCount), not a Repeater over the groups,
    // so a count changing elsewhere does not rebuild one (and restart its fade).
    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        // A pixel robot, drawn like the Bluetooth glyphs (PixelIcon). Dimmed,
        // as the meetings calendar is, so the counts carry the widget.
        PixelIcon {
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 1
            opacity: 0.7
            tint: AgentState.waiting > 0 ? Theme.palette.love : AgentState.working > 0 ? Theme.palette.gold : AgentState.justFinished > 0 ? finished.color : Theme.palette.muted
            bitmap: [
                "...X...",
                ".XXXXX.",
                "XX.X.XX",
                ".XXXXX.",
                ".X...X."
            ]
        }

        AgentCount {
            count: AgentState.waiting
            color: Theme.palette.love
        }
        AgentCount {
            count: AgentState.working
            color: Theme.palette.gold
        }
        AgentCount {
            id: finished
            count: AgentState.justFinished
            color: Theme.palette.green

            // Each turn that ends starts it green again.
            property int last: 0
            onCountChanged: {
                if (count > last) {
                    fade.stop();
                    color = Theme.palette.green;
                    fade.start();
                }
                last = count;
            }

            SequentialAnimation {
                id: fade
                PauseAnimation {
                    duration: root.holdMs
                }
                ColorAnimation {
                    target: finished
                    property: "color"
                    to: Theme.palette.muted
                    duration: Math.max(0, AgentState.finishedMs - root.holdMs)
                    easing.type: Easing.InOutQuad
                }
            }
        }
        AgentCount {
            count: AgentState.idle
            color: Theme.palette.muted
        }
    }
}
