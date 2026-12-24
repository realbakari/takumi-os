// Bluetooth devices speak as they connect, by themselves or because you asked: their name, and the battery they report.
// Once more when one runs low. BlueZ says all of it, so nothing is asked on a clock. See docs/bluetooth.md.
import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io
import "../Look"

QtObject {
    id: devices
    required property var core             // CoreState
    readonly property int low: 15          // percent, as the computer's own battery (Rest.qml)
    // What was connected before the shell started is no news.
    property bool settled: false
    property Timer settle: Timer { interval: 4000; running: true; onTriggered: devices.settled = true }

    function connected(name, kind, level) {
        const said = Words.tr("Connected to {name}", { name: name });
        // Asked for in the Core, it has just been said there (takumi bluetooth connect): only the battery is news.
        if (level < 0 && core.flash?.title === said) return;
        core.notice(glyph(kind), said, level >= 0 ? Words.tr("Battery {percent}%", { percent: level }) : "", -1);
    }
    function runsLow(name, kind, level) {
        core.notice(glyph(kind), Words.tr("{name} needs charging soon", { name: name }), Words.tr("Battery {percent}%", { percent: level }), -1);
    }
    // BlueZ's own icon name for what a device is: audio-headset, audio-headphones, input-mouse, phone…
    function glyph(kind) { return /^audio-head/.test(kind) ? "headphones" : "bt"; }

    property Instantiator each: Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            id: device
            required property var modelData
            readonly property bool here: modelData.connected && modelData.paired
            readonly property int level: modelData.batteryAvailable ? Math.round(modelData.battery * 100) : -1
            // The output can arrive after BlueZ, even at login when notices are quiet. Stop
            // waiting on disconnect. A battery change must never undo a manual output choice.
            property Process route: Process {
                command: ["takumi", "audio", "bluetooth", device.modelData.address]
                running: device.here && !!device.modelData.address && !/^(input-|phone$)/.test(device.modelData.icon)
            }
            property bool toldLow: false
            onHereChanged: {
                toldLow = false;
                if (here && devices.settled) hear.restart(); else hear.stop();
            }
            // The battery comes a moment after the connection: said with it when it comes in time, without it when not.
            onLevelChanged: {
                if (hear.running) { if (level >= 0) hear.say(); return; }
                if (!here || !devices.settled || level < 0) return;
                if (level > devices.low + 5) toldLow = false;
                else if (level <= devices.low && !toldLow) { toldLow = true; devices.runsLow(modelData.name, modelData.icon, level); }
            }
            property Timer hear: Timer {
                interval: 2500
                function say() {
                    stop();
                    device.toldLow = device.level >= 0 && device.level <= devices.low;
                    devices.connected(device.modelData.name, device.modelData.icon, device.level);
                }
                onTriggered: say()
            }
        }
    }
}
