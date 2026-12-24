import QtQuick

// On-screen keyboard for typing with a controller (or a touch screen).
// D-pad moves, A types, X deletes, Y is a space, B closes, Menu is Enter.
Item {
    id: osk
    property bool active: false
    property Item target: null          // a TextInput
    property var onEnter: null          // function called on Enter
    property bool shift: false
    property int fr: 1
    property int fc: 0
    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    height: Math.round(root.height * 0.38)
    y: active ? root.height - height : root.height + 10
    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    visible: y < root.height
    z: 60

    readonly property var rows: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "\u232b"],
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "@"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "'", "!"],
        ["\u21e7", "z", "x", "c", "v", "b", "n", "m", ",", ".", "-"],
        ["space", "Done"]
    ]
    readonly property real keyW: Math.min(width * 0.8 / 11, height / 5 * 1.25)
    readonly property real keyH: (height - 40) / 5

    function open(input, enterFn) {
        target = input
        onEnter = enterFn || null
        active = true
        fr = 1; fc = 0
    }
    function close() { active = false }

    function widthOf(r, c) {
        if (r === 4) return c === 0 ? keyW * 7.6 : keyW * 3.2
        return keyW - 6
    }
    function xOf(r, c) {
        var total = r === 4 ? keyW * 7.6 + keyW * 3.2 + 6 : keyW * 11
        var start = (width - total) / 2
        if (r === 4) return start + (c === 0 ? 0 : keyW * 7.6 + 6)
        return start + c * keyW
    }

    function press(k) {
        if (!target) return
        var t = target
        if (k === "\u232b") {
            if (t.cursorPosition > 0) t.remove(t.cursorPosition - 1, t.cursorPosition)
        } else if (k === "\u21e7") {
            shift = !shift
        } else if (k === "space") {
            t.insert(t.cursorPosition, " ")
        } else if (k === "Done") {
            if (onEnter) onEnter()
            close()
        } else {
            t.insert(t.cursorPosition, shift ? k.toUpperCase() : k)
            shift = false
        }
    }

    function nav(a) {
        switch (a) {
        case "left": fc = Math.max(0, fc - 1); return true
        case "right": fc = Math.min(rows[fr].length - 1, fc + 1); return true
        case "up": case "down": {
            var nr = Math.max(0, Math.min(rows.length - 1, fr + (a === "up" ? -1 : 1)))
            if (nr === fr) return true
            var cx = xOf(fr, fc) + widthOf(fr, fc) / 2
            var best = 0, bd = 1e9
            for (var c = 0; c < rows[nr].length; c++) {
                var d = Math.abs(xOf(nr, c) + widthOf(nr, c) / 2 - cx)
                if (d < bd) { bd = d; best = c }
            }
            fr = nr; fc = best
            return true
        }
        case "accept": press(rows[fr][fc]); return true
        case "options": press("\u232b"); return true
        case "search": press("space"); return true
        case "menu": press("Done"); return true
        case "back": close(); return true
        case "lb": if (target && target.cursorPosition > 0) target.cursorPosition--; return true
        case "rb": if (target) target.cursorPosition++; return true
        }
        return true
    }

    GlassPanel { anchors.fill: parent; tintOpacity: 0.9 }

    readonly property var flatKeys: {
        var out = []
        for (var r = 0; r < rows.length; r++)
            for (var c = 0; c < rows[r].length; c++)
                out.push({ r: r, c: c, k: rows[r][c] })
        return out
    }

    Repeater {
        model: osk.flatKeys
        Item {
            readonly property bool on: osk.fr === modelData.r && osk.fc === modelData.c
            x: osk.xOf(modelData.r, modelData.c)
            y: 20 + modelData.r * osk.keyH
            width: osk.widthOf(modelData.r, modelData.c)
            height: osk.keyH - 6
            Glass {
                anchors.fill: parent
                tint: parent.on ? "#3d8ee8" : "#2b3a4c"
                lit: kmouse.containsMouse
                radius: 3
            }
            Text {
                anchors.centerIn: parent
                text: modelData.k === "space" ? "Space"
                    : (osk.shift && modelData.k.length === 1 ? modelData.k.toUpperCase() : modelData.k)
                color: "white"
                font.family: theme.font
                font.pixelSize: Math.round(osk.keyH * 0.36)
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: -3
                color: "transparent"; border.color: "white"; border.width: 2
                visible: parent.on
            }
            MouseArea {
                id: kmouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { osk.fr = modelData.r; osk.fc = modelData.c; osk.press(modelData.k) }
            }
        }
    }
}
