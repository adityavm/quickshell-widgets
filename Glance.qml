import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Cocoa
import Quickshell.Wayland

// A black panel that grows out of the notch (or the top edge, on a display
// without one) on the focused display: a big clock, the next meeting and the
// time to it, unread Slack conversations, and the running `tt` blocks.
// Toggled by touching a file, which skhd does (kqueue: the next event-loop
// turn, where `qs ipc` takes 150-200 ms to start and connect), or over IPC:
//
//   touch ~/.cache/quickshell-glance/toggle
//   qs ipc -c desk call glance toggle     (also: open, close)
//
// Nothing runs while it is closed: the window is released, the seconds clock
// is off, and `tt status` and slack-unreads.py only run while it shows (on
// opening, then every 30 s and 60 s). Meetings come from the Meetings
// singleton, which polls anyway. Click it to close it.
Scope {
    id: root

    property bool open: false
    // The display it opened on, kept while it shows so it doesn't jump.
    property string screenKey: ""

    property real panelWidth: 440
    // Bottom corners, and the concave fillets where the panel meets the top.
    property real radius: 22
    property real ear: 10
    // Opening: a fast grow past full size by `bounce` (a fraction of it),
    // then back under and settled, `settleMs` for each half.
    property int openMs: 170
    property real bounce: 0.06
    property int settleMs: 90
    property int closeMs: 160

    readonly property var pal: Theme.darkPalette

    function toggle(): void {
        if (open) {
            open = false;
            return;
        }
        const focused = OmniWM.focusedScreen() ?? Quickshell.screens[0];
        screenKey = Screens.key(focused);
        open = true;
    }

    readonly property string triggerDir: Quickshell.env("HOME") + "/.cache/quickshell-glance"
    property bool triggerReady: false

    // A file the watcher can see appear is only picked up, not fired on, so
    // it is made here before anyone touches it.
    Process {
        running: true
        command: ["/bin/sh", "-c", `mkdir -p "${root.triggerDir}" && { [ -e "${root.triggerDir}/toggle" ] || : > "${root.triggerDir}/toggle"; }`]
        onExited: root.triggerReady = true
    }

    FileWatcher {
        // Only once the directory exists.
        directory: root.triggerReady ? root.triggerDir : ""
        files: ["toggle"]
        onChanged: root.toggle()
    }

    IpcHandler {
        target: "glance"
        function toggle(): void {
            root.toggle();
        }
        function open(): void {
            if (!root.open)
                root.toggle();
        }
        function close(): void {
            root.open = false;
        }
    }

    Connections {
        target: SessionLock
        function onIsLockedChanged() {
            if (SessionLock.isLocked)
                root.open = false;
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
        enabled: root.open
    }
    readonly property real now: clock.date.getTime()

    // ---- Meetings -------------------------------------------------------

    readonly property var current: Meetings.events.find(e => e.start <= now && e.end > now) ?? null
    readonly property var next: Meetings.events.find(e => e.start > now) ?? null

    // "12m" under the hour, "1h05" above, "<1m" in the last minute.
    function duration(ms: real): string {
        const mins = Math.ceil(ms / 60000);
        if (mins <= 1 && ms < 60000)
            return "<1m";
        return mins < 60 ? mins + "m" : Math.floor(mins / 60) + "h" + String(mins % 60).padStart(2, "0");
    }

    // ---- tt -------------------------------------------------------------

    // [{ task, note, start }], start in ms since the epoch.
    property var blocks: []

    // "1:02:03" from an hour, "2:03" under it.
    function elapsed(ms: real): string {
        const s = Math.max(0, Math.floor(ms / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
        const mm = String(m).padStart(h > 0 ? 2 : 1, "0"), ss = String(sec).padStart(2, "0");
        return h > 0 ? `${h}:${mm}:${ss}` : `${mm}:${ss}`;
    }

    Timer {
        interval: 30000
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: status.running = true
    }

    Process {
        id: status
        command: ["/usr/local/bin/tt", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                // ▶ Tracking on <task> for HH:MM:SS — <note>
                const at = Date.now();
                const out = [];
                for (const line of text.split("\n")) {
                    const m = line.match(/Tracking on\s+(\S+)\s+for\s+(\d+):(\d{2}):(\d{2})(?:\s+—\s+(.*))?/);
                    if (!m)
                        continue;
                    const ms = ((+m[2] * 60 + +m[3]) * 60 + +m[4]) * 1000;
                    out.push({ task: m[1], note: (m[5] ?? "").trim(), start: at - ms });
                }
                // Longest-running first.
                out.sort((a, b) => a.start - b.start);
                root.blocks = out;
            }
        }
    }

    // ---- Slack ----------------------------------------------------------

    // slack-unreads.py's output: {ok, channels: [{name, kind, count}], more,
    // checked, total, stale, error}. The token stays in that script.
    property var slack: null

    Timer {
        interval: 60000
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: slackProc.running = true
    }

    Process {
        id: slackProc
        command: ["/usr/bin/python3", Quickshell.shellPath("slack-unreads.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.slack = JSON.parse(text);
                } catch (e) {
                    root.slack = { ok: false, error: "no answer" };
                }
            }
        }
    }

    // ---- The panel ------------------------------------------------------

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: win

            readonly property bool target: Screens.key(modelData) === root.screenKey
            readonly property var notch: Screens.notch(modelData)
            // Where it grows from: the notch, or a sliver of the top edge.
            readonly property real fromWidth: notch ? notch.width : 160
            readonly property real fromHeight: notch ? notch.height : 0
            readonly property real centre: notch ? notch.left + notch.width / 2 : modelData.width / 2
            // Content starts below the notch, or a little below the edge.
            readonly property real topPad: notch ? notch.height + 8 : 14

            readonly property real fullWidth: root.panelWidth
            readonly property real fullHeight: content.implicitHeight + topPad + 22
            // Room for the opening overshoot.
            readonly property real slack: 32

            property real progress: 0
            readonly property bool shown: root.open && target
            onShownChanged: {
                if (shown) {
                    closeAnim.stop();
                    openAnim.restart();
                } else {
                    openAnim.stop();
                    closeAnim.restart();
                }
            }

            SequentialAnimation {
                id: openAnim
                NumberAnimation {
                    target: win
                    property: "progress"
                    to: 1 + root.bounce
                    duration: root.openMs
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: win
                    property: "progress"
                    to: 1 - root.bounce / 3
                    duration: root.settleMs
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: win
                    property: "progress"
                    to: 1
                    duration: root.settleMs
                    easing.type: Easing.InOutSine
                }
            }

            NumberAnimation {
                id: closeAnim
                target: win
                property: "progress"
                to: 0
                duration: root.closeMs
                easing.type: Easing.InCubic
            }

            deskLayer: WlrLayer.Overlay
            animate: false
            visible: insetsKnown && progress > 0
            mask: Region {
                item: panel
            }

            top: 0
            left: Math.round(centre - implicitWidth / 2)
            implicitWidth: fullWidth + 2 * root.ear + 2 * slack
            implicitHeight: fullHeight + slack

            Item {
                id: panel
                width: win.fromWidth + (win.fullWidth - win.fromWidth) * win.progress
                height: Math.max(0, win.fromHeight + (win.fullHeight - win.fromHeight) * win.progress)
                x: (win.width - width) / 2
                y: 0

                Shape {
                    id: shape
                    x: -root.ear
                    width: panel.width + 2 * root.ear
                    height: panel.height
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real e: Math.min(root.ear, panel.height / 2)
                    readonly property real r: Math.min(root.radius, panel.height / 2, panel.width / 2)
                    readonly property real w: panel.width
                    readonly property real h: panel.height

                    ShapePath {
                        fillColor: "black"
                        strokeColor: "transparent"
                        startX: 0
                        startY: 0
                        // Concave fillet into the left side.
                        PathArc {
                            x: root.ear
                            y: shape.e
                            radiusX: root.ear
                            radiusY: shape.e
                        }
                        PathLine {
                            x: root.ear
                            y: shape.h - shape.r
                        }
                        PathArc {
                            x: root.ear + shape.r
                            y: shape.h
                            radiusX: shape.r
                            radiusY: shape.r
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: root.ear + shape.w - shape.r
                            y: shape.h
                        }
                        PathArc {
                            x: root.ear + shape.w
                            y: shape.h - shape.r
                            radiusX: shape.r
                            radiusY: shape.r
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: root.ear + shape.w
                            y: shape.e
                        }
                        // Concave fillet out of the right side.
                        PathArc {
                            x: shape.w + 2 * root.ear
                            y: 0
                            radiusX: root.ear
                            radiusY: shape.e
                        }
                        PathLine {
                            x: 0
                            y: 0
                        }
                    }
                }

                // Clipped to the panel, so it is uncovered as the panel grows.
                Item {
                    anchors.fill: parent
                    clip: true

                    ColumnLayout {
                        id: content
                        x: (parent.width - width) / 2
                        y: win.topPad
                        width: win.fullWidth - 48
                        spacing: 14
                        opacity: Math.max(0, Math.min(1, (win.progress - 0.5) / 0.4))

                        // The clock.
                        ColumnLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 0

                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4

                                Text {
                                    id: hhmm
                                    text: Qt.formatTime(clock.date, "HH:mm")
                                    renderType: Text.NativeRendering
                                    font.family: Theme.numeral
                                    font.pixelSize: 80
                                    color: root.pal.fg
                                }
                                Text {
                                    anchors.baseline: hhmm.baseline
                                    text: Qt.formatTime(clock.date, "ss")
                                    renderType: Text.NativeRendering
                                    font.family: Theme.numeral
                                    font.pixelSize: 32
                                    color: root.pal.muted
                                }
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: Qt.formatDate(clock.date, "dddd d MMMM").toLowerCase()
                                font.family: Theme.mono
                                font.pixelSize: 11
                                color: root.pal.muted
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.pal.bg1
                        }

                        // The meeting in progress, if any.
                        RowLayout {
                            visible: root.current !== null
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "now"
                                font.family: Theme.mono
                                font.pixelSize: 11
                                color: root.pal.rose
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.current?.subject ?? ""
                                elide: Text.ElideRight
                                font.family: Theme.sans
                                font.pixelSize: 13
                                color: root.pal.fg1
                            }
                            Text {
                                text: root.current ? root.duration(root.current.end - root.now) + " left" : ""
                                renderType: Text.NativeRendering
                                font.family: Theme.numeral
                                font.pixelSize: 16
                                color: root.pal.rose
                            }
                        }

                        // The next meeting.
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            readonly property real until: root.next ? root.next.start - root.now : -1
                            readonly property bool soon: until >= 0 && until <= 10 * 60000

                            PixelIcon {
                                Layout.alignment: Qt.AlignVCenter
                                cell: 2
                                tint: parent.soon ? root.pal.rose : root.pal.fg1
                                bitmap: [".X.X.", "XXXXX", "X...X", "X...X", "XXXXX"]
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: root.next?.subject ?? "no more meetings today"
                                    elide: Text.ElideRight
                                    font.family: Theme.sans
                                    font.pixelSize: 15
                                    color: root.next ? root.pal.fg : root.pal.muted
                                }
                                Text {
                                    visible: root.next !== null
                                    text: root.next ? Qt.formatTime(new Date(root.next.start), "h:mm ap").toLowerCase() : ""
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    color: root.pal.muted
                                }
                            }
                            Text {
                                visible: root.next !== null
                                Layout.alignment: Qt.AlignBaseline
                                text: "in"
                                font.family: Theme.mono
                                font.pixelSize: 11
                                color: root.pal.muted
                            }
                            Text {
                                visible: root.next !== null
                                Layout.alignment: Qt.AlignBaseline
                                text: root.duration(parent.until)
                                renderType: Text.NativeRendering
                                font.family: Theme.numeral
                                font.pixelSize: 32
                                color: parent.soon ? root.pal.rose : root.pal.fg1
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.pal.bg1
                        }

                        // Unread Slack conversations.
                        ColumnLayout {
                            id: slackList
                            Layout.fillWidth: true
                            spacing: 5
                            // Not set up (no token in the Keychain): no section at all.
                            visible: root.slack !== null && !root.slack.noToken

                            readonly property var s: root.slack ?? {}

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "slack"
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    color: root.pal.muted
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideLeft
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    color: slackList.s.ok === false ? root.pal.love : root.pal.muted
                                    text: {
                                        const s = slackList.s;
                                        if (s.ok === false)
                                            return s.error;
                                        const parts = [];
                                        if (s.checked < s.total)
                                            parts.push(`checked ${s.checked}/${s.total}`);
                                        if (s.stale)
                                            parts.push(s.error || "stale");
                                        return parts.join(" · ");
                                    }
                                }
                            }

                            Text {
                                visible: slackList.s.ok === true && (slackList.s.channels ?? []).length === 0
                                text: "all read"
                                font.family: Theme.mono
                                font.pixelSize: 12
                                color: root.pal.muted
                            }

                            Repeater {
                                model: slackList.s.ok ? slackList.s.channels : []

                                RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    // @ for people, # for channels.
                                    Text {
                                        Layout.preferredWidth: 10
                                        text: modelData.kind === "im" || modelData.kind === "group" ? "@" : "#"
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        color: modelData.kind === "im" ? root.pal.rose : root.pal.muted
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        elide: Text.ElideRight
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        color: root.pal.fg
                                    }
                                    Text {
                                        text: modelData.count >= 100 ? "99+" : String(modelData.count)
                                        renderType: Text.NativeRendering
                                        font.family: Theme.numeral
                                        font.pixelSize: 16
                                        color: modelData.kind === "im" ? root.pal.rose : root.pal.fg1
                                    }
                                }
                            }

                            Text {
                                visible: (slackList.s.more ?? 0) > 0
                                text: `+${slackList.s.more} more`
                                font.family: Theme.mono
                                font.pixelSize: 11
                                color: root.pal.muted
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                Layout.topMargin: 9
                                color: root.pal.bg1
                            }
                        }

                        // Running tt blocks.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                visible: root.blocks.length === 0
                                text: "nothing tracked"
                                font.family: Theme.mono
                                font.pixelSize: 12
                                color: root.pal.muted
                            }

                            Repeater {
                                model: root.blocks

                                RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: root.pal.green
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.task
                                            elide: Text.ElideRight
                                            font.family: Theme.mono
                                            font.pixelSize: 13
                                            color: root.pal.fg
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            visible: modelData.note !== ""
                                            text: modelData.note
                                            elide: Text.ElideRight
                                            font.family: Theme.sans
                                            font.pixelSize: 11
                                            color: root.pal.muted
                                        }
                                    }
                                    Text {
                                        text: root.elapsed(root.now - modelData.start)
                                        renderType: Text.NativeRendering
                                        font.family: Theme.numeral
                                        font.pixelSize: 16
                                        font.features: { "tnum": 1 }
                                        color: root.pal.fg1
                                    }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.open = false
                }
            }
        }
    }
}
