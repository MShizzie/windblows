import QtQuick

// One of the white line icons in glyphs/.
Image {
    property string name: ""
    property real size: 24
    width: size
    height: size
    source: name ? Qt.resolvedUrl("glyphs/" + name + ".svg") : ""
    sourceSize.width: Math.ceil(size * 2)
    sourceSize.height: Math.ceil(size * 2)
    smooth: true
    fillMode: Image.PreserveAspectFit
}
