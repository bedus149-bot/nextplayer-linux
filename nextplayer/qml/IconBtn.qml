import QtQuick
import QtQuick.Controls
import "theme"

AbstractButton {
    id: root
    property string glyph
    property string tip
    property color tint: Theme.textColor
    property color fill: "transparent"
    property int size: 40
    implicitWidth: size
    implicitHeight: size
    focusPolicy: Qt.TabFocus
    background: Rectangle {
        radius: height / 2
        color: root.fill
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.tint
            opacity: root.down ? 0.2 : root.hovered || root.visualFocus ? 0.1 : 0
        }
    }
    contentItem: Item {
        Icon { anchors.centerIn: parent; glyph: root.glyph; color: root.tint; size: root.size > 48 ? root.size * 0.6 : 22 }
    }
    ToolTip.visible: hovered && tip !== ""
    ToolTip.delay: 600
    ToolTip.text: tip
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
