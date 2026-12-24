import QtQuick

// Dark Windows 7 glass for the charms, panes, menus and app bar: the
// blurred wallpaper, a smoky tint, a light top edge and a faint diagonal
// reflection.
Item {
    id: panel
    property color tint: "#0d1826"
    property real tintOpacity: 0.84
    property real radius: 0
    property bool edgeTop: true
    property bool edgeLeft: false

    ShaderEffectSource {
        anchors.fill: parent
        sourceItem: root.blurLayer
        sourceRect: {
            var _x = panel.x + panel.width + panel.y + panel.height + (panel.parent ? panel.parent.x + panel.parent.y : 0)
            var p = panel.mapToItem(root.contentItem, 0, 0)
            return Qt.rect(p.x, p.y, panel.width, panel.height)
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.radius
        color: panel.tint
        opacity: panel.tintOpacity
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.02) }
            GradientStop { position: 0.36; color: Qt.rgba(1, 1, 1, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
        }
    }
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: Math.min(parent.height * 0.5, 60)
        radius: panel.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }
    Rectangle {
        visible: panel.edgeTop
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 1
        color: Qt.rgba(1, 1, 1, 0.45)
    }
    Rectangle {
        visible: panel.edgeLeft
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        width: 1
        color: Qt.rgba(1, 1, 1, 0.35)
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.radius
        color: "transparent"
        border.color: Qt.rgba(0, 0, 0, 0.6)
        border.width: 1
    }
}
