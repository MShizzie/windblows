import QtQuick

// Windows 8.1 "Search everywhere" pane, sliding in from the right.
Item {
    id: sp
    property bool active: false
    property var results: []
    property var files: []
    property int focusIndex: 0
    readonly property var all: results.concat(files)
    width: Math.round(Math.max(380 * root.s, Math.min(root.width * 0.3, 620 * root.s)))
    height: root.height
    x: active ? root.width - width : root.width + 10
    Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    visible: x < root.width
    z: 40

    function open(text, withKeyboard) {
        active = true
        input.text = text || ""
        input.cursorPosition = input.text.length
        focusIndex = 0
        input.forceActiveFocus()
        update()
        if (withKeyboard) osk.open(input, function () { sp.nav("accept") })
    }
    function close() {
        if (!active) return
        active = false
        osk.close()
        keyCatcher.forceActiveFocus()
    }
    function update() {
        results = wb.search(input.text)
        files = []
        if (input.text.trim().length >= 2) wb.searchFiles(input.text)
        focusIndex = 0
    }
    Connections {
        target: wb
        function onFileResults(list, text) {
            if (text === input.text) sp.files = list.map(function (f) {
                return { type: "file", name: f.name, path: f.path, icon: f.folder ? "folder" : "text-x-generic", sub: f.path }
            })
        }
    }

    function openResult(r) {
        if (!r) return
        switch (r.type) {
        case "app": case "setting": wb.launchApp(r.id, ""); break
        case "game": wb.launchGame(r.id); break
        case "window": wb.activateWindow(r.id); break
        case "file": wb.openPath(r.path); break
        }
    }

    function nav(a) {
        switch (a) {
        case "up": focusIndex = Math.max(0, focusIndex - 1); list.positionViewAtIndex(focusIndex, ListView.Contain); return true
        case "down": focusIndex = Math.min(all.length - 1, focusIndex + 1); list.positionViewAtIndex(focusIndex, ListView.Contain); return true
        case "accept": openResult(all[focusIndex]); return true
        case "search": osk.active ? osk.close() : osk.open(input, function () { sp.nav("accept") }); return true
        case "back": if (osk.active) osk.close(); else close(); return true
        case "options": {
            var r = all[focusIndex]
            if (r && (r.type === "app" || r.type === "game")) appBar.openForApp({ type: r.type, data: r.type === "app" ? root.appIndex[r.id] : { appid: r.id, name: r.name } })
            return true
        }
        }
        return true
    }

    // clicking outside closes it
    MouseArea {
        x: -sp.x; width: root.width - sp.width; height: parent.height
        enabled: sp.active
        onClicked: sp.close()
    }

    GlassPanel { anchors.fill: parent; edgeTop: false; edgeLeft: true; tintOpacity: 0.88 }

    Column {
        id: head
        x: Math.round(28 * root.s); y: Math.round(40 * root.s)
        width: parent.width - 2 * x
        spacing: Math.round(14 * root.s)
        Text {
            text: "Search"
            color: "white"
            font.family: theme.fontLight
            font.pixelSize: Math.round(root.height * 0.04)
        }
        Text {
            text: "Everywhere"
            color: Qt.rgba(1, 1, 1, 0.75)
            font.family: theme.fontSemilight
            font.pixelSize: Math.round(root.height * 0.019)
        }
        // the white search box of Windows 8.1, with a Windows 7 sunken edge
        Rectangle {
            width: parent.width
            height: Math.round(root.height * 0.042)
            color: "white"
            border.color: "#6a8fb5"
            border.width: 1
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1; height: 2; color: "#d6e2ee" }
            TextInput {
                id: input
                anchors.left: parent.left; anchors.leftMargin: 10
                anchors.right: mag.left; anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                font.family: theme.font
                font.pixelSize: Math.round(parent.height * 0.48)
                color: "#111"
                selectByMouse: true
                clip: true
                onTextChanged: sp.update()
                Keys.onPressed: (e) => {
                    var map = {}
                    map[Qt.Key_Up] = "up"; map[Qt.Key_Down] = "down"
                    map[Qt.Key_Return] = "accept"; map[Qt.Key_Enter] = "accept"
                    map[Qt.Key_Escape] = "back"; map[Qt.Key_Menu] = "options"
                    if (map[e.key] !== undefined) { e.accepted = true; root.dispatch(map[e.key], "key") }
                    else if (e.key === Qt.Key_Tab) e.accepted = true
                }
            }
            Text {
                visible: input.text.length === 0
                anchors.left: input.left; anchors.verticalCenter: parent.verticalCenter
                text: root.padHints ? "Press Y to type" : "Type to search"
                color: "#8a8a8a"
                font: input.font
            }
            Rectangle {
                id: mag
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                anchors.margins: 1
                width: height
                gradient: Gradient {
                    GradientStop { position: 0; color: "#5a9be0" }
                    GradientStop { position: 0.5; color: "#2b72c0" }
                    GradientStop { position: 1; color: "#1d5aa0" }
                }
                Glyph { anchors.centerIn: parent; name: "search"; size: parent.height * 0.6 }
                MouseArea { anchors.fill: parent; onClicked: sp.nav("accept") }
            }
        }
    }

    ListView {
        id: list
        anchors.top: head.bottom; anchors.topMargin: Math.round(18 * root.s)
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: osk.active ? osk.height : 0
        clip: true
        model: sp.all
        delegate: Item {
            width: list.width
            height: Math.round(root.height * 0.058)
            readonly property bool on: sp.focusIndex === index
            Rectangle {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                color: parent.on ? Qt.rgba(1, 1, 1, 0.16) : (rmouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                border.color: parent.on && root.showFocus ? "white" : "transparent"
                border.width: 2
            }
            Item {
                id: ico
                x: 26
                width: parent.height * 0.72; height: width
                anchors.verticalCenter: parent.verticalCenter
                Glass {
                    anchors.fill: parent
                    visible: modelData.type === "app"
                    tint: modelData.color || "#2d89ef"
                    radius: 2
                }
                Image {
                    anchors.centerIn: parent
                    visible: modelData.type !== "game"
                    width: modelData.type === "app" ? parent.width * 0.74 : parent.width
                    height: width
                    source: modelData.icon ? "image://icon/" + modelData.icon : ""
                    sourceSize.width: Math.ceil(width); sourceSize.height: Math.ceil(width)
                }
                Image {
                    anchors.fill: parent
                    visible: modelData.type === "game"
                    source: modelData.art || ""
                    fillMode: Image.PreserveAspectCrop
                }
            }
            Column {
                anchors.left: ico.right; anchors.leftMargin: 14
                anchors.right: parent.right; anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    text: modelData.name
                    color: "white"
                    elide: Text.ElideRight
                    font.family: theme.font
                    font.pixelSize: Math.round(root.height * 0.019)
                }
                Text {
                    width: parent.width
                    text: modelData.sub || ""
                    color: Qt.rgba(1, 1, 1, 0.6)
                    elide: Text.ElideMiddle
                    font.family: theme.font
                    font.pixelSize: Math.round(root.height * 0.0145)
                }
            }
            MouseArea {
                id: rmouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { sp.focusIndex = index; sp.openResult(modelData) }
            }
        }
        Text {
            visible: input.text.trim().length > 0 && sp.all.length === 0
            x: 28
            text: "No results for \u201c" + input.text + "\u201d"
            color: Qt.rgba(1, 1, 1, 0.7)
            font.family: theme.font
            font.pixelSize: Math.round(root.height * 0.018)
        }
    }
}
