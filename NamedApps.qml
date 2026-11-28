pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The apps that named mode switches to, read from ~/.skhdrc:
//
//   named < w : open /Applications/Safari.app ; skhd -k escape
//   named < q : open -a "Rex Beta" ; skhd -k escape
//
// Each live `named < <key> : open <app>` line is an entry {key, name, target}.
// Commented-out lines, chords (`hyper - w`) and other commands are skipped.
Singleton {
    id: root

    property var apps: []

    // How many windows an app has, by its name as OmniWM reports it. "Rex"
    // belongs to "Rex Beta": a window's app name may be the start of the
    // entry's.
    function windowsOf(app, counts): int {
        const name = app.name.toLowerCase();
        let total = 0;
        for (const key of Object.keys(counts)) {
            if (key === name || name.startsWith(key + " "))
                total += counts[key];
        }
        return total;
    }

    // Bring the app forward and leave named mode.
    function open(app): void {
        Quickshell.execDetached(["/bin/sh", "-c", 'open -a "$1"; /opt/homebrew/bin/skhd -k escape', "sh", app.target]);
    }

    FileView {
        path: Quickshell.env("HOME") + "/.skhdrc"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const line = /^\s*named\s*<\s*(\S+)\s*:\s*open\s+(.+?)\s*;\s*skhd\b/;
            const found = [];
            for (const row of text().split("\n")) {
                const match = row.match(line);
                if (!match)
                    continue;
                let target = match[2].replace(/^-a\s+/, "");
                target = target.replace(/^"(.*)"$/, "$1").replace(/^'(.*)'$/, "$1").replace(/\\(.)/g, "$1");
                const name = target.split("/").pop().replace(/\.app$/, "");
                found.push({
                    key: match[1],
                    name: name,
                    target: target
                });
            }
            if (JSON.stringify(found) !== JSON.stringify(root.apps))
                root.apps = found;
        }
    }
}
