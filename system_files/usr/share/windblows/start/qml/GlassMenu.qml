import QtQuick

// Pop-up menus: power (top right), the account menu, and the Windows 8.1
// power-user menu (Meta+X, bottom left).
Item {
    id: m
    property bool active: false
    property var items: []
    property int focusIndex: 0
    property real px: 0
    property real py: 0
    property bool fromBottom: false
    anchors.fill: parent
    visible: active
    z: 55

    function show(list, x, y, bottom) {
        items = list; px = x; py = y; fromBottom = !!bottom
        focusIndex = 0
        while (focusIndex < items.length && items[focusIndex].sep) focusIndex++
        active = true
    }
    function close() { active = false }

    function openPower() {
        var b = root.width - Math.round(root.width * 0.035)
        show([
            { label: "Sleep", glyph: "sleep", act: function () { wb.power("sleep") } },
            { label: "Shut down", glyph: "power", act: function () { wb.power("shutdown") } },
            { label: "Restart", glyph: "restart", act: function () { wb.power("restart") } }
        ], b, root.height * 0.15, false)
    }
    function openUser() {
        show([
            { label: "Change account picture", glyph: "user", act: function () { wb.openSettings("kcm_users") } },
            { label: "Lock", glyph: "lock", act: function () { wb.power("lock") } },
            { label: "Sign out", glyph: "signout", act: function () { wb.power("logout") } }
        ], root.width - Math.round(root.width * 0.035), root.height * 0.15, false)
    }
    function openWinX() {
        function app(id, alt) { return root.appIndex[id] ? id : (alt && root.appIndex[alt] ? alt : "") }
        var list = [
            { label: "Apps and features", act: function () { wb.launchApp("io.github.kolunmi.Bazaar.desktop", "") } },
            { label: "Power options", act: function () { wb.openSettings("kcm_powerdevilprofilesconfig") } },
            { label: "System", act: function () { wb.openSettings("kcm_about-distro") } },
            { label: "Device information", act: function () { wb.launchApp("org.kde.kinfocenter.desktop", "") } },
            { label: "Network connections", act: function () { wb.openSettings("kcm_networkmanagement") } },
            { label: "Disks", act: function () { wb.openSettings("kcm_disks") } },
            { sep: true },
            { label: "Terminal", act: function () { wb.launchApp(app("org.kde.konsole.desktop", "org.gnome.Ptyxis.desktop") || "org.kde.konsole.desktop", "") } },
            { sep: true },
            { label: "Task Manager", act: function () { wb.launchApp("org.kde.plasma-systemmonitor.desktop", "") } },
            { label: "Settings", act: function () { wb.openSettings("") } },
            { label: "File Explorer", act: function () { wb.launchApp("org.kde.dolphin.desktop", "") } },
            { label: "Search", act: function () { m.close(); searchPane.open("", false) } },
            { label: "Run", act: function () { wb.runDialog() } },
            { sep: true },
            { label: "Sign out", act: function () { wb.power("logout") } },
            { label: "Sleep", act: function () { wb.power("sleep") } },
            { label: "Shut down", act: function () { wb.power("shutdown") } },
            { label: "Restart", act: function () { wb.power("restart") } },
            { sep: true },
            { label: "Desktop", act: function () { wb.hide() } }
        ]
        show(list, root.leftMargin * 0.25, root.height - root.bottomSpace * 0.3, true)
    }

    function nav(a) {
        var step = 0
        switch (a) {
        case "up": step = -1; break
        case "down": step = 1; break
        case "accept": { var it = items[focusIndex]; close(); if (it && it.act) it.act(); return true }
        case "back": case "left": case "right": close(); return true
        default: return true
        }
        var i = focusIndex + step
        while (i >= 0 && i < items.length && items[i].sep) i += step
        if (i >= 0 && i < items.length) focusIndex = i
        return true
    }

    MouseArea { anchors.fill: parent; onClicked: m.close() }

    Item {
        id: box
        readonly property real rowH: Math.round(root.height * 0.04)
        width: Math.round(Math.max(260 * root.s, root.height * 0.27))
        height: col.height + 16
        x: m.fromBottom ? m.px : m.px - width
        y: m.fromBottom ? m.py - height : m.py
        GlassPanel { anchors.fill: parent; tint: "#0b1522"; tintOpacity: 0.92 }
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            y: 8
            width: parent.width
            Repeater {
                model: m.items
                Item {
                    width: col.width
                    height: modelData.sep ? 9 : box.rowH
                    Rectangle {
                        visible: !!modelData.sep
                        anchors.verticalCenter: parent.verticalCenter
                        x: 12; width: parent.width - 24; height: 1
                        color: Qt.rgba(1, 1, 1, 0.22)
                    }
                    Rectangle {
                        visible: !modelData.sep
                        anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 4
                        radius: 2
                        color: m.focusIndex === index || mm.containsMouse ? Qt.rgba(0.35, 0.6, 0.9, 0.45) : "transparent"
                        border.color: m.focusIndex === index && root.showFocus ? "white" : "transparent"
                    }
                    Row {
                        visible: !modelData.sep
                        x: 16; anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        Glyph { visible: !!modelData.glyph; name: modelData.glyph || ""; size: box.rowH * 0.5; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: modelData.label || ""
                            color: "white"
                            font.family: theme.font
                            font.pixelSize: Math.round(box.rowH * 0.42)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        id: mm
                        anchors.fill: parent
                        enabled: !modelData.sep
                        hoverEnabled: true
                        onClicked: { var it = modelData; m.close(); if (it.act) it.act() }
                    }
                }
            }
        }
    }
}
