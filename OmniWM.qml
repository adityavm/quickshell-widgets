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
    // The displays, each {id, name, x, y, width, height} in Qt's coordinates
    // (top left of the primary display, y down) to compare with a screen's.
    property var displays: []
    // Workspace id -> its windows, scratchpad windows left out.
    property var windowCounts: ({})
    // Lower-cased app name -> how many windows it has, on any workspace.
    property var appCounts: ({})
    // Workspace id -> workspace, for every one mentioned so far.
    property var workspaces: ({})
    // Display id -> its workspaces, by number, empty ones included.
    property var workspaceLists: ({})
    // True once the window counts have arrived.
    property bool ready: false

    function displayOf(screen): var {
        if (!screen)
            return null;
        return displays.find(d => d.x === screen.x && d.y === screen.y && d.width === screen.width && d.height === screen.height)
        // Geometry can disagree for a moment while displays are rearranged.
        ?? displays.find(d => d.name === screen.name) ?? null;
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

    function handle(message): void {
        const payload = message?.result?.payload;
        if (message?.kind !== "event" || !payload)
            return;

        switch (message.channel) {
        case "windows-changed":
            {
                const counts = {};
                const apps = {};
                for (const window of payload.windows ?? []) {
                    const app = String(window.app?.name ?? window.appName ?? "").toLowerCase();
                    if (app && !window.isScratchpad)
                        apps[app] = (apps[app] ?? 0) + 1;
                    if (window.isScratchpad || !window.workspace)
                        continue;
                    counts[window.workspace.id] = (counts[window.workspace.id] ?? 0) + 1;
                }
                remember((payload.windows ?? []).map(window => window.workspace));
                // It also fires for focus and frame changes; leave the bindings
                // alone unless a count actually moved.
                if (!ready || JSON.stringify(counts) !== JSON.stringify(windowCounts))
                    windowCounts = counts;
                if (JSON.stringify(apps) !== JSON.stringify(appCounts))
                    appCounts = apps;
                ready = true;
                break;
            }
        case "active-workspace":
            if (payload.workspace) {
                remember([payload.workspace]);
                focused = payload.workspace;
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
        case "display-changed":
            {
                const next = {};
                const list = payload.displays ?? [];
                // OmniWM gives Cocoa frames: origin at the primary display's
                // bottom left, y up. The primary is the one at the origin.
                const primary = list.find(d => d.frame?.x === 0 && d.frame?.y === 0) ?? list[0];
                const top = primary ? primary.frame.y + primary.frame.height : 0;
                displays = list.map(d => ({
                            id: d.id,
                            name: d.name,
                            x: d.frame.x,
                            y: top - (d.frame.y + d.frame.height),
                            width: d.frame.width,
                            height: d.frame.height
                        }));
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
        command: [root.omniwmctl, "subscribe", "windows-changed,active-workspace,workspace-bar,display-changed", "--reconnect", "--format", "ndjson"]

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

    Timer {
        id: restart
        interval: 2000
        onTriggered: watch.running = true
    }
}
