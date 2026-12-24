import QtQuick

// Controller button hints along the bottom, shown while a controller is in use.
Row {
    id: bar
    property string mode: "start"
    spacing: Math.round(root.height * 0.02)
    readonly property real px: Math.max(12, Math.round(root.height * 0.017))

    readonly property var items: {
        switch (mode) {
        case "osk": return []
        case "menu": case "calendar": return [["A", "Select"], ["B", "Back"]]
        case "appbar": return [["A", "Select"], ["B", "Done"]]
        case "search": return [["A", "Open"], ["Y", "Keyboard"], ["B", "Back"]]
        case "settings": case "charms": return [["A", "Select"], ["B", "Back"]]
        case "apps": return [["A", "Open"], ["X", "Pin"], ["Y", "Search"], ["LB RB", "Letters"], ["View", "Start"], ["B", "Back"]]
        case "switcher": return [["A", "Switch"], ["X", "Close"], ["B", "Back"]]
        default: return [["A", "Open"], ["X", "Options"], ["Y", "Search"], ["Menu", "Charms"], ["View", "All apps"], ["B", "Desktop"]]
        }
    }

    Repeater {
        model: bar.items
        Row {
            spacing: Math.round(bar.px * 0.45)
            Rectangle {
                readonly property bool round: modelData[0].length === 1
                height: bar.px * 1.55
                width: round ? height : btnText.width + bar.px
                radius: round ? height / 2 : height * 0.3
                anchors.verticalCenter: parent.verticalCenter
                color: {
                    switch (modelData[0]) {
                    case "A": return "#3f9f3a"
                    case "B": return "#c8312b"
                    case "X": return "#2f6fd0"
                    case "Y": return "#d9a81c"
                    }
                    return "#3a4552"
                }
                border.color: Qt.rgba(1, 1, 1, 0.6)
                Rectangle {
                    x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.48
                    radius: parent.radius
                    color: Qt.rgba(1, 1, 1, 0.25)
                }
                Text {
                    id: btnText
                    anchors.centerIn: parent
                    text: modelData[0]
                    color: "white"
                    font.family: theme.fontSemibold
                    font.pixelSize: bar.px * 0.85
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData[1]
                color: "white"
                font.family: theme.font
                font.pixelSize: bar.px
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
            }
        }
    }
}
