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

    // Ticks once a minute while any empty desk is visible, so the today
    // list's past/now/upcoming colours refresh without polling all day.
    property real now: Date.now()
    property int anyVisible: 0
    Timer {
        interval: 60000
        running: root.anyVisible > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    // Ink height of the numeral, as a share of the screen's height.
    property real scale: 0.62
    property string fontFamily: Theme.serif
    property real dot: 2
    property real fade: 0.3
    property real grain: 0.55
    // Space between the numeral and its caption, as a share of screen width.
    property real captionGap: 0.06
    property string captionFont: Theme.mono
    property int captionSize: 12

    // The desk starts as just a numeral and caption. After this long (ms)
    // visible, it expands: the numeral shrinks and slides left, the caption
    // fades out, and two columns appear in the centre — today's meetings and
    // the last few tasks tracked with `tt`.
    property int expandAfter: 5000
    property int expandDuration: 500
    // When expanded, the numeral's ink-height multiplier and the gap it
    // keeps from the left edge of the centre columns (share of screen width).
    property real expandedNumeralFactor: 0.45
    property real expandedNumeralGap: 0.04
    // Maximum rows per centre column, and how wide each column's text line is
    // allowed to grow before eliding (share of screen width).
    property int columnRows: 6
    property real columnWidth: 0.22
    // Gap between TODAY and RECENT columns, in points.
    property real columnGap: 20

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

            visible: insetsKnown && empty
            animate: false

            // Window height is reserved from the full-size numeral so it
            // doesn't jump when the numeral shrinks on expand.
            readonly property real reservedHeight: modelData.height * root.scale
            readonly property real numeralTop: (modelData.height - reservedHeight) / 2
            left: 0
            right: 0
            top: numeralTop
            bottom: 0

            // Always expanded: small numeral on the left and the two centre
            // columns, with no initial large-numeral phase.
            readonly property bool expanded: true

            onVisibleChanged: {
                CursorUse.want(desk, visible && root.sand);
                root.anyVisible += visible ? 1 : -1;
                if (visible) {
                    root.now = Date.now();
                    content.opacity = 0;
                    fadeIn.restart();
                }
            }
            Component.onDestruction: {
                CursorUse.want(desk, false);
                if (visible)
                    root.anyVisible -= 1;
            }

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

                component CaptionLine: Text {
                    renderType: Text.NativeRendering
                    font.family: root.captionFont
                    font.pixelSize: root.captionSize
                    font.letterSpacing: 1
                    font.capitalization: Font.AllUppercase
                }

                DitheredText {
                    id: numeral
                    // Centred while small; sitting just left of the centre
                    // columns while expanded. Behavior animates the slide.
                    x: desk.expanded ? columns.x - implicitWidth - desk.modelData.width * root.expandedNumeralGap : (parent.width - implicitWidth) / 2
                    y: (desk.reservedHeight - implicitHeight) / 2
                    text: desk.workspace ? String(desk.workspace.number) : ""
                    glyphHeight: desk.modelData.height * root.scale * (desk.expanded ? root.expandedNumeralFactor : 1)
                    fontFamily: root.fontFamily
                    color: Theme.palette.fg
                    dot: root.dot
                    fade: root.fade
                    grain: root.grain
                    // Each desk gets its own mottling.
                    seed: (desk.workspace?.number ?? 0) * 13.37

                    Behavior on x {
                        NumberAnimation {
                            duration: root.expandDuration
                            easing.type: Easing.InOutQuad
                        }
                    }
                    Behavior on glyphHeight {
                        NumberAnimation {
                            duration: root.expandDuration
                            easing.type: Easing.InOutQuad
                        }
                    }
                    Behavior on y {
                        NumberAnimation {
                            duration: root.expandDuration
                            easing.type: Easing.InOutQuad
                        }
                    }
                }

                // The two centre columns: today's meetings on the left, the
                // last tt-tracked tasks on the right. Visible only once the
                // desk has been idle long enough to expand.
                Row {
                    id: columns
                    y: (desk.reservedHeight - height) / 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.columnGap
                    opacity: desk.expanded ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.expandDuration
                            easing.type: Easing.InQuad
                        }
                    }

                    readonly property real colW: desk.modelData.width * root.columnWidth

                    Column {
                        width: columns.colW
                        spacing: 8

                        CaptionLine {
                            text: "today"
                            color: Theme.palette.muted
                        }

                        Repeater {
                            model: MeetingsBackend.events.slice(0, root.columnRows)
                            delegate: Row {
                                spacing: 10
                                required property var modelData
                                readonly property bool past: !!(modelData && modelData.end && modelData.end < root.now)
                                readonly property bool now: !!(modelData && modelData.start <= root.now && modelData.end > root.now)
                                CaptionLine {
                                    text: parent.modelData ? Qt.formatTime(new Date(parent.modelData.start), "HH:mm") : ""
                                    color: parent.past ? Theme.palette.muted : parent.now ? Theme.palette.rose : Theme.palette.fg1
                                }
                                CaptionLine {
                                    text: parent.modelData ? (parent.modelData.subject || "") : ""
                                    color: parent.past ? Theme.palette.muted : Theme.palette.fg
                                    font.capitalization: Font.MixedCase
                                    width: columns.colW - 70
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // A free day: say so warmly rather than leave the
                        // column blank.
                        Column {
                            spacing: 2
                            visible: MeetingsBackend.events.length === 0
                            CaptionLine {
                                text: "no meetings today"
                                color: Theme.palette.fg1
                            }
                            CaptionLine {
                                text: "The whole day is yours \u2014 enjoy the quiet."
                                color: Theme.palette.muted
                                font.capitalization: Font.MixedCase
                                font.pixelSize: root.captionSize - 1
                                width: columns.colW
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Column {
                        width: columns.colW
                        spacing: 8

                        CaptionLine {
                            text: "recent"
                            color: Theme.palette.muted
                        }

                        Repeater {
                            model: TtTasks.tasks
                            delegate: Column {
                                id: taskItem
                                spacing: 2
                                required property var modelData
                                CaptionLine {
                                    text: taskItem.modelData ? (taskItem.modelData.task || "") : ""
                                    color: Theme.palette.fg
                                }
                                CaptionLine {
                                    text: taskItem.modelData ? (taskItem.modelData.note || "") : ""
                                    color: Theme.palette.muted
                                    font.capitalization: Font.MixedCase
                                    font.pixelSize: root.captionSize - 1
                                    width: columns.colW
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        CaptionLine {
                            text: "no recent tasks"
                            color: Theme.palette.muted
                            visible: TtTasks.tasks.length === 0
                        }
                    }
                }
            }
        }
    }
}
