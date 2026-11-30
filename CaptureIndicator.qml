pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Tracks macOS's camera / screen-recording state, so widgets can get out of
// the way of the green/purple menu-bar dot in the top-right corner.
//
// Approach (cheapest that works, option 1 from the plan):
//   - Camera: `ioreg -r -c AppleH13CamIn` exposes `FrontCameraStreaming = Yes`
//     while the built-in camera is in use. The class name is Apple-Silicon
//     specific; external UVC cameras aren't covered yet.
//   - Screen recording: `pgrep -x screencapture` catches macOS's built-in
//     screenshot/record tool (cmd-shift-5). Third-party recorders (Loom,
//     QuickTime screen record, OBS, Zoom share) aren't caught; if we start
//     caring about those we'll swap in a `log stream` watcher (option 2).
//
// One `sh` subprocess every pollInterval ms — nothing running in between.
Singleton {
    id: root

    property bool cameraOn: false
    property bool screenRecordingOn: false
    readonly property bool anyOn: cameraOn || screenRecordingOn

    property int pollInterval: 3000

    Timer {
        interval: root.pollInterval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }

    Process {
        id: poll
        command: ["/bin/sh", "-c",
            // Prints two flags, "<cam> <rec>", each 0 or 1.
            "cam=0; ioreg -r -c AppleH13CamIn 2>/dev/null | grep -q 'FrontCameraStreaming\" = Yes' && cam=1; " +
            "rec=0; pgrep -x screencapture >/dev/null 2>&1 && rec=1; " +
            "echo \"$cam $rec\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                if (parts.length !== 2)
                    return;
                root.cameraOn = parts[0] === "1";
                root.screenRecordingOn = parts[1] === "1";
            }
        }
    }
}
