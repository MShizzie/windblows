import QtQuick

// The Windows 8 app bar along the bottom: what you can do with the chosen
// tile (unpin, resize, move, live tile on/off) or app (pin to Start).
Item {
    id: bar
    property bool active: false
    property var target: null        // a StartView entry, or {type, data} from the Apps view
    property bool forApp: false
    property string sub: ""          // "" or "resize"
    property int focusIndex: 0
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.round(root.height * 0.12)
    y: active ? root.height - height : root.height + 4
    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    visible: y < root.height
    z: 48

    function openFor(entry) {
        target = entry; forApp = false; sub = ""; focusIndex = 0
        startView.customizing = true
        active = true
    }
    function openForApp(item) {
        target = item; forApp = true; sub = ""; focusIndex = 0
        active = true
    }
    function close() {
        active = false
        startView.customizing = false
    }

    function groupsCopy() { return JSON.parse(JSON.stringify(wb.groups)) }
    function layoutTile() { return target && !forApp ? wb.groups[target.gi].tiles[target.ti] : null }

    function pinnedIndex(kind, ref) {
        var g = wb.groups
        for (var i = 0; i < g.length; i++)
            for (var j = 0; j < g[i].tiles.length; j++) {
                var t = g[i].tiles[j]
                if (t.kind === kind && (t.ref === ref || (t.alts || []).indexOf(ref) >= 0)) return [i, j]
            }
        return null
    }

    readonly property var actions: {
        if (!target) return []
        var a = []
        if (forApp) {
            var isGame = target.type === "game"
            var kind = isGame ? "game" : "app"
            var ref = isGame ? target.data.appid : target.data.id
            var pinned = pinnedIndex(kind, ref)
            a.push(pinned ? { glyph: "unpin", label: "Unpin from Start", act: function () {
                    var g = groupsCopy(); g[pinned[0]].tiles.splice(pinned[1], 1); wb.saveGroups(g.filter(function (x) { return x.tiles.length }))
                } }
                : { glyph: "pin", label: "Pin to Start", act: function () {
                    var g = groupsCopy()
                    var t = { kind: kind, ref: ref, size: isGame ? "wide" : "medium" }
                    if (g.length === 0) g.push({ name: "", tiles: [] })
                    g[g.length - 1].tiles.push(t)
                    wb.saveGroups(g)
                } })
            a.push({ glyph: "play", label: isGame ? "Play" : "Open", act: function () {
                if (isGame) wb.launchGame(ref); else wb.launchApp(ref, "")
            } })
            return a
        }
        if (sub === "resize") {
            var sizes = [["small", "Small"], ["medium", "Medium"], ["wide", "Wide"], ["large", "Large"]]
            for (var i = 0; i < sizes.length; i++) {
                (function (sz) {
                    a.push({ glyph: target.info.size === sz[0] ? "check" : "resize", label: sz[1], act: function () {
                        var g = groupsCopy(); g[target.gi].tiles[target.ti].size = sz[0]; wb.saveGroups(g); sub = ""
                    } })
                })(sizes[i])
            }
            a.push({ glyph: "back", label: "Back", act: function () { sub = "" } })
            return a
        }
        a.push({ glyph: "unpin", label: "Unpin from Start", act: function () {
            var g = groupsCopy(); g[target.gi].tiles.splice(target.ti, 1)
            wb.saveGroups(g.filter(function (x) { return x.tiles.length })); close()
        } })
        a.push({ glyph: "resize", label: "Resize", act: function () { sub = "resize"; focusIndex = 0 } })
        a.push({ glyph: "move", label: "Move", act: function () { close(); startView.customizing = true; startView.moveMode = true } })
        if (target.info.kind === "live") {
            a.push({ glyph: "live", label: wb.settings.liveTiles === false ? "Turn live tiles on" : "Turn live tiles off", act: function () {
                wb.setSetting("liveTiles", wb.settings.liveTiles === false)
            } })
        }
        if (target.info.kind === "live" && target.info.ref === "music" && wb.music.title) {
            a.push({ glyph: wb.music.playing ? "pause" : "play", label: wb.music.playing ? "Pause" : "Play", act: function () { wb.musicCommand("playpause") } })
            a.push({ glyph: "next", label: "Next", act: function () { wb.musicCommand("next") } })
        }
        a.push({ glyph: "apps", label: "All apps", act: function () { close(); root.setView("apps") } })
        return a
    }

    function nav(a) {
        switch (a) {
        case "left": focusIndex = Math.max(0, focusIndex - 1); return true
        case "right": focusIndex = Math.min(actions.length - 1, focusIndex + 1); return true
        case "accept": if (actions[focusIndex]) actions[focusIndex].act(); return true
        case "back": case "options": if (sub) sub = ""; else close(); return true
        case "up": case "down": return true
        }
        return true
    }

    MouseArea { x: 0; y: -root.height + bar.height; width: root.width; height: root.height - bar.height; enabled: bar.active; onClicked: bar.close() }
    GlassPanel { anchors.fill: parent; tint: "#07101b"; tintOpacity: 0.9 }

    Row {
        anchors.centerIn: parent
        spacing: Math.round(root.height * 0.035)
        Repeater {
            model: bar.actions
            RoundButton {
                glyph: modelData.glyph
                label: modelData.label
                size: Math.round(root.height * 0.045)
                focusRing: bar.focusIndex === index && root.showFocus
                checked: bar.focusIndex === index && root.showFocus
                onClicked: { bar.focusIndex = index; modelData.act() }
            }
        }
    }
}
