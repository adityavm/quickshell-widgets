import QtQuick
import QtQuick.Layouts

// Two pixel glyphs for bluetooth peripherals I actually care about: the Corne
// split keyboard, and a pair of AirPods. Each appears only while the device
// is connected; the whole widget hides (taking no space in the stack) when
// neither is.
//
// The glyphs sit in a rounded pill that grows and shrinks (animated) as
// devices come and go. The pill is tinted relative to what the wallpaper is
// showing beneath it — darker than the wallpaper in dark mode, lighter in
// light mode — using the Backdrop luma map (same source the FocusRing uses).
//
// Shared state (probe + connect/disconnect banners) lives in the
// BluetoothState singleton, so a multi-display shell doesn't poll twice or
// fire two notifications.
Item {
    id: root

    // The display this widget is on, so Backdrop can look up the wallpaper
    // luma under it. Without it we fall back to the theme palette.
    property var screen: null

    readonly property bool corneConnected: BluetoothState.corneConnected
    readonly property bool airpodsConnected: BluetoothState.airpodsConnected

    // How far the pill's tint sits away from the wallpaper's own brightness,
    // 0..1. Positive in light mode, negative in dark mode; applied on top of
    // the luma under the pill.
    property real tintShift: 0.18
    // The pill's alpha: leaves the wallpaper partly visible through it, so
    // the "relative to wallpaper" feel survives when the luma map is stale.
    property real pillAlpha: 0.72

    visible: corneConnected || airpodsConnected
    implicitWidth: pill.implicitWidth
    implicitHeight: pill.implicitHeight

    // Wallpaper brightness directly beneath the pill's centre, 0 (black) to 1
    // (white), or null before the first luma reading. The map updates every
    // hour and after light/dark switches, so this re-evaluates whenever
    // Backdrop.maps changes.
    readonly property var wallpaperLuma: {
        const maps = Backdrop.maps; // dependency
        if (!root.screen || !root.visible)
            return null;
        const p = pill.mapToGlobal(pill.width / 2, pill.height / 2);
        return Backdrop.lumaAt(root.screen, p.x, p.y);
    }

    readonly property color pillColor: {
        // Fallback greyscale value when the wallpaper hasn't been read yet.
        const fallback = Theme.dark ? 0.18 : 0.88;
        const base = wallpaperLuma ?? fallback;
        const shift = Theme.dark ? -root.tintShift : root.tintShift;
        const v = Math.max(0, Math.min(1, base + shift));
        return Qt.rgba(v, v, v, root.pillAlpha);
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        // Nudged down by the same 2pt as the battery pips and the clocks,
        // so the glyphs sit on the clocks' optical centre line.
        anchors.verticalCenterOffset: 2
        // 6pt padding either side of the icons, 6pt top and bottom.
        implicitWidth: row.implicitWidth + 12
        implicitHeight: row.implicitHeight + 12
        radius: height / 2
        color: root.pillColor
        antialiasing: true

        // Grow / shrink smoothly when a device connects or disconnects.
        Behavior on implicitWidth {
            NumberAnimation {
                duration: 200
                easing.type: Easing.InOutCubic
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 300
            }
        }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 10

            // Corne split keyboard: two 3×3 key blocks with a 2-key thumb
            // cluster under each half, mirrored across a 1-cell gap.
            PixelIcon {
                visible: root.corneConnected
                tint: Theme.palette.fg1
                bitmap: [
                    "XXX.XXX",
                    "XXX.XXX",
                    "XXX.XXX",
                    ".XX.XX."
                ]
            }

            // AirPods: two buds (2×2) with tapered stems (1×2) hanging below,
            // sat shoulder-to-shoulder with a single-cell gap.
            PixelIcon {
                visible: root.airpodsConnected
                tint: Theme.palette.fg1
                bitmap: [
                    "XX.XX",
                    "XX.XX",
                    ".X.X.",
                    ".X.X."
                ]
            }
        }
    }
}
