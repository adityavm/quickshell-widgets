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
    readonly property var shown: ["move", "named", "raycast", "resize", "layout", "display", "moveworkspace"]
    readonly property string mode: shown.indexOf(SkhdMode.name) >= 0 ? SkhdMode.name : ""

    // Pinned to the top-left and vertically centred on the menu-bar strip
    // via DeskWidget.menuBarCenterTop, so notched and plain displays both
    // line up without per-widget offsets.
    property real leftMargin: 7
    property int fade: 200

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: tile

            animate: false
            visible: insetsKnown && badge.opacity > 0

            top: menuBarCenterTop(badge.implicitHeight)
            left: root.leftMargin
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
