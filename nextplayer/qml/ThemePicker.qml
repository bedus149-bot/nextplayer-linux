import QtQuick
import "theme"

// One swatch per colour theme, showing its primary, secondary and tertiary colours.
Flow {
    id: root
    property string value
    signal picked(string value)
    spacing: 8
    Repeater {
        model: Theme.themes
        delegate: Item {
            id: option
            required property var modelData
            readonly property bool on: Theme.chosen.key === modelData.key
            readonly property var colors: Theme.dark ? modelData.dark : modelData.light
            width: 72; height: 84
            activeFocusOnTab: visible
            Keys.onSpacePressed: root.picked(modelData.key)
            Keys.onReturnPressed: root.picked(modelData.key)
            Rectangle {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                width: 60; height: 60
                // Expressive shape change: the selected swatch morphs from circle to squircle.
                radius: option.on ? 18 : 30
                color: option.on ? option.colors.primaryContainer : "transparent"
                border.width: option.on || option.activeFocus ? 2 : 0
                border.color: option.colors.primary
                Behavior on radius { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                Canvas {
                    anchors.centerIn: parent
                    width: 44; height: 44
                    property var colors: option.colors
                    onColorsChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        const slice = (from, to, fill) => {
                            ctx.beginPath(); ctx.moveTo(22, 22)
                            ctx.arc(22, 22, 22, from, to)
                            ctx.fillStyle = fill; ctx.fill()
                        }
                        slice(Math.PI, 2 * Math.PI, colors.primary)
                        slice(Math.PI / 2, Math.PI, colors.secondaryContainer)
                        slice(0, Math.PI / 2, colors.tertiary)
                    }
                }
            }
            Txt {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                text: option.modelData.name
                font.pixelSize: 12
                font.weight: option.on ? Font.DemiBold : Font.Normal
            }
            TapHandler { onTapped: root.picked(option.modelData.key) }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
}
