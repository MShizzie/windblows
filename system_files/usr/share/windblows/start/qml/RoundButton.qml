import QtQuick

// The round outlined buttons of Windows 8.1 (power, search, the Apps arrow),
// with a Windows 7 glass bubble when you point at them.
Item {
    id: btn
    property string glyph: ""
    property string label: ""
    property real size: Math.round(root.height * 0.04)
    property bool bare: false          // the glyph already draws its own circle
    property bool focusRing: false
    property bool checked: false
    signal clicked()
    width: size
    height: size + (label ? labelText.height + 4 : 0)

    Rectangle {
        id: bubble
        width: btn.size; height: btn.size
        radius: width / 2
        color: "transparent"
        border.width: btn.bare ? 0 : Math.max(1.5, btn.size * 0.06)
        border.color: "white"
        Rectangle {
            anchors.fill: parent
            anchors.margins: btn.bare ? btn.size * 0.04 : parent.border.width
            radius: width / 2
            visible: mouse.containsMouse || btn.checked || mouse.pressed
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, mouse.pressed ? 0.25 : 0.45) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.12) }
                GradientStop { position: 0.51; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(0.6, 0.85, 1, mouse.pressed ? 0.15 : 0.35) }
            }
        }
        Glyph {
            anchors.centerIn: parent
            name: btn.glyph
            size: btn.bare ? btn.size : btn.size * 0.52
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: width / 2
            color: "transparent"
            border.color: "white"
            border.width: 2
            visible: btn.focusRing
        }
    }
    Text {
        id: labelText
        visible: !!btn.label
        anchors.top: bubble.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: bubble.horizontalCenter
        text: btn.label
        color: "white"
        font.family: theme.font
        font.pixelSize: Math.max(11, btn.size * 0.28)
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: btn.clicked()
    }
}
