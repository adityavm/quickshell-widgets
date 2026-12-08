pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Port of lib/colors.js (palettes) and lib/isLight.js (appearance).
//
// The theme name comes from ~/.config/widgets/theme.conf (`theme: rosepine` or
// `theme: gruvbox`), as before; with no file it is rosepine. Unlike the
// Übersicht version, both the file and the macOS appearance are followed live.
Singleton {
    id: root

    readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    property string name: "rosepine"
    readonly property var palette: (palettes[name] ?? palettes.rosepine)[dark ? "dark" : "light"]
    // The same theme's other appearance: light colours in dark mode and dark
    // ones in light mode, for surfaces that should stand out (notifications).
    readonly property var inversePalette: (palettes[name] ?? palettes.rosepine)[dark ? "light" : "dark"]
    // The theme's dark appearance whatever the system's, for surfaces that
    // are always dark (the lock screen).
    readonly property var darkPalette: (palettes[name] ?? palettes.rosepine).dark
    // The three families the widgets share. `mono` is a fallback chain, for
    // `font.families`; the others are one family each.
    property string serif: "Baskerville"
    property string sans: Qt.application.font.family
    // Font used for small numerals across the widgets (workspace numbers,
    // clock, meeting counts). The big empty-desk numeral keeps `serif`.
    property string numeral: "Pixel Operator SC"
    readonly property var monoChain: ["Commit Mono Nerd Font", "CommitMono Nerd Font", "Commit Mono", "CommitMono"]
    // The first of the chain that is installed (the chain's own first, if none).
    readonly property string mono: monoChain.find(f => Qt.fontFamilies().indexOf(f) >= 0) ?? monoChain[0]

    readonly property var palettes: ({
            rosepine: {
                light: {
                    bg: "#faf4ed",
                    bg0: "#fffaf3",
                    bg1: "#f2e9e1",
                    bg2: "#f4ede8",
                    bg3: "#dfdad9",
                    bg4: "#cecacd",
                    fg: "#575279",
                    fg0: "#9893a5",
                    fg1: "#797593",
                    fg2: "#797593",
                    fg3: "#797593",
                    fg4: "#797593",
                    red: "#eb6f92",
                    // Rosé Pine Dawn's "love": error surfaces, under white text.
                    love: "#b4637a",
                    // Rosé Pine Dawn's "gold": the palette's orange, for busy.
                    gold: "#ea9d34",
                    // Rosé Pine has no green: Dawn's "foam", its colour for success.
                    green: "#56949f",
                    // Secondary text: dimmer than fg1 against the background.
                    // Rosé Pine Dawn's "muted".
                    muted: "#9893a5",
                    // Accent for what is selected: Rosé Pine Dawn's "rose".
                    rose: "#d7827e"
                },
                dark: {
                    bg: "#232136",
                    bg0: "#2a273f",
                    bg1: "#393552",
                    bg2: "#2a283e",
                    bg3: "#44415a",
                    bg4: "#56526e",
                    fg: "#e0def4",
                    fg0: "#d0cce6",
                    fg1: "#c4c0dc",
                    fg2: "#c4c0dc",
                    fg3: "#c4c0dc",
                    fg4: "#c4c0dc",
                    red: "#b4637a",
                    // Rosé Pine Moon's "love".
                    love: "#eb6f92",
                    // Rosé Pine Moon's "gold".
                    gold: "#f6c177",
                    // Rosé Pine Moon's "foam".
                    green: "#9ccfd8",
                    // fg0 is brighter than fg1 here, so it cannot mute anything.
                    // Rosé Pine Moon's "muted".
                    muted: "#6e6a86",
                    // Rosé Pine Moon's "rose".
                    rose: "#ea9a97"
                }
            },
            gruvbox: {
                light: {
                    bg: "#faf4ed",
                    bg0: "#fffaf3",
                    bg1: "#f2e9e1",
                    bg2: "#f4ede8",
                    bg3: "#dfdad9",
                    bg4: "#a89984",
                    fg: "#333333",
                    fg0: "#af9f97",
                    fg1: "#887e76",
                    fg2: "#615a56",
                    fg3: "#3c3836",
                    fg4: "#282828",
                    red: "#d3869b",
                    // Gruvbox has no love: its red, dark enough for white text.
                    love: "#cc241d",
                    // Gruvbox has no gold: its orange.
                    gold: "#d65d0e",
                    green: "#79740e",
                    muted: "#af9f97",
                    // Gruvbox has no rose: its orange, as the warm accent.
                    rose: "#af3a03"
                },
                dark: {
                    bg: "#1d1d1d",
                    bg0: "#282828",
                    bg1: "#3c3836",
                    bg2: "#615a56",
                    bg3: "#887e76",
                    bg4: "#af9f97",
                    fg: "#faf4ed",
                    fg0: "#a89984",
                    fg1: "#dfdad9",
                    fg2: "#f4ede8",
                    fg3: "#f2e9e1",
                    fg4: "#fffaf3",
                    red: "#b16286",
                    love: "#cc241d",
                    gold: "#fe8019",
                    green: "#b8bb26",
                    muted: "#a89984",
                    rose: "#fe8019"
                }
            }
        })

    FileView {
        path: Quickshell.env("HOME") + "/.config/widgets/theme.conf"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const match = text().match(/^\s*theme:\s*["']?(\w+)/m);
            root.name = match ? match[1] : "rosepine";
        }
        onLoadFailed: root.name = "rosepine"
    }
}
