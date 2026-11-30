import QtQuick
import QtQuick.Layouts
import Quickshell

// Desktop widgets, ported from ~/Library/Application Support/Übersicht/widgets.
ShellRoot {
    // Size of the numbers in the stacks: the workspaces and the current time.
    readonly property int numberSize: 15

    // The notification stack: top-right, newest at the top of the column.
    // Notify announces each load ("started" on a fresh quickshell, "updated"
    // on a hot-reload); widgets can also call Notify.send(title, body).
    Notifications {}

    // One of everything inside per display: a Variants over the screens makes
    // a copy for each, and each stack goes on its display.
    Variants {
        model: Quickshell.screens

        Scope {
            id: display
            required property var modelData

            // Left to right: the first is leftmost. Hidden widgets take no space.
            LeftStack {
                id: left
                modelData: display.modelData
                // Points from the top and left edges.
                top: 4
                inset: 8
                // Takes clicks: the workspace numbers switch workspace.
                clickable: true
                spacing: 16

                // This display's workspaces, the one showing underlined.
                Workspaces {
                    screen: left.screen
                    fontFamily: Theme.numeral
                    fontSize: numberSize - 1
                }
            }

            // Right to left: the first is rightmost. Hidden widgets take no space.
            RightStack {
                modelData: display.modelData
                // Points from the top and right edges. Shoved further in when
                // macOS shows its camera/screen-recording indicator in the
                // top-right corner, so the stack doesn't collide with the dot.
                top: 2
                inset: CaptureIndicator.anyOn ? 26 : 6
                Behavior on inset { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                // Gap between widgets, in points.
                spacing: 16

                DateTime {
                    // Delhi, from Sydney during daylight saving; [-4, -30] the rest of the year.
                    offset: [-5, -30]
                    numberFont: Theme.numeral
                    timeSize: numberSize
                }

                TeamsMeetings {
                    Layout.leftMargin: 4
                }

                Battery {
                    // A widget can widen its own gaps, e.g.:
                    // Layout.leftMargin: 8
                }
            }
        }
    }

    // A dithered ring of light round the focused window, in the gaps between
    // windows; its dots fly to the next window when focus moves.
    FocusRing {
        corner: 10
    }

    // The workspace's number, while it has no windows.
    EmptyDesk {
        fontFamily: Theme.serif
        scale: 0.62
    }

    // In named mode, on an empty desk: the open apps as planets in orbit.
    Planets {}

    // The skhd mode's icon, left of the notch, in any mode but the default.
    Mode {}

    // In move mode: each display's workspaces, large, in its middle.
    WorkspaceOverlay {
        modes: ["move"]
        // Point sizes of the active workspace's number and the others'.
        selectedSize: 60
        otherSize: 36
    }
}
