pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// How far each screen's visible frame sits inside its full frame.
//
// quickshell-macos anchors panels to the full frame, as Übersicht lays widgets
// out, so these don't move a panel. They size the menu-bar strip: DeskWidget's
// menuBarHeight / menuBarNotched, which top-band widgets centre themselves on.
//
// Prefer OmniWM.insets (keyed the same way and available as soon as the first
// display-changed event arrives, so DeskWidget doesn't race the osascript
// probe); keep the probe as a fallback in case omniwmctl is offline.
//
// Keyed by the screen's geometry in Qt's coordinates ("x,y,w,h"), not its
// name: two identical monitors share a name, and a rearrangement keeps the
// names but moves the screens. A screen not in the table (a new arrangement,
// resolution or monitor) gets the table re-read.
Singleton {
    id: root

    property var byGeometry: ({})
    // Keys already re-read for once, so a screen that never matches cannot
    // set off probe after probe. Cleared when the screens change.
    property var retried: ({})

    function key(screen): string {
        return screen ? `${screen.x},${screen.y},${screen.width},${screen.height}` : "";
    }

    function insets(screen): var {
        const k = key(screen);
        const fromOmni = OmniWM.insets[k];
        if (fromOmni)
            return fromOmni;
        const found = byGeometry[k];
        if (!found && screen && !retried[k]) {
            retried[k] = true; // a plain write: nothing should rebind on it
            Qt.callLater(refresh);
        }
        return found ?? {
            top: 0,
            bottom: 0,
            left: 0,
            right: 0
        };
    }

    // True once OmniWM or the probe has supplied real insets for this screen,
    // so panels know not to anchor themselves before the inset is known.
    function ready(screen): bool {
        const k = key(screen);
        return !!(OmniWM.insets[k] || byGeometry[k]);
    }

    // The notch as {left, width, height} in points from the screen's top
    // left, or null on a display without one. Only the probe knows it.
    function notch(screen): var {
        return byGeometry[key(screen)]?.notch ?? null;
    }

    function refresh(): void {
        if (!probe.running)
            probe.running = true;
    }

    Component.onCompleted: refresh()

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.retried = {};
            root.refresh();
        }
    }

    Process {
        id: probe
        command: ["/usr/bin/osascript", "-l", "JavaScript", "-e", `
            ObjC.import("AppKit");
            const out = {};
            const screens = $.NSScreen.screens;
            // Cocoa's origin is the primary screen's bottom left, y up; Qt's is
            // its top left, y down.
            const top = screens.count > 0 ? screens.objectAtIndex(0).frame.origin.y + screens.objectAtIndex(0).frame.size.height : 0;
            for (let i = 0; i < screens.count; i++) {
                const s = screens.objectAtIndex(i), f = s.frame, v = s.visibleFrame;
                const key = [f.origin.x, top - (f.origin.y + f.size.height), f.size.width, f.size.height].join(",");
                out[key] = {
                    top: (f.origin.y + f.size.height) - (v.origin.y + v.size.height),
                    bottom: v.origin.y - f.origin.y,
                    left: v.origin.x - f.origin.x,
                    right: (f.origin.x + f.size.width) - (v.origin.x + v.size.width),
                };
                // The notch: the gap between the menu bar's two halves.
                const l = s.auxiliaryTopLeftArea, r = s.auxiliaryTopRightArea;
                if (l && r && l.size.width > 0 && r.size.width > 0)
                    out[key].notch = {
                        left: l.size.width,
                        width: f.size.width - l.size.width - r.size.width,
                        height: l.size.height,
                    };
            }
            JSON.stringify(out);`]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.byGeometry = JSON.parse(text);
                } catch (e) {
                    console.warn("Screens: could not read screen insets:", e, text);
                }
            }
        }
    }
}
