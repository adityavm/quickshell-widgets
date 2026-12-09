pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Today's meetings, merged from two sources:
//
//   Outlook: $HOME/Library/Group Containers/UBF8T346G9.Office/Library/
//            Application Support/Calendar Widget/store.json — the Outlook
//            macOS Calendar Widget's own store, kept in sync while Outlook
//            is running. Same source the teams_meetings Übersicht widget
//            reads; its timestamps are Mac absolute-time (seconds since
//            2001-01-01 UTC).
//
//   iCal:    `icalBuddy eventsToday` — macOS Calendar via EventKit. First
//            run pops a permission prompt on quickshell; grant it under
//            System Settings → Privacy → Calendar.
//
// Each event is {start, end: ms since unix epoch, subject, source}. `events`
// is the merged list for today, sorted by start.
Singleton {
    id: root

    property var outlook: []
    property var ical: []
    property var events: []

    // Outlook-specific health, for a badge that mirrors teams_meetings.jsx.
    property bool outlookAbsent: false
    property string outlookError: ""
    // Unix ms of the store.json's mtime; 0 when unknown.
    property real outlookMTime: 0
    // How old (minutes) the store may be before we call it stale.
    property real outlookStaleAfter: 24 * 60

    // Ticking "now" so staleness and "minutes to next meeting" bindings update.
    property real now: Date.now()
    readonly property real outlookAgeMin: outlookMTime > 0 ? (now - outlookMTime) / 60000 : -1
    readonly property bool outlookStale: outlookAgeMin >= 0 && outlookAgeMin > outlookStaleAfter

    // The next upcoming event today (ms) across the merged list, and whether
    // we're inside one. Named `outlook*` for the badge's historical reasons,
    // but now reflects Outlook + iCal so the widget still works when the
    // Outlook store is missing (e.g. Outlook not running).
    readonly property real outlookNextStart: {
        for (const e of events) {
            if (e.start > now && e.start <= endOfToday())
                return e.start;
        }
        return 0;
    }
    readonly property bool outlookInMeeting: outlookCurrentEnd > 0
    // Minutes (rounded up) to the next meeting, -1 if none is left today.
    readonly property int outlookMinsToNext: outlookNextStart > 0 ? Math.ceil((outlookNextStart - now) / 60000) : -1
    // Not in a meeting and the next one starts within `upNextMins`: the badge
    // moves into the notch (NotchMeeting) on a notched display.
    property int upNextMins: 15
    readonly property bool upNext: !outlookInMeeting && outlookMinsToNext >= 0 && outlookMinsToNext <= upNextMins
    // End time (ms) of the meeting currently in progress, 0 if none. If
    // several overlap, pick the one that ends soonest — that's the next
    // deadline the user actually cares about.
    readonly property real outlookCurrentEnd: {
        let soonest = 0;
        for (const e of events) {
            if (e.start <= now && e.end > now) {
                if (soonest === 0 || e.end < soonest)
                    soonest = e.end;
            }
        }
        return soonest;
    }
    readonly property real outlookMinsLeft: outlookCurrentEnd > 0 ? Math.max(0, Math.ceil((outlookCurrentEnd - now) / 60000)) : -1
    readonly property int outlookUpcomingCount: {
        const end = endOfToday();
        let n = 0;
        for (const e of events) {
            if (e.start > now && e.start <= end)
                n += 1;
        }
        return n;
    }

    function endOfToday(): real {
        const d = new Date();
        d.setHours(23, 59, 59, 999);
        return d.getTime();
    }

    readonly property string home: Quickshell.env("HOME")
    readonly property string store: home + "/Library/Group Containers/UBF8T346G9.Office/Library/Application Support/Calendar Widget/store.json"
    // NSDate reference date (2001-01-01 UTC), as unix seconds.
    readonly property real macEpoch: Date.UTC(2001, 0, 1) / 1000

    function recompute() {
        const dayEnd = (() => {
                const d = new Date();
                d.setHours(23, 59, 59, 999);
                return d.getTime();
            })();
        const dayStart = (() => {
                const d = new Date();
                d.setHours(0, 0, 0, 0);
                return d.getTime();
            })();
        const seen = {};
        const out = [];
        // Qualify with root.: an unqualified name can resolve to an object id
        // instead of the property (it used to pick up the icalBuddy Process).
        for (const e of [].concat(root.outlook, root.ical)) {
            if (!e || typeof e.start !== "number" || e.start < dayStart || e.start > dayEnd)
                continue;
            // Collapse the Outlook and iCal copies of the same meeting.
            const key = Math.round(e.start / 60000) + "/" + (e.subject || "").toLowerCase().trim();
            if (seen[key])
                continue;
            const copy = Object.assign({}, e);
            seen[key] = copy;
            out.push(copy);
        }
        out.sort((a, b) => a.start - b.start);
        root.events = out;
    }

    FileView {
        path: root.store
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                const list = data.dayToAppointments || [];
                const out = [];
                // dayToAppointments is a flat [dayTs, appts[], ...] pairs.
                for (let i = 1; i < list.length; i += 2) {
                    for (const a of list[i] || []) {
                        if (!a || a.isCancelled || a.isAllDay)
                            continue;
                        // Response 4 = declined.
                        if (a.responseStatus === 4)
                            continue;
                        if (typeof a.startTime !== "number")
                            continue;
                        out.push({
                            start: (a.startTime + root.macEpoch) * 1000,
                            end: (typeof a.endTime === "number" ? a.endTime + root.macEpoch : a.startTime + root.macEpoch + 3600) * 1000,
                            subject: ((a.subject || "") + "").trim() || "(no title)",
                            source: "outlook"
                        });
                    }
                }
                out.sort((a, b) => a.start - b.start);
                root.outlook = out;
                root.outlookError = "";
                root.outlookAbsent = false;
                root.recompute();
            } catch (e) {
                console.warn("MeetingsBackend: outlook store parse failed:", e);
                root.outlookError = String(e && e.message || e);
            }
        }
        onLoadFailed: root.outlookAbsent = true
    }

    // Keep `now` ticking so staleness / countdown update once a minute.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    // Store-file mtime, refreshed every minute so we can tell if Outlook has
    // stopped syncing. `stat -f %m` on macOS prints the mtime in seconds.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: stat.running = true
    }

    Process {
        id: stat
        command: ["/usr/bin/stat", "-f", "%m", root.store]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseFloat(text);
                if (isFinite(n)) {
                    root.outlookMTime = n * 1000;
                    root.outlookAbsent = false;
                } else {
                    root.outlookAbsent = true;
                }
            }
        }
    }

    // icalBuddy polling. One minute is plenty: it's quick to run and events
    // rarely change intra-minute.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: icalProc.running = true
    }

    Process {
        id: icalProc
        // -b "" no bullet, -nc no calendar name, -npn no property names,
        // -iep title,datetime,notes,url so we can pull the Teams meeting URL
        // out of each event's body. Non-indented lines start a new event; the
        // following indented lines are its properties.
        command: ["/opt/homebrew/bin/icalBuddy", "-b", "", "-nc", "-npn", "-ea", "-eed", "-iep", "title,datetime,notes,url", "eventsToday"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const out = [];
                    const lines = text.split("\n");
                    const today = new Date();
                    // 24-hour ("14:00") or 12-hour ("2:00 PM"), with an
                    // optional "- end" in the same format.
                    const timeRe = /(\d{1,2}):(\d{2})\s*([AaPp][Mm])?(?:\s*-\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])?)?/;
                    const hour24 = (h, ap) => {
                        h = parseInt(h, 10);
                        if (!ap)
                            return h;
                        const pm = /p/i.test(ap);
                        return (h % 12) + (pm ? 12 : 0);
                    };

                    // Group into events: a non-indented non-blank line is a
                    // title, every following indented line belongs to it.
                    const groups = [];
                    let cur = null;
                    for (const raw of lines) {
                        if (!raw.trim()) {
                            cur = null;
                            continue;
                        }
                        if (/^\s/.test(raw)) {
                            if (cur)
                                cur.body.push(raw);
                        } else {
                            cur = { title: raw.trim(), body: [] };
                            groups.push(cur);
                        }
                    }

                    for (const g of groups) {
                        let tm = null;
                        for (const b of g.body) {
                            const m = b.match(timeRe);
                            if (m) {
                                tm = m;
                                break;
                            }
                        }
                        if (!tm)
                            continue;
                        const start = new Date(today.getFullYear(), today.getMonth(), today.getDate(), hour24(tm[1], tm[3]), parseInt(tm[2], 10), 0, 0);
                        const end = tm[4] !== undefined ? new Date(today.getFullYear(), today.getMonth(), today.getDate(), hour24(tm[4], tm[6] || tm[3]), parseInt(tm[5], 10), 0, 0) : new Date(start.getTime() + 3600 * 1000);
                        out.push({
                            start: start.getTime(),
                            end: end.getTime(),
                            subject: g.title,
                            source: "ical"
                        });
                    }
                    root.ical = out;
                    root.recompute();
                } catch (e) {
                    console.warn("MeetingsBackend: icalBuddy parse failed:", e);
                }
            }
        }
    }
}
