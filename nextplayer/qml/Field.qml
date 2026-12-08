import QtQuick
import QtQuick.Controls
import "theme"

TextField {
    color: Theme.textColor
    placeholderTextColor: Theme.textMuted
    selectionColor: Theme.primaryContainer
    selectedTextColor: Theme.primaryContainerText
    implicitHeight: 48
    leftPadding: 14
    background: Rectangle {
        radius: 4
        color: "transparent"
        border.color: parent.activeFocus ? Theme.primary : Theme.outline
        border.width: parent.activeFocus ? 2 : 1
    }
}
