pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// How light each display's wallpaper is, place by place, for things drawn over
// it that need to stand out (the focus ring's dots). wallpaper-luma.sh reads
// the wallpaper windows' own pixels into a coarse greyscale map per display:
// once an hour, and whenever macOS switches between light and dark or the
// displays change.
Singleton {
    id: root

    readonly property int cols: 64
    readonly property int rows: 40

    // "x,y,w,h" (as Screens.key) -> {url, grid}: the map as an image, and as a
    // list of brightnesses 0 (black) to 1 (white), row by row.
    property var maps: ({})

    // The map as an image for a screen, or "" before the first reading.
    function imageOf(screen): string {
        return maps[Screens.key(screen)]?.url ?? "";
    }

    // Brightness behind a point (global coordinates), or null before the first reading.
    function lumaAt(screen, x: real, y: real): var {
        const grid = maps[Screens.key(screen)]?.grid;
        if (!grid)
            return null;
        const c = Math.max(0, Math.min(cols - 1, Math.floor((x - screen.x) / screen.width * cols)));
        const r = Math.max(0, Math.min(rows - 1, Math.floor((y - screen.y) / screen.height * rows)));
        return grid[r * cols + c];
    }

    function refresh(): void {
        if (!reader.running) {
            reader.command = [Quickshell.shellPath("wallpaper-luma.sh"), String(Date.now())];
            reader.running = true;
        }
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    // The wallpaper fades to its other look over a moment: read it once it has.
    Timer {
        id: later
        interval: 2500
        onTriggered: root.refresh()
    }

    Connections {
        target: Theme
        function onDarkChanged() {
            later.restart();
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            later.restart();
        }
    }

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {};
                for (const line of text.split("\n")) {
                    const parts = line.trim().split(" ");
                    if (parts.length !== 3 || parts[2].length !== root.cols * root.rows * 2)
                        continue;
                    const grid = new Array(root.cols * root.rows);
                    for (let i = 0; i < grid.length; i++)
                        grid[i] = parseInt(parts[2].substr(i * 2, 2), 16) / 255;
                    next[parts[0]] = {
                        url: "file://" + parts[1],
                        grid: grid
                    };
                }
                if (Object.keys(next).length > 0)
                    root.maps = next;
            }
        }
    }
}
