import QtQuick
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
Item {
    id: root

    property string font: Theme.mono
    property int fontSize: 12

    readonly property int count: Meetings.outlookUpcomingCount
    readonly property bool inMeeting: Meetings.outlookInMeeting
    readonly property real nextStart: Meetings.outlookNextStart
    readonly property real minsToNext: nextStart > 0 ? (nextStart - Meetings.now) / 60000 : -1
    readonly property bool soon: minsToNext >= 0 && minsToNext <= 10
    readonly property bool stale: Meetings.outlookStale
    readonly property bool errored: Meetings.outlookError !== ""
    readonly property bool absent: Meetings.outlookAbsent

    // Next time as "10:30am" when the next meeting is within the hour and we
    // aren't already in one.
    readonly property string nextTime: !inMeeting && minsToNext >= 0 && minsToNext <= 60 ? Qt.formatTime(new Date(nextStart), "h:mmap").toLowerCase().replace(" ", "") : ""

    visible: !absent && (errored || stale || inMeeting || count > 0)
    implicitWidth: pill.implicitWidth + (inMeeting ? 8 : 0)
    implicitHeight: 28

    Rectangle {
        id: pillBg
        anchors.centerIn: parent
        width: pill.implicitWidth + 8
        height: 16
        radius: 4
        color: Theme.palette.rose
        visible: root.inMeeting
    }

    Row {
        id: pill
        anchors.centerIn: parent
        spacing: 3

        // Nerd-Font calendar glyph.
        Text {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf073"
            renderType: Text.NativeRendering
            font.family: root.font
            font.pixelSize: root.fontSize
            color: root.inMeeting ? "black" : root.errored ? Theme.palette.red : (root.soon || root.stale) ? Theme.palette.rose : Theme.palette.fg0
        }

        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            renderType: Text.NativeRendering
            font.family: root.font
            font.pixelSize: root.fontSize
            font.features: { "tnum": 1 }
            text: root.errored ? "cal?" : root.stale ? "?" : String(root.count || 0)
            color: root.inMeeting ? "black" : root.errored ? Theme.palette.red : root.soon || root.stale ? Theme.palette.rose : Theme.palette.fg1
        }

        // The upcoming start-time chip.
        Rectangle {
            visible: root.nextTime !== "" && !root.inMeeting
            width: nextText.implicitWidth + 10
            height: 16
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(1, 1, 1, 0.08)

            Text {
                id: nextText
                anchors.centerIn: parent
                text: root.nextTime
                renderType: Text.NativeRendering
                font.family: root.font
                font.pixelSize: root.fontSize - 1
                color: root.soon ? Theme.palette.rose : Theme.palette.fg1
            }
        }
    }
}
