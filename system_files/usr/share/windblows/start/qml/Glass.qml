import QtQuick
import QtQuick.Shapes

// Windows 7 glass on a square Windows 8 tile: blurred wallpaper behind a
// coloured tint, a lighter top, a sharp gloss band over the top half, a
// thin light inner edge and a dark outer edge. Hover or keyboard/controller
// focus lights it from below like a Windows 7 taskbar button.
Item {
    id: glass
    property color tint: "#2b5797"
    property real tintOpacity: 0.80
    property bool lit: false          // hover or focus
    property real litX: width / 2     // where the light sits (follows the pointer)
    property bool pressed: false
    property real radius: 3
    property bool gloss: true
    property Item blurSource: null    // the blurred wallpaper layer
    property Item mapRoot: null       // coordinates of blurSource

    // wallpaper behind the glass, blurred
    ShaderEffectSource {
        id: behind
        anchors.fill: parent
        visible: glass.blurSource !== null
        sourceItem: glass.blurSource
        live: true
        recursive: false
        sourceRect: {
            if (!glass.blurSource || !glass.mapRoot || !glass.visible)
                return Qt.rect(0, 0, 0, 0)
            // re-evaluated as the tiles scroll (x/y bindings below)
            var _dep = glass.scrollDep
            var p = glass.mapToItem(glass.mapRoot, 0, 0)
            return Qt.rect(p.x, p.y, glass.width, glass.height)
        }
    }
    property real scrollDep: 0

    Rectangle {
        id: tintRect
        anchors.fill: parent
        radius: glass.radius
        color: glass.tint
        opacity: glass.pressed ? Math.min(1, glass.tintOpacity + 0.12) : glass.tintOpacity
    }
    // lighter top, darker bottom
    Rectangle {
        anchors.fill: parent
        radius: glass.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, glass.lit ? 0.22 : 0.14) }
            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.18) }
        }
    }
    // Windows 7 colour hot-track: a glow rising from the bottom edge
    Shape {
        anchors.fill: parent
        opacity: glass.lit ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: glass.litX; centerY: glass.height * 1.05
                focalX: glass.litX; focalY: glass.height * 1.05
                centerRadius: Math.max(glass.width, glass.height) * 0.85
                focalRadius: 0
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                GradientStop { position: 0.45; color: Qt.lighter(glass.tint, 1.9) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            startX: 0; startY: 0
            PathLine { x: glass.width; y: 0 }
            PathLine { x: glass.width; y: glass.height }
            PathLine { x: 0; y: glass.height }
            PathLine { x: 0; y: 0 }
        }
    }
    // the gloss band
    Rectangle {
        visible: glass.gloss
        x: 1; y: 1
        width: parent.width - 2
        height: Math.round(parent.height * 0.46)
        radius: Math.max(0, glass.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, glass.pressed ? 0.14 : 0.34) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, glass.pressed ? 0.03 : 0.08) }
        }
    }
    // edges
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, glass.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, glass.lit ? 0.55 : 0.30)
    }
    Rectangle {
        anchors.fill: parent
        radius: glass.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.55)
    }
}
