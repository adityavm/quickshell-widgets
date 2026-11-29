pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The last 3 distinct tasks touched by `tt`. `tt log -l N` output lines look
// like:
//
//   ● #230 30/11/2026 09:18–now  1m   pi-widgets — empty desk: meetings...
//     #229 27/11/2026 10:00–now 71h   btl-catalogue — flow charts...
//
// so the task is the token right before the em-dash, and the note is the rest.
// We walk newest→oldest and pick the first three distinct task names.
Singleton {
    id: root

    // [{ task, note }], newest first.
    property var tasks: []

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: log.running = true
    }

    Process {
        id: log
        command: ["/usr/local/bin/tt", "log", "-l", "100"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const seen = {};
                const out = [];
                for (const line of lines) {
                    const dash = line.indexOf("—");
                    if (dash < 0)
                        continue;
                    const before = line.substring(0, dash).trim();
                    const parts = before.split(/\s+/);
                    if (parts.length < 2)
                        continue;
                    const task = parts[parts.length - 1];
                    if (!/^[a-z0-9]/i.test(task))
                        continue;
                    if (seen[task])
                        continue;
                    seen[task] = true;
                    const note = line.substring(dash + 1).trim();
                    out.push({
                        task: task,
                        note: note
                    });
                    if (out.length >= 3)
                        break;
                }
                root.tasks = out;
            }
        }
    }
}
