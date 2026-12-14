import QtQuick
import Quickshell.Widgets

Item {
    id: card
    property var host: null
    property bool revealed: false
    property real uiScale: 1
    property color accent: "#A9C78F"
    readonly property var ctx: host ? host.context : null
    readonly property bool busy: ctx ? ctx.unlockInProgress : false
    readonly property bool failed: ctx ? ctx.showFailure : false
    readonly property int count: ctx ? ctx.currentText.length : 0
    readonly property string userLabel: host ? host.userName.toLowerCase() : "r4k3"
    readonly property color baseColor: "#1A1C18"
    readonly property color surfaceColor: Qt.lighter(baseColor, 1.3)
    width: 380 * uiScale
    height: 480 * uiScale
    opacity: revealed ? 0.7 : 0
    visible: opacity > 0
    enabled: revealed
    scale: revealed ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400 } }
    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

    FontLoader { id: regular; source: "../pixie/fonts/FlexRounded-R.ttf" }
    FontLoader { id: boldFont; source: "../pixie/fonts/FlexRounded-B.ttf" }

    Rectangle {
        anchors.fill: parent
        radius: 32 * card.uiScale
        color: card.failed ? "#442222" : card.baseColor
        Behavior on color { ColorAnimation { duration: 200 } }
    }

    ClippingRectangle {
        width: 120 * card.uiScale
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        y: 40 * card.uiScale
        radius: width / 2
        color: card.surfaceColor
        Image {
            id: profile
            anchors.fill: parent
            source: "../pixie/matched-avatar.jpg"
            fillMode: Image.PreserveAspectCrop
            smooth: true
            visible: status === Image.Ready
        }
        Text {
            anchors.centerIn: parent
            visible: !profile.visible
            text: card.userLabel.charAt(0).toUpperCase()
            color: card.accent
            font.family: boldFont.name
            font.pixelSize: 48 * card.uiScale
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 201 * card.uiScale
        text: card.userLabel
        color: "white"
        font.family: boldFont.name
        font.pixelSize: 24 * card.uiScale
        font.weight: Font.Bold
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 260 * card.uiScale
        width: 180 * card.uiScale
        height: 36 * card.uiScale
        radius: height / 2
        color: card.surfaceColor
        border.width: Math.max(1, card.uiScale)
        border.color: Qt.lighter(card.baseColor, 1.6)
        Text {
            anchors.centerIn: parent
            text: "Hyprland"
            color: "white"
            font.family: regular.name
            font.pixelSize: 14 * card.uiScale
            font.weight: Font.Medium
        }
    }

    // Visual only: Ukishima's existing raw-key handler owns password input.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 340 * card.uiScale
        width: 300 * card.uiScale
        height: 36 * card.uiScale
        radius: height / 2
        color: card.surfaceColor
        border.width: Math.max(1, 2 * card.uiScale)
        border.color: card.failed ? "#ff9696" : card.accent
        clip: true
        Text {
            anchors.fill: parent
            anchors.leftMargin: 8 * card.uiScale
            anchors.rightMargin: 8 * card.uiScale
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideLeft
            text: card.busy ? "Verifying..." : card.count > 0
                  ? Array(Math.min(card.count, 128) + 1).join("\u2022")
                  : card.failed ? "Incorrect password" : "Enter Password"
            color: card.failed ? "#ffb0b0" : card.count > 0 ? "white" : "#b6b6b6"
            font.family: regular.name
            font.pixelSize: 18 * card.uiScale
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 390 * card.uiScale
        width: 64 * card.uiScale
        height: width
        radius: width / 2
        color: card.busy ? Qt.lighter(card.baseColor, 1.6)
              : unlockMouse.pressed ? Qt.darker(card.accent, 1.1) : card.accent
        Text {
            anchors.centerIn: parent
            text: card.busy ? "\u22ef" : "\u2192"
            color: "white"
            font.pixelSize: 32 * card.uiScale
        }
        MouseArea {
            id: unlockMouse
            anchors.fill: parent
            enabled: card.ctx !== null && !card.busy && card.count > 0
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: card.ctx.tryUnlock()
        }
    }

    transform: Translate { id: shake }
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -8 * card.uiScale; duration: 55 }
        NumberAnimation { target: shake; property: "x"; to: 7 * card.uiScale; duration: 70 }
        NumberAnimation { target: shake; property: "x"; to: -4 * card.uiScale; duration: 70 }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 70 }
    }
    onFailedChanged: if (failed) shakeAnim.restart()
}
