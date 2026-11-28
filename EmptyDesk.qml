import QtQuick
import Quickshell
import Quickshell.Cocoa

// On each display, while the workspace showing there has no windows: its
// number, large and dithered, with a caption ("DESK FOUR / NOT USED TODAY"),
// over dunes of dots along the bottom that scatter like sand under the pointer.
//
// One window per display, from the numeral's top to the bottom edge, so the
// numeral is always drawn over the dots.
//
// Desktop level, behind everything and click-through. The window exists only
// while there is something to show; hidden, the port releases its graphics.
Scope {
    id: root

    // Ink height of the numeral, as a share of the screen's height.
    property real scale: 0.62
    property string fontFamily: Theme.serif
    property real dot: 2
    property real fade: 0.3
    property real grain: 0.55
    // Space between the numeral and its caption, as a share of screen width.
    property real captionGap: 0.06
    property string captionFont: "DankMono Nerd Font"
    property int captionSize: 12

    // The sand: how much of the screen's height it covers, and DotField's
    // settings (lattice pitch, dot size, pointer reach, shove, settle time).
    property bool sand: true
    property real sandHeight: 0.42
    property real sandSpacing: 7
    property real sandDot: 2
    property real sandRadius: 50
    property real sandPush: 24
    property real sandSettle: 2.2

    readonly property var words: ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]

    function title(workspace): string {
        const name = OmniWM.label(workspace);
        // A renamed workspace keeps its name; a numbered one is spelt out.
        if (String(workspace.number) === name && words[workspace.number])
            return "desk " + words[workspace.number];
        return "desk " + name;
    }

    function subtitle(workspace): string {
        if (!DeskHistory.usedToday(workspace))
            return "not used today";
        return "empty since " + Qt.formatTime(new Date(DeskHistory.lastUsedOf(workspace)), "hh:mm");
    }

    Variants {
        model: Quickshell.screens

        DeskWidget {
            id: desk

            // modelData (this display) comes from DeskWidget, set by Variants.
            readonly property var workspace: OmniWM.workspaceOn(modelData)
            readonly property bool empty: OmniWM.ready && workspace !== null && OmniWM.windowsOn(workspace) === 0 && !SkhdMode.isActive("named")

            visible: empty
            animate: false

            // Full width, from the numeral's top down to the bottom edge.
            readonly property real numeralTop: (modelData.height - numeral.implicitHeight) / 2
            left: 0
            right: 0
            top: numeralTop
            bottom: 0

            onVisibleChanged: {
                CursorUse.want(desk, visible && root.sand);
                if (visible) {
                    content.opacity = 0;
                    fadeIn.restart();
                }
            }
            Component.onDestruction: CursorUse.want(desk, false)

            // The pointer, in the sand's own coordinates; this window's top is
            // numeralTop from the screen's, and the sand sits at its bottom.
            Connections {
                target: Cursor
                enabled: desk.visible && root.sand
                function onPositionChanged() {
                    sand.poke(Cursor.x - desk.modelData.x, Cursor.y - desk.modelData.y - desk.numeralTop - sand.y);
                }
            }

            Item {
                id: content
                anchors.fill: parent

                NumberAnimation on opacity {
                    id: fadeIn
                    running: false
                    to: 1
                    duration: 300
                    easing.type: Easing.OutQuad
                }

                DotField {
                    id: sand
                    visible: root.sand
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: desk.modelData.height * root.sandHeight
                    color: Theme.palette.fg
                    spacing: root.sandSpacing
                    dotSize: root.sandDot
                    radius: root.sandRadius
                    push: root.sandPush
                    settle: root.sandSettle
                    seed: (desk.workspace?.number ?? 0) * 7.1
                }

                DitheredText {
                    id: numeral
                    x: (parent.width - implicitWidth) / 2
                    text: desk.workspace ? String(desk.workspace.number) : ""
                    glyphHeight: desk.modelData.height * root.scale
                    fontFamily: root.fontFamily
                    color: Theme.palette.fg
                    dot: root.dot
                    fade: root.fade
                    grain: root.grain
                    // Each desk gets its own mottling.
                    seed: (desk.workspace?.number ?? 0) * 13.37
                }

                // Off the numeral's right side, level with its middle.
                Column {
                    id: caption
                    x: numeral.x + numeral.width + desk.modelData.width * root.captionGap
                    y: (numeral.height - height) / 2
                    spacing: 4

                    component Line: Text {
                        renderType: Text.NativeRendering
                        font.family: root.captionFont
                        font.pixelSize: root.captionSize
                        font.letterSpacing: 1
                        font.capitalization: Font.AllUppercase
                    }

                    Line {
                        text: desk.workspace ? root.title(desk.workspace) : ""
                        color: Theme.palette.fg
                    }
                    Line {
                        text: desk.workspace && desk.empty ? root.subtitle(desk.workspace) : ""
                        color: Theme.palette.muted
                    }
                }
            }
        }
    }
}
