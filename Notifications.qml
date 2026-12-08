import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Cocoa
import Quickshell.Wayland

// The visible side of Notify: a column stacking downwards from the top-right
// of the primary display, in the opposite appearance to the system (light cards
// in dark mode, dark in light), a title in Pixel Operator SC small caps over
// the body. Each banner fades in on insert, waits Notify.displaySeconds, then
// fades out and removes itself from Notify.model. Click to dismiss early.
// Error cards are the theme's love with white text; sticky ones skip the wait
// and carry a close mark, staying until clicked. Set up once in
// shell.qml; widgets talk to the Notify singleton, not to this.
DeskWidget {
    id: root

    // One per display (shell.qml's Variants sets modelData), shown only on
    // the display with keyboard focus: a panel cannot move between screens
    // once made, so the stack moves by swapping which copy is up. Until
    // OmniWM names a focused display, the primary shows them.
    readonly property bool onFocusedScreen: {
        const focused = OmniWM.focusedScreen();
        return focused ? Screens.key(focused) === Screens.key(modelData) : modelData === Quickshell.screens[0];
    }
    // Never on the lock screen: the Overlay layer draws above it, and
    // anyone at the Mac could read the cards.
    readonly property bool locked: SessionLock.isLocked
    visible: insetsKnown && onFocusedScreen && !locked

    // Placement: top-right corner, offset in points.
    property real topOffset: 36
    property real rightOffset: 12
    property real cardWidth: 260
    property real cardSpacing: 6

    top: topOffset
    right: rightOffset
    // Above every window, like a real notification banner.
    // Overlay, not Top, so banners stay above the Dock. Top now maps to the
    // Floating window level, which sits below the Dock (where the focus ring
    // and other Top-layer surfaces want to be).
    deskLayer: WlrLayer.Overlay
    // Click-through while nothing is shown, so the top-right isn't a dead zone.
    interactive: Notify.model.count > 0
    implicitWidth: cardWidth
    implicitHeight: Math.max(1, column.implicitHeight)

    ColumnLayout {
        id: column
        anchors.right: parent.right
        anchors.top: parent.top
        width: root.cardWidth
        spacing: root.cardSpacing

        Repeater {
            // Only the focused copy builds cards, so the others hold no
            // delegates or timers. Moving focus rebuilds them there, each
            // with a fresh dismiss timer.
            // Built only while unlocked, too: cards that arrive while
            // locked wait in Notify.model and get their full time on screen
            // after unlocking, not dismissed unseen behind the lock.
            model: root.onFocusedScreen && !root.locked ? Notify.model : null

            delegate: Rectangle {
                id: card
                required property int index
                required property int nid
                required property string title
                required property string body
                // Variants, from Notify.send's options.
                required property bool error
                required property bool sticky
                // Where a click takes you, if anywhere (see Notify.activate).
                required property string window
                required property string command

                // Error cards are love with white text; the rest follow the
                // inverse palette.
                readonly property color titleColor: error ? "white" : Theme.inversePalette.fg
                readonly property color bodyColor: error ? "white" : Theme.inversePalette.fg1

                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                implicitHeight: content.implicitHeight + 16
                radius: 6
                color: error ? Theme.inversePalette.love : Theme.inversePalette.bg0
                border.color: error ? Qt.darker(Theme.inversePalette.love, 1.15) : Theme.inversePalette.bg1
                border.width: 1
                opacity: 0
                scale: 0.98

                // Fade/slide in on insert, fade out on dismiss timer.
                Component.onCompleted: {
                    opacity = 1;
                    scale = 1;
                    // Sticky cards wait for a click.
                    if (!sticky)
                        life.start();
                }
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Timer {
                    id: life
                    interval: Notify.displaySeconds * 1000
                    onTriggered: card.dismiss()
                }

                function dismiss() {
                    card.opacity = 0;
                    gone.start();
                }
                Timer {
                    id: gone
                    interval: 200
                    onTriggered: Notify.dismiss(card.nid)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Notify.activate(card.window, card.command);
                        card.dismiss();
                    }
                }

                ColumnLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: card.title.length > 0 || card.sticky

                        Text {
                            Layout.fillWidth: true
                            text: card.title
                            color: card.titleColor
                            font.family: Theme.numeral
                            // 16px: Pixel Operator's own grid, so it stays crisp.
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            // Lowercase in a small-caps face: every letter a small
                            // capital of one height, no tall initials.
                            font.capitalization: Font.AllLowercase
                            elide: Text.ElideRight
                        }
                        // A sticky card's close mark: it stays until clicked.
                        Text {
                            Layout.alignment: Qt.AlignTop
                            visible: card.sticky
                            text: "×"
                            color: card.titleColor
                            opacity: 0.7
                            font.family: Theme.numeral
                            font.pixelSize: 16
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.body
                        color: card.bodyColor
                        font.family: Theme.sans
                        font.pointSize: 13
                        wrapMode: Text.Wrap
                        visible: text.length > 0
                    }
                }
            }
        }
    }
}
