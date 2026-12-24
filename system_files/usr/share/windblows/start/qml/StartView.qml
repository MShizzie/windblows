import QtQuick

// The tiles: groups side by side, scrolling sideways, packed the way
// Windows 8 packs them (columns four small tiles wide, filled top to bottom).
Item {
    id: sv
    property real unit: 80
    property real gap: 10
    property int rows: 8
    property real leftMargin: 120
    property real groupGap: unit * 1.1
    property var flat: []          // visible tiles: {info, x, y, w, h, gi, ti}
    property var groupBoxes: []    // {name, x, width, gi}
    property int focusIndex: -1
    property bool customizing: false
    property bool moveMode: false
    property real contentWidthPx: 0
    property int entranceToken: 0
    readonly property alias contentX: flick.contentX
    readonly property var current: focusIndex >= 0 && focusIndex < flat.length ? flat[focusIndex] : null
    signal leftEdge()
    signal topEdge()
    signal bottomEdge()
    signal tileMenu(var entry)

    readonly property var sizeUnits: ({ small: [1, 1], medium: [2, 2], wide: [4, 2], large: [4, 4] })

    // -- packing --------------------------------------------------------------------
    function relayout() {
        var keepKey = current ? keyOf(current) : ""
        var groups = wb.groups || []
        var out = []
        var boxes = []
        var x = leftMargin
        var pitch = unit + gap
        for (var gi = 0; gi < groups.length; gi++) {
            var g = groups[gi]
            var occ = {}
            var placed = []
            var maxCol = 0
            var tiles = g.tiles || []
            for (var ti = 0; ti < tiles.length; ti++) {
                var info = root.resolveTile(tiles[ti])
                if (!info)
                    continue
                var su = sizeUnits[info.size] || sizeUnits.medium
                var w = su[0], h = Math.min(su[1], rows)
                var spot = findSpot(occ, w, h)
                for (var c = spot.c; c < spot.c + w; c++)
                    for (var r = spot.r; r < spot.r + h; r++)
                        occ[c + "," + r] = true
                placed.push({ info: info, c: spot.c, r: spot.r, w: w, h: h, gi: gi, ti: ti })
                maxCol = Math.max(maxCol, spot.c + w)
            }
            if (placed.length === 0 && !customizing)
                continue
            if (placed.length === 0)
                maxCol = 4
            var widthPx = maxCol * pitch - gap
            for (var i = 0; i < placed.length; i++) {
                var p = placed[i]
                out.push({ info: p.info, x: x + p.c * pitch, y: p.r * pitch,
                           w: p.w * unit + (p.w - 1) * gap, h: p.h * unit + (p.h - 1) * gap,
                           gi: p.gi, ti: p.ti })
            }
            boxes.push({ name: g.name || "", x: x, width: widthPx, gi: gi })
            x += widthPx + groupGap
        }
        flat = out
        groupBoxes = boxes
        contentWidthPx = x - groupGap + leftMargin
        if (keepKey) {
            for (var k = 0; k < out.length; k++)
                if (keyOf(out[k]) === keepKey) { focusIndex = k; return }
        }
        if (focusIndex >= out.length)
            focusIndex = out.length - 1
    }

    function keyOf(e) { return e.gi + ":" + e.ti }

    function findSpot(occ, w, h) {
        for (var s = 0; s < 200; s++) {
            for (var r = 0; r + h <= rows; r++) {
                for (var c = s * 4; c + w <= s * 4 + 4; c++) {
                    var free = true
                    for (var cc = c; cc < c + w && free; cc++)
                        for (var rr = r; rr < r + h && free; rr++)
                            if (occ[cc + "," + rr]) free = false
                    if (free)
                        return { c: c, r: r }
                }
            }
        }
        return { c: 0, r: 0 }
    }

    // -- focus and scrolling -------------------------------------------------------
    function ensureVisible(i) {
        if (i < 0 || i >= flat.length)
            return
        var e = flat[i]
        var margin = leftMargin * 0.8
        var target = flick.contentX
        if (e.x - target < margin)
            target = e.x - margin
        else if (e.x + e.w - target > width - margin)
            target = e.x + e.w - width + margin
        target = Math.max(0, Math.min(target, Math.max(0, flick.contentWidth - width)))
        scrollTo(target)
    }

    function scrollTo(x) {
        scrollAnim.stop()
        scrollAnim.from = flick.contentX
        scrollAnim.to = Math.max(0, Math.min(x, Math.max(0, flick.contentWidth - width)))
        scrollAnim.start()
    }

    function firstInView() {
        var best = -1, bx = 1e9
        for (var i = 0; i < flat.length; i++) {
            var e = flat[i]
            if (e.x + e.w > flick.contentX + leftMargin * 0.5 && (e.x < bx || (e.x === bx && e.y < flat[best].y))) {
                bx = e.x; best = i
            }
        }
        return best < 0 ? (flat.length ? 0 : -1) : best
    }

    function focusFirst() {
        focusIndex = firstInView()
        ensureVisible(focusIndex)
    }

    function overlap(a0, a1, b0, b1) { return Math.min(a1, b1) - Math.max(a0, b0) }

    function move(dir) {
        if (flat.length === 0)
            return false
        if (focusIndex < 0) { focusFirst(); return true }
        var r = flat[focusIndex]
        var best = -1, bestScore = 1e12
        for (var i = 0; i < flat.length; i++) {
            if (i === focusIndex)
                continue
            var c = flat[i]
            var primary, perp, ov
            if (dir === "right" || dir === "left") {
                if (dir === "right" && c.x < r.x + r.w - 1) continue
                if (dir === "left" && c.x + c.w > r.x + 1) continue
                primary = dir === "right" ? c.x - (r.x + r.w) : r.x - (c.x + c.w)
                ov = overlap(r.y, r.y + r.h, c.y, c.y + c.h)
                perp = ov > 0 ? Math.abs((c.y + c.h / 2) - (r.y + r.h / 2)) * 0.15
                              : -ov + Math.abs((c.y + c.h / 2) - (r.y + r.h / 2)) * 0.5
            } else {
                if (dir === "down" && c.y < r.y + r.h - 1) continue
                if (dir === "up" && c.y + c.h > r.y + 1) continue
                primary = dir === "down" ? c.y - (r.y + r.h) : r.y - (c.y + c.h)
                ov = overlap(r.x, r.x + r.w, c.x, c.x + c.w)
                if (ov <= 0) continue   // up/down stay in the same column
                perp = Math.abs((c.x + c.w / 2) - (r.x + r.w / 2)) * 0.15
            }
            var score = primary + perp * 2
            if (score < bestScore) { bestScore = score; best = i }
        }
        if (best >= 0) {
            focusIndex = best
            ensureVisible(best)
            return true
        }
        if (dir === "left") leftEdge()
        else if (dir === "up") topEdge()
        else if (dir === "down") bottomEdge()
        return false
    }

    function jumpGroup(delta) {
        if (flat.length === 0) return
        var gi = current ? current.gi : -1
        var order = groupBoxes.map(function (b) { return b.gi })
        var pos = order.indexOf(gi)
        var next = Math.max(0, Math.min(order.length - 1, pos + delta))
        for (var i = 0; i < flat.length; i++)
            if (flat[i].gi === order[next]) { focusIndex = i; ensureVisible(i); return }
    }

    function page(delta) {
        scrollTo(flick.contentX + delta * width * 0.8)
        pageFocus.start()
    }
    Timer { id: pageFocus; interval: 260; onTriggered: sv.focusFirst() }

    function activateCurrent() {
        if (current) root.activateTile(current.info)
    }

    // -- moving a tile (customize mode) ---------------------------------------------
    function moveCurrent(dir) {
        if (!current) return
        var groups = JSON.parse(JSON.stringify(wb.groups))
        var gi = current.gi, ti = current.ti
        var tiles = groups[gi].tiles
        var t = tiles[ti]
        if (dir === "left" || dir === "up") {
            if (ti > 0) { tiles.splice(ti, 1); tiles.splice(ti - 1, 0, t) }
            else if (gi > 0) { tiles.splice(ti, 1); groups[gi - 1].tiles.push(t) }
        } else if (dir === "right" || dir === "down") {
            if (ti < tiles.length - 1) { tiles.splice(ti, 1); tiles.splice(ti + 1, 0, t) }
            else if (gi < groups.length - 1) { tiles.splice(ti, 1); groups[gi + 1].tiles.unshift(t) }
            else { tiles.splice(ti, 1); groups.push({ name: "", tiles: [t] }) }
        }
        groups = groups.filter(function (g) { return g.tiles.length > 0 })
        movingKey = JSON.stringify(t)
        wb.saveGroups(groups)
    }
    property string movingKey: ""
    function refocusMoved() {
        if (!movingKey) return
        for (var i = 0; i < flat.length; i++) {
            var gt = wb.groups[flat[i].gi].tiles[flat[i].ti]
            if (JSON.stringify(gt) === movingKey) { focusIndex = i; ensureVisible(i); return }
        }
    }

    function nav(a) {
        if (moveMode) {
            if (["up", "down", "left", "right"].indexOf(a) >= 0) { moveCurrent(a); return true }
            if (a === "accept" || a === "back" || a === "options") { moveMode = false; movingKey = ""; return true }
            return true
        }
        switch (a) {
        case "up": case "down": case "left": case "right": move(a); return true
        case "accept": activateCurrent(); return true
        case "options": if (current) tileMenu(current); return true
        case "lb": jumpGroup(-1); return true
        case "rb": jumpGroup(1); return true
        case "lt": page(-1); return true
        case "rt": page(1); return true
        case "first": focusIndex = flat.length ? 0 : -1; ensureVisible(0); return true
        case "last": focusIndex = flat.length - 1; ensureVisible(focusIndex); return true
        case "scrollleft": flick.contentX = Math.max(0, flick.contentX - unit * 0.6); return true
        case "scrollright": flick.contentX = Math.min(Math.max(0, flick.contentWidth - width), flick.contentX + unit * 0.6); return true
        }
        return false
    }

    function playEntrance() { entranceToken++ }

    onUnitChanged: relayout()
    onRowsChanged: relayout()
    onWidthChanged: relayout()
    onCustomizingChanged: relayout()
    Connections {
        target: wb
        function onGroupsChanged() { sv.relayout(); sv.refocusMoved() }
        function onAppsChanged() { sv.relayout() }
        function onGamesChanged() { sv.relayout() }
        function onPlatformChanged() { sv.relayout() }
        function onPhotosChanged() { sv.relayout() }
    }
    Component.onCompleted: relayout()

    NumberAnimation {
        id: scrollAnim
        target: flick
        property: "contentX"
        duration: 280
        easing.type: Easing.OutCubic
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: Math.max(width, sv.contentWidthPx)
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.DragOverBounds
        clip: false
        interactive: !sv.moveMode

        // group names (Windows 8.1: thin text above each group)
        Repeater {
            model: sv.groupBoxes
            Text {
                x: modelData.x
                y: -height - sv.gap * 1.2
                width: modelData.width
                text: modelData.name
                elide: Text.ElideRight
                color: "white"
                font.family: theme.fontSemilight
                font.pixelSize: Math.round(sv.unit * 0.3)
                opacity: tileEnterOpacity
                property real tileEnterOpacity: 1
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.35)
            }
        }

        Repeater {
            id: tiles
            model: sv.flat
            Tile {
                id: t
                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                info: modelData.info
                unit: sv.unit
                focused: sv.focusIndex === index && root.showFocus && root.inputLayer === "start"
                selected: sv.customizing && sv.focusIndex === index
                moving: sv.moveMode && sv.focusIndex === index
                blurSource: root.blurLayer
                mapRoot: root.contentItem
                scrollDep: flick.contentX + root.enterShift
                liveOn: wb.settings.liveTiles !== false
                onActivated: { sv.focusIndex = index; root.activateTile(modelData.info) }
                onContextRequested: { sv.focusIndex = index; sv.tileMenu(modelData) }

                // Windows 8 entrance: tiles slide in from the right, column by column.
                Connections {
                    target: sv
                    function onEntranceTokenChanged() {
                        enterAnim.stop()
                        t.enter = 0
                        enterDelay.duration = Math.max(0, Math.min(420, (t.x - flick.contentX) / Math.max(1, sv.width) * 380))
                        enterAnim.start()
                    }
                }
                SequentialAnimation {
                    id: enterAnim
                    PauseAnimation { id: enterDelay; duration: 0 }
                    NumberAnimation { target: t; property: "enter"; to: 1; duration: 520; easing.type: Easing.OutQuart }
                }
            }
        }
    }

    // mouse wheel scrolls sideways, as on Windows 8
    WheelHandler {
        target: null
        orientation: Qt.Vertical | Qt.Horizontal
        onWheel: (ev) => {
            var d = (ev.angleDelta.y !== 0 ? -ev.angleDelta.y : ev.angleDelta.x) * 1.4
            scrollAnim.stop()
            flick.contentX = Math.max(0, Math.min(Math.max(0, flick.contentWidth - sv.width), flick.contentX + d))
        }
    }
}
