import QtQuick
import QtQuick.Controls
import "theme"

AbstractButton {
    id: root
    property bool filled: false
    property color tint: filled ? Theme.primaryText : Theme.primary
    implicitHeight: 40
    implicitWidth: label.implicitWidth + 28
    opacity: enabled ? 1 : 0.4
    focusPolicy: Qt.TabFocus
    background: Rectangle {
        radius: 20
        color: root.filled ? Theme.primary : root.hovered || root.visualFocus ? Theme.secondaryContainer : "transparent"
    }
    contentItem: Txt {
        id: label
        text: root.text
        color: root.tint
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
