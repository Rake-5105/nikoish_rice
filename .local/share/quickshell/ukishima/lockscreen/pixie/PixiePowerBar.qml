pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

Item {
    id: bar
    property real s: 1
    property color ink: "#A9C78F"
    property bool actionsEnabled: false
    property string pending: ""
    property string message: ""
    width: buttons.width
    height: buttons.height

    Process {
        id: powerProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                bar.message = "Power action failed"
                clearTimer.restart()
            }
        }
    }
    Timer {
        id: clearTimer
        interval: 4000
        onTriggered: {
            bar.pending = ""
            bar.message = ""
        }
    }
    function requestAction(action, label) {
        if (!bar.actionsEnabled || powerProc.running)
            return;
        if (action !== "suspend" && bar.pending !== action) {
            bar.pending = action;
            bar.message = "Click again to " + label.toLowerCase();
            clearTimer.restart();
            return;
        }
        bar.pending = "";
        bar.message = "";
        powerProc.command = ["/usr/bin/systemctl", "--no-ask-password", action];
        powerProc.running = true;
    }
    Row {
        id: buttons
        spacing: 12 * bar.s
        Repeater {
            model: [
                { glyph: "󰖔", action: "suspend", label: "Suspend" },
                { glyph: "󰜉", action: "reboot", label: "Restart" },
                { glyph: "󰐥", action: "poweroff", label: "Shutdown" }
            ]
            delegate: Rectangle {
                id: tile
                required property var modelData
                width: 44 * bar.s
                height: width
                radius: width / 2
                color: pointer.containsMouse || bar.pending === tile.modelData.action
                       ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    text: tile.modelData.glyph
                    font.family: "JetBrainsMono NF"
                    font.pixelSize: 26 * bar.s
                    color: bar.ink
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.requestAction(tile.modelData.action, tile.modelData.label)
                }
            }
        }
    }
    Text {
        anchors.top: buttons.bottom
        anchors.topMargin: 8 * bar.s
        anchors.right: buttons.right
        text: bar.message !== "" ? bar.message : ""
        color: bar.ink
        font.pixelSize: 14 * bar.s
    }
}
