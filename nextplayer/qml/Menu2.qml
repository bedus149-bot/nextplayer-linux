import QtQuick
import QtQuick.Controls
import "theme"

// Popup menu built from [{label, run}]
Menu {
    id: root
    property var actions: []
    implicitWidth: 220
    background: Rectangle { color: Theme.containerHigh; radius: 8; border.color: Theme.outlineVariant }
    Instantiator {
        model: root.actions
        delegate: MenuItem {
            id: item
            required property var modelData
            contentItem: Txt { text: item.modelData.label; verticalAlignment: Text.AlignVCenter; leftPadding: 6 }
            background: Rectangle { implicitHeight: 40; color: item.highlighted ? Theme.secondaryContainer : "transparent" }
            onTriggered: item.modelData.run()
        }
        onObjectAdded: (index, object) => root.insertItem(index, object)
        onObjectRemoved: (index, object) => root.removeItem(object)
    }
}
