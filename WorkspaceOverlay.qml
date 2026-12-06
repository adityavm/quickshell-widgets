import QtQuick
import Quickshell
import Quickshell.Wayland

// In the chosen skhd modes (move, by default): in the middle of each display,
// the workspaces on it in the shared serif -- the one showing large and
// bright, the rest small and muted. Fades in on entering the mode and out on
// leaving it; once faded, the window is hidden and costs nothing.
//
// Above every window and every other widget (Overlay, not Top: Top is shared
// with the menu-bar widgets, the planets and the focus ring), click-through.
Scope {
    id: root

    // skhd modes (names from ~/.skhdrc) in which the overlay shows.
    property var modes: ["move"]
    readonly property bool inMode: modes.some(mode => SkhdMode.isActive(mode))
    // In 'move' mode, flip the palette: a light panel with dark numbers.
    // Makes the overlay read differently from the default selection UI, so
    // there is no mistaking which mode you are in.
    readonly property bool reversed: SkhdMode.isActive("move")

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

            deskLayer: WlrLayer.Overlay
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
                selectedColor: root.reversed ? Theme.palette.bg : Theme.palette.fg
                mutedColor: Theme.palette.muted
                backdrop: root.backdrop
                backdropOpacity: root.backdropOpacity
                backdropColor: root.reversed ? Theme.palette.fg : Theme.palette.bg

                Behavior on selectedColor { ColorAnimation { duration: 180 } }
                Behavior on backdropColor { ColorAnimation { duration: 180 } }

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
