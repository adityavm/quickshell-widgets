pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Cocoa

// The active skhd mode.
//
// Each mode in ~/.skhdrc writes a short code to ~/.skhd_mode when entered
// (`:: move : echo "m" > ~/.skhd_mode; ...`). Both files are watched: the mode
// file says which code is active, and ~/.skhdrc says which mode each code means,
// so widgets can ask by name and the codes can change without touching them.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")

    // What ~/.skhd_mode currently holds, e.g. "m".
    property string code: ""
    // Mode name -> code, from the `::` declarations in ~/.skhdrc.
    property var codes: ({})
    // The active mode's name, or "" if no declaration writes this code.
    readonly property string name: Object.keys(codes).find(mode => codes[mode] === code) ?? ""

    function isActive(mode: string): bool {
        return code !== "" && (codes[mode] ?? mode) === code;
    }

    // FileView's own watching goes through FSEvents, which batches changes for
    // ~400 ms: too slow for a mode indicator. The port's kqueue watcher sees
    // the write on the next event-loop turn.
    FileWatcher {
        directory: root.home
        files: [".skhd_mode"]
        onChanged: modeFile.reload()
    }

    FileView {
        id: modeFile
        path: root.home + "/.skhd_mode"
        printErrors: false
        onLoaded: {
            // `echo m > file` truncates before it writes; skip that empty read
            // rather than flicker out of the mode and back.
            const value = text().trim();
            if (value !== "")
                root.code = value;
        }
    }

    FileView {
        path: root.home + "/.skhdrc"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // `:: <name> [@] : ... echo "<code>" > ~/.skhd_mode ...`
            const declaration = /^\s*::\s*([\w-]+)\s*@?\s*:.*?\becho\s+(?:"([^"]*)"|'([^']*)'|(\S+))\s*>\s*\S*\.skhd_mode/;
            const found = {};
            for (const line of text().split("\n")) {
                const match = line.match(declaration);
                if (match)
                    found[match[1]] = (match[2] ?? match[3] ?? match[4]).trim();
            }
            root.codes = found;
        }
    }
}
