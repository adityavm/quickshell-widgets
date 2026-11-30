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

    // The next upcoming Outlook event today (ms), and whether we're inside one.
    readonly property real outlookNextStart: {
        for (const e of outlook) {
            if (e.start > now && e.start <= endOfToday())
                return e.start;
        }
        return 0;
    }
    readonly property bool outlookInMeeting: {
        for (const e of outlook) {
            if (e.start <= now && e.end > now)
                return true;
        }
        return false;
    }
    readonly property int outlookUpcomingCount: {
        const end = endOfToday();
        let n = 0;
        for (const e of outlook) {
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
        for (const e of [].concat(outlook, ical)) {
            if (!e || e.start < dayStart || e.start > dayEnd)
                continue;
            // Collapse the Outlook and iCal copies of the same meeting.
            const key = Math.round(e.start / 60000) + "/" + (e.subject || "").toLowerCase().trim();
            if (seen[key]) {
                // Fold in a join URL from the duplicate if the kept copy lacks one.
                if (!seen[key].joinUrl && e.joinUrl)
                    seen[key].joinUrl = e.joinUrl;
                continue;
            }
            const copy = Object.assign({}, e);
            seen[key] = copy;
            out.push(copy);
        }
        out.sort((a, b) => a.start - b.start);
        root.events = out;
    }

    // The Teams meeting URL that can be joined right now: the current event's
    // if we're in one, else the next upcoming today's. Empty when none.
    readonly property string joinableUrl: {
        for (const e of events) {
            if (e.start <= now && e.end > now && e.joinUrl)
                return e.joinUrl;
        }
        for (const e of events) {
            if (e.start > now && e.joinUrl)
                return e.joinUrl;
        }
        return "";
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
                console.warn("Meetings: outlook store parse failed:", e);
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
        onTriggered: ical.running = true
    }

    Process {
        id: ical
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
                    const timeRe = /(\d{1,2}):(\d{2})(?:\s*-\s*(\d{1,2}):(\d{2}))?/;
                    const joinRe = /https:\/\/(?:teams\.microsoft\.com\/l\/meetup-join\/[^\s>\])"']+|teams\.live\.com\/meet\/[^\s>\])"']+)/i;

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
                        const start = new Date(today.getFullYear(), today.getMonth(), today.getDate(), parseInt(tm[1], 10), parseInt(tm[2], 10), 0, 0);
                        const end = tm[3] !== undefined ? new Date(today.getFullYear(), today.getMonth(), today.getDate(), parseInt(tm[3], 10), parseInt(tm[4], 10), 0, 0) : new Date(start.getTime() + 3600 * 1000);
                        const joinMatch = g.body.join("\n").match(joinRe);
                        out.push({
                            start: start.getTime(),
                            end: end.getTime(),
                            subject: g.title,
                            source: "ical",
                            joinUrl: joinMatch ? joinMatch[0] : ""
                        });
                    }
                    root.ical = out;
                    root.recompute();
                } catch (e) {
                    console.warn("Meetings: icalBuddy parse failed:", e);
                }
            }
        }
    }
}
