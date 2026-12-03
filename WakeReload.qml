import QtQuick
import Quickshell
import Quickshell.Io

// Reloads the whole shell when the Mac wakes from sleep, so every widget
// re-reads the appearance, the wallpaper and the displays. wake-watch.sh blocks
// on a macOS notification, so this costs nothing while the Mac is awake.
Scope {
    Process {
        running: true
        command: [Quickshell.shellPath("wake-watch.sh")]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "wake")
                    reloadDelay.restart();
            }
        }
    }

    // Give the displays and the wallpaper a moment to come back first.
    Timer {
        id: reloadDelay
        interval: 3000
        onTriggered: Quickshell.reload(true)
    }
}
