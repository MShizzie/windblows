/*
    WindBlows login splash: the orb on black and one line of text,
    the way Windows 7 says "Starting Windows".
    Based on the structure of Plasma's Breeze splash (GPL-2.0-or-later).
*/
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    color: "black"

    property int stage

    onStageChanged: {
        if (stage == 2) {
            fadeIn.running = true;
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        Image {
            id: orb
            readonly property real size: Kirigami.Units.gridUnit * 7
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -Kirigami.Units.gridUnit * 2
            asynchronous: true
            source: "images/orb.svg"
            sourceSize.width: size
            sourceSize.height: size

            SequentialAnimation on opacity {
                running: Kirigami.Units.longDuration > 1
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.55; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.55; to: 1; duration: 1100; easing.type: Easing.InOutSine }
            }
        }

        Text {
            anchors.top: orb.bottom
            anchors.topMargin: Kirigami.Units.gridUnit * 2
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#f2f4f7"
            font.family: "Selawik"
            font.pointSize: 16
            text: "Starting WindBlows"
            textFormat: Text.PlainText
        }
    }

    OpacityAnimator {
        id: fadeIn
        running: false
        target: content
        from: 0
        to: 1
        duration: Kirigami.Units.veryLongDuration * 2
        easing.type: Easing.InOutQuad
    }
}
