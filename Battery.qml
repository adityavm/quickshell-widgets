import QtQuick
import Quickshell.Services.UPower

// Port of battery.jsx. Reads the battery from IOKit as it changes rather than
// polling `pmset` every minute. Hidden, taking no space in a RightStack, on a
// machine without a battery.
Item {
    id: root

    readonly property var device: UPower.displayDevice

    visible: device?.isPresent ?? false
    implicitWidth: meter.implicitWidth + 8 // padding: 0 4px
    implicitHeight: 28

    BatteryMeter {
        id: meter
        anchors.centerIn: parent
        percent: Math.round((root.device?.percentage ?? 0) * 100)
        charging: root.device?.state === UPowerDeviceState.Charging
        lit: Theme.palette.fg1
        unlit: Theme.palette.bg3
    }
}
