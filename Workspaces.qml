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
    implicitWidth: view.implicitWidth
    implicitHeight: 28

    WorkspacesView {
        id: view
        // Nudged down by the same 2pt as DateTimeView's clocks, so Baskerville's
        // high-sitting numerals land on the same optical centre as the time.
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        workspaces: OmniWM.workspacesOn(root.screen)
        selected: OmniWM.workspaceOn(root.screen)
        selectedColor: Theme.palette.fg
        mutedColor: Theme.palette.muted
        underlineColor: Theme.palette.rose
        fontFamily: Theme.serif
        onPicked: workspace => OmniWM.focus(workspace)
    }
}
