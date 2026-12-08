pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// In named mode, a number, 1 to 9, for each window showing on any display:
// displays left to right, then each display's windows left to right, top to
// bottom. WindowBadges draws them; skhd runs named-number.sh for a digit, which
// reads ~/.cache/quickshell-window-numbers and focuses that window.
//
// The windows are asked for once on entering the mode, and again when OmniWM
// says something moved while it lasts. Nothing runs outside the mode.
Singleton {
    id: root

    readonly property bool active: SkhdMode.isActive("named")
    readonly property string file: Quickshell.env("HOME") + "/.cache/quickshell-window-numbers"
    // Share of a window that must be on a screen to count as showing: a Niri
    // column scrolled out of view still reports itself visible.
    property real minOnScreen: 0.3

    // {number, id, x, y, width, height}, in Qt's global coordinates, numbered.
    property var windows: []
    readonly property int count: windows.length

    function onScreen(w): real {
        let area = 0;
        for (const screen of Quickshell.screens) {
            const across = Math.min(w.x + w.width, screen.x + screen.width) - Math.max(w.x, screen.x);
            const down = Math.min(w.y + w.height, screen.y + screen.height) - Math.max(w.y, screen.y);
            if (across > 0 && down > 0)
                area += across * down;
        }
        return area / Math.max(1, w.width * w.height);
    }

    // Index of the screen a window's centre is on, by screen order (left to
    // right, then top to bottom), or -1.
    function screenRank(w, screens): int {
        const cx = w.x + w.width / 2, cy = w.y + w.height / 2;
        return screens.findIndex(s => cx >= s.x && cx < s.x + s.width && cy >= s.y && cy < s.y + s.height);
    }

    function number(list): void {
        const screens = Quickshell.screens.slice().sort((a, b) => a.x - b.x || a.y - b.y);
        const top = OmniWM.cocoaTop;
        const shown = [];
        for (const w of list) {
            if (!w.isVisible || w.isScratchpad || w.isAppHidden || !w.frame)
                continue;
            const q = {
                id: w.id,
                x: w.frame.x,
                y: top - (w.frame.y + w.frame.height),
                width: w.frame.width,
                height: w.frame.height
            };
            if (onScreen(q) < minOnScreen)
                continue;
            q.rank = screenRank(q, screens);
            shown.push(q);
        }
        shown.sort((a, b) => a.rank - b.rank || a.x - b.x || a.y - b.y);
        const next = shown.slice(0, 9).map((w, i) => ({
                    number: i + 1,
                    id: w.id,
                    x: w.x,
                    y: w.y,
                    width: w.width,
                    height: w.height
                }));
        if (JSON.stringify(next) !== JSON.stringify(windows))
            windows = next;
    }

    function refresh(): void {
        if (!active)
            return;
        if (ask.running)
            again = true;
        else
            ask.running = true;
    }
    property bool again: false

    // The last numbers are kept on leaving, for the badges to fade out with,
    // and dropped on entering, so none show where windows used to be.
    onActiveChanged: {
        if (active) {
            windows = [];
            refresh();
        } else {
            settle.stop();
        }
        write();
    }

    Process {
        id: ask
        command: [OmniWM.omniwmctl, "query", "windows", "--fields", "id,frame,is-visible,is-scratchpad,is-app-hidden", "--format", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.active)
                    return;
                try {
                    root.number(JSON.parse(text)?.result?.payload?.windows ?? []);
                } catch (e) {
                    console.warn("WindowNumbers: could not read windows:", e);
                }
            }
        }
        onExited: if (root.again) {
            root.again = false;
            root.refresh();
        }
    }

    // Windows slide into place after a change, and OmniWM says nothing when
    // they arrive: ask a few more times, then stop.
    Timer {
        id: settle
        property int ticks: 0
        interval: 150
        repeat: true
        onRunningChanged: if (running)
            ticks = 0
        onTriggered: {
            if (++ticks > 6)
                stop();
            root.refresh();
        }
    }

    Connections {
        target: root.active ? OmniWM : null
        function onWindowCountsChanged() {
            root.refresh();
            settle.restart();
        }
        function onShownChanged() {
            root.refresh();
            settle.restart();
        }
        function onFocusRawChanged() {
            root.refresh();
            settle.restart();
        }
    }

    // "<number>\t<window id>" a line, for named-number.sh; empty outside the mode.
    function write(): void {
        let lines = "";
        for (const w of (active ? windows : []))
            lines += w.number + "\t" + w.id + "\n";
        Quickshell.execDetached(["/bin/sh", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "sh", file, lines]);
    }
    onWindowsChanged: write()
    Component.onCompleted: write()
}
