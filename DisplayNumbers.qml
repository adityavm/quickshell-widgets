pragma Singleton
import QtQuick
import Quickshell

// In moveworkspace mode, a number, 1 to 9, for each display: left to right,
// then top to bottom (the order WindowNumbers uses). DisplayOverlay draws them;
// skhd runs move-workspace-number.sh for a digit, which reads
// ~/.cache/quickshell-display-numbers and moves the focused workspace there.
//
// OmniWM only moves a workspace to an adjacent monitor, so each number carries
// the steps (left, right, up, down) from the focused display to its own.
// Nothing runs outside the mode: the file is written on entering, on a focus
// change while it lasts, and emptied on leaving.
Singleton {
    id: root

    readonly property bool active: SkhdMode.isActive("moveworkspace")
    readonly property string file: Quickshell.env("HOME") + "/.cache/quickshell-display-numbers"

    readonly property var screens: Quickshell.screens.slice().sort((a, b) => a.x - b.x || a.y - b.y)

    // 1-based, or 0 for a screen not (yet) among them.
    function numberOf(screen): int {
        if (!screen)
            return 0;
        return screens.findIndex(s => s.x === screen.x && s.y === screen.y && s.width === screen.width && s.height === screen.height) + 1;
    }

    // The nearest display wholly beyond `from`'s edge in `dir`, or null.
    function neighbour(from, dir: string): var {
        const cx = from.x + from.width / 2, cy = from.y + from.height / 2;
        let best = null, bestDistance = Infinity;
        for (const s of screens) {
            const beyond = dir === "left" ? s.x + s.width <= from.x + 1 : dir === "right" ? s.x >= from.x + from.width - 1 : dir === "up" ? s.y + s.height <= from.y + 1 : s.y >= from.y + from.height - 1;
            if (!beyond)
                continue;
            const d = Math.hypot(s.x + s.width / 2 - cx, s.y + s.height / 2 - cy);
            if (d < bestDistance) {
                best = s;
                bestDistance = d;
            }
        }
        return best;
    }

    // The steps from one display to another, sideways first, or null if the
    // walk does not arrive.
    function steps(from, to): var {
        const path = [];
        let at = from;
        for (let i = 0; i < screens.length && numberOf(at) !== numberOf(to); i++) {
            const dir = to.x + to.width <= at.x + 1 ? "left" : to.x >= at.x + at.width - 1 ? "right" : to.y + to.height <= at.y + 1 ? "up" : "down";
            at = neighbour(at, dir);
            if (!at)
                return null;
            path.push(dir);
        }
        return numberOf(at) === numberOf(to) ? path : null;
    }

    // "<number>\t<workspace>\t<steps, space-separated>" a line, for
    // move-workspace-number.sh; the focused display's has no steps. Empty
    // outside the mode.
    readonly property string lines: {
        if (!active)
            return "";
        const from = OmniWM.focusedScreen();
        // The id (a UUID): `workspace move-to-monitor` gives not_found for a name.
        const workspace = OmniWM.focused?.id ?? "";
        if (!from || !workspace)
            return "";
        let out = "";
        for (let i = 0; i < screens.length && i < 9; i++) {
            const path = steps(from, screens[i]);
            if (path)
                out += (i + 1) + "\t" + workspace + "\t" + path.join(" ") + "\n";
        }
        return out;
    }

    function write(): void {
        Quickshell.execDetached(["/bin/sh", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "sh", file, lines]);
    }
    onLinesChanged: write()
    Component.onCompleted: write()
}
