import QtQuick
import QtQuick.Layouts
import Quickshell

// Port of teams_meetings.jsx: a tiny top-bar badge with Outlook's count of
// remaining meetings today and, if the next one is within an hour, its start
// time. Hidden when there's nothing to say.
//
//   active (currently in a meeting)   → rose pill, black text
//   soon   (next meeting within 10m)  → rose number
//   stale  (store.json > 24h old)     → rose "?"
//   error  (parse failed)             → red "cal?"
//   absent (no store.json)            → hidden
//
// Hidden while `inNotch`: NotchMeeting is showing it in this display's notch.
Item {
    id: root

    property bool inNotch: false

    property string font: Theme.mono
    // Numerals (count, time chip) use the pixel font.
    property string numberFont: Theme.numeral
    // The mono health glyphs ("cal?", "?").
    property int fontSize: 11
    // The count and times: 16px, Pixel Operator's own grid, as Agents' counts.
    property int numberSize: 16

    readonly property int count: MeetingsBackend.outlookUpcomingCount
    readonly property bool inMeeting: MeetingsBackend.outlookInMeeting
    readonly property int minsLeft: MeetingsBackend.outlookMinsLeft
    // "12m" under the hour, "1h12m" above. 0 renders as "0m" so the pill
    // doesn't blink out a beat before the meeting actually ends.
    readonly property string minsLeftText: minsLeft < 0 ? "" : minsLeft < 60 ? (minsLeft + "m") : (Math.floor(minsLeft / 60) + "h" + (minsLeft % 60) + "m")
    readonly property real nextStart: MeetingsBackend.outlookNextStart
    readonly property real minsToNext: nextStart > 0 ? (nextStart - MeetingsBackend.now) / 60000 : -1
    readonly property bool soon: minsToNext >= 0 && minsToNext <= 10
    readonly property bool stale: MeetingsBackend.outlookStale
    readonly property bool errored: MeetingsBackend.outlookError !== ""
    readonly property bool absent: MeetingsBackend.outlookAbsent

    // The label shows a health glyph ("cal?", "?") only when there's no live
    // data to show; a count shown while stale keeps the pixel font.
    readonly property bool glyph: !inMeeting && count <= 0 && (errored || stale)

    // Next time as "10:30am" when the next meeting is within the hour and we
    // aren't already in one.
    readonly property string nextTime: !inMeeting && minsToNext >= 0 && minsToNext <= 60 ? Qt.formatTime(new Date(nextStart), "h:mmap").toLowerCase().replace(" ", "") : ""

    // Visible whenever the merged list has anything, or Outlook health needs
    // flagging. `absent` only hides the widget if iCal is also empty.
    visible: !inNotch && (inMeeting || count > 0 || ((errored || stale) && !absent))
    implicitWidth: pill.implicitWidth + (inMeeting ? 8 : 0)
    implicitHeight: 28

    // TopStack lifts its row 2pt above the strip's midline (for the text
    // widgets' optical centre); the solid pill reads high there, so it
    // drops back onto the midline, level with its neighbours. Only the pill:
    // out of a meeting the row sits where Agents' does.
    readonly property real centreOffset: inMeeting ? 2 : 0

    Rectangle {
        id: pillBg
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.centreOffset
        width: pill.implicitWidth + 8
        height: 18
        radius: 4
        color: Theme.palette.rose
        visible: root.inMeeting
    }

    RowLayout {
        id: pill
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.centreOffset
        spacing: 3

        // A pixel calendar, drawn like the Agents robot (PixelIcon): two
        // binding rings over a page with a header bar, as tall as the robot
        // (5 rows) but narrower (5 columns). Dimmed so the count beside it carries the widget.
        // Pixels rather than a Nerd Font glyph, which needs a Nerd Font
        // installed to show at all.
        PixelIcon {
            id: icon
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 2
            bitmap: [
                ".X.X.",
                "XXXXX",
                "X...X",
                "X...X",
                "XXXXX"
            ]
            opacity: 0.7
            tint: root.inMeeting ? "white" : root.errored ? Theme.palette.red : (root.soon || root.stale) ? Theme.palette.rose : Theme.palette.fg0
        }

        Text {
            id: label
            Layout.alignment: Qt.AlignVCenter
            // Pixel Operator's figures sit high; the same nudge as Agents' counts.
            Layout.topMargin: root.glyph ? 0 : 2
            renderType: Text.NativeRendering
            font.family: root.glyph ? root.font : root.numberFont
            font.pixelSize: root.glyph ? root.fontSize : root.numberSize
            font.features: { "tnum": 1 }
            // Prefer live data (minutes left, upcoming count) over Outlook
            // health glyphs when iCal is filling the gap.
            text: root.inMeeting ? root.minsLeftText : root.count > 0 ? String(root.count) : root.errored ? "cal?" : root.stale ? "?" : "0"
            color: root.inMeeting ? "white" : root.errored ? Theme.palette.red : root.soon || root.stale ? Theme.palette.rose : Theme.palette.fg1
        }

        // The upcoming start-time chip.
        // The text holds the row's line; only the background drops 2px so
        // the figures, which sit low in the font, get even padding.
        Item {
            visible: root.nextTime !== "" && !root.inMeeting
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: nextText.implicitWidth + 10
            Layout.preferredHeight: 18

            Rectangle {
                width: parent.width
                height: parent.height
                y: 2
                radius: 4
                color: Qt.alpha(Theme.palette.fg, 0.08)
            }

            Text {
                id: nextText
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: root.nextTime
                renderType: Text.NativeRendering
                font.family: root.numberFont
                font.pixelSize: root.numberSize
                color: root.soon ? Theme.palette.rose : Theme.palette.fg1
            }
        }
    }
}
