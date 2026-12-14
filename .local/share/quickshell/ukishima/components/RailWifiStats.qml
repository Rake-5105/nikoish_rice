pragma ComponentBehavior: Bound
import QtQuick
import "../Singletons"
import QtQuick.Controls
import Quickshell.Io

Item {
    id: stats
    property real s: 1
    property bool connected: false
    property bool radioOn: false
    property real level: 0
    property bool hovered: false
    property string ssid: ""
    property string iface: "wlo1"
    property color ink: Theme.cream
    property color muted: Theme.cream
    readonly property bool sampling: visible && connected && radioOn
    property real lastRx: -1
    property real lastTx: -1
    property real lastTime: 0
    property real rx: 0
    property real tx: 0
    property bool ready: false
    readonly property int lit: connected && radioOn ? Math.max(1, Math.min(4, Math.ceil(level * 4))) : 0

    implicitWidth: readout.implicitWidth
    implicitHeight: readout.implicitHeight
    width: implicitWidth
    height: implicitHeight

    function resetCounters() {
        lastRx = -1; lastTx = -1; lastTime = 0;
        rx = 0; tx = 0; ready = false;
    }
    function sample() {
        if (sampling && !reader.running) reader.running = true;
    }
    function updateCounters(raw) {
        if (!sampling) return;
        const a = raw.trim().split(/\s+/);
        if (a.length !== 2) { resetCounters(); return; }
        const r = Number(a[0]), t = Number(a[1]), now = Date.now();
        if (!Number.isFinite(r) || !Number.isFinite(t)) { resetCounters(); return; }
        const dt = (now - lastTime) / 1000;
        if (lastRx >= 0 && dt > 0 && dt < 5 && r >= lastRx && t >= lastTx) {
            rx = (r - lastRx) / dt; tx = (t - lastTx) / dt; ready = true;
        } else { rx = 0; tx = 0; ready = false; }
        lastRx = r; lastTx = t; lastTime = now;
    }
    function speed(n) {
        if (n >= 1000000) return (n / 1000000).toFixed(1) + " MB/s";
        return (n / 1000).toFixed(0) + " KB/s";
    }

    onSamplingChanged: { resetCounters(); if (sampling) sample(); }
    onIfaceChanged: resetCounters()
    onSsidChanged: resetCounters()

    Process {
        id: reader
        command: ["/usr/bin/cat", "/sys/class/net/" + stats.iface + "/statistics/rx_bytes", "/sys/class/net/" + stats.iface + "/statistics/tx_bytes"]
        stdout: StdioCollector {
            onStreamFinished: stats.updateCounters(text)
        }
        onExited: (code) => { if (code !== 0) stats.resetCounters(); }
    }
    Timer {
        interval: 1000
        running: stats.sampling
        repeat: true
        triggeredOnStart: true
        onTriggered: stats.sample()
    }
    Row {
        id: readout
        anchors.centerIn: parent
        spacing: 6 * stats.s
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2 * stats.s
            height: 14 * stats.s
            Repeater {
                model: 4
                delegate: Rectangle {
                    required property int index
                    anchors.bottom: parent.bottom
                    width: 3 * stats.s
                    height: (5 + index * 3) * stats.s
                    radius: 1.5 * stats.s
                    color: index < stats.lit ? stats.ink : Qt.rgba(0.5, 0.5, 0.5, 0.35)
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: stats.connected && stats.radioOn
            text: "↓ " + (stats.ready ? stats.speed(stats.rx) : "—")
            color: stats.ink
            font.family: "JetBrainsMono NF"
            font.pixelSize: 10.5 * stats.s
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: stats.connected && stats.radioOn
            text: "↑ " + (stats.ready ? stats.speed(stats.tx) : "—")
            color: stats.muted
            font.family: "JetBrainsMono NF"
            font.pixelSize: 10.5 * stats.s
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !stats.connected || !stats.radioOn
            text: stats.radioOn ? "Offline" : "Off"
            color: stats.muted
            font.pixelSize: 10.5 * stats.s
        }
    }
    ToolTip.visible: hovered && visible
    ToolTip.delay: 600
    ToolTip.text: !radioOn ? "Wi-Fi off" : !connected ? "Wi-Fi disconnected" : (ssid || iface) + " · " + Math.round(level * 100) + "%"
}
