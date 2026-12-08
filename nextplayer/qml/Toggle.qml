import QtQuick
import "theme"

Rectangle {
    property bool checked
    signal toggled()
    width: 52; height: 32; radius: 16
    color: checked ? Theme.primary : Theme.containerHighest
    border.color: checked ? Theme.primary : Theme.outline
    border.width: 2
    Rectangle {
        width: parent.checked ? 24 : 16; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: parent.checked ? 24 : 8
        color: parent.checked ? Theme.primaryText : Theme.outline
        Behavior on x { NumberAnimation { duration: 120 } }
    }
    TapHandler { onTapped: parent.toggled() }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
