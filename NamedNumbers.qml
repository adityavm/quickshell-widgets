pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Temporary numbers, up to 9, for the open apps that have no key of their own in
// named mode. They start after the windows' numbers (WindowNumbers), so a digit
// means one thing. Handed out when named mode is entered (and to apps that open while
// it lasts), and taken back when it is left, which is what switching to an app
// does. The numbers are written to a file for named-number.sh, which skhd runs
// when a number is pressed in named mode.
Singleton {
    id: root

    readonly property bool active: SkhdMode.isActive("named")
    readonly property string file: Quickshell.env("HOME") + "/.cache/quickshell-named-numbers"

    // Open apps no named-mode key reaches: {name, count}, by name.
    readonly property var others: {
        const found = [];
        const counts = OmniWM.appCounts;
        for (const key of Object.keys(counts)) {
            const named = NamedApps.apps.some(app => app.name.toLowerCase() === key || app.name.toLowerCase().startsWith(key + " "));
            if (!named)
                found.push({
                    name: OmniWM.appNames[key] ?? key,
                    count: counts[key]
                });
        }
        return found.sort((a, b) => a.name.localeCompare(b.name));
    }

    // Lower-cased app name -> its number, while named mode lasts.
    property var numbers: ({})

    function numberOf(name: string): string {
        const n = numbers[name.toLowerCase()];
        return n ? String(n) : "";
    }

    // Keep the numbers of apps still open, give the lowest free ones to new apps.
    function sync(): void {
        if (!active || !OmniWM.ready) {
            if (Object.keys(numbers).length > 0)
                numbers = ({});
            return;
        }
        const next = {};
        const used = {};
        const taken = WindowNumbers.count;
        for (let n = 1; n <= taken; n++)
            used[n] = true;
        for (const app of others) {
            const key = app.name.toLowerCase();
            if (numbers[key] && !used[numbers[key]]) {
                next[key] = numbers[key];
                used[numbers[key]] = true;
            }
        }
        for (const app of others) {
            const key = app.name.toLowerCase();
            if (next[key])
                continue;
            for (let n = 1; n <= 9; n++) {
                if (!used[n]) {
                    next[key] = n;
                    used[n] = true;
                    break;
                }
            }
        }
        if (JSON.stringify(next) !== JSON.stringify(numbers))
            numbers = next;
    }

    onActiveChanged: sync()
    onOthersChanged: sync()
    Connections {
        target: WindowNumbers
        function onCountChanged() {
            root.sync();
        }
    }
    Component.onCompleted: {
        sync();
        write();
    }

    // "<number>\t<app>" a line, for named-number.sh; empty when none are given.
    function write(): void {
        let lines = "";
        for (const app of others) {
            const n = numbers[app.name.toLowerCase()];
            if (n)
                lines += n + "\t" + app.name + "\n";
        }
        Quickshell.execDetached(["/bin/sh", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "sh", file, lines]);
    }
    onNumbersChanged: write()
}
