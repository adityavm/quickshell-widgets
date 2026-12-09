import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Cocoa
import Quickshell.Wayland

// On the lock screen, below the clock: two dark circles side by side, each a
// pixel icon in its top-left and a large figure in the middle, in the theme's
// dark palette whatever the system appearance. Only on the primary display,
// the one with the menu bar, which is where the lock screen puts its clock.
//
//   agents    the count in each group with agents in it, in the group's
//             colour as in the menu bar: love waiting, gold working, green
//             just done, light idle; a muted 0 when none are running
//   meeting   minutes left in this one (rose), or to the next (rose within
//             10 minutes); a muted 0 when none are left today
//
// The Overlay layer is what lets it draw there: quickshell-macos moves Overlay
// panels into a SkyLight space above the lock screen while locked. The window
// only exists while locked (visible follows SessionLock.isLocked), and it reads
// AgentState and MeetingsBackend, which run anyway for the menu-bar widgets, so it
// adds no polling. Nothing animates.
//
// Only figures: no agent, session or meeting names, since anyone at the Mac
// can read the lock screen.
Scope {
    id: root

    // The circles' top edge, as a fraction of the display's height: below the
    // lock screen's clock. Tune by eye.
    property real topFraction: 0.30
    property real diameter: 96
    property real gap: 16
    // Show it unlocked too, to lay it out without locking the Mac.
    property bool preview: false

    readonly property var pal: Theme.darkPalette
    readonly property real totalWidth: diameter * 2 + gap
    // Pixel Operator is drawn on a 16px grid, so the figures step down it
    // (64, 48, 32) as they get wider: more agent groups, longer durations.
    function sizeFor(chars: int): int {
        return chars <= 2 ? 64 : chars === 3 ? 48 : 32;
    }
    // Where an icon's centre sits: on the outline, at the top-left (45°),
    // half in and half out of the circle.
    readonly property real iconAt: diameter / 2 * (1 - Math.SQRT1_2)

    // "12m" under the hour, "1h05" above.
    function duration(mins: int): string {
        return mins < 60 ? mins + "m" : Math.floor(mins / 60) + "h" + String(mins % 60).padStart(2, "0");
    }

    Variants {
        // The primary display is the one at the origin of Qt's coordinates.
        // Falls back to the first screen if none is (mid display change).
        model: {
            const screens = Quickshell.screens;
            const primary = screens.find(s => s.x === 0 && s.y === 0) ?? screens[0];
            return primary ? [primary] : [];
        }

        DeskWidget {
            id: panel

            deskLayer: WlrLayer.Overlay
            animate: false
            visible: insetsKnown && (SessionLock.isLocked || root.preview)

            // A fixed size, so nothing resizes the window while it shows.
            left: (modelData.width - root.totalWidth) / 2
            top: Math.round(modelData.height * root.topFraction)
            implicitWidth: root.totalWidth
            implicitHeight: root.diameter

            Row {
                spacing: root.gap

                // Agents.
                Rectangle {
                    width: root.diameter
                    height: root.diameter
                    radius: root.diameter / 2
                    color: Qt.alpha(root.pal.bg, 0.88)
                    border.color: root.pal.bg3
                    border.width: 1

                    // A backing in the fill colour breaks the outline
                    // round the icon.
                    Rectangle {
                        x: root.iconAt - width / 2
                        y: root.iconAt - height / 2
                        width: agentIcon.width + 10
                        height: agentIcon.height + 10
                        radius: 4
                        color: root.pal.bg

                        PixelIcon {
                            id: agentIcon
                            anchors.centerIn: parent
                            cell: 3
                            tint: AgentState.waiting > 0 ? root.pal.love : AgentState.working > 0 ? root.pal.gold : root.pal.fg1
                            bitmap: [
                                "...X...",
                                ".XXXXX.",
                                "XX.X.XX",
                                ".XXXXX.",
                                ".X...X."
                            ]
                        }
                    }

                    RowLayout {
                        id: agentRow

                        readonly property int groups: [AgentState.waiting, AgentState.working, AgentState.justFinished, AgentState.idle].filter(n => n > 0).length

                        anchors.centerIn: parent
                        spacing: 6

                        // Rebuilt when a count changes; that is rare
                        // and nothing in a delegate holds state.
                        Repeater {
                            model: [
                                { n: AgentState.waiting, c: root.pal.love },
                                { n: AgentState.working, c: root.pal.gold },
                                { n: AgentState.justFinished, c: root.pal.green },
                                { n: AgentState.idle, c: root.pal.fg }
                            ].filter(g => g.n > 0)

                            Text {
                                required property var modelData
                                text: String(modelData.n)
                                renderType: Text.NativeRendering
                                font.family: Theme.numeral
                                font.pixelSize: root.sizeFor(agentRow.groups)
                                color: modelData.c
                            }
                        }
                        Text {
                            visible: AgentState.count === 0
                            text: "0"
                            renderType: Text.NativeRendering
                            font.family: Theme.numeral
                            font.pixelSize: root.sizeFor(1)
                            color: root.pal.muted
                        }
                    }
                }

                // The next meeting.
                Rectangle {
                    id: meeting

                    readonly property bool inMeeting: MeetingsBackend.outlookInMeeting
                    readonly property real nextStart: MeetingsBackend.outlookNextStart
                    readonly property int minsToNext: nextStart > 0 ? Math.max(0, Math.ceil((nextStart - MeetingsBackend.now) / 60000)) : -1
                    readonly property bool soon: minsToNext >= 0 && minsToNext <= 10
                    readonly property bool none: !inMeeting && minsToNext < 0

                    width: root.diameter
                    height: root.diameter
                    radius: root.diameter / 2
                    color: Qt.alpha(root.pal.bg, 0.88)
                    border.color: root.pal.bg3
                    border.width: 1

                    // A backing in the fill colour breaks the outline
                    // round the icon.
                    Rectangle {
                        x: root.iconAt - width / 2
                        y: root.iconAt - height / 2
                        width: meetingIcon.width + 10
                        height: meetingIcon.height + 10
                        radius: 4
                        color: root.pal.bg

                        PixelIcon {
                            id: meetingIcon
                            anchors.centerIn: parent
                            cell: 3
                            tint: meeting.inMeeting || meeting.soon ? root.pal.rose : root.pal.fg1
                            bitmap: [
                                ".X.X.",
                                "XXXXX",
                                "X...X",
                                "X...X",
                                "XXXXX"
                            ]
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: meeting.inMeeting ? root.duration(MeetingsBackend.outlookMinsLeft) : meeting.none ? "0" : root.duration(meeting.minsToNext)
                        renderType: Text.NativeRendering
                        font.family: Theme.numeral
                        font.pixelSize: root.sizeFor(text.length)
                        color: meeting.none ? root.pal.muted : meeting.inMeeting || meeting.soon ? root.pal.rose : root.pal.fg
                    }
                }
            }
        }
    }
}
