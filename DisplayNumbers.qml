pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// In moveworkspace mode, a number, 1 to 9, for each display: left to right,
// then top to bottom (the order WindowNumbers uses). DisplayOverlay draws them;
// each digit's skhd binding (inline in ~/.skhdrc) reads
// ~/.cache/quickshell-display-numbers and moves the focused workspace there.
//
// OmniWM only moves a workspace to an adjacent monitor, so each number carries
// the steps (left, right, up, down) from the focused display to its own, found
// on OmniWM's custom routing grid when it has one (macOS's layout can differ:
// displays touching at a corner have no neighbour there), else on the frames.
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

    // OmniWM's own arrangements (settings.toml, `[routing] mode = "custom"`):
    // each a list of {column, row, uuid, name}. With custom routing OmniWM finds
    // the adjacent monitor on this grid, not on macOS's display layout.
    property bool customRouting: false
    property var arrangements: []

    FileView {
        path: Quickshell.env("HOME") + "/.config/omniwm/settings.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parseSettings(text())
    }

    // Just enough TOML for `[routing] mode` and the arrangement tables.
    function parseSettings(text: string): void {
        let table = "", mode = "", monitor = null;
        const found = [];
        for (const raw of text.split("\n")) {
            const line = raw.trim();
            if (line === "" || line.startsWith("#"))
                continue;
            const header = line.match(/^\[\[?([^\]]+)\]\]?$/);
            if (header) {
                table = header[1].trim();
                monitor = null;
                if (line.startsWith("[[") && table === "routing.arrangements")
                    found.push([]);
                else if (line.startsWith("[[") && table === "routing.arrangements.monitors" && found.length) {
                    monitor = {};
                    found[found.length - 1].push(monitor);
                }
                continue;
            }
            const pair = line.match(/^([\w.]+)\s*=\s*(.*)$/);
            if (!pair)
                continue;
            const value = pair[2].replace(/^"(.*)"$/, "$1");
            if (table === "routing" && pair[1] === "mode")
                mode = value;
            else if (monitor)
                monitor[pair[1]] = value;
        }
        customRouting = mode === "custom";
        arrangements = found.map(a => a.map(m => ({
                        column: parseInt(m.gridColumn),
                        row: parseInt(m.gridRow),
                        uuid: m.monitorDisplayUUID ?? "",
                        name: m.monitorName ?? ""
                    })));
    }

    // The arrangement's monitor for a display: by UUID, else by name, else by
    // name less the " (2)" OmniWM adds to twins if that leaves only one.
    function cellFor(arrangement, display): var {
        if (!display)
            return null;
        const byUuid = display.uuid ? arrangement.find(m => m.uuid === display.uuid) : null;
        if (byUuid)
            return byUuid;
        const byName = arrangement.filter(m => m.name === display.name);
        if (byName.length === 1)
            return byName[0];
        const byBase = arrangement.filter(m => m.name.replace(/ \(\d+\)$/, "") === display.name);
        return byBase.length === 1 ? byBase[0] : null;
    }

    // Where each screen (in `screens` order) sits for finding neighbours: its
    // cell in the first OmniWM arrangement that holds exactly these displays,
    // as a 1x1 box, or its frame when routing is not custom or none fits.
    readonly property var places: {
        if (customRouting) {
            for (const arrangement of arrangements) {
                if (arrangement.length !== screens.length)
                    continue;
                const cells = screens.map(s => cellFor(arrangement, OmniWM.displayOf(s)));
                if (cells.every((c, i) => c && !isNaN(c.column) && !isNaN(c.row) && cells.indexOf(c) === i))
                    return cells.map(c => ({
                                x: c.column,
                                y: c.row,
                                width: 1,
                                height: 1
                            }));
            }
        }
        return screens.map(s => ({
                    x: s.x,
                    y: s.y,
                    width: s.width,
                    height: s.height
                }));
    }

    // Index of the nearest place wholly beyond place `from`'s edge in `dir`, or -1.
    function neighbour(from: int, dir: string): int {
        const f = places[from];
        const cx = f.x + f.width / 2, cy = f.y + f.height / 2;
        let best = -1, bestDistance = Infinity;
        for (let i = 0; i < places.length; i++) {
            const s = places[i];
            const beyond = dir === "left" ? s.x + s.width <= f.x : dir === "right" ? s.x >= f.x + f.width : dir === "up" ? s.y + s.height <= f.y : dir === "down" ? s.y >= f.y + f.height : false;
            if (!beyond)
                continue;
            const d = Math.hypot(s.x + s.width / 2 - cx, s.y + s.height / 2 - cy);
            if (d < bestDistance) {
                best = i;
                bestDistance = d;
            }
        }
        return best;
    }

    // The fewest steps from place `from` to place `to` (breadth first over the
    // neighbours), or null if it cannot be reached.
    function steps(from: int, to: int): var {
        const paths = {
            [from]: []
        };
        const queue = [from];
        while (queue.length) {
            const at = queue.shift();
            if (at === to)
                return paths[at];
            for (const dir of ["left", "right", "up", "down"]) {
                const next = neighbour(at, dir);
                if (next >= 0 && !(next in paths)) {
                    paths[next] = paths[at].concat([dir]);
                    queue.push(next);
                }
            }
        }
        return null;
    }

    // "<number>\t<workspace>\t<steps, space-separated>" a line, for
    // the skhd bindings; the focused display's has no steps. Empty
    // outside the mode.
    readonly property string lines: {
        if (!active)
            return "";
        const from = numberOf(OmniWM.focusedScreen()) - 1;
        const workspace = OmniWM.focused?.rawName ?? "";
        if (from < 0 || !workspace || places.length !== screens.length)
            return "";
        let out = "";
        for (let i = 0; i < screens.length && i < 9; i++) {
            const path = steps(from, i);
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
