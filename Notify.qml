pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// In-shell notification bus. Any widget can call
//
//     Notify.send("title", "body")
//     Notify.send("title", "body", { error: true, sticky: true })
//
// to drop a banner into the top-right stack (see Notifications.qml). On load
// the singleton also announces itself once with either "started" (fresh
// quickshell) or "updated" (same pid as last time, i.e. a QML hot-reload),
// by comparing Quickshell.processId against one cached in statePath via a
// FileView. Set `announceOnLoad: false` from a parent to opt out.
//
// Variants, combinable: `error` draws the card in the theme's love with white
// text; `sticky` skips the dismiss timer, so the card stays until clicked.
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
    signal sent(string title, string body)
    // Emitted once, after the load-reason check, with "started" or "updated".
    signal loaded(string reason)

    ListModel {
        id: items
    }

    // CLI bridge:
    //   qs ipc call notify send "title" "body"
    //   qs ipc call notify error "title" "body"
    //   qs ipc call notify sticky "title" "body"
    //   qs ipc call notify post "title" "body" "error sticky"
    //   qs ipc call notify clear
    // Pick the config with `-p ~/.config/quickshell/desk` or similar if
    // several quickshells are running.
    IpcHandler {
        target: "notify"
        function send(title: string, body: string): void {
            root.send(title, body);
        }
        function error(title: string, body: string): void {
            root.send(title, body, { error: true });
        }
        function sticky(title: string, body: string): void {
            root.send(title, body, { sticky: true });
        }
        // Any mix of variants, as words: "error", "sticky", "error sticky".
        function post(title: string, body: string, variants: string): void {
            const words = variants.split(/[\s,]+/);
            root.send(title, body, {
                error: words.includes("error"),
                sticky: words.includes("sticky")
            });
        }
        function clear(): void {
            items.clear();
        }
    }
    property int _seq: 0

    // No type annotations: typed `string` coerces missing args to the literal
    // "undefined" before a default can run.
    function send(title, body, options) {
        const t = title == null ? "" : String(title);
        const b = body == null ? "" : String(body);
        const o = options ?? {};
        // Newest at the top; older cards slide down.
        items.insert(0, {
            nid: ++root._seq,
            title: t,
            body: b,
            error: !!o.error,
            sticky: !!o.sticky
        });
        // Over the cap, drop the oldest card that would time out anyway;
        // sticky ones go only when nothing else is left to drop.
        while (items.count > root.maxVisible) {
            let drop = items.count - 1;
            while (drop > 0 && items.get(drop).sticky)
                drop--;
            items.remove(drop > 0 ? drop : items.count - 1);
        }
        root.sent(t, b);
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
