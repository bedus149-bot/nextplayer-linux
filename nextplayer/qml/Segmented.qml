import QtQuick
import "theme"

// Material 3 segmented button row
Item {
    id: root
    property var options: []   // [{value, label}]
    property var value
    property color ink: Theme.textColor
    signal picked(var value)
    implicitHeight: 40
    implicitWidth: options.length * 110
    Row {
        anchors.fill: parent
        Repeater {
            model: root.options
            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool on: root.value === modelData.value
                width: root.width / root.options.length
                height: 40
                color: on ? Theme.secondaryContainer : "transparent"
                border.color: Theme.outline
                topLeftRadius: index === 0 ? 20 : 0
                bottomLeftRadius: index === 0 ? 20 : 0
                topRightRadius: index === root.options.length - 1 ? 20 : 0
                bottomRightRadius: index === root.options.length - 1 ? 20 : 0
                Txt {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    text: (parent.on ? "✓  " : "") + parent.modelData.label
                    color: parent.on ? Theme.secondaryContainerText : root.ink
                    font.pixelSize: 13
                }
                TapHandler { onTapped: root.picked(parent.modelData.value) }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
}
