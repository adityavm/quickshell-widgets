pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// OmniWM's workspaces as the widgets need them, from one long-lived
// `omniwmctl subscribe`: pushed on change, nothing polled.
//
//   windows-changed   every window and its workspace -> windowCounts
//   active-workspace  the focused workspace and its display -> focused, shown
//   workspace-bar     every display's workspaces, in order -> workspaceLists
//   display-changed   the displays: their frames and active workspaces
//                     -> displays, shown (it does not fire on a workspace
//                     switch; active-workspace does)
//
// Displays are matched to Quickshell's screens by geometry, not name: two
// identical monitors share a name.
//
// A workspace is {id, number, displayName, rawName}, as OmniWM reports it.
Singleton {
    id: root

    property string omniwmctl: "/opt/homebrew/bin/omniwmctl"

    // The workspace with keyboard focus, or null until OmniWM has said.
    property var focused: null
    // Display id -> the workspace showing on it.
    property var shown: ({})
    // Id of the display with keyboard focus (the focused workspace's), or ""
    // until OmniWM has said.
    property string focusedDisplay: ""
    // The displays, each {id, name, uuid, x, y, width, height} in Qt's coordinates
    // (top left of the primary display, y down) to compare with a screen's.
    property var displays: []
    // Keyed by screen geometry ("x,y,w,h", matching Screens.key): how far the
    // visible area sits inside the full frame. Computed from omniwmctl's
    // menuBarHeight and visibleFrame; available as soon as the first
    // display-changed event arrives, so widgets don't race an osascript
    // probe for the menu-bar height.
    property var insets: ({})
    // Keyed the same way: OmniWM's own gaps between a tiled window and the
    // visible-frame edge (from its settings.toml). The top gap matters for
    // the top stack, which sits in the strip above a window alongside the
    // focus ring.
    property var outerGaps: ({})
    // Workspace id -> its windows, scratchpad windows left out.
    property var windowCounts: ({})
    // Lower-cased app name -> how many windows it has, on any workspace.
    property var appCounts: ({})
    // Lower-cased app name -> the name as the app gives it, for the same apps.
    property var appNames: ({})
    // Workspace id -> workspace, for every one mentioned so far.
    property var workspaces: ({})
    // Display id -> its workspaces, by number, empty ones included.
    property var workspaceLists: ({})
    // True once the window counts have arrived.
    property bool ready: false
    // The focused window as OmniWM gave it ({id, desk, x, y, width, height},
    // Cocoa coordinates), or null: none, floating in the scratchpad, fullscreen
    // or on a desk that is not showing.
    property var focusRaw: null
    // Top edge of the primary display, to turn Cocoa's y (up) into Qt's (down).
    property real cocoaTop: 0

    // The same in Qt's coordinates, to place beside a screen's x, y.
    readonly property var focusWindow: focusRaw ? ({
            id: focusRaw.id,
            number: windowNumber(focusRaw.id),
            desk: focusRaw.desk,
            x: focusRaw.x,
            y: cocoaTop - (focusRaw.y + focusRaw.height),
            width: focusRaw.width,
            height: focusRaw.height
        }) : null

    // The CGWindowID in an OmniWM window id ("ow_" and, base64url, "uuid:pid:number"), or 0.
    function windowNumber(id: string): int {
        if (!id.startsWith("ow_"))
            return 0;
        let b = id.slice(3).replace(/-/g, "+").replace(/_/g, "/");
        while (b.length % 4)
            b += "=";
        const n = parseInt(Qt.atob(b).split(":").pop());
        return isNaN(n) ? 0 : n;
    }

    function displayOf(screen): var {
        if (!screen)
            return null;
        return displays.find(d => d.x === screen.x && d.y === screen.y && d.width === screen.width && d.height === screen.height)
        // Geometry can disagree for a moment while displays are rearranged.
        ?? displays.find(d => d.name === screen.name) ?? null;
    }

    // The Quickshell screen with keyboard focus, or null if OmniWM has not said
    // or its display matches no screen (yet).
    function focusedScreen(): var {
        if (!focusedDisplay)
            return null;
        return Quickshell.screens.find(s => displayOf(s)?.id === focusedDisplay) ?? null;
    }

    function workspaceOn(screen): var {
        const display = displayOf(screen);
        return display ? (shown[display.id] ?? null) : null;
    }

    function workspacesOn(screen): var {
        const display = displayOf(screen);
        return display ? (workspaceLists[display.id] ?? []) : [];
    }

    function windowsOn(workspace): int {
        return workspace ? (windowCounts[workspace.id] ?? 0) : 0;
    }

    // Switch to a workspace, on whichever display it is.
    function focus(workspace): void {
        if (workspace?.rawName)
            Quickshell.execDetached([omniwmctl, "workspace", "focus-name", workspace.rawName]);
    }

    // Focus one window by its OmniWM id (`ow_…`), switching to its workspace
    // and display as needed.
    function focusById(id: string): void {
        if (id)
            Quickshell.execDetached([omniwmctl, "window", "focus", id]);
    }

    // A label for a workspace: its name, else its number.
    function label(workspace): string {
        return workspace ? (workspace.displayName || workspace.rawName || String(workspace.number)) : "";
    }

    function remember(list): void {
        let next = null;
        for (const workspace of list) {
            if (!workspace?.id || JSON.stringify(workspaces[workspace.id]) === JSON.stringify(workspace))
                continue;
            next = next ?? Object.assign({}, workspaces);
            next[workspace.id] = workspace;
        }
        if (next)
            workspaces = next;
    }

    // Take the focused window from a list of windows. True if it moved.
    function setFocus(windows): bool {
        const f = windows.find(w => w.isFocused && w.isVisible && !w.isScratchpad && !w.isFullscreen && w.frame);
        const raw = f ? {
            id: f.id,
            desk: f.workspace?.id ?? "",
            x: f.frame.x,
            y: f.frame.y,
            width: f.frame.width,
            height: f.frame.height
        } : null;
        if (JSON.stringify(raw) === JSON.stringify(focusRaw))
            return false;
        focusRaw = raw;
        return true;
    }

    // OmniWM slides windows into place after a focus change and says nothing
    // when they arrive, so the frame in the event is only where the slide
    // began. Ask again until it has stopped moving.
    Timer {
        id: settle
        property int quiet: 0
        property int ticks: 0
        interval: 120
        repeat: true
        onRunningChanged: if (running) {
            quiet = 0;
            ticks = 0;
        }
        onTriggered: {
            if (++ticks > 25 || quiet >= 3)
                stop();
            else if (!ask.running)
                ask.running = true;
        }
    }

    // Resizing, from OmniWM or by hand, sends no event at all, so while a
    // window has focus its frame is asked for now and then.
    Timer {
        interval: 400
        running: root.focusRaw !== null && !settle.running
        repeat: true
        onTriggered: if (!ask.running)
            ask.running = true
    }

    Process {
        id: ask
        command: [root.omniwmctl, "query", "windows", "--focused", "--fields", "id,frame,workspace,is-visible,is-scratchpad,is-fullscreen", "--format", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const windows = JSON.parse(text)?.result?.payload?.windows ?? [];
                    // The query's one window is the focused one.
                    for (const w of windows)
                        w.isFocused = true;
                    settle.quiet = root.setFocus(windows) ? 0 : settle.quiet + 1;
                } catch (e) {}
            }
        }
    }

    function handle(message): void {
        const payload = message?.result?.payload;
        if (message?.kind !== "event" || !payload)
            return;

        switch (message.channel) {
        case "windows-changed":
            {
                const counts = {};
                const apps = {};
                const names = {};
                for (const window of payload.windows ?? []) {
                    const real = String(window.app?.name ?? window.appName ?? "");
                    const app = real.toLowerCase();
                    if (app && !window.isScratchpad) {
                        apps[app] = (apps[app] ?? 0) + 1;
                        names[app] = real;
                    }
                    if (window.isScratchpad || !window.workspace)
                        continue;
                    counts[window.workspace.id] = (counts[window.workspace.id] ?? 0) + 1;
                }
                remember((payload.windows ?? []).map(window => window.workspace));
                // It also fires for focus and frame changes; leave the bindings
                // alone unless a count actually moved.
                if (!ready || JSON.stringify(counts) !== JSON.stringify(windowCounts))
                    windowCounts = counts;
                if (JSON.stringify(names) !== JSON.stringify(appNames))
                    appNames = names;
                if (JSON.stringify(apps) !== JSON.stringify(appCounts))
                    appCounts = apps;
                if (setFocus(payload.windows ?? []))
                    settle.restart();
                ready = true;
                break;
            }
        case "active-workspace":
            if (payload.workspace) {
                remember([payload.workspace]);
                focused = payload.workspace;
                if (payload.display?.id && payload.display.id !== focusedDisplay)
                    focusedDisplay = payload.display.id;
                if (payload.display?.id)
                    shown = Object.assign({}, shown, {
                        [payload.display.id]: payload.workspace
                    });
            }
            break;
        case "workspace-bar":
            {
                // Each workspace as the others are kept, plus how many apps
                // it has windows from: no windows, no titles.
                const next = {};
                for (const monitor of payload.monitors ?? []) {
                    next[monitor.id] = (monitor.workspaces ?? []).map(w => ({
                                id: w.id,
                                number: w.number,
                                displayName: w.displayName,
                                rawName: w.rawName,
                                // Its windows come grouped by app; count apps
                                // by bundle id, in case one appears twice.
                                apps: new Set((w.windows ?? []).map(a => a.bundleId || a.appName)).size
                            })).sort((a, b) => a.number - b.number);
                }
                // It fires for window changes too; rebind only if a list moved.
                if (JSON.stringify(next) !== JSON.stringify(workspaceLists)) {
                    workspaceLists = next;
                    remember([].concat(...Object.values(next)));
                }
                break;
            }
        case "layout-changed":
        case "focus":
            // Windows resized, moved or refocused: they may still be sliding to
            // their new frames, so keep asking where the focused one is.
            settle.restart();
            break;
        case "display-changed":
            {
                const next = {};
                const list = payload.displays ?? [];
                // OmniWM gives Cocoa frames: origin at the primary display's
                // bottom left, y up. The primary is the one at the origin.
                const primary = list.find(d => d.frame?.x === 0 && d.frame?.y === 0) ?? list[0];
                const top = primary ? primary.frame.y + primary.frame.height : 0;
                cocoaTop = top;
                const nextDisplays = list.map(d => ({
                            id: d.id,
                            name: d.name,
                            uuid: d.uuid ?? "",
                            x: d.frame.x,
                            y: top - (d.frame.y + d.frame.height),
                            width: d.frame.width,
                            height: d.frame.height
                        }));
                displays = nextDisplays;
                // menuBarHeight is 0 when the bar auto-hides; the Cocoa-to-Qt
                // flip means the visibleFrame bottom becomes our top inset and
                // its top becomes our bottom inset.
                const nextInsets = {};
                for (let i = 0; i < list.length; i++) {
                    const d = list[i];
                    const f = d.frame, v = d.visibleFrame ?? f;
                    const qt = nextDisplays[i];
                    const key = `${qt.x},${qt.y},${qt.width},${qt.height}`;
                    const topInset = Math.max(d.menuBarHeight ?? 0, (f.y + f.height) - (v.y + v.height));
                    nextInsets[key] = {
                        top: topInset,
                        bottom: v.y - f.y,
                        left: v.x - f.x,
                        right: (f.x + f.width) - (v.x + v.width)
                    };
                }
                insets = nextInsets;
                const nextGaps = {};
                for (let i = 0; i < list.length; i++) {
                    const d = list[i];
                    const qt = nextDisplays[i];
                    const key = `${qt.x},${qt.y},${qt.width},${qt.height}`;
                    nextGaps[key] = {
                        top: d.outerGapTop ?? 0,
                        bottom: d.outerGapBottom ?? 0,
                        left: d.outerGapLeft ?? 0,
                        right: d.outerGapRight ?? 0
                    };
                }
                outerGaps = nextGaps;
                for (const display of list) {
                    if (display.activeWorkspace)
                        next[display.id] = display.activeWorkspace;
                }
                remember(Object.values(next));
                shown = next;
                break;
            }
        }
    }

    // A shell that was SIGKILLed (or crashed) could not stop its subscriber,
    // which lives on under launchd (parent 1). Clear those before subscribing;
    // SIGKILL, because omniwmctl --reconnect rides out a SIGTERM.
    Process {
        running: true
        command: ["/usr/bin/pkill", "-KILL", "-P", "1", "-f", "omniwmctl subscribe"]
        onExited: watch.running = true
    }

    Process {
        id: watch
        // --reconnect rides out OmniWM restarting; each channel's first event
        // is its current state, so there is no separate query.
        command: [root.omniwmctl, "subscribe", "windows-changed,active-workspace,workspace-bar,display-changed,layout-changed,focus", "--reconnect", "--format", "ndjson"]

        stdout: SplitParser {
            onRead: line => {
                try {
                    root.handle(JSON.parse(line));
                } catch (e) {}
            }
        }

        // If omniwmctl itself goes away, start it again.
        onExited: restart.start()
    }

    // `omniwmctl query windows` for processes that device-level allowlisting
    // stops running it (pi's qs-notify extension) but lets the shell. The
    // JSON goes to `out`, written whole (empty if the query failed); the
    // caller waits for it.
    //   qs -c desk ipc call omniwm windows focused|window:<id>|bundle:<id> <out>
    IpcHandler {
        target: "omniwm"
        function windows(selector: string, out: string): void {
            const [kind, value] = [selector.split(":")[0], selector.slice(selector.indexOf(":") + 1)];
            const args = kind === "focused" ? ["--focused"] : kind === "window" && value ? ["--window", value] : kind === "bundle" && value ? ["--bundle-id", value] : null;
            if (!args || !out.startsWith("/"))
                return;
            windowQuery.createObject(root, {
                command: [root.omniwmctl, "query", "windows", ...args, "--fields", "id,pid,app,title", "--format", "json"],
                out
            });
        }
    }

    Component {
        id: windowQuery
        Process {
            id: job
            property string out
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    result.setText(text);
                    Qt.callLater(job.destroy);
                }
            }
            property FileView result: FileView {
                path: job.out
                preload: false
                atomicWrites: true
                blockWrites: true
            }
        }
    }

    Timer {
        id: restart
        interval: 2000
        onTriggered: watch.running = true
    }
}
