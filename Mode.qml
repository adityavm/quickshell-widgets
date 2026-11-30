import QtQuick
import Quickshell

// Port of mode.jsx: in any of the skhd modes it has an icon for, a small tile
// with that icon, just left of the notch (220 points left of the screen's
// centre, as before) on every display. It fades in and out over 0.2s, and
// in the default mode its window is hidden.
//
// The mode comes from SkhdMode (the ~/.skhd_mode file, watched with kqueue),
// by name rather than by the one-letter codes the original matched on.
Scope {
    id: root

    // Modes with an icon (see ModeBadge). Any other mode shows nothing, as in
    // the original.
    readonly property var shown: ["move", "named", "raycast", "resize", "layout", "display"]
    readonly property string mode: shown.indexOf(SkhdMode.name) >= 0 ? SkhdMode.name : ""

    // Position, as mode.jsx's className: top 3px, left calc(50% - 220px).
    property real top: 3
    property real fromCentre: -220
    property int fade: 200

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: tile

            animate: false
            visible: insetsKnown && badge.opacity > 0

            top: root.top
            left: modelData.width / 2 + root.fromCentre
            implicitWidth: badge.implicitWidth
            implicitHeight: badge.implicitHeight

            ModeBadge {
                id: badge
                anchors.fill: parent
                // Keeps the last mode's icon while it fades out.
                property string lastMode: ""
                mode: root.mode || lastMode
                live: tile.visible
                opacity: root.mode !== "" ? 1 : 0

                rim: Theme.palette.bg1
                fill: Theme.palette.bg0
                iconColor: Theme.palette.fg0
                raycastColor: Theme.palette.red

                Connections {
                    target: root
                    function onModeChanged() {
                        if (root.mode !== "")
                            badge.lastMode = root.mode;
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.fade
                    }
                }
            }
        }
    }
}
