import QtQuick

// One Start screen tile. `info` comes from Main.resolveTile().
Item {
    id: tile
    property var info: ({})
    property real unit: 80
    property bool focused: false
    property bool selected: false      // picked in customize mode
    property bool moving: false        // being moved with the keyboard/controller
    property Item blurSource: null
    property Item mapRoot: null
    property real scrollDep: 0
    property real enter: 1             // entrance animation, 0 -> 1
    property bool liveOn: true
    signal activated()
    signal contextRequested()

    readonly property string size: info.size || "medium"
    readonly property real labelPx: Math.max(11, Math.round(unit * 0.17))
    readonly property real pad: Math.max(6, Math.round(unit * 0.1))
    readonly property bool hovered: mouse.containsMouse
    readonly property bool isSmall: size === "small"

    opacity: enter
    transform: [
        Translate { x: (1 - tile.enter) * tile.unit * 3.2 },
        Scale {
            origin.x: tile.width / 2; origin.y: tile.height / 2
            xScale: mouse.pressed ? 0.96 : (tile.moving ? 1.05 : 1)
            yScale: xScale
            Behavior on xScale { NumberAnimation { duration: 90 } }
        }
    ]
    z: moving ? 5 : 0

    Glass {
        id: glass
        anchors.fill: parent
        tint: tile.info.color || "#2b5797"
        lit: tile.hovered || tile.focused
        litX: tile.hovered ? mouse.mouseX : tile.width / 2
        pressed: mouse.pressed
        radius: Math.max(2, Math.round(tile.unit * 0.035))
        blurSource: tile.blurSource
        mapRoot: tile.mapRoot
        scrollDep: tile.scrollDep
        gloss: !tile.hasArt
        tintOpacity: tile.hasArt ? 1 : 0.88
    }

    readonly property bool hasArt: content.item ? (content.item.fullBleed === true) : false

    Item {
        id: clipper
        anchors.fill: parent
        anchors.margins: 1
        clip: true
        Loader {
            id: content
            anchors.fill: parent
            sourceComponent: {
                var k = tile.info.kind
                if (k === "game" || k === "recentgame") return gameFace
                if (k === "live") {
                    switch (tile.info.ref) {
                    case "calendar": return calendarFace
                    case "pc": return pcFace
                    case "music": return musicFace
                    case "photos": return photosFace
                    case "files": return filesFace
                    }
                }
                if (k === "special" && tile.info.ref === "desktop") return desktopFace
                return appFace
            }
        }
    }

    // gloss over pictures too, but lighter, so art tiles still read as glass
    Rectangle {
        visible: tile.hasArt
        x: 1; y: 1
        width: parent.width - 2
        height: Math.round(parent.height * 0.46)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
        }
    }
    Rectangle {
        visible: tile.hasArt
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.6)
        radius: glass.radius
        Rectangle {
            anchors.fill: parent; anchors.margins: 1
            color: "transparent"; radius: Math.max(0, glass.radius - 1)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, tile.focused || tile.hovered ? 0.5 : 0.22)
        }
    }

    // Windows 8 keyboard focus: a white frame just outside the tile
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Math.max(3, Math.round(tile.unit * 0.05))
        color: "transparent"
        border.width: Math.max(2, Math.round(tile.unit * 0.035))
        border.color: "white"
        radius: glass.radius + 2
        visible: tile.focused
    }
    // customize mode: the check in the corner
    Item {
        visible: tile.selected
        anchors.top: parent.top; anchors.right: parent.right
        width: Math.round(tile.unit * 0.45); height: width
        clip: true
        Rectangle {
            width: parent.width * 1.42; height: width; rotation: 45
            x: parent.width * 0.29; y: -parent.width * 0.71
            color: "#3d8ee8"
            border.color: "white"; border.width: 1
        }
        Glyph { name: "check"; size: parent.width * 0.44; x: parent.width * 0.52; y: parent.width * 0.06 }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        pressAndHoldInterval: 600
        onClicked: (e) => { if (e.button === Qt.RightButton) tile.contextRequested(); else tile.activated() }
        onPressAndHold: tile.contextRequested()
    }

    // -- the label every tile but a small one has ---------------------------------
    component Label: Text {
        text: tile.info.title || ""
        color: "white"
        font.family: theme.font
        font.pixelSize: tile.labelPx
        elide: Text.ElideRight
        width: tile.width - tile.pad * 2
        x: tile.pad
        y: tile.height - height - tile.pad * 0.75
        visible: !tile.isSmall
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.35)
    }

    // -- faces --------------------------------------------------------------------
    Component {
        id: appFace
        Item {
            readonly property real iconPx: tile.isSmall ? tile.width * 0.64
                                         : tile.size === "large" ? tile.height * 0.34
                                         : tile.height * (tile.size === "wide" ? 0.5 : 0.5)
            Image {
                visible: !tile.info.glyph
                source: tile.info.icon ? "image://icon/" + tile.info.icon : ""
                sourceSize.width: Math.ceil(parent.iconPx)
                sourceSize.height: Math.ceil(parent.iconPx)
                width: parent.iconPx; height: parent.iconPx
                x: (parent.width - width) / 2
                y: tile.isSmall ? (parent.height - height) / 2 : (parent.height - height) / 2 - tile.labelPx * 0.55
                smooth: true
                asynchronous: true
            }
            Glyph {
                visible: !!tile.info.glyph
                name: tile.info.glyph || ""
                size: parent.iconPx * 0.82
                x: (parent.width - width) / 2
                y: tile.isSmall ? (parent.height - height) / 2 : (parent.height - height) / 2 - tile.labelPx * 0.55
            }
            Label {}
        }
    }

    Component {
        id: gameFace
        Item {
            property bool fullBleed: true
            readonly property var art: tile.info.art || {}
            readonly property string pic: tile.size === "large" ? (art.hero || art.portrait || art.header || "")
                                        : tile.size === "wide" ? (art.header || art.hero || art.portrait || "")
                                        : (art.portrait || art.header || "")
            Rectangle { anchors.fill: parent; color: "#1c2733" }
            Image {
                id: pic
                anchors.fill: parent
                source: parent.pic
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: tile.size === "large" && parent.art.hero ? Image.AlignHCenter : Image.AlignHCenter
                asynchronous: true
                smooth: true
                sourceSize.width: Math.ceil(tile.width * 1.2)
            }
            // no art yet: the name on the tile
            Text {
                visible: pic.status !== Image.Ready
                anchors.centerIn: parent
                width: parent.width - tile.pad * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: tile.info.title || ""
                color: "white"
                font.family: theme.fontLight
                font.pixelSize: tile.labelPx * 1.5
            }
            Image {
                visible: tile.size === "large" && !!parent.art.logo && !!parent.art.hero
                source: parent.art.logo || ""
                width: parent.width * 0.78
                height: parent.height * 0.34
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.42
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                sourceSize.width: Math.ceil(width * 1.5)
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: tile.labelPx * (tile.size === "large" ? 4.2 : 2.6)
                visible: !tile.isSmall
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.72) }
                }
            }
            Row {
                visible: tile.size === "large"
                x: tile.pad
                y: tile.height - tile.pad * 0.75 - tile.labelPx * 2.6
                spacing: tile.pad * 0.6
                Glyph { name: "play"; size: tile.labelPx * 1.1; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: tile.info.ref === 0 ? "Continue playing" : "Play"
                    color: "white"
                    font.family: theme.fontSemibold
                    font.pixelSize: tile.labelPx
                }
            }
            Label {}
        }
    }

    Component {
        id: calendarFace
        Item {
            property date now: new Date()
            Timer { interval: 30000; running: true; repeat: true; onTriggered: parent.now = new Date() }
            Text {
                x: tile.pad
                y: tile.pad * 0.2
                text: Qt.formatDate(parent.now, "d")
                color: "white"
                font.family: theme.fontLight
                font.pixelSize: tile.height * 0.46
            }
            Text {
                x: tile.pad
                y: tile.height * 0.56
                text: Qt.formatDate(parent.now, "dddd")
                color: "white"
                font.family: theme.font
                font.pixelSize: tile.labelPx * 1.05
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: tile.pad
                y: tile.pad * 0.9
                visible: tile.size !== "small"
                text: Qt.formatTime(parent.now, theme.timeFormat)
                color: Qt.rgba(1, 1, 1, 0.85)
                font.family: theme.fontSemilight
                font.pixelSize: tile.labelPx * 1.25
            }
            Label { text: Qt.formatDate(parent.now, "MMMM yyyy") }
        }
    }

    Component {
        id: pcFace
        Item {
            id: pc
            readonly property var d: (wb.status && wb.status.disk) ? wb.status.disk : ({})
            readonly property real used: d.total ? (d.total - d.free) / d.total : 0
            readonly property bool full: used > 0.9
            Image {
                source: "image://icon/computer"
                width: tile.height * 0.36; height: width
                sourceSize.width: Math.ceil(width); sourceSize.height: Math.ceil(width)
                x: tile.pad; y: tile.pad
                smooth: true
            }
            Column {
                x: tile.pad
                y: tile.height * 0.5
                width: tile.width - tile.pad * 2
                spacing: tile.pad * 0.35
                visible: !!pc.d.total
                Text {
                    text: theme.bytes(pc.d.free) + " free of " + theme.bytes(pc.d.total)
                    color: "white"
                    font.family: theme.font
                    font.pixelSize: tile.labelPx * 0.88
                    width: parent.width
                    elide: Text.ElideRight
                }
                // the Windows 7 drive bar
                Rectangle {
                    width: parent.width
                    height: Math.max(6, tile.unit * 0.1)
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: Qt.rgba(1, 1, 1, 0.45)
                    border.width: 1
                    Rectangle {
                        x: 1; y: 1
                        height: parent.height - 2
                        width: (parent.width - 2) * pc.used
                        gradient: Gradient {
                            GradientStop { position: 0; color: pc.full ? "#f0a0a0" : "#7fd0ff" }
                            GradientStop { position: 0.5; color: pc.full ? "#d02020" : "#26a0da" }
                            GradientStop { position: 1; color: pc.full ? "#a01010" : "#1478b4" }
                        }
                    }
                }
            }
            Label {}
        }
    }

    Component {
        id: musicFace
        Item {
            readonly property var m: wb.music || ({})
            readonly property bool playing: !!m.title
            property bool fullBleed: false
            Image {
                id: cover
                visible: parent.playing && status === Image.Ready
                width: tile.height; height: tile.height
                source: parent.playing ? (parent.m.art || "") : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: Math.ceil(width)
            }
            Glyph {
                visible: !parent.playing || cover.status !== Image.Ready
                name: "music"
                size: tile.height * 0.4
                x: parent.playing ? (tile.height - width) / 2 : (parent.width - width) / 2
                y: (tile.height - height) / 2 - (parent.playing ? 0 : tile.labelPx * 0.5)
            }
            Column {
                visible: parent.playing
                x: tile.height + tile.pad
                y: tile.pad
                width: parent.width - x - tile.pad
                spacing: 2
                Text {
                    width: parent.width
                    text: parent.parent.m.title || ""
                    color: "white"
                    font.family: theme.fontSemilight
                    font.pixelSize: tile.labelPx * 1.35
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: parent.parent.m.artist || ""
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.family: theme.font
                    font.pixelSize: tile.labelPx
                    elide: Text.ElideRight
                }
            }
            Glyph {
                visible: parent.playing
                name: parent.m.playing ? "pause" : "play"
                size: tile.labelPx * 1.3
                anchors.right: parent.right; anchors.rightMargin: tile.pad
                y: tile.height - height - tile.pad * 0.8
            }
            Label {
                x: parent.playing ? tile.height + tile.pad : tile.pad
                width: tile.width - x - tile.pad * 3
                text: parent.playing ? (parent.m.app || "Music") : "Music"
            }
        }
    }

    Component {
        id: photosFace
        Item {
            property bool fullBleed: wb.photos.length > 0
            property int idx: 0
            Timer {
                interval: 6000 + Math.floor(Math.random() * 3000)
                running: tile.liveOn && wb.photos.length > 1 && tile.visible
                repeat: true
                onTriggered: parent.idx = (parent.idx + 1) % wb.photos.length
            }
            Rectangle { anchors.fill: parent; color: "#2a3b55"; visible: wb.photos.length > 0 }
            Repeater {
                model: wb.photos.length > 0 ? 2 : 0
                Image {
                    // two pictures that take turns sliding up, like a live tile
                    readonly property bool front: (parent.idx % 2) === index
                    width: tile.width; height: tile.height
                    y: front ? 0 : tile.height
                    Behavior on y { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                    z: front ? 1 : 0
                    source: wb.photos.length ? wb.photos[(front ? parent.idx : parent.idx + 1) % wb.photos.length] : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: Math.ceil(tile.width * 1.2)
                }
            }
            Glyph {
                visible: wb.photos.length === 0
                name: "photos"; size: tile.height * 0.4
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -tile.labelPx * 0.5
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: tile.labelPx * 2.6
                z: 3
                visible: wb.photos.length > 0
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.6) }
                }
            }
            Label { z: 4 }
        }
    }

    Component {
        id: filesFace
        Item {
            id: ff
            property int face: 0
            readonly property bool hasRecent: wb.recent.length > 0 && tile.size !== "small"
            Timer {
                interval: 5200 + Math.floor(Math.random() * 3500)
                running: tile.liveOn && ff.hasRecent && tile.visible
                repeat: true
                onTriggered: ff.face = 1 - ff.face
            }
            Item {
                width: parent.width; height: parent.height * 2
                y: -ff.face * parent.height
                Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
                Image {
                    readonly property real s: tile.isSmall ? tile.width * 0.64 : tile.height * 0.5
                    source: "image://icon/" + (tile.info.icon || "system-file-manager")
                    width: s; height: s
                    sourceSize.width: Math.ceil(s); sourceSize.height: Math.ceil(s)
                    x: (tile.width - s) / 2
                    y: tile.isSmall ? (tile.height - s) / 2 : (tile.height - s) / 2 - tile.labelPx * 0.55
                }
                Column {
                    y: tile.height + tile.pad * 0.8
                    x: tile.pad
                    width: tile.width - tile.pad * 2
                    spacing: Math.max(1, tile.pad * 0.15)
                    Text {
                        text: "Recent"
                        color: "white"
                        font.family: theme.fontSemibold
                        font.pixelSize: tile.labelPx
                    }
                    Repeater {
                        model: Math.min(tile.size === "medium" ? 3 : 4, wb.recent.length)
                        Text {
                            width: parent.width
                            text: wb.recent[index].name
                            color: Qt.rgba(1, 1, 1, 0.88)
                            font.family: theme.font
                            font.pixelSize: tile.labelPx * 0.9
                            elide: Text.ElideRight
                        }
                    }
                }
            }
            Label {}
        }
    }

    Component {
        id: desktopFace
        Item {
            property bool fullBleed: true
            Image {
                anchors.fill: parent
                source: wb.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: Math.ceil(tile.width * 1.2)
            }
            // a little Windows 7 taskbar along the bottom
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: Math.max(8, tile.height * 0.15)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(0.55, 0.7, 0.85, 0.55) }
                    GradientStop { position: 0.5; color: Qt.rgba(0.1, 0.2, 0.32, 0.75) }
                    GradientStop { position: 1; color: Qt.rgba(0.02, 0.06, 0.12, 0.85) }
                }
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.5) }
                Image {
                    source: "image://icon/windblows-start"
                    height: parent.height * 0.9; width: height
                    sourceSize.width: Math.ceil(width * 2); sourceSize.height: Math.ceil(width * 2)
                    x: parent.height * 0.3
                    anchors.verticalCenter: parent.verticalCenter
                }
                Row {
                    x: parent.height * 1.6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: parent.height * 0.35
                    Repeater {
                        model: 4
                        Rectangle {
                            width: tile.height * 0.15 * 1.3; height: tile.height * 0.15 * 0.7
                            radius: 2
                            color: Qt.rgba(1, 1, 1, index === 0 ? 0.35 : 0.18)
                            border.color: Qt.rgba(1, 1, 1, 0.35)
                        }
                    }
                }
            }
            Text {
                text: tile.info.title || "Desktop"
                color: "white"
                font.family: theme.font
                font.pixelSize: tile.labelPx
                x: tile.pad
                y: tile.height - tile.height * 0.15 - height - tile.pad * 0.5
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.5)
            }
        }
    }
}
