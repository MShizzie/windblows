import QtQuick

// Windows 8.1 Apps view: every app (and Steam game) in columns under
// letter or category headings, scrolling sideways.
Item {
    id: av
    property real unit: 80
    property real leftMargin: 120
    property string sort: "name"     // name | category
    readonly property string sortLabel: sort === "name" ? "by name" : "by category"
    property var cells: []           // {type, x, y, data, sel}
    property var selectable: []      // indexes into cells
    property int focusSel: -1
    readonly property real itemH: Math.round(unit * 0.72)
    readonly property real colW: Math.round(unit * 3.6)
    readonly property real iconBox: Math.round(unit * 0.56)
    readonly property int perCol: Math.max(3, Math.floor(height / itemH))
    readonly property var current: focusSel >= 0 && focusSel < selectable.length ? cells[selectable[focusSel]] : null

    function cycleSort() { sort = sort === "name" ? "category" : "name"; rebuild() }
    function reset() { rebuild(); focusSel = -1; flick.contentX = 0 }

    readonly property var catNames: ({
        Game: "Games", AudioVideo: "Music & video", Audio: "Music & video", Video: "Music & video",
        Graphics: "Graphics", Network: "Internet", Office: "Office", Development: "Development",
        Education: "Education", Science: "Education", Settings: "Settings", System: "System tools",
        Utility: "Accessories"
    })

    function category(a) {
        var cats = a.categories || []
        var order = ["Game", "AudioVideo", "Audio", "Video", "Graphics", "Network", "Office", "Development",
                     "Education", "Science", "Settings", "System", "Utility"]
        for (var i = 0; i < order.length; i++)
            if (cats.indexOf(order[i]) >= 0) return catNames[order[i]]
        return "Other"
    }

    function rebuild() {
        var entries = []
        var apps = wb.apps
        for (var i = 0; i < apps.length; i++)
            entries.push({ type: "app", name: apps[i].name, data: apps[i], group: "" })
        var games = wb.games
        for (var j = 0; j < games.length; j++)
            entries.push({ type: "game", name: games[j].name, data: games[j], group: "" })
        for (var k = 0; k < entries.length; k++) {
            var e = entries[k]
            if (sort === "name") {
                var ch = e.name.charAt(0).toUpperCase()
                e.group = (ch >= "A" && ch <= "Z") ? ch : "#"
            } else {
                e.group = e.type === "game" ? "Games" : category(e.data)
            }
        }
        entries.sort(function (a, b) {
            if (a.group !== b.group) {
                if (a.group === "#") return -1
                if (b.group === "#") return 1
                return a.group < b.group ? -1 : 1
            }
            return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1
        })
        var out = [], sel = []
        var col = 0, row = 0, last = null
        for (var n = 0; n < entries.length; n++) {
            var en = entries[n]
            if (en.group !== last) {
                // a heading never sits alone at the foot of a column
                if (row >= perCol - 1) { col++; row = 0 }
                out.push({ type: "header", text: en.group, x: col * (colW + unit * 0.3), y: row * itemH })
                row++
                last = en.group
            }
            if (row >= perCol) { col++; row = 0 }
            sel.push(out.length)
            out.push({ type: en.type, data: en.data, x: col * (colW + unit * 0.3), y: row * itemH, col: col, row: row })
            row++
        }
        cells = out
        selectable = sel
        if (focusSel >= sel.length) focusSel = sel.length - 1
    }

    Connections {
        target: wb
        function onAppsChanged() { if (av.visible) av.rebuild() }
        function onGamesChanged() { if (av.visible) av.rebuild() }
    }
    onPerColChanged: rebuild()

    function ensureVisible() {
        if (!current) return
        var x = current.x
        var target = flick.contentX
        if (x - target < 0) target = x - unit
        else if (x + colW - target > width - leftMargin * 2) target = x + colW - width + leftMargin * 2
        anim.to = Math.max(0, Math.min(target, Math.max(0, flick.contentWidth - width + leftMargin)))
        anim.restart()
    }

    function move(dir) {
        if (selectable.length === 0) return false
        if (focusSel < 0) { focusSel = 0; ensureVisible(); return true }
        var c = current
        if (dir === "up") { if (focusSel > 0 && cells[selectable[focusSel - 1]].col === c.col) focusSel--; else return false }
        else if (dir === "down") { if (focusSel < selectable.length - 1 && cells[selectable[focusSel + 1]].col === c.col) focusSel++ }
        else {
            var targetCol = c.col + (dir === "right" ? 1 : -1)
            var best = -1, bd = 1e9
            for (var i = 0; i < selectable.length; i++) {
                var o = cells[selectable[i]]
                if (o.col !== targetCol) continue
                var d = Math.abs(o.y - c.y)
                if (d < bd) { bd = d; best = i }
            }
            if (best >= 0) focusSel = best
        }
        ensureVisible()
        return true
    }

    function jumpSection(delta) {
        if (!current) { focusSel = 0; ensureVisible(); return }
        var idx = selectable[focusSel]
        var step = delta > 0 ? 1 : -1
        // find the previous/next header, then the first item after it
        var i = idx + step
        if (delta < 0) {
            while (i > 0 && cells[i].type !== "header") i--
            i--
            while (i > 0 && cells[i].type !== "header") i--
        } else {
            while (i < cells.length && cells[i].type !== "header") i++
        }
        i = Math.max(0, i)
        for (var k = 0; k < selectable.length; k++)
            if (selectable[k] > i) { focusSel = k; break }
        ensureVisible()
    }

    function openCurrent() {
        if (!current) return
        if (current.type === "game") wb.launchGame(current.data.appid)
        else wb.launchApp(current.data.id, "")
    }

    function nav(a) {
        switch (a) {
        case "up": if (!move("up")) root.region = "tiles"; return true
        case "down": case "left": case "right": move(a); return true
        case "accept": openCurrent(); return true
        case "options": if (current) appBar.openForApp(current); return true
        case "lb": jumpSection(-1); return true
        case "rb": jumpSection(1); return true
        case "lt": flick.contentX = Math.max(0, flick.contentX - width * 0.8); return true
        case "rt": flick.contentX = Math.min(Math.max(0, flick.contentWidth - width), flick.contentX + width * 0.8); return true
        case "first": focusSel = 0; ensureVisible(); return true
        case "last": focusSel = selectable.length - 1; ensureVisible(); return true
        }
        return false
    }

    NumberAnimation { id: anim; target: flick; property: "contentX"; duration: 260; easing.type: Easing.OutCubic }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: av.leftMargin
        contentWidth: (av.cells.length ? av.cells[av.cells.length - 1].x + av.colW : 0) + av.leftMargin
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        clip: false

        Repeater {
            model: av.cells
            Item {
                x: modelData.x
                y: modelData.y
                width: av.colW
                height: av.itemH
                readonly property bool isHeader: modelData.type === "header"
                readonly property bool focused: !isHeader && av.selectable[av.focusSel] === index && root.showFocus

                Text {
                    visible: parent.isHeader
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.isHeader ? modelData.text : ""
                    color: "white"
                    font.family: theme.fontSemilight
                    font.pixelSize: Math.round(av.unit * (av.sort === "name" ? 0.42 : 0.3))
                    style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.35)
                }

                Rectangle {
                    visible: !parent.isHeader
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 3
                    color: imouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                    border.color: parent.focused ? "white" : "transparent"
                    border.width: 2
                }
                Item {
                    id: box
                    visible: !parent.isHeader
                    x: 6
                    width: av.iconBox; height: av.iconBox
                    anchors.verticalCenter: parent.verticalCenter
                    Glass {
                        anchors.fill: parent
                        visible: modelData.type === "app"
                        tint: modelData.type === "app" ? (modelData.data.color || "#2d89ef") : "#1c2733"
                        radius: 2
                        lit: imouse.containsMouse
                    }
                    Image {
                        visible: modelData.type === "app"
                        anchors.centerIn: parent
                        width: parent.width * 0.76; height: width
                        source: modelData.type === "app" && modelData.data.icon ? "image://icon/" + modelData.data.icon : ""
                        sourceSize.width: Math.ceil(width); sourceSize.height: Math.ceil(width)
                        asynchronous: true
                    }
                    Image {
                        visible: modelData.type === "game"
                        anchors.fill: parent
                        source: modelData.type === "game" ? (modelData.data.art.portrait || modelData.data.art.header || "") : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: Math.ceil(width * 2)
                        asynchronous: true
                    }
                }
                Column {
                    visible: !parent.isHeader
                    anchors.left: box.right; anchors.leftMargin: av.unit * 0.16
                    anchors.right: parent.right; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width
                        text: parent.parent.isHeader ? "" : modelData.data.name
                        color: "white"
                        font.family: theme.font
                        font.pixelSize: Math.max(12, Math.round(av.unit * 0.19))
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: !parent.parent.isHeader && (modelData.type === "game" || modelData.data.isNew === true)
                        text: modelData.type === "game" ? "Steam" : "New"
                        color: modelData.type === "game" ? Qt.rgba(1, 1, 1, 0.65) : "#ffd54a"
                        font.family: theme.fontSemibold
                        font.pixelSize: Math.max(10, Math.round(av.unit * 0.14))
                    }
                }
                MouseArea {
                    id: imouse
                    anchors.fill: parent
                    enabled: !parent.isHeader
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (e) => {
                        av.focusSel = av.selectable.indexOf(index)
                        if (e.button === Qt.RightButton) appBar.openForApp(modelData)
                        else av.openCurrent()
                    }
                    onPressAndHold: { av.focusSel = av.selectable.indexOf(index); appBar.openForApp(modelData) }
                }
            }
        }
    }

    WheelHandler {
        target: null
        onWheel: (ev) => {
            var d = (ev.angleDelta.y !== 0 ? -ev.angleDelta.y : ev.angleDelta.x) * 1.4
            flick.contentX = Math.max(0, Math.min(Math.max(0, flick.contentWidth - av.width), flick.contentX + d))
        }
    }
}
