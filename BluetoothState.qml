pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One probe, shared across every display. The Bluetooth widget is
// instantiated once per screen (shell.qml's Variants over Quickshell.screens),
// so polling and notifying from the widget itself would fire two of
// everything on a multi-display setup — that's what this singleton exists
// to avoid.
//
// `system_profiler SPBluetoothDataType -json` returns in ~200ms and lists
// only connected devices under `device_connected`; polled every 15s, a
// bluetooth link coming up or dropping doesn't need faster feedback than
// that from a status indicator.
Singleton {
    id: root

    property bool corneConnected: false
    property bool airpodsConnected: false

    // Matched case-insensitively against the device's bluetooth name.
    property string corneNameMatch: "corne"
    // The user has renamed their AirPods, so match on Apple's minorType
    // ("Headphones") as well as names containing "pods".
    property string airpodsNameMatch: "pods"

    // Friendly names used in the connect / disconnect banners.
    property string corneLabel: "Corne"
    property string airpodsLabel: "AirPods"

    // We only start sending banners after the first successful probe: on a
    // fresh shell (or a QML hot-reload) the flags flip from their defaults
    // to the real state, which isn't a connection event the user caused.
    property bool _primed: false

    onCorneConnectedChanged: if (_primed) _announce(corneLabel, corneConnected)
    onAirpodsConnectedChanged: if (_primed) _announce(airpodsLabel, airpodsConnected)

    function _announce(label, connected) {
        Notify.send("Bluetooth", `${label} ${connected ? "connected" : "disconnected"}`);
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    Process {
        id: probe
        // -json is faster than the plain report and easy to parse. Errors go
        // to /dev/null so a transient bluetoothd hiccup doesn't spam logs.
        command: ["/bin/sh", "-c", "system_profiler SPBluetoothDataType -json 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                let corne = false;
                let airpods = false;
                try {
                    const data = JSON.parse(text);
                    const connected = (data.SPBluetoothDataType?.[0]?.device_connected) ?? [];
                    const corneNeedle = root.corneNameMatch.toLowerCase();
                    const podsNeedle = root.airpodsNameMatch.toLowerCase();
                    for (const entry of connected) {
                        for (const name in entry) {
                            const info = entry[name] ?? {};
                            const lowered = name.toLowerCase();
                            if (lowered.includes(corneNeedle))
                                corne = true;
                            if (lowered.includes(podsNeedle) || info.device_minorType === "Headphones")
                                airpods = true;
                        }
                    }
                    // Only a successful parse primes the notifier: a failed
                    // probe mustn't look like everything just disconnected.
                    root.corneConnected = corne;
                    root.airpodsConnected = airpods;
                    root._primed = true;
                } catch (e) {
                    // Keep the previous state; a parse failure is almost
                    // always system_profiler returning nothing mid-sleep.
                }
            }
        }
    }
}
