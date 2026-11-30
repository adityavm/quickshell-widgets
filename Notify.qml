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
// by comparing the live quickshell pid against one cached in statePath. Set
// `announceOnLoad: false` from a parent to opt out.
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

    // One-shot: tell started from updated by pid, then announce.
    Process {
        id: detect
        running: root.announceOnLoad
        command: ["/bin/sh", "-c",
            'pid=$(pgrep -xn quickshell); ' +
            'prev=$(cat "$1" 2>/dev/null); ' +
            'mkdir -p "$(dirname "$1")"; ' +
            'printf "%s" "$pid" > "$1"; ' +
            '[ -n "$pid" ] && [ "$pid" = "$prev" ] && echo updated || echo started',
            "sh", Quickshell.statePath("notify.pid")]
        stdout: StdioCollector {
            onStreamFinished: {
                const reason = text.trim();
                if (reason !== "started" && reason !== "updated")
                    return;
                root.send("Quickshell", reason === "updated" ? "Config reloaded" : "Config loaded");
                root.loaded(reason);
            }
        }
    }
}
