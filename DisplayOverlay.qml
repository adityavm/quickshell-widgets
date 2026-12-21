import QtQuick
import Quickshell
import Quickshell.Wayland

// In moveworkspace mode: in the middle of each display, its number
// (DisplayNumbers), on the same reversed panel as WorkspaceOverlay's move mode.
// Press the number to send the focused workspace there. The focused display's
// number is muted: it is where the workspace already is. Fades in and out;
// once faded, the window is hidden and costs nothing.
Scope {
    id: root

    readonly property bool inMode: DisplayNumbers.active

    property real size: 60
    property bool backdrop: true
    property real backdropOpacity: 1
    property int fadeIn: 150
    property int fadeOut: 250

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: overlay

            readonly property int number: DisplayNumbers.numberOf(modelData)
            readonly property bool here: OmniWM.focusedDisplay !== "" && OmniWM.displayOf(modelData)?.id === OmniWM.focusedDisplay
            readonly property var entry: ({
                    id: "display",
                    number: number
                })

            deskLayer: WlrLayer.Overlay
            animate: false
            visible: insetsKnown && number > 0 && view.opacity > 0

            left: (modelData.width - view.implicitWidth) / 2
            top: (modelData.height - view.implicitHeight) / 2
            implicitWidth: view.implicitWidth
            implicitHeight: view.implicitHeight

            WorkspaceOverlayView {
                id: view
                anchors.fill: parent
                opacity: root.inMode ? 1 : 0
                workspaces: [overlay.entry]
                selected: overlay.entry
                fontFamily: Theme.numeral
                selectedSize: root.size
                otherSize: root.size
                selectedColor: overlay.here ? Theme.palette.muted : Theme.palette.bg
                mutedColor: Theme.palette.muted
                backdrop: root.backdrop
                backdropOpacity: root.backdropOpacity
                backdropColor: Theme.palette.fg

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
