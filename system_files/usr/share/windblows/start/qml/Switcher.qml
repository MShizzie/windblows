import QtQuick

// Open windows down the left edge, like the Windows 8 app switcher.
Item {
    id: sw
    property bool active: false
    property int focusIndex: 0
    signal done()
    visible: wb.windows.length > 0
    readonly property real cell: width

    function nav(a) {
        var n = wb.windows.length
        if (n === 0) { done(); return true }
        switch (a) {
        case "up": focusIndex = Math.max(0, focusIndex - 1); return true
        case "down": focusIndex = Math.min(n - 1, focusIndex + 1); return true
        case "right": case "back": done(); return true
        case "accept": wb.activateWindow(wb.windows[focusIndex].id); return true
        case "options": wb.closeWindow(wb.windows[focusIndex].id); focusIndex = Math.max(0, Math.min(focusIndex, n - 2)); return true
        }
        return true
    }

    Column {
        spacing: Math.round(root.gap * 0.8)
        Repeater {
            model: wb.windows.slice(0, 6)
            Item {
                width: sw.cell
                height: sw.cell
                Glass {
                    anchors.fill: parent
                    tint: "#24405f"
                    lit: wmouse.containsMouse || (sw.active && sw.focusIndex === index)
                    radius: 3
                    blurSource: root.blurLayer
                    mapRoot: root.contentItem
                }
                Image {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -parent.height * 0.06
                    width: parent.width * 0.5; height: width
                    source: "image://icon/" + modelData.icon
                    sourceSize.width: Math.ceil(width); sourceSize.height: Math.ceil(width)
                }
                Text {
                    width: parent.width - 8
                    x: 4
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                    text: modelData.title
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: "white"
                    font.family: theme.font
                    font.pixelSize: Math.max(10, sw.cell * 0.12)
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: -4
                    color: "transparent"; border.color: "white"; border.width: 2
                    visible: sw.active && sw.focusIndex === index && root.showFocus
                }
                MouseArea {
                    id: wmouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: (e) => e.button === Qt.MiddleButton ? wb.closeWindow(modelData.id) : wb.activateWindow(modelData.id)
                }
            }
        }
    }
}
