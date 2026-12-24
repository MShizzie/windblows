import QtQuick

// The Windows 7 clock flyout: a clock and this month's calendar.
Item {
    id: cal
    property bool active: false
    property date now: new Date()
    property date shown: new Date()
    anchors.fill: parent
    visible: active
    z: 50

    function open() { now = new Date(); shown = new Date(now.getFullYear(), now.getMonth(), 1); active = true }
    function close() { active = false }
    function shift(months) { shown = new Date(shown.getFullYear(), shown.getMonth() + months, 1) }

    function nav(a) {
        switch (a) {
        case "left": case "lb": case "up": shift(-1); return true
        case "right": case "rb": case "down": shift(1); return true
        case "accept": case "back": close(); return true
        }
        return true
    }

    Timer { interval: 1000; running: cal.active; repeat: true; onTriggered: cal.now = new Date() }
    MouseArea { anchors.fill: parent; onClicked: cal.close() }

    Item {
        id: box
        width: Math.round(root.height * 0.5)
        height: Math.round(root.height * 0.56)
        anchors.centerIn: parent
        GlassPanel { anchors.fill: parent; radius: 4; tint: "#0b1726"; tintOpacity: 0.9 }
        MouseArea { anchors.fill: parent }
        Column {
            anchors.fill: parent
            anchors.margins: Math.round(box.width * 0.06)
            spacing: Math.round(box.height * 0.025)
            Text {
                text: Qt.formatTime(cal.now, "h:mm:ss AP")
                color: "white"; font.family: theme.fontLight
                font.pixelSize: Math.round(box.height * 0.1)
            }
            Text {
                text: Qt.formatDate(cal.now, "dddd, MMMM d, yyyy")
                color: "#9fd4ff"; font.family: theme.font
                font.pixelSize: Math.round(box.height * 0.035)
            }
            Item {
                width: parent.width; height: Math.round(box.height * 0.08)
                RoundButton { glyph: "back"; bare: true; size: parent.height * 0.8; anchors.verticalCenter: parent.verticalCenter; onClicked: cal.shift(-1) }
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDate(cal.shown, "MMMM yyyy")
                    color: "white"; font.family: theme.fontSemilight
                    font.pixelSize: Math.round(box.height * 0.045)
                }
                RoundButton { glyph: "back"; bare: true; rotation: 180; size: parent.height * 0.8; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; onClicked: cal.shift(1) }
            }
            Grid {
                id: grid
                columns: 7
                readonly property real cw: parent.width / 7
                readonly property int lead: cal.shown.getDay()
                readonly property int days: new Date(cal.shown.getFullYear(), cal.shown.getMonth() + 1, 0).getDate()
                Repeater {
                    model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
                    Text { width: grid.cw; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Qt.rgba(1, 1, 1, 0.6)
                           font.family: theme.font; font.pixelSize: Math.round(box.height * 0.032) }
                }
                Repeater {
                    model: 42
                    Item {
                        width: grid.cw; height: Math.round(box.height * 0.075)
                        readonly property int day: index - grid.lead + 1
                        readonly property bool inMonth: day >= 1 && day <= grid.days
                        readonly property bool today: inMonth && day === cal.now.getDate() && cal.shown.getMonth() === cal.now.getMonth()
                                                      && cal.shown.getFullYear() === cal.now.getFullYear()
                        Rectangle {
                            anchors.fill: parent; anchors.margins: 2
                            visible: parent.today
                            color: "#2f86d8"; border.color: "white"
                            Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.45; color: Qt.rgba(1, 1, 1, 0.25) }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: parent.inMonth ? parent.day : ""
                            color: "white"; font.family: theme.font
                            font.pixelSize: Math.round(box.height * 0.035)
                        }
                    }
                }
            }
        }
    }
}
