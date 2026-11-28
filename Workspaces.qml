import QtQuick

// The workspaces on one display (OmniWM), as numbers in the shared serif: the
// one showing on that display underlined in rose with brighter text, the rest
// muted. Hidden, taking no space in a RightStack, until OmniWM has said.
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
        anchors.verticalCenter: parent.verticalCenter
        workspaces: OmniWM.workspacesOn(root.screen)
        selected: OmniWM.workspaceOn(root.screen)
        selectedColor: Theme.palette.fg
        mutedColor: Theme.palette.muted
        underlineColor: Theme.palette.rose
        fontFamily: Theme.serif
    }
}
