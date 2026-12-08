import QtQuick
import QtQuick.Controls
import "theme"

Slider {
    id: root
    property color tint: Theme.primary
    implicitHeight: 28
    focusPolicy: Qt.NoFocus
    background: Rectangle {
        x: root.leftPadding; y: root.topPadding + root.availableHeight / 2 - 2
        width: root.availableWidth; height: 4; radius: 2
        color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.3)
        Rectangle { width: root.visualPosition * parent.width; height: 4; radius: 2; color: root.tint }
    }
    handle: Rectangle {
        x: root.leftPadding + root.visualPosition * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        width: 16; height: 16; radius: 8
        color: root.tint
    }
}
