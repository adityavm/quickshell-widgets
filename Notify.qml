pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// In-shell notification bus. Any widget can call
//
//     Notify.send("title", "body")        // optional 3rd arg: subtitle
//
// to drop a banner into the top-right stack (see Notifications.qml). On load
// the singleton also announces itself once with either "started" (fresh
// quickshell) or "updated" (same pid as last time, i.e. a QML hot-reload),
// by comparing Quickshell.processId against one cached in statePath via a
// FileView. Set `announceOnLoad: false` from a parent to opt out.
Singleton {
    id: root

    // How long a banner stays before it fades out, in seconds.
    property int displaySeconds: 5
    // Hard cap on the stack: older ones drop off the top if the queue outruns
    // the dismiss timer.
    property int maxVisible: 6
    property bool announceOnLoad: true

    // The live stack, newest last. Notifications.qml binds to this.
    readonly property alias model: items
    // Emitted whenever send() dispatches — handy for logging.
    signal sent(string title, string body, string subtitle)
    // Emitted once, after the load-reason check, with "started" or "updated".
    signal loaded(string reason)

    ListModel {
        id: items
    }

    // CLI bridge:
    //   qs ipc call notify send "title" "body" "subtitle"
    //   qs ipc call notify clear
    // Pick the config with `-p ~/.config/quickshell/desk` or similar if
    // several quickshells are running.
    IpcHandler {
        target: "notify"
        function send(title: string, body: string, subtitle: string): void {
            root.send(title, body, subtitle);
        }
        function clear(): void {
            items.clear();
        }
    }
    property int _seq: 0

    // No type annotations: typed `string` coerces missing args to the literal
    // "undefined" before a default can run.
    function send(title, body, subtitle) {
        const t = title == null ? "" : String(title);
        const b = body == null ? "" : String(body);
        const s = subtitle == null ? "" : String(subtitle);
        // Newest at the top; older cards slide down.
        items.insert(0, { nid: ++root._seq, title: t, body: b, subtitle: s });
        while (items.count > root.maxVisible)
            items.remove(items.count - 1);
        root.sent(t, b, s);
    }

    function dismiss(nid) {
        for (let i = 0; i < items.count; i++) {
            if (items.get(i).nid === nid) {
                items.remove(i);
                return;
            }
        }
    }

    // One-shot: tell started from updated by pid, then announce. The pid
    // comes from QML (Quickshell.processId), not pgrep, because a Process
    // spawned by Quickshell on macOS gets a sanitised env in which `pgrep`
    // silently returns empty — the old shell dance always classified as
    // "started" and often wrote an empty pid file.
    FileView {
        id: pidFile
        path: Quickshell.statePath("notify.pid")
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        // Missing on first run; swallow that so the load still announces.
        onLoadFailed: function (error) { announce(""); }
        onLoaded: announce(text().trim())

        function announce(prev) {
            if (!root.announceOnLoad)
                return;
            const pid = String(Quickshell.processId);
            const reason = (prev && prev === pid) ? "updated" : "started";
            setText(pid);
            root.send("Quickshell", reason === "updated" ? "Config reloaded" : "Config loaded");
            root.loaded(reason);
        }
    }
}
