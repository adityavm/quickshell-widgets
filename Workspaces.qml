import QtQuick

// The workspaces on one display (OmniWM), as numbers in the shared serif: the
// one showing on that display underlined in rose with brighter text, the rest
// muted. Click a number to switch to it (the stack must be `clickable`).
// Hidden, taking no space in its stack, until OmniWM has said.
Item {
    id: root

    // The display whose workspaces to show.
    property var screen: null

    property alias fontFamily: view.fontFamily
    property alias fontSize: view.fontSize
    property alias spacing: view.spacing

    visible: view.workspaces.length > 0
    // Room either side for the lit pill, which reaches past the numbers;
    // kept always so the stack doesn't shift on entering the mode.
    implicitWidth: view.implicitWidth + 2 * view.litPadX
    implicitHeight: 28

    WorkspacesView {
        id: view
        // Centred and nudged down exactly as DateTimeView's clocks are
        // (clockOffsetY), so in the same font the numbers sit on the time's
        // line. The view's height is the numbers' alone; the underline hangs
        // below.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        workspaces: OmniWM.workspacesOn(root.screen)
        selected: OmniWM.workspaceOn(root.screen)
        selectedColor: Theme.palette.fg
        mutedColor: Theme.palette.muted
        underlineColor: Theme.palette.rose
        fontFamily: Theme.serif
        // In moveworkspace mode, on the focused display: the workspace that
        // a number will send to another display.
        lit: DisplayNumbers.active && OmniWM.focusedDisplay !== "" && OmniWM.displayOf(root.screen)?.id === OmniWM.focusedDisplay
        litColor: Theme.palette.rose
        litTextColor: Theme.palette.bg
        onPicked: workspace => OmniWM.focus(workspace)
    }
}
