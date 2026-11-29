pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The current desktop wallpaper's average colour, keyed by screen name.
// Updated every minute, and on screen-change. Widgets can match their
// backdrops to it so they feel flush with the desktop.
Singleton {
    id: root

    // Default used until the probe returns.
    property color fallback: Theme.palette.bg
    // { "<screen name>": "#rrggbb" }
    property var byScreen: ({})

    function colorFor(screen): color {
        if (!screen)
            return fallback;
        const hex = byScreen[screen.name];
        return hex ? hex : fallback;
    }

    // Poll once a minute. Wallpapers rarely change; this is cheap enough.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { probe.running = true; }
    }

    // Screenshot a small patch of each screen (the one place the wallpaper
    // is reliably the colour the compositor is actually showing) and average
    // its pixels. Avoids HEIC dynamic-wallpaper picking the wrong frame.
    Process {
        id: probe
        command: ["/usr/bin/osascript", "-l", "JavaScript", "-e", `
            ObjC.import("AppKit");
            ObjC.import("Foundation");
            const screens = $.NSScreen.screens;
            if (screens.count === 0) { "{}"; }
            // Global Cocoa frame has y up with origin at the primary screen's
            // bottom-left; screencapture -R uses y-down from the primary's top.
            const primary = screens.objectAtIndex(0).frame;
            const top = primary.origin.y + primary.size.height;

            const out = {};
            const fm = $.NSFileManager.defaultManager;
            for (let i = 0; i < screens.count; i++) {
                const s = screens.objectAtIndex(i);
                const name = s.localizedName.js;
                const f = s.frame;
                // A 24×24 patch near the vertical middle, biased 25% from the
                // left edge to miss widgets at the corners.
                const w = 24, h = 24;
                const x = Math.round(f.origin.x + f.size.width * 0.25);
                const y = Math.round(top - (f.origin.y + f.size.height) + f.size.height * 0.55);
                const path = "/tmp/qs-wall-" + i + ".png";
                const task = $.NSTask.alloc.init;
                task.launchPath = "/usr/sbin/screencapture";
                task.arguments = ["-x", "-t", "png", "-R", x + "," + y + "," + w + "," + h, path];
                task.launch;
                task.waitUntilExit;
                if (!fm.fileExistsAtPath(path)) continue;
                const img = $.NSImage.alloc.initWithContentsOfFile(path);
                if (!img) continue;
                const rep = $.NSBitmapImageRep.alloc.initWithData(img.TIFFRepresentation);
                if (!rep) continue;
                const W = rep.pixelsWide, H = rep.pixelsHigh;
                let r = 0, g = 0, b = 0, n = 0;
                for (let py = 0; py < H; py++) {
                    for (let px = 0; px < W; px++) {
                        const c = rep.colorAtXY(px, py);
                        if (!c) continue;
                        r += c.redComponent; g += c.greenComponent; b += c.blueComponent; n++;
                    }
                }
                fm.removeItemAtPathError(path, null);
                if (n === 0) continue;
                const hex = v => Math.round(v * 255 / n).toString(16).padStart(2, "0");
                out[name] = "#" + hex(r) + hex(g) + hex(b);
            }
            JSON.stringify(out);
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    root.byScreen = parsed;
                } catch (e) {
                    console.warn("Wallpaper: could not parse probe output:", e, text);
                }
            }
        }
    }
}
