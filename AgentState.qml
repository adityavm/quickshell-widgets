pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The coding agents (pi, claude) running in Rex terminals, and what each is
// doing. Agents report their state to Rex (OSC 7501, Program Status) and Rex
// announces changes on each session's event stream; this follows
// the server's stream for sessions and one stream per session for its panes.
// Pushed on change, nothing polled.
//
// A pane counts while its status record comes from one of `apps` and the
// process that reported it is still the pane's foreground process: Rex keeps
// the record after the agent exits, back to the shell prompt.
//
// Each agent is put in one of four groups:
//   waiting   blocked on you (a permission or question) or stopped on an error
//   working   in a turn
//   finished  its turn just ended (working, then done or idle), for
//             `finishedMs`; Agents shows it green, fading to muted
//   idle      running but not working: done with its turn, or never started
Singleton {
    id: root

    // The programs that count as agents, as they name themselves to Rex.
    property var apps: ["pi", "claude", "claude-code"]

    // Rex's session ids, each followed by its own stream (below).
    property var sessions: []
    // Block id -> {session, state, app, owner}, and block id -> foreground pid.
    property var records: ({})
    property var foreground: ({})
    // Block id -> when its turn ended, while that is under finishedMs ago.
    property var finished: ({})
    // How long a finished agent stays in its own group: Agents' green hold
    // and fade together.
    property int finishedMs: 5000

    // The agents, each {block, session, app, state, owner, group}.
    readonly property var agents: {
        const out = [];
        for (const block in records) {
            const r = records[block];
            if (!apps.includes(r.app) || !r.owner || foreground[block] !== r.owner)
                continue;
            const group = groupOf(r.state);
            out.push(Object.assign({ block, group: group === "idle" && block in finished ? "finished" : group }, r));
        }
        return out;
    }
    readonly property int waiting: agents.filter(a => a.group === "waiting").length
    readonly property int working: agents.filter(a => a.group === "working").length
    readonly property int justFinished: agents.filter(a => a.group === "finished").length
    readonly property int idle: agents.filter(a => a.group === "idle").length
    readonly property int count: agents.length

    function groupOf(state: string): string {
        if (state === "blocked" || state === "error")
            return "waiting";
        if (state === "working")
            return "working";
        // idle, done, and anything newer the protocol adds.
        return "idle";
    }

    function without(map, key) {
        const next = Object.assign({}, map);
        delete next[key];
        return next;
    }

    function setRecord(block, r): void {
        const before = records[block];
        if (JSON.stringify(before) === JSON.stringify(r))
            return;
        // A turn that ends (not one that stops for you: that is waiting).
        if (before?.state === "working" && groupOf(r.state) === "idle") {
            finished = Object.assign({}, finished, { [block]: Date.now() });
            // If one is already counting down, its handler schedules the rest.
            if (!expire.running) {
                expire.interval = finishedMs;
                expire.start();
            }
        } else if (block in finished) {
            finished = without(finished, block);
        }
        records = Object.assign({}, records, { [block]: r });
    }

    // Ends the finished group of each agent whose turn ended finishedMs ago.
    // Runs only while one is in it, once per ending.
    Timer {
        id: expire
        onTriggered: {
            const now = Date.now();
            const next = {};
            let soonest = Infinity;
            for (const block in root.finished) {
                const left = root.finished[block] + root.finishedMs - now;
                if (left > 20) {
                    next[block] = root.finished[block];
                    soonest = Math.min(soonest, left);
                }
            }
            root.finished = next;
            if (soonest !== Infinity) {
                interval = soonest;
                restart();
            } else {
                interval = root.finishedMs;
            }
        }
    }

    function setForeground(block, pid): void {
        if (foreground[block] !== pid)
            foreground = Object.assign({}, foreground, { [block]: pid });
    }

    function addSession(id): void {
        if (id && !sessions.includes(id))
            sessions = sessions.concat([id]);
    }

    function dropSession(id): void {
        sessions = sessions.filter(s => s !== id);
        const next = {};
        for (const block in records)
            if (records[block].session !== id)
                next[block] = records[block];
        if (Object.keys(next).length !== Object.keys(records).length)
            records = next;
    }

    // Rex's CLI, run directly: device-level allowlisting can stop it when a
    // script starts it.
    readonly property string rex: Quickshell.env("HOME") + "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
    // quickshell points XDG_RUNTIME_DIR at its own directory, where Rex would
    // then look for its socket; without it Rex finds its usual one.
    readonly property var rexEnv: ({
            XDG_RUNTIME_DIR: null
        })

    // Runs `rex --autostart=false <args>` (never starting a server just to
    // watch it) and calls done with its output parsed, or null if it failed.
    function call(args, done): void {
        rexCall.createObject(root, {
            command: [rex, "--autostart=false", ...args],
            done
        });
    }

    Component {
        id: rexCall
        Process {
            id: job
            property var done
            running: true
            environment: root.rexEnv
            stdout: StdioCollector {
                onStreamFinished: {
                    let out = null;
                    try {
                        out = JSON.parse(text);
                    } catch (e) {}
                    // done may touch a stream that has since gone.
                    try {
                        job.done(out);
                    } catch (e) {}
                    Qt.callLater(job.destroy);
                }
            }
        }
    }

    // A line from the server's stream: sessions coming and going.
    function handleServer(line): void {
        if (!line.includes('"session_'))
            return;
        const m = JSON.parse(line);
        if (m.type === "session_created")
            addSession(m.payload?.session?.session_id ?? m.payload?.session_id);
        else if (m.type === "session_destroyed")
            dropSession(m.payload?.session_id);
    }

    // A session's panes as they are now: each terminal block's status record
    // and foreground process. Calls done once all have answered.
    function snapshot(session, done): void {
        call(["api", "call", "-s", session, "session.list_blocks"], out => {
            const blocks = (out?.blocks ?? []).filter(b => b.creator_name === "com.superlogical.terminal").map(b => b.block_id);
            let pending = blocks.length * 2;
            if (!pending)
                return done();
            const answered = () => {
                if (--pending === 0)
                    done();
            };
            for (const b of blocks) {
                const method = name => ["api", "call", "-s", session, "block.method", JSON.stringify({
                        block_id: b,
                        method: name
                    })];
                call(method("program_status"), st => {
                    const r = (st?.records ?? []).find(r => (r.id ?? "") === "");
                    if (r)
                        setRecord(b, { session, state: r.state, app: r.effective_app ?? r.app ?? "", owner: r.owner?.pid ?? 0 });
                    answered();
                });
                call(method("process"), pr => {
                    if (pr)
                        setForeground(b, pr.foreground?.pid ?? 0);
                    answered();
                });
            }
        });
    }

    // A line from one session's stream. Most of what a session sends
    // (titles, cwd, output) is skipped unparsed.
    function handleSession(session, line): void {
        if (!/program_status_|process_changed|block_closed/.test(line))
            return;
        const m = JSON.parse(line);
        const e = m.payload?.event;
        if (e?.type === "block_closed") {
            records = without(records, e.payload?.block_id);
            foreground = without(foreground, e.payload?.block_id);
            return;
        }
        if (e?.type !== "block_event")
            return;
        const p = e.payload ?? {};
        // Only the root record: child records (id "build/test") are a
        // program's sub-tasks, not the program.
        if ((p.payload?.id ?? "") !== "")
            return;
        if (p.name === "program_status_changed") {
            const r = p.payload.record ?? {};
            setRecord(p.block_id, { session, state: r.state, app: r.effective_app ?? r.app ?? "", owner: r.owner?.pid ?? 0 });
        } else if (p.name === "program_status_removed") {
            records = without(records, p.block_id);
        } else if (p.name === "process_changed") {
            setForeground(p.block_id, p.payload?.foreground?.pid ?? 0);
        }
    }

    // Starting up: clear streams a SIGKILLed (or crashed) shell could not
    // stop, which live on under launchd until their next write fails (they
    // are the only `rex --autostart=false events` there), then list the
    // sessions and follow the server's stream.
    Process {
        id: cleanup
        running: true
        command: ["/usr/bin/pkill", "-P", "1", "-f", "--", "--autostart=false events"]
        onExited: root.call(["api", "call", "session.list"], out => {
            if (!out)
                return retry.start();
            for (const s of out.sessions ?? [])
                root.addSession(s.session_id);
            server.running = true;
        })
    }

    Process {
        id: server
        command: [root.rex, "--autostart=false", "events", "--json"]
        environment: root.rexEnv
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.handleServer(line);
                } catch (e) {}
            }
        }
        // The Rex server stopped or restarted (or is not up yet): forget what
        // it said and try again shortly, from a fresh snapshot.
        onExited: {
            root.sessions = [];
            root.records = {};
            root.foreground = {};
            retry.start();
        }
    }

    Timer {
        id: retry
        interval: 10000
        onTriggered: cleanup.running = true
    }

    // One stream per session, started once its snapshot is in; a session
    // that goes away takes its stream with it.
    Variants {
        model: root.sessions

        Process {
            id: stream
            required property string modelData
            command: [root.rex, "--autostart=false", "events", "-s", modelData, "--json"]
            environment: root.rexEnv
            Component.onCompleted: root.snapshot(modelData, () => stream.running = true)
            stdout: SplitParser {
                onRead: line => {
                    try {
                        root.handleSession(stream.modelData, line);
                    } catch (e) {}
                }
            }
        }
    }
}
