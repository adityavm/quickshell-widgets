import QtQuick

// What datetime_vertical.jsx draws: a second time zone's time, tagged with
// its offset, then the local day, date and time. 12-hour clock the way the
// original computes it (00 at midnight, 12 at noon, no AM/PM).
Row {
    id: view

    property date now: new Date()
    // The second zone, as [hours, minutes] from local time. Both carry the
    // same sign, e.g. five and a half hours behind is [-5, -30].
    property var offset: [-5, -30]

    // Secondary text: the offset, the date, a weekday's name.
    property color muted: "gray"
    property color fg1: "white"
    property color fg2: "white"

    // `"system-ui"` in the CSS: WebKit takes it as the system font (SF), quotes
    // and all, so DankMono after it is never used.
    property string labelFont: Theme.sans
    // The serif for the times.
    property string numberFont: Theme.serif
    property int labelWeight: Font.DemiBold
    property int timeWeight: Font.Normal
    // Baskerville has a SemiBold, which CommitMono (installed only as Regular
    // and Bold) did not.
    property int secondaryTimeWeight: Font.Normal
    // Size of the local time.
    property int timeSize: 18
    // Size of the second zone's time: 0.8 of the local one (12 beside 15, as
    // it was; 16 beside 20, a whole-pixel size for Pixel Operator).
    property int secondaryTimeSize: Math.round(timeSize * 0.8)
    // Vertical nudge for clock digits, so a pixel font whose glyphs sit high
    // in the line box lines up optically with the label text beside them.
    property real clockOffsetY: 2

    readonly property var local: fields(now, [0, 0])
    readonly property var other: fields(now, offset)
    readonly property bool weekend: now.getDay() === 0 || now.getDay() === 6

    function fields(date: date, offset: var): var {
        const offsetMinutes = offset[0] * 60 + offset[1];
        const dayMinutes = date.getHours() * 60 + date.getMinutes() + offsetMinutes;
        const total = ((dayMinutes % 1440) + 1440) % 1440;
        const hours = Math.floor(total / 60);
        return {
            hours: String(hours > 12 ? hours - 12 : hours).padStart(2, "0"),
            mins: String(total % 60).padStart(2, "0")
        };
    }

    spacing: 10

    // macOS's own rasteriser, as WebKit uses: greyscale anti-aliasing. Qt's
    // default text rendering left colour fringes on the transparent window.
    component Label: Text {
        renderType: Text.NativeRendering
        font.family: view.labelFont
        font.pixelSize: 10
        font.weight: view.labelWeight
        font.capitalization: Font.AllUppercase
        color: view.weekend ? view.fg1 : view.muted
    }

    // The times, the bright numbers, are set in the serif with lining figures
    // (Baskerville's default old-style ones drop 3, 4, 5, 7 and 9 below the
    // baseline); the muted offset and date stay in labelFont.
    component ClockPart: Text {
        renderType: Text.NativeRendering
        font.family: view.numberFont
        font.features: ({
                lnum: 1
            })
    }

    component Clock: Row {
        id: clock
        property string hours
        property string mins
        property int size: 18
        property color color: view.fg1
        property int weight: view.timeWeight

        ClockPart {
            text: clock.hours
            font.pixelSize: clock.size
            font.weight: clock.weight
            color: clock.color
        }
        ClockPart {
            text: ":"
            leftPadding: 1
            rightPadding: 1
            font.pixelSize: clock.size
            font.weight: clock.weight
            color: clock.color
        }
        ClockPart {
            text: clock.mins
            font.pixelSize: clock.size
            font.weight: clock.weight
            color: clock.color
        }
    }

    // Both blocks centred on each other, as the wrapper's align-items: center
    // does; a Row otherwise top-aligns, lifting the shorter second-zone block.

    // Local (primary), on the left.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        padding: 3
        spacing: 6

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][view.now.getDay()]
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                color: view.muted
                font.letterSpacing: -1
                text: `${view.now.getDate()}.${String(view.now.getMonth() + 1).padStart(2, "0")}`
            }
        }
        Clock {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: view.clockOffsetY
            hours: view.local.hours
            mins: view.local.mins
            size: view.timeSize
            color: view.fg2
        }
    }

    // The second zone, on the right. Its offset label is muted to the date's colour.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        padding: 3
        // Tighter than the local block's 6: the time belongs to its offset.
        spacing: 3

        Label {
            anchors.verticalCenter: parent.verticalCenter
            color: view.muted
            text: `${view.offset[0]}${Math.abs(view.offset[1])}`
        }
        Clock {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: view.clockOffsetY
            hours: view.other.hours
            mins: view.other.mins
            size: view.secondaryTimeSize
            color: view.fg1
            weight: view.secondaryTimeWeight
        }
    }
}
