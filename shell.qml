import QtQuick
import QtQuick.Layouts
import Quickshell

// Desktop widgets, ported from ~/Library/Application Support/Übersicht/widgets.
ShellRoot {
    // One of everything inside per display: a Variants over the screens makes
    // a copy for each, and DeskWidget puts each copy on its own display.
    Variants {
        model: Quickshell.screens

        // Right to left: the first is rightmost. Hidden widgets take no space.
        RightStack {
            // Gap between widgets, in points.
            spacing: 16

            DateTime {
                // Delhi, from Sydney during daylight saving; [-4, -30] the rest of the year.
                offset: [-5, -30]
            }

            Battery {
                // A widget can widen its own gaps, e.g.:
                // Layout.leftMargin: 8
            }
        }
    }

    // The workspace's number, while it has no windows.
    EmptyDesk {
        fontFamily: "Baskerville"
        scale: 0.62
    }

    WorkspaceCursor {
        offsetX: 16
        offsetY: 16
        hideAfter: 2000
        modes: ["move"]
    }
}
