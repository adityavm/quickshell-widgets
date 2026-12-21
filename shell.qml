import QtQuick
import QtQuick.Layouts
import Quickshell

// Desktop widgets, ported from ~/Library/Application Support/Übersicht/widgets.
ShellRoot {
    // Size of the numbers in the stacks: the workspaces and the current time.
    // Theme.numeral (Pixel Operator) is drawn on a 16px grid, so 16 and 24 are
    // pixel-exact on a 2x display; 20 sits between them, a little softer.
    readonly property int numberSize: 20

    // Reloads everything when the Mac wakes from sleep.
    WakeReload {}

    // One of everything inside per display: a Variants over the screens makes
    // a copy for each, and each stack goes on its display.
    Variants {
        model: Quickshell.screens

        Scope {
            id: display
            required property var modelData

            // The notification stack: top-right, newest at the top of the
            // column, shown on whichever display has keyboard focus. Notify
            // announces each load ("started" on a fresh quickshell, "updated"
            // on a hot-reload); widgets can also call Notify.send(title, body).
            Notifications {
                modelData: display.modelData
            }

            // Right-aligned against the notch (or centre line); the first
            // widget listed sits innermost. Hidden widgets take no space.
            LeftStack {
                id: left
                modelData: display.modelData
                // Flush against the top edge; height fills the menu-bar gap.
                top: 0
                // Widgets sit 2pt above the strip's centre line.
                lift: 2
                // Takes clicks: the workspace numbers switch workspace.
                clickable: true
                spacing: 16
                // Out of the way of the meeting wing on the notch's left.
                notchHalfGap: 120 + (notchMeeting.active ? notchMeeting.wingWidth + notchMeeting.ear : 0)

                // This display's workspaces, the one showing underlined.
                Workspaces {
                    screen: left.screen
                    fontFamily: Theme.numeral
                    fontSize: numberSize
                }

                // Teams meeting indicator; in the notch (NotchMeeting)
                // instead while a meeting is up next.
                Meetings {
                    Layout.leftMargin: 4
                    inNotch: notchMeeting.active && Screens.notch(display.modelData) !== null
                }

                // Coding agents (pi, claude) and what they are doing,
                // outermost (farthest from the notch).
                Agents {}
            }

            // Left-aligned against the notch (or centre line); the first
            // widget listed sits innermost. Hidden widgets take no space.
            RightStack {
                modelData: display.modelData
                // Flush against the top edge; height fills the menu-bar gap.
                top: 0
                // Widgets sit 2pt above the strip's centre line.
                lift: 2
                // Gap between widgets, in points.
                spacing: 16

                DateTime {
                    // Delhi, from Sydney during daylight saving; [-4, -30] the rest of the year.
                    offset: [-5, -30]
                    numberFont: Theme.numeral
                    timeSize: numberSize
                }

                // Pixel glyphs for the Corne keyboard and AirPods, each
                // shown only while that device is connected. Sits just
                // inside the battery pips.
                // Pixel glyphs for the Corne keyboard and AirPods, in a
                // rounded pill tinted relative to the wallpaper beneath it.
                // Each glyph appears only while that device is connected.
                Bluetooth {
                    screen: display.modelData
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
    // The focus ring's style: "techno" (+ marks at the focused window's
    // corners over a hatched quad, growing from its centre) or "dots" (a
    // dithered ring of light whose dots fly to the next window). Only the
    // chosen one is loaded.
    readonly property string focusStyle: "techno"

    LazyLoader {
        active: focusStyle === "dots"
        FocusRing {
            corner: 10
        }
    }

    LazyLoader {
        active: focusStyle === "techno"
        TechnoRing {}
    }

    // The workspace's number, while it has no windows.
    EmptyDesk {
        fontFamily: Theme.serif
        scale: 0.62
    }

    // In named mode, on an empty desk: the open apps as planets in orbit.
    Planets {}

    // In named mode: a number on each showing window, at its top right.
    WindowBadges {}

    // The skhd mode's icon, left of the notch, in any mode but the default.
    Mode {}

    // On the lock screen, below the clock: the agents and the next meeting.
    // (preview: true shows it unlocked, for laying it out.)
    LockScreen {}

    // Out of the notch, on `qs ipc -c desk call glance toggle`: a big clock,
    // the next meeting and the running tt blocks.
    Glance {
        id: glance
    }

    // A wing on the notch's left, while a meeting starts within 15
    // minutes: the time to it. Notched displays only.
    NotchMeeting {
        id: notchMeeting
        hidden: glance.open
    }

    // In move mode: each display's workspaces, large, in its middle.
    WorkspaceOverlay {
        modes: ["move"]
        // Point sizes of the active workspace's number and the others'.
        selectedSize: 60
        otherSize: 36
    }

    // In moveworkspace mode: each display's number, large, in its middle.
    DisplayOverlay {
        size: 60
    }
}
