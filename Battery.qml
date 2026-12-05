import QtQuick
import Quickshell.Services.UPower

// Port of battery.jsx. Reads the battery from IOKit as it changes rather than
// polling `pmset` every minute. Hidden, taking no space in a RightStack, on a
// machine without a battery.
Item {
    id: root

    readonly property var device: UPower.displayDevice
    // Below this percentage the meter's head pip turns red.
    property int lowBelow: 10

    visible: device?.isPresent ?? false
    implicitWidth: meter.implicitWidth + 8 // padding: 0 4px
    implicitHeight: 28

    BatteryMeter {
        id: meter
        // Nudged down by the same 2pt as the clocks, so the pips sit on the
        // DateTime digits' optical centre line rather than the geometric one.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        percent: Math.round((root.device?.percentage ?? 0) * 100)
        charging: root.device?.state === UPowerDeviceState.Charging
        pluggedIn: root.device?.isPresent === true && !UPower.onBattery
        low: percent < root.lowBelow
        lit: Theme.palette.fg1
        // muted, not fg0: in dark mode fg0 is brighter than fg1.
        unlit: Theme.palette.muted
        lowColor: Theme.palette.red
    }
}
