import QtQuick

// The Settings charm: quick settings at the bottom (network, volume, screen,
// notifications, power, gaming), Start screen options at the top.
Item {
    id: pane
    property bool active: false
    property string page: "main"
    property var history: []
    property int fr: 0        // focused row
    property int fc: 0        // focused column (grids)
    property string pwSsid: ""
    property string message: ""
    width: Math.round(Math.max(380 * root.s, Math.min(root.width * 0.28, 600 * root.s)))
    height: root.height
    x: active ? root.width - width : root.width + 10
    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    visible: x < root.width
    z: 46

    function open(p) {
        active = true
        history = []
        go(p || "main", true)
    }
    function close() { active = false; osk.close(); keyCatcher.forceActiveFocus() }
    function go(p, fresh) {
        if (!fresh) history = history.concat([page])
        page = p
        message = ""
        fr = 0; fc = 0
        if (p === "network") wb.refreshNetworks(true)
        Qt.callLater(function () { pane.fr = pane.firstFocusable() })
    }
    function back() {
        if (osk.active) { osk.close(); return }
        if (history.length) {
            var h = history.slice()
            page = h.pop()
            history = h
            fr = firstFocusable(); fc = 0
        } else close()
    }

    readonly property var st: wb.status || ({})

    function volLabel() { return st.volume < 0 ? "--" : (st.muted ? "Muted" : st.volume + "") }
    function netLabel() {
        if (st.wired) return "Wired"
        if (!st.wifiOn) return "Wi-Fi off"
        return st.wifiName || "Not connected"
    }
    function gamingLabel() { return wb.platform.gamingMode ? "Gaming Mode" : "Big Picture" }

    readonly property var rows: {
        var s = st, set = wb.settings, r = []
        switch (page) {
        case "main":
            r.push({ t: "title", text: "Settings" }, { t: "sub", text: "Start" })
            r.push({ t: "link", label: "Tiles", act: function () { go("tiles") } })
            r.push({ t: "link", label: "Personalize", act: function () { wb.openSettings("kcm_wallpaper") } })
            r.push({ t: "link", label: "Controls and help", act: function () { go("help") } })
            r.push({ t: "fill" })
            r.push({ t: "grid", items: [
                { glyph: s.wired ? "wired" : (s.wifiOn ? "network" : "network-off"), label: netLabel(), act: function () { go("network") } },
                { glyph: s.muted || s.volume === 0 ? "volume-off" : "volume", label: volLabel(), act: function () { go("volume") } },
                { glyph: "brightness", label: s.brightness >= 0 ? "Screen " + s.brightness + "%" : "Screen", act: function () { go("screen") } }
            ] })
            r.push({ t: "grid", items: [
                { glyph: s.quiet ? "notifications-off" : "notifications", label: s.quiet ? "Hidden" : "Notifications", act: function () { go("notifications") } },
                { glyph: "power", label: "Power", act: function () { go("power") } },
                { glyph: "gaming", label: gamingLabel(), act: function () { if (wb.platform.gamingMode) wb.gamingMode(); else wb.openSteam("bigpicture") } }
            ] })
            r.push({ t: "link", label: "Change PC settings", act: function () { wb.openSettings("") } })
            break
        case "tiles":
            r.push({ t: "title", text: "Tiles" })
            r.push({ t: "toggle", label: "Show more tiles", on: !!set.moreTiles, act: function () { wb.setSetting("moreTiles", !set.moreTiles) } })
            r.push({ t: "toggle", label: "Show Start when I sign in", on: set.showOnLogin !== false, act: function () { wb.setSetting("showOnLogin", set.showOnLogin === false) } })
            r.push({ t: "toggle", label: "Live tiles", on: set.liveTiles !== false, act: function () { wb.setSetting("liveTiles", set.liveTiles === false) } })
            r.push({ t: "toggle", label: "Cover the taskbar", on: !!set.coverTaskbar, act: function () { wb.setSetting("coverTaskbar", !set.coverTaskbar) } })
            r.push({ t: "toggle", label: "Always show controller hints", on: set.hints === "always", act: function () { wb.setSetting("hints", set.hints === "always" ? "auto" : "always") } })
            r.push({ t: "link", label: "Put the tiles back the way they were", act: function () { wb.resetLayout(); pane.message = "Tiles reset." } })
            break
        case "network":
            r.push({ t: "title", text: "Networks" })
            r.push({ t: "toggle", label: "Wi-Fi", on: !!s.wifiOn, act: function () { wb.setWifi(!s.wifiOn) } })
            if (s.wifiOn) {
                var nets = wb.networks
                for (var i = 0; i < nets.length && i < 9; i++) {
                    (function (n) {
                        r.push({ t: "net", net: n, act: function () {
                            if (n.active) return
                            if (n.secure && !n.known) { pwSsid = n.ssid; go("password") }
                            else { wb.connectWifi(n.ssid, ""); pane.message = "Connecting to " + n.ssid + "\u2026" }
                        } })
                    })(nets[i])
                }
                if (nets.length === 0) r.push({ t: "note", text: "Looking for networks\u2026" })
            }
            r.push({ t: "link", label: "Network settings", act: function () { wb.openSettings("kcm_networkmanagement") } })
            break
        case "password":
            r.push({ t: "title", text: pwSsid })
            r.push({ t: "note", text: "Enter the network security key" })
            r.push({ t: "password" })
            r.push({ t: "link", label: "Connect", act: function () { pane.connectPw() } })
            break
        case "volume":
            r.push({ t: "title", text: "Volume" })
            r.push({ t: "slider", glyph: "volume", value: Math.max(0, s.volume), act: function (v) { wb.setVolume(v) } })
            r.push({ t: "toggle", label: "Mute", on: !!s.muted, act: function () { wb.toggleMute() } })
            r.push({ t: "link", label: "Sound settings", act: function () { wb.openSettings("kcm_pulseaudio") } })
            break
        case "screen":
            r.push({ t: "title", text: "Screen" })
            if (s.brightness >= 0)
                r.push({ t: "slider", glyph: "brightness", value: s.brightness, act: function (v) { wb.setBrightness(v) } })
            else
                r.push({ t: "note", text: "This screen's brightness is set on the screen itself." })
            r.push({ t: "link", label: "Display settings", act: function () { wb.openSettings("kcm_kscreen") } })
            break
        case "notifications":
            r.push({ t: "title", text: "Notifications" })
            r.push({ t: "link", label: "Hide for 1 hour", act: function () { wb.setQuiet(1); back() } })
            r.push({ t: "link", label: "Hide for 3 hours", act: function () { wb.setQuiet(3); back() } })
            r.push({ t: "link", label: "Hide for 8 hours", act: function () { wb.setQuiet(8); back() } })
            r.push({ t: "link", label: "Show notifications", act: function () { wb.setQuiet(0); back() } })
            break
        case "power":
            r.push({ t: "title", text: "Power" })
            r.push({ t: "link", glyph: "sleep", label: "Sleep", act: function () { wb.power("sleep") } })
            r.push({ t: "link", glyph: "power", label: "Shut down", act: function () { wb.power("shutdown") } })
            r.push({ t: "link", glyph: "restart", label: "Restart", act: function () { wb.power("restart") } })
            r.push({ t: "link", glyph: "signout", label: "Sign out", act: function () { wb.power("logout") } })
            r.push({ t: "link", glyph: "lock", label: "Lock", act: function () { wb.power("lock") } })
            break
        case "devices":
            r.push({ t: "title", text: "Devices" })
            r.push({ t: "link", glyph: "gaming", label: "Game controllers", act: function () { wb.openSettings("kcm_gamecontroller") } })
            r.push({ t: "link", glyph: "monitor", label: "Displays and TVs", act: function () { wb.openSettings("kcm_kscreen") } })
            r.push({ t: "link", glyph: "volume", label: "Speakers and headsets", act: function () { wb.openSettings("kcm_pulseaudio") } })
            r.push({ t: "link", glyph: "devices", label: "Bluetooth", act: function () { wb.openSettings("kcm_bluetooth") } })
            r.push({ t: "link", glyph: "keyboard", label: "Keyboard", act: function () { wb.openSettings("kcm_keyboard") } })
            break
        case "help":
            r.push({ t: "title", text: "Controls" })
            var lines = [
                ["Controller", "A open \u00b7 B back \u00b7 X tile options \u00b7 Y search"],
                ["", "Menu: charms \u00b7 View: all apps \u00b7 LB/RB: next group"],
                ["", "Hold View + Menu anywhere to open Start"],
                ["Keyboard", "Meta: Start \u00b7 type to search \u00b7 Tab: all apps"],
                ["", "Menu key or Shift+F10: tile options \u00b7 Esc: back"],
                ["Mouse", "Right-click a tile to change it \u00b7 wheel scrolls"],
                ["", "Point at a right-hand corner for the charms"],
                ["Steam Deck", "D-pad moves \u00b7 A open \u00b7 B back \u00b7 View: all apps"]
            ]
            for (var k = 0; k < lines.length; k++) r.push({ t: "help", a: lines[k][0], b: lines[k][1] })
            break
        }
        return r
    }

    function focusable(row) { return ["link", "toggle", "grid", "slider", "net", "password"].indexOf(row.t) >= 0 }
    function firstFocusable() { for (var i = 0; i < rows.length; i++) if (focusable(rows[i])) return i; return 0 }

    function connectPw() {
        wb.connectWifi(pwSsid, pwField.text)
        pwField.text = ""
        message = "Connecting to " + pwSsid + "\u2026"
        osk.close()
        back()
    }
    Connections {
        target: wb
        function onWifiResult(ok, ssid) { pane.message = ok ? "Connected to " + ssid + "." : "Couldn't connect to " + ssid + "." }
    }

    function nav(a) {
        var row = rows[fr]
        switch (a) {
        case "up": case "down": {
            var step = a === "up" ? -1 : 1
            for (var i = fr + step; i >= 0 && i < rows.length; i += step)
                if (focusable(rows[i])) {
                    fr = i
                    if (rows[i].t === "grid") fc = Math.min(fc, rows[i].items.length - 1)
                    list.positionViewAtIndex(i, ListView.Contain)
                    return true
                }
            return true
        }
        case "left": case "right":
            if (row && row.t === "grid") { fc = Math.max(0, Math.min(row.items.length - 1, fc + (a === "left" ? -1 : 1))); return true }
            if (row && row.t === "slider") { row.act(Math.max(0, Math.min(100, row.value + (a === "left" ? -5 : 5)))); return true }
            if (a === "right" && row && row.t === "link") { row.act(); return true }
            return true
        case "accept":
            if (!row) return true
            if (row.t === "grid") row.items[fc].act()
            else if (row.t === "password") { pwField.forceActiveFocus(); osk.open(pwField, connectPw) }
            else if (row.t !== "slider" && row.act) row.act()
            return true
        case "back": back(); return true
        case "settings": close(); return true
        case "menu": close(); return true
        }
        return true
    }

    MouseArea {
        x: -pane.x; width: root.width - pane.width; height: parent.height
        enabled: pane.active
        onClicked: pane.close()
    }

    GlassPanel { anchors.fill: parent; edgeTop: false; edgeLeft: true; tint: "#0a1422"; tintOpacity: 0.9 }

    // back arrow, as in Windows 8.1
    RoundButton {
        id: backBtn
        glyph: "back"; bare: true
        size: Math.round(root.height * 0.034)
        x: Math.round(22 * root.s); y: Math.round(44 * root.s)
        onClicked: pane.back()
    }

    ListView {
        id: list
        anchors.top: parent.top; anchors.topMargin: Math.round(36 * root.s)
        anchors.left: backBtn.right; anchors.leftMargin: Math.round(14 * root.s)
        anchors.right: parent.right; anchors.rightMargin: Math.round(24 * root.s)
        anchors.bottom: parent.bottom; anchors.bottomMargin: osk.active ? osk.height + 10 : Math.round(30 * root.s)
        interactive: contentHeight > height
        clip: true
        model: pane.rows
        spacing: Math.round(6 * root.s)
        readonly property real fs: Math.round(root.height * 0.02)
        delegate: Loader {
            width: list.width
            readonly property var row: modelData
            readonly property int rowIndex: index
            readonly property bool on: pane.fr === index && pane.active
            sourceComponent: {
                switch (modelData.t) {
                case "title": return titleC
                case "sub": return subC
                case "link": return linkC
                case "toggle": return toggleC
                case "grid": return gridC
                case "slider": return sliderC
                case "net": return netC
                case "password": return pwC
                case "fill": return fillC
                case "help": return helpC
                default: return noteC
                }
            }
        }
        footer: Text {
            width: list.width
            visible: pane.message !== ""
            text: pane.message
            wrapMode: Text.WordWrap
            topPadding: 16
            color: "#9fd4ff"
            font.family: theme.font
            font.pixelSize: list.fs
        }
    }

    // the empty space that pushes the quick settings to the bottom
    readonly property real fillHeight: {
        if (page !== "main") return 0
        var used = root.height * 0.04 + list.fs * 1.6 + 3 * list.fs * 2.6 + 2 * root.height * 0.115 + list.fs * 2.6 + 140 * root.s
        return Math.max(0, list.height - used)
    }

    Component { id: fillC; Item { height: pane.fillHeight } }
    Component {
        id: titleC
        Text {
            text: parent.row.text; color: "white"
            font.family: theme.fontLight; font.pixelSize: Math.round(root.height * 0.038)
            elide: Text.ElideRight
            height: implicitHeight + 6
        }
    }
    Component {
        id: subC
        Text { text: parent.row.text; color: Qt.rgba(1, 1, 1, 0.7); font.family: theme.fontSemilight; font.pixelSize: list.fs; height: implicitHeight + 10 }
    }
    Component {
        id: noteC
        Text { text: parent.row.text || ""; color: Qt.rgba(1, 1, 1, 0.75); wrapMode: Text.WordWrap; font.family: theme.font; font.pixelSize: list.fs * 0.9 }
    }
    Component {
        id: helpC
        Row {
            spacing: 10
            Text { width: list.width * 0.3; text: parent.parent.row.a; color: "white"; font.family: theme.fontSemibold; font.pixelSize: list.fs * 0.85 }
            Text { width: list.width * 0.68; text: parent.parent.row.b; color: Qt.rgba(1, 1, 1, 0.85); wrapMode: Text.WordWrap; font.family: theme.font; font.pixelSize: list.fs * 0.85 }
        }
    }
    component Hilite: Rectangle {
        property bool on: false
        property bool hover: false
        anchors.fill: parent
        color: on ? Qt.rgba(1, 1, 1, 0.14) : (hover ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
        border.color: on && root.showFocus ? "white" : "transparent"
        border.width: 2
    }
    Component {
        id: linkC
        Item {
            height: list.fs * 2.6
            Hilite { on: parent.parent.on; hover: lm.containsMouse }
            Row {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Glyph { visible: !!parent.parent.parent.row.glyph; name: parent.parent.parent.row.glyph || ""; size: list.fs * 1.3; anchors.verticalCenter: parent.verticalCenter }
                Text { text: parent.parent.parent.row.label; color: "white"; font.family: theme.font; font.pixelSize: list.fs; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; onClicked: { pane.fr = parent.parent.rowIndex; parent.parent.row.act() } }
        }
    }
    Component {
        id: toggleC
        Item {
            id: tg
            readonly property var row: parent.row
            height: list.fs * 3.2
            Hilite { on: tg.parent.on; hover: tm.containsMouse }
            Text { x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - sw.width - 30; wrapMode: Text.WordWrap
                   text: tg.row.label; color: "white"; font.family: theme.font; font.pixelSize: list.fs }
            // a Windows 8 switch with a glassy Windows 7 thumb
            Rectangle {
                id: sw
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                width: list.fs * 3.2; height: list.fs * 1.25
                color: tg.row.on ? "#2f86d8" : "#3a4552"
                border.color: "white"; border.width: 2
                Rectangle {
                    width: parent.height * 0.75; height: parent.height + 6
                    y: -3
                    x: tg.row.on ? parent.width - width : 0
                    Behavior on x { NumberAnimation { duration: 120 } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#ffffff" }
                        GradientStop { position: 0.5; color: "#dfe8f2" }
                        GradientStop { position: 1; color: "#aebfd2" }
                    }
                    border.color: "#24364a"
                }
            }
            Text { anchors.right: sw.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                   text: tg.row.on ? "On" : "Off"; color: Qt.rgba(1, 1, 1, 0.8); font.family: theme.font; font.pixelSize: list.fs * 0.9 }
            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: { pane.fr = tg.parent.rowIndex; tg.row.act() } }
        }
    }
    Component {
        id: gridC
        Row {
            id: gr
            readonly property var row: parent.row
            readonly property real cw: (list.width - 2 * spacing) / 3
            spacing: Math.round(6 * root.s)
            height: Math.round(root.height * 0.115)
            Repeater {
                model: gr.row.items
                Item {
                    width: gr.cw; height: gr.height
                    readonly property bool on: gr.parent.on && pane.fc === index
                    Hilite { on: parent.on; hover: gm.containsMouse }
                    Glyph { name: modelData.glyph; size: gr.height * 0.36; anchors.horizontalCenter: parent.horizontalCenter; y: gr.height * 0.14 }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: gr.height * 0.62
                        width: parent.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: modelData.label; color: "white"; font.family: theme.font; font.pixelSize: list.fs * 0.82
                    }
                    MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; onClicked: { pane.fr = gr.parent.rowIndex; pane.fc = index; modelData.act() } }
                }
            }
        }
    }
    Component {
        id: sliderC
        Item {
            id: sl
            readonly property var row: parent.row
            height: list.fs * 4
            Hilite { on: sl.parent.on; hover: false }
            Glyph { x: 8; name: sl.row.glyph; size: list.fs * 1.4; anchors.verticalCenter: parent.verticalCenter }
            // Windows 7 track bar
            Item {
                id: track
                x: list.fs * 2.6
                width: parent.width - x - list.fs * 3
                height: parent.height
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 6
                    color: "#1b2633"; border.color: Qt.rgba(1, 1, 1, 0.4)
                    Rectangle { width: parent.width * sl.row.value / 100; height: parent.height; color: "#3d9be9" }
                }
                Rectangle {
                    width: list.fs * 0.9; height: list.fs * 1.6
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width * sl.row.value / 100 - width / 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#ffffff" }
                        GradientStop { position: 0.5; color: "#d8e4f0" }
                        GradientStop { position: 1; color: "#9fb4c9" }
                    }
                    border.color: "#20324a"
                }
                MouseArea {
                    anchors.fill: parent
                    function setAt(mx) { sl.row.act(Math.round(Math.max(0, Math.min(1, mx / width)) * 100)) }
                    onPressed: (m) => { pane.fr = sl.parent.rowIndex; setAt(m.x) }
                    onPositionChanged: (m) => { if (pressed) setAt(m.x) }
                }
            }
            Text { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                   text: sl.row.value; color: "white"; font.family: theme.font; font.pixelSize: list.fs }
        }
    }
    Component {
        id: netC
        Item {
            id: nc
            readonly property var row: parent.row
            height: list.fs * 3
            Hilite { on: nc.parent.on; hover: nm.containsMouse }
            Glyph { x: 8; name: "network"; size: list.fs * 1.4; anchors.verticalCenter: parent.verticalCenter; opacity: 0.4 + 0.6 * nc.row.net.signal / 100 }
            Column {
                x: list.fs * 2.6; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 8
                Text { width: parent.width; elide: Text.ElideRight; text: nc.row.net.ssid; color: "white"; font.family: theme.font; font.pixelSize: list.fs }
                Text {
                    text: nc.row.net.active ? "Connected" : (nc.row.net.known ? "Saved" : (nc.row.net.secure ? "Secured" : "Open"))
                    color: nc.row.net.active ? "#9fd4ff" : Qt.rgba(1, 1, 1, 0.6); font.family: theme.font; font.pixelSize: list.fs * 0.8
                }
            }
            MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: { pane.fr = nc.parent.rowIndex; nc.row.act() } }
        }
    }
    Component {
        id: pwC
        Rectangle {
            height: list.fs * 2.4
            color: "white"
            border.color: parent.on && root.showFocus ? "#3d9be9" : "#6a8fb5"
            border.width: 2
            TextInput {
                id: pwInput
                anchors.fill: parent; anchors.margins: 8
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                font.family: theme.font; font.pixelSize: list.fs
                color: "#111"
                Component.onCompleted: pane.pwField = pwInput
                Keys.onReturnPressed: pane.connectPw()
                Keys.onEscapePressed: pane.back()
            }
            MouseArea { anchors.fill: parent; onClicked: { pwInput.forceActiveFocus(); osk.open(pwInput, pane.connectPw) } }
        }
    }
    property Item pwField: null
}
