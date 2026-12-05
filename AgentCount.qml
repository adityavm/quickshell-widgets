import QtQuick
import QtQuick.Layouts

// One of Agents' counts: a number in the pixel font, hidden at zero.
Text {
    property int count

    visible: count > 0
    Layout.alignment: Qt.AlignVCenter
    // Pixel Operator's figures sit high; the same nudge as the clock.
    Layout.topMargin: 2
    text: String(count)
    renderType: Text.NativeRendering
    font.family: Theme.numeral
    // 16px: Pixel Operator's own grid.
    font.pixelSize: 16
}
