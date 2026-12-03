import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// The visible side of Notify: a column stacking downwards from the top-right
// of the primary display, dark cards with light Pixel Code 11pt text. Each
// banner fades in on insert, waits Notify.displaySeconds, then fades out and
// removes itself from Notify.model. Click to dismiss early. Set up once in
// shell.qml; widgets talk to the Notify singleton, not to this.
DeskWidget {
    id: root

    // Lives on the primary. DeskWidget.modelData no longer falls back to
    // Quickshell.screens[0] on its own (that fallback caused secondaries to
    // briefly read the primary's inset during construction and pin
    // off-screen), so we set it here explicitly.
    modelData: Quickshell.screens[0]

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
            model: Notify.model

            delegate: Rectangle {
                id: card
                required property int index
                required property int nid
                required property string title
                required property string body
                required property string subtitle

                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                implicitHeight: content.implicitHeight + 16
                radius: 6
                color: Theme.palette.bg0
                border.color: Theme.palette.bg1
                border.width: 1
                opacity: 0
                scale: 0.98

                // Fade/slide in on insert, fade out on dismiss timer.
                Component.onCompleted: {
                    opacity = 1;
                    scale = 1;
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
                    onClicked: card.dismiss()
                }

                ColumnLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: card.title
                        color: Theme.palette.fg
                        font.family: Theme.numeral
                        font.pointSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        visible: text.length > 0
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.body
                        color: Theme.palette.fg1
                        font.family: Theme.sans
                        font.pointSize: 11
                        wrapMode: Text.Wrap
                        visible: text.length > 0
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.subtitle
                        color: Theme.palette.muted
                        font.family: Theme.sans
                        font.pointSize: 11
                        wrapMode: Text.Wrap
                        visible: text.length > 0
                    }
                }
            }
        }
    }
}
