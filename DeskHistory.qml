pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// When each workspace last had windows, so an empty one can say whether it
// was used today. Keyed by OmniWM's raw workspace name, which survives
// OmniWM restarting.
//
// Written only when a workspace empties (that is the moment its "last used"
// is settled), not on every window event; kept in Quickshell's state dir.
Singleton {
    id: root

    // rawName -> ms since epoch of the last time it had windows.
    property var lastUsed: ({})
    // Workspace id -> rawName, for those that had windows at the last count.
    property var occupied: ({})

    function lastUsedOf(workspace): real {
        return workspace ? (lastUsed[workspace.rawName] ?? 0) : 0;
    }

    function usedToday(workspace): bool {
        const when = lastUsedOf(workspace);
        return when > 0 && new Date(when).toDateString() === new Date().toDateString();
    }

    function record(): void {
        if (!OmniWM.ready)
            return;

        const now = Date.now();
        const nextUsed = Object.assign({}, lastUsed);
        const nextOccupied = {};
        let emptied = false;

        // Occupied now: in use as of this moment.
        for (const id in OmniWM.windowCounts) {
            const name = OmniWM.workspaces[id]?.rawName;
            if (name === undefined)
                continue;
            nextOccupied[id] = name;
            nextUsed[name] = now;
        }

        // Occupied before, empty now: its last use was just now, and that is
        // the one moment worth writing down.
        for (const id in occupied) {
            if (nextOccupied[id] === undefined) {
                nextUsed[occupied[id]] = now;
                emptied = true;
            }
        }

        occupied = nextOccupied;
        lastUsed = nextUsed;
        if (emptied)
            store.setText(JSON.stringify(lastUsed));
    }

    Connections {
        target: OmniWM
        function onWindowCountsChanged() {
            root.record();
        }
        function onWorkspacesChanged() {
            root.record();
        }
    }

    FileView {
        id: store
        path: Quickshell.statePath("desk-history.json")
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                root.lastUsed = Object.assign(JSON.parse(text()) || {}, root.lastUsed);
            } catch (e) {}
        }
    }
}
