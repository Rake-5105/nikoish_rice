import QtQuick
import QtQuick.Effects
import "../pixie"

Item {
    id: root

    property var host: null
    property bool revealed: false
    property date now: new Date()

    readonly property color accent: "#A9C78F"
    readonly property real s: Math.min(width / 1920, height / 1080)

    FontLoader {
        id: pixieFont
        source: "../pixie/fonts/FlexRounded-R.ttf"
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Item {
        anchors.fill: parent
        opacity: root.host ? root.host.held : 1

        Image {
            id: wallpaper
            anchors.fill: parent
            source: "../pixie/background.jpg"
            fillMode: Image.PreserveAspectCrop
        }

        MultiEffect {
            anchors.fill: parent
            source: wallpaper
            blurEnabled: true
            blur: root.revealed ? 1 : 0
            opacity: root.revealed ? 1 : 0
            autoPaddingEnabled: false

            Behavior on blur {
                NumberAnimation { duration: 400 }
            }

            Behavior on opacity {
                NumberAnimation { duration: 400 }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: root.revealed ? 0.6 : 0.4

            Behavior on opacity {
                NumberAnimation { duration: 400 }
            }
        }

        Text {
            x: 60 * root.s
            y: 50 * root.s
            text: Qt.formatDateTime(root.now, "dddd, MMMM d")
            color: root.accent
            font.family: pixieFont.name
            font.pixelSize: 22 * root.s
        }

        Item {
            anchors.fill: parent
            opacity: root.revealed ? 0 : 1

            Behavior on opacity {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.InOutQuad
                }
            }

            PixieClock {
                anchors.centerIn: parent
                scale: root.s
                fontFamily: pixieFont.name
                baseAccent: root.accent
                use24HourClock: true
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 45 * root.s
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Press any key to unlock"
                color: "#E3E3DC"
                opacity: 0.6
                font.family: pixieFont.name
                font.pixelSize: 16 * root.s
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.revealed
            onClicked: root.revealed = true
        }

        PixiePowerBar {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 30 * root.s
            anchors.rightMargin: 40 * root.s
            s: root.s
            ink: root.accent
            z: 100
            actionsEnabled: root.host !== null
                            && !root.host.context.unlockInProgress
                            && !root.host.closing
        }

        PixieMatchedCard {
            id: loginCard
            anchors.centerIn: parent
            host: root.host
            revealed: root.revealed
            uiScale: root.s
            accent: root.accent
        }
    }
}
