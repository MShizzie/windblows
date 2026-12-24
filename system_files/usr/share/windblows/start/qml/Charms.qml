import QtQuick

// The Windows 8 charms bar and its big clock, in dark Windows 7 glass.
Item {
    id: ch
    property bool active: false
    property int focusIndex: 2
    anchors.fill: parent
    visible: active || bar.x < root.width
    z: 45

    readonly property var items: [
        { glyph: "search", label: "Search" },
        { glyph: "gaming", label: wb.platform.gamingMode ? "Gaming Mode" : "Big Picture" },
        { glyph: "", label: "Start" },
        { glyph: "devices", label: "Devices" },
        { glyph: "settings", label: "Settings" }
    ]

    function open() { active = true; focusIndex = 2 }
    function close() { active = false }

    function pick(i) {
        switch (i) {
        case 0: close(); searchPane.open("", root.padRecently); break
        case 1: close(); if (wb.platform.gamingMode) wb.gamingMode(); else wb.openSteam("bigpicture"); break
        case 2: close(); root.setView("start"); break
        case 3: close(); settingsPane.open("devices"); break
        case 4: close(); settingsPane.open("main"); break
        }
    }

    function nav(a) {
        switch (a) {
        case "up": focusIndex = Math.max(0, focusIndex - 1); return true
        case "down": focusIndex = Math.min(items.length - 1, focusIndex + 1); return true
        case "accept": pick(focusIndex); return true
        case "back": case "menu": case "left": close(); return true
        }
        return true
    }

    MouseArea { anchors.fill: parent; enabled: ch.active; onClicked: ch.close() }

    // date and time, bottom left
    Item {
        id: clock
        x: Math.round(root.width * 0.045)
        width: clockRow.width + Math.round(60 * root.s)
        height: Math.round(root.height * 0.16)
        y: root.height - height - Math.round(root.height * 0.07)
        opacity: ch.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        property date now: new Date()
        Timer { interval: 1000; running: ch.active; repeat: true; triggeredOnStart: true; onTriggered: clock.now = new Date() }
        GlassPanel { anchors.fill: parent; tintOpacity: 0.86 }
        Row {
            id: clockRow
            x: Math.round(30 * root.s)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(24 * root.s)
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Glyph {
                    name: (wb.status.wired ? "wired" : (wb.status.wifiOn && wb.status.wifiName ? "network" : "network-off"))
                    size: Math.round(root.height * 0.03)
                }
                Glyph {
                    visible: !!(wb.status.battery && wb.status.battery.percent !== undefined)
                    name: "battery"; size: Math.round(root.height * 0.03)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(clock.now, theme.timeFormat).replace(/\s?[AaPp]\.?[Mm]\.?$/, "")
                color: "white"
                font.family: theme.fontLight
                font.pixelSize: Math.round(root.height * 0.1)
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: Qt.formatDate(clock.now, "dddd")
                    color: "white"; font.family: theme.fontSemilight
                    font.pixelSize: Math.round(root.height * 0.03)
                }
                Text {
                    text: Qt.formatDate(clock.now, "MMMM d")
                    color: "white"; font.family: theme.fontSemilight
                    font.pixelSize: Math.round(root.height * 0.03)
                }
            }
        }
    }

    Item {
        id: bar
        width: Math.round(root.height * 0.105)
        height: root.height
        x: ch.active ? root.width - width : root.width + 4
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        GlassPanel { anchors.fill: parent; tint: "#060b12"; tintOpacity: 0.9; edgeTop: false; edgeLeft: true }
        MouseArea { anchors.fill: parent }   // keep clicks on the bar
        Column {
            anchors.centerIn: parent
            spacing: Math.round(root.height * 0.035)
            Repeater {
                model: ch.items
                Item {
                    width: bar.width
                    height: Math.round(bar.width * 0.95)
                    readonly property bool on: ch.focusIndex === index
                    Rectangle {
                        anchors.fill: parent
                        color: parent.on || cmouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        border.color: parent.on && root.showFocus ? "white" : "transparent"
                        border.width: 2
                    }
                    Glyph {
                        visible: !!modelData.glyph
                        name: modelData.glyph
                        size: bar.width * 0.38
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.12
                    }
                    Image {
                        visible: !modelData.glyph
                        source: "image://icon/windblows-start"
                        width: bar.width * 0.46; height: width
                        sourceSize.width: width * 2; sourceSize.height: width * 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.08
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom; anchors.bottomMargin: parent.height * 0.08
                        text: modelData.label
                        color: "white"
                        font.family: theme.font
                        font.pixelSize: Math.round(bar.width * 0.13)
                    }
                    MouseArea { id: cmouse; anchors.fill: parent; hoverEnabled: true; onClicked: ch.pick(index) }
                }
            }
        }
    }
}
