import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Cocoa

// A small square beside the pointer naming the OmniWM workspace in focus.
//
// Follows the pointer through Quickshell.Cocoa's Cursor (NSEvent monitors, no
// polling) and hears about workspace changes from OmniWM.qml's subscription,
// so it costs nothing while neither changes. Click-through, above windows.
//
// Shown only in the skhd modes listed in `modes`. Entering one shows it at
// once, as does moving the pointer while in one; it fades out `hideAfter` ms
// after the pointer comes to rest, or straight away on leaving the mode.
DeskWidget {
    id: root

    // Where the square sits relative to the pointer, in points. Near a screen
    // edge it flips to the other side of the pointer so it stays on screen.
    property real offsetX: 16
    property real offsetY: 16

    property real size: 22
    property real radius: 0
    property color background: "black"
    property color foreground: "white"
    property int fontSize: 12

    // Milliseconds of stillness before the fade starts, and how long it takes.
    property int hideAfter: 2000
    property int fadeDuration: 400

    // skhd modes (names from ~/.skhdrc) in which the square is shown.
    property var modes: ["move"]
    readonly property bool inMode: modes.some(mode => SkhdMode.isActive(mode))

    function wake(): void {
        fadeOut.stop();
        box.opacity = 1;
        idle.restart();
    }

    // Name of the focused workspace; empty until OmniWM has said.
    readonly property string workspace: OmniWM.label(OmniWM.focused)

    readonly property real pointerX: Cursor.x - screen.x
    readonly property real pointerY: Cursor.y - screen.y

    deskLayer: WlrLayer.Top
    // Hidden once faded out, so a resting pointer costs nothing.
    visible: workspace !== "" && box.opacity > 0
    // The fade below is the only animation; the port's own open/close one
    // would delay the square appearing.
    animate: false

    // Whichever screen the pointer is on.
    screen: Quickshell.screens.find(s => Cursor.x >= s.x && Cursor.x < s.x + s.width && Cursor.y >= s.y && Cursor.y < s.y + s.height) ?? Quickshell.screens[0]

    left: pointerX + offsetX + implicitWidth > screen.width ? pointerX - offsetX - implicitWidth : pointerX + offsetX
    top: pointerY + offsetY + implicitHeight > screen.height ? pointerY - offsetY - implicitHeight : pointerY + offsetY

    // Square, widening only if a workspace name does not fit.
    implicitWidth: Math.max(size, label.implicitWidth + 10)
    implicitHeight: size

    // Outside the modes this widget does not need the pointer (CursorUse
    // stops following it when nothing does).
    Component.onCompleted: CursorUse.want(root, inMode)
    Component.onDestruction: CursorUse.want(root, false)

    onInModeChanged: {
        CursorUse.want(root, inMode);
        if (inMode) {
            wake();
        } else {
            idle.stop();
            fadeOut.start();
        }
    }

    Connections {
        target: Cursor
        enabled: root.inMode
        function onPositionChanged() {
            root.wake();
        }
    }

    Timer {
        id: idle
        interval: root.hideAfter
        onTriggered: fadeOut.start()
    }

    NumberAnimation {
        id: fadeOut
        target: box
        property: "opacity"
        to: 0
        duration: root.fadeDuration
        easing.type: Easing.OutQuad
    }

    Rectangle {
        id: box
        anchors.fill: parent
        opacity: 0
        color: root.background
        radius: root.radius

        Text {
            id: label
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: root.workspace
            color: root.foreground
            font.pixelSize: root.fontSize
            font.bold: true
        }
    }
}
