import QtQuick
import QtQuick.Window
import QtQuick.Effects

// WindBlows Start screen: the Windows 8.1 Start screen, in Windows 7 glass.
Window {
    id: root
    title: "WindBlows Start"
    color: "#0b2a52"
    flags: Qt.FramelessWindowHint
    visible: false
    width: 1920
    height: 1080

    property bool wbFullScreen: false
    property bool keepOpen: false

    // -- look ------------------------------------------------------------------------
    QtObject {
        id: theme
        readonly property string font: "Selawik"
        readonly property string fontLight: "Selawik Light"
        readonly property string fontSemilight: "Selawik Semilight"
        readonly property string fontSemibold: "Selawik Semibold"
        readonly property color accent: "#1f6fc5"
        readonly property color panel: "#101c2b"
        // the PC's own clock format (12 or 24 hour), short
        readonly property string timeFormat: Qt.locale().timeFormat(Locale.ShortFormat).replace(":ss", "")
        function bytes(n) {
            if (!n) return "0 GB"
            var gb = n / 1e9
            if (gb >= 1000) return (gb / 1000).toFixed(gb >= 10000 ? 0 : 1) + " TB"
            return Math.round(gb) + " GB"
        }
    }

    // -- sizes (everything follows the window height, like Windows 8) -----------------
    readonly property real s: Math.max(0.55, Math.min(2.2, height / 1080))
    readonly property int rows: (wb.settings.moreTiles ? 10 : 8) - (height < 620 ? 2 : 0)
    readonly property real topY: Math.round(height * 0.215)
    readonly property real bottomSpace: Math.round(height * 0.11)
    readonly property real tileArea: height - topY - bottomSpace
    readonly property real unit: Math.floor(tileArea / (rows + (rows - 1) * 0.125))
    readonly property real gap: Math.max(4, Math.round(unit * 0.125))
    readonly property real leftMargin: Math.max(Math.round(width * 0.068), Math.round(unit * 1.2))

    // -- state -------------------------------------------------------------------------
    property string view: "start"          // start | apps
    property string region: "tiles"        // tiles | header | arrow | switcher
    property int headerFocus: 0            // 0 user, 1 power, 2 search
    property bool showFocus: false         // keyboard/controller focus frame
    property double lastPadInput: 0
    property bool padHints: (wb.settings.hints === "always") ||
                            (wb.settings.hints !== "never" && (wb.gamepadConnected || padRecently))
    property bool padRecently: false
    property real enterShift: 0
    property alias blurLayer: blurLayer

    readonly property string inputLayer: osk.active ? "osk"
        : menu.active ? "menu"
        : appBar.active ? "appbar"
        : settingsPane.active ? "settings"
        : charms.active ? "charms"
        : searchPane.active ? "search"
        : calendar.active ? "calendar"
        : view === "apps" ? "apps"
        : region === "header" ? "header"
        : region === "arrow" ? "arrow"
        : region === "switcher" ? "switcher"
        : "start"

    // -- tiles: what each layout entry shows ---------------------------------------------
    property var appIndex: ({})
    function rebuildAppIndex() {
        var m = {}
        var list = wb.apps
        for (var i = 0; i < list.length; i++) m[list[i].id] = list[i]
        appIndex = m
    }
    Connections { target: wb; function onAppsChanged() { root.rebuildAppIndex() } }

    readonly property var windowsNames: ({
        "systemsettings.desktop": "PC settings",
        "org.kde.systemsettings.desktop": "PC settings",
        "io.github.kolunmi.Bazaar.desktop": "Store",
        "org.kde.plasma-systemmonitor.desktop": "Task Manager",
        "org.kde.dolphin.desktop": "File Explorer"
    })

    function findApp(t) {
        var ids = [t.ref].concat(t.alts || [])
        for (var i = 0; i < ids.length; i++)
            if (appIndex[ids[i]]) return appIndex[ids[i]]
        return null
    }

    function resolveTile(t) {
        var size = t.size || "medium"
        switch (t.kind) {
        case "app": {
            var a = findApp(t)
            if (!a) return null
            return { kind: "app", ref: a.id, size: size, title: windowsNames[a.id] || a.name,
                     icon: a.icon, color: a.color || "#2d89ef" }
        }
        case "recentgame": {
            var g = wb.games[t.ref]
            if (!g) return null
            return { kind: "recentgame", ref: t.ref, appid: g.appid, size: size, title: g.name,
                     art: g.art, color: "#1c2733" }
        }
        case "game": {
            for (var j = 0; j < wb.games.length; j++)
                if (wb.games[j].appid === t.ref)
                    return { kind: "game", ref: t.ref, appid: t.ref, size: size, title: wb.games[j].name,
                             art: wb.games[j].art, color: "#1c2733" }
            return null
        }
        case "live":
            switch (t.ref) {
            case "calendar": return { kind: "live", ref: "calendar", size: size, title: "Calendar", color: "#603cba" }
            case "pc": return { kind: "live", ref: "pc", size: size, title: "This PC", color: "#2b5797" }
            case "music": return { kind: "live", ref: "music", size: size, title: "Music", color: "#c8452a" }
            case "photos": return { kind: "live", ref: "photos", size: size, title: "Photos", color: "#00a3a0" }
            case "files": {
                var d = appIndex["org.kde.dolphin.desktop"]
                return { kind: "live", ref: "files", size: size, title: "File Explorer",
                         icon: d ? d.icon : "system-file-manager", color: "#b07a12" }
            }
            }
            return null
        case "special":
            if (t.ref === "desktop")
                return { kind: "special", ref: "desktop", size: size, title: "Desktop", color: "#1d4f8a" }
            if (t.ref === "gaming") {
                if (wb.platform.gamingMode)
                    return { kind: "special", ref: "gaming", size: size, title: "Gaming Mode", glyph: "gaming", color: "#22364d" }
                if (wb.platform.steam)
                    return { kind: "special", ref: "gaming", size: size, title: "Big Picture", glyph: "gaming", color: "#22364d" }
            }
            return null
        }
        return null
    }

    function activateTile(info) {
        switch (info.kind) {
        case "app": wb.launchApp(info.ref, ""); break
        case "recentgame": case "game": wb.launchGame(info.appid); break
        case "live":
            if (info.ref === "calendar") calendar.open()
            else if (info.ref === "pc") wb.launchApp("org.kde.dolphin.desktop", "")
            else if (info.ref === "files") wb.launchApp("org.kde.dolphin.desktop", "")
            else if (info.ref === "photos") wb.launchApp(appIndex["org.kde.gwenview.desktop"] ? "org.kde.gwenview.desktop" : "org.kde.dolphin.desktop", "")
            else if (info.ref === "music") {
                if (appIndex["com.spotify.Client.desktop"]) wb.launchApp("com.spotify.Client.desktop", "")
                else if (wb.music.title) wb.musicCommand("playpause")
            }
            break
        case "special":
            if (info.ref === "desktop") wb.hide()
            else if (info.ref === "gaming") { if (wb.platform.gamingMode) wb.gamingMode(); else wb.openSteam("bigpicture") }
            break
        }
    }

    // -- showing and hiding --------------------------------------------------------------
    Connections {
        target: wb
        function onOpened(v) {
            root.closeAllPanels()
            root.view = "start"
            root.region = "tiles"
            exitFx.opacity = 1
            exitFx.scale = 1
            startView.playEntrance()
            headerEnter.restart()
            root.goTo(v)
        }
        function onGoTo(v) { root.goTo(v) }
        function onClosing() {
            exitAnim.restart()
            root.closeAllPanels()
        }
        function onGamepadAction(word) { root.padInput(word) }
        function onShowRequested(v) {}
    }

    function goTo(v) {
        switch (v) {
        case "apps": closeAllPanels(); setView("apps"); break
        case "search": searchPane.open("", false); break
        case "charms": charms.open(); break
        case "settings": settingsPane.open("main"); break
        case "winx": menu.openWinX(); break
        case "switcher": if (wb.windows.length) { region = "switcher"; switcher.focusIndex = 0; showFocus = true } break
        default: if (view !== "start") setView("start")
        }
    }

    function setView(v) {
        if (v === view) return
        view = v
        region = "tiles"
        if (v === "apps") {
            appsView.reset()
        } else {
            wb.markAppsSeen()
        }
    }

    function closeAllPanels() {
        osk.close(); menu.close(); appBar.close(); settingsPane.close(); charms.close()
        searchPane.close(); calendar.close()
        startView.customizing = false
        startView.moveMode = false
    }

    // -- input -----------------------------------------------------------------------------
    property var lastAction: ({ a: "", t: 0, src: "" })
    function dispatch(a, src) {
        // Steam's desktop controller layout sends arrow keys while we also read
        // the pad itself: drop the copy that arrives a moment later.
        var now = Date.now()
        if (a === lastAction.a && src !== lastAction.src && now - lastAction.t < 90) return
        lastAction = { a: a, t: now, src: src }
        if (["up", "down", "left", "right"].indexOf(a) >= 0 && !showFocus) {
            showFocus = true
            if (inputLayer === "start" && startView.focusIndex < 0) { startView.focusFirst(); return }
        }
        route(a)
    }

    function route(a) {
        var layer = inputLayer
        var handled = false
        switch (layer) {
        case "osk": handled = osk.nav(a); break
        case "menu": handled = menu.nav(a); break
        case "appbar": handled = appBar.nav(a); break
        case "settings": handled = settingsPane.nav(a); break
        case "charms": handled = charms.nav(a); break
        case "search": handled = searchPane.nav(a); break
        case "calendar": handled = calendar.nav(a); break
        case "apps": handled = appsView.nav(a); break
        case "header": handled = headerNav(a); break
        case "arrow": handled = arrowNav(a); break
        case "switcher": handled = switcher.nav(a); break
        default: handled = startView.nav(a)
        }
        if (handled) return
        // things that work from anywhere
        switch (a) {
        case "back":
            if (layer === "apps") setView("start")
            else if (layer === "start" || layer === "header" || layer === "arrow") wb.hide()
            break
        case "menu": charms.active ? charms.close() : charms.open(); break
        case "view": if (layer === "start" || layer === "apps" || layer === "header" || layer === "arrow") setView(view === "apps" ? "start" : "apps"); break
        case "search": searchPane.open("", padRecently); break
        case "settings": settingsPane.open("main"); break
        }
    }

    function padInput(word) {
        padRecently = true
        padTimer.restart()
        var map = { a: "accept", b: "back", x: "options", y: "search", menu: "menu", view: "view",
                    lb: "lb", rb: "rb", lt: "lt", rt: "rt", up: "up", down: "down", left: "left", right: "right",
                    scrollleft: "scrollleft", scrollright: "scrollright", scrollup: "scrollup", scrolldown: "scrolldown",
                    guide: "back" }
        if (map[word]) dispatch(map[word], "pad")
    }
    Timer { id: padTimer; interval: 20000; onTriggered: root.padRecently = false }

    function headerNav(a) {
        switch (a) {
        case "left": headerFocus = Math.max(0, headerFocus - 1); return true
        case "right": headerFocus = Math.min(2, headerFocus + 1); return true
        case "down": region = "tiles"; return true
        case "up": return true
        case "accept":
            if (headerFocus === 0) menu.openUser()
            else if (headerFocus === 1) menu.openPower()
            else searchPane.open("", padRecently)
            return true
        case "back": region = "tiles"; return true
        }
        return false
    }

    function arrowNav(a) {
        switch (a) {
        case "up": region = "tiles"; return true
        case "accept": setView("apps"); return true
        case "right": region = "tiles"; return true
        }
        return false
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onPressed: (e) => {
            var a = ""
            var ctrl = e.modifiers & Qt.ControlModifier
            switch (e.key) {
            case Qt.Key_Left: a = "left"; break
            case Qt.Key_Right: a = "right"; break
            case Qt.Key_Up: a = "up"; break
            case Qt.Key_Down: a = "down"; break
            case Qt.Key_Return: case Qt.Key_Enter: a = "accept"; break
            case Qt.Key_Space: if (root.inputLayer !== "search") a = "accept"; break
            case Qt.Key_Escape: a = "back"; break
            case Qt.Key_Backspace: if (root.inputLayer !== "search" && root.inputLayer !== "osk") a = "back"; break
            case Qt.Key_Menu: a = "options"; break
            case Qt.Key_F10: if (e.modifiers & Qt.ShiftModifier) a = "options"; break
            case Qt.Key_PageDown: a = "rt"; break
            case Qt.Key_PageUp: a = "lt"; break
            case Qt.Key_Home: a = "first"; break
            case Qt.Key_End: a = "last"; break
            case Qt.Key_Tab: a = "view"; break   // Steam Deck: the View button sends Tab
            case Qt.Key_F3: a = "search"; break
            case Qt.Key_F: if (ctrl) a = "search"; break
            case Qt.Key_Meta: case Qt.Key_Super_L: case Qt.Key_Super_R: wb.hide(); e.accepted = true; return
            }
            if (a) {
                e.accepted = true
                root.dispatch(a, "key")
                return
            }
            // Windows 8: just start typing to search
            if (e.text && e.text.length === 1 && e.text >= " " && !ctrl && root.inputLayer !== "osk" && root.inputLayer !== "search"
                    && root.inputLayer !== "menu" && root.inputLayer !== "settings") {
                e.accepted = true
                searchPane.open(e.text, false)
            }
        }
    }

    // pointer movement hides the controller focus frame and hints
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        z: 100
        property point last
        onPositionChanged: (m) => {
            if (Math.abs(m.x - last.x) + Math.abs(m.y - last.y) > 6) {
                root.showFocus = false
                root.padRecently = false
            }
            last = Qt.point(m.x, m.y)
            // the right-hand corners bring up the charms, as on Windows 8
            if (!charms.active && m.x >= root.width - 3 && (m.y < 4 || m.y > root.height - 5))
                charms.open()
        }
    }

    // -- the picture behind everything ---------------------------------------------------------
    Item {
        id: background
        anchors.fill: parent
        Image {
            id: wallpaper
            anchors.fill: parent
            source: wb.wallpaper
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: Math.min(3840, root.width)
            Rectangle { anchors.fill: parent; color: "#0b2a52"; visible: wallpaper.status !== Image.Ready }
        }
    }
    // a blurred copy that only the glass uses; it sits under the sharp one
    MultiEffect {
        id: blurLayer
        anchors.fill: parent
        source: background
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        saturation: 0.15
        z: -1
    }
    // darken the top for the header and the whole screen a touch, like 8.1
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.01, 0.06, 0.14, 0.62) }
            GradientStop { position: 0.24; color: Qt.rgba(0.01, 0.06, 0.14, 0.30) }
            GradientStop { position: 0.8; color: Qt.rgba(0.01, 0.06, 0.14, 0.20) }
            GradientStop { position: 1.0; color: Qt.rgba(0.01, 0.06, 0.14, 0.45) }
        }
    }

    // everything that animates away when the Start screen closes
    Item {
        id: exitFx
        anchors.fill: parent
        transformOrigin: Item.Center
        ParallelAnimation {
            id: exitAnim
            NumberAnimation { target: exitFx; property: "opacity"; to: 0; duration: 160; easing.type: Easing.InQuad }
            NumberAnimation { target: exitFx; property: "scale"; to: 0.94; duration: 160; easing.type: Easing.InQuad }
        }

        // ---- header ----------------------------------------------------------------------
        Item {
            id: header
            x: root.leftMargin
            width: root.width - root.leftMargin - Math.round(root.width * 0.035)
            y: Math.round(root.height * 0.055)
            height: Math.round(root.height * 0.085)
            opacity: 1
            transform: Translate { id: headerShift; x: 0 }
            SequentialAnimation {
                id: headerEnter
                ParallelAnimation {
                    NumberAnimation { target: header; property: "opacity"; from: 0; to: 1; duration: 400 }
                    NumberAnimation { target: headerShift; property: "x"; from: root.unit * 1.5; to: 0; duration: 520; easing.type: Easing.OutQuart }
                }
            }

            Row {
                id: titleRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(root.unit * 0.22)
                // the Windows 7 orb next to the Windows 8.1 title
                Image {
                    source: "image://icon/windblows-start"
                    width: Math.round(header.height * 0.86); height: width
                    sourceSize.width: width * 2; sourceSize.height: width * 2
                    anchors.verticalCenter: parent.verticalCenter
                    smooth: true
                }
                Text {
                    id: titleText
                    text: root.view === "apps" ? "Apps" : "Start"
                    color: "white"
                    font.family: theme.fontLight
                    font.pixelSize: Math.round(root.height * 0.064)
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -Math.round(header.height * 0.05)
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#a0000000"; shadowBlur: 0.6; shadowVerticalOffset: 1; shadowHorizontalOffset: 0 }
                }
                // Apps view sorting, like 8.1's "by name"
                Text {
                    visible: root.view === "apps"
                    text: appsView.sortLabel + "  \u2304"
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.family: theme.fontSemilight
                    font.pixelSize: Math.round(root.height * 0.024)
                    anchors.baseline: titleText.baseline
                    MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: appsView.cycleSort() }
                }
            }

            // user, power and search, top right (8.1 Update)
            Row {
                id: userRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(root.unit * 0.22)
                layoutDirection: Qt.LeftToRight

                Item {
                    id: userBox
                    width: userName.width + picture.width + Math.round(root.unit * 0.2)
                    height: picture.height
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -6
                        color: Qt.rgba(1, 1, 1, userMouse.containsMouse ? 0.12 : 0)
                        border.color: "white"
                        border.width: root.region === "header" && root.headerFocus === 0 && root.showFocus ? 2 : 0
                    }
                    Text {
                        id: userName
                        anchors.verticalCenter: parent.verticalCenter
                        text: wb.user.full || wb.user.name || ""
                        color: "white"
                        font.family: theme.fontSemilight
                        font.pixelSize: Math.round(root.height * 0.026)
                    }
                    // account picture in a Windows 7 glass frame
                    Item {
                        id: picture
                        anchors.right: parent.right
                        width: Math.round(header.height * 0.72); height: width
                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            gradient: Gradient {
                                GradientStop { position: 0; color: "#d8ecff" }
                                GradientStop { position: 0.5; color: "#7fa8d0" }
                                GradientStop { position: 1; color: "#3b6894" }
                            }
                            border.color: Qt.rgba(0, 0, 0, 0.5)
                        }
                        Rectangle {
                            anchors.fill: parent; anchors.margins: Math.max(3, width * 0.08)
                            color: "#2d6fb8"
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: wb.user.picture || ""
                                fillMode: Image.PreserveAspectCrop
                                visible: !!wb.user.picture
                            }
                            Glyph {
                                visible: !wb.user.picture
                                name: "user"; size: parent.width * 0.7
                                anchors.centerIn: parent
                            }
                        }
                        Rectangle {
                            x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.45
                            radius: 2
                            color: Qt.rgba(1, 1, 1, 0.22)
                        }
                    }
                    MouseArea { id: userMouse; anchors.fill: parent; hoverEnabled: true; onClicked: menu.openUser() }
                }

                RoundButton {
                    glyph: "power"
                    anchors.verticalCenter: parent.verticalCenter
                    focusRing: root.region === "header" && root.headerFocus === 1 && root.showFocus
                    onClicked: menu.openPower()
                }
                RoundButton {
                    glyph: "search"
                    anchors.verticalCenter: parent.verticalCenter
                    focusRing: root.region === "header" && root.headerFocus === 2 && root.showFocus
                    onClicked: searchPane.open("", false)
                }
            }
        }

        // ---- the two views -----------------------------------------------------------------
        Item {
            id: views
            anchors.fill: parent
            property real slide: root.view === "apps" ? 1 : 0
            Behavior on slide { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

            StartView {
                id: startView
                y: root.topY - views.slide * root.height * 0.9
                width: root.width
                height: root.tileArea
                opacity: 1 - views.slide
                visible: opacity > 0.01
                unit: root.unit
                gap: root.gap
                rows: root.rows
                leftMargin: root.leftMargin
                onLeftEdge: if (wb.windows.length) { root.region = "switcher"; switcher.focusIndex = 0 }
                onTopEdge: { root.region = "header"; root.headerFocus = 2 }
                onBottomEdge: root.region = "arrow"
                onTileMenu: (entry) => appBar.openFor(entry)
            }

            AppsView {
                id: appsView
                y: root.topY + (1 - views.slide) * root.height * 0.9
                width: root.width
                height: root.tileArea
                opacity: views.slide
                visible: opacity > 0.01
                unit: root.unit
                leftMargin: root.leftMargin
            }
        }

        // the round arrow, bottom left: Start <-> Apps
        RoundButton {
            id: arrowBtn
            glyph: root.view === "apps" ? "arrow-up" : "arrow-down"
            bare: true
            size: Math.round(root.height * 0.042)
            x: root.leftMargin
            y: root.height - root.bottomSpace / 2 - height / 2
            focusRing: root.region === "arrow" && root.showFocus && root.view === "start"
            onClicked: root.setView(root.view === "apps" ? "start" : "apps")
            Text {
                visible: root.view === "start" && wb.apps.some(function (a) { return a.isNew })
                anchors.left: parent.right; anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "New apps installed"
                color: "white"
                font.family: theme.font
                font.pixelSize: Math.round(root.height * 0.017)
            }
        }

        // the open-windows strip on the left edge (Windows 8 app switcher)
        Switcher {
            id: switcher
            x: Math.round((root.leftMargin - width) / 2)
            y: root.topY
            height: root.tileArea
            width: Math.round(root.unit * 1.05)
            active: root.inputLayer === "switcher"
            onDone: root.region = "tiles"
        }

        HintBar {
            id: hints
            anchors.right: parent.right
            anchors.rightMargin: Math.round(root.width * 0.035)
            y: root.height - root.bottomSpace / 2 - height / 2
            visible: root.padHints && !osk.active
            mode: root.inputLayer
        }
    }

    CalendarFlyout { id: calendar }
    SearchPane { id: searchPane }
    Charms { id: charms }
    SettingsPane { id: settingsPane }
    AppBar { id: appBar }
    GlassMenu { id: menu }
    Osk { id: osk }

    Component.onCompleted: rebuildAppIndex()
}
