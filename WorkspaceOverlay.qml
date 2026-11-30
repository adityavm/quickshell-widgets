import QtQuick
import Quickshell
import Quickshell.Wayland

// In the chosen skhd modes (move, by default): in the middle of each display,
// the workspaces on it in the shared serif -- the one showing large and
// bright, the rest small and muted. Fades in on entering the mode and out on
// leaving it; once faded, the window is hidden and costs nothing.
//
// Above windows (that is where you are when moving them), click-through.
Scope {
    id: root

    // skhd modes (names from ~/.skhdrc) in which the overlay shows.
    property var modes: ["move"]
    readonly property bool inMode: modes.some(mode => SkhdMode.isActive(mode))

    property real selectedSize: 72
    property real otherSize: 30
    property real spacing: 28
    property bool backdrop: true
    // 1 for an opaque panel; lower lets what is behind show through.
    property real backdropOpacity: 1
    property int fadeIn: 150
    property int fadeOut: 250

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: overlay

            readonly property var workspaces: OmniWM.workspacesOn(modelData)

            deskLayer: WlrLayer.Top
            // The fade below is the only animation.
            animate: false
            visible: insetsKnown && workspaces.length > 0 && view.opacity > 0

            left: (modelData.width - view.implicitWidth) / 2
            top: (modelData.height - view.implicitHeight) / 2
            implicitWidth: view.implicitWidth
            implicitHeight: view.implicitHeight

            WorkspaceOverlayView {
                id: view
                anchors.fill: parent
                opacity: root.inMode ? 1 : 0
                workspaces: overlay.workspaces
                selected: OmniWM.workspaceOn(overlay.modelData)
                fontFamily: Theme.numeral
                selectedSize: root.selectedSize
                otherSize: root.otherSize
                spacing: root.spacing
                selectedColor: Theme.palette.fg
                mutedColor: Theme.palette.muted
                backdrop: root.backdrop
                backdropOpacity: root.backdropOpacity
                backdropColor: Theme.palette.bg

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.inMode ? root.fadeIn : root.fadeOut
                        easing.type: Easing.OutQuad
                    }
                }
            }
        }
    }
}
