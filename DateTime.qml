import QtQuick
import Quickshell

// Port of datetime_vertical.jsx. Updates on the minute (the original polled
// every 15 s) and follows the theme and the macOS appearance live.
Item {
    id: root

    // The second zone, as [hours, minutes] from local time (see DateTimeView).
    property var offset: [-5, -30]
    // Size of the local time.
    property alias timeSize: view.timeSize
    property alias numberFont: view.numberFont

    implicitWidth: view.implicitWidth
    implicitHeight: 28

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    DateTimeView {
        id: view
        anchors.verticalCenter: parent.verticalCenter
        now: clock.date
        offset: root.offset
        muted: Theme.palette.muted
        numberFont: Theme.serif // overridden by shell.qml
        fg1: Theme.palette.fg1
        fg2: Theme.palette.fg2
    }
}
