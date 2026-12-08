import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme"

// Material dialog with a title, free content and Cancel / confirm buttons.
Popup {
    id: root
    property string title
    property string confirmText: "Okay"
    property string cancelText: "Cancel"
    property bool canConfirm: true
    default property alias content: body.data
    signal accepted()
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    width: Math.min(420, parent ? parent.width - 32 : 420)
    height: Math.min(implicitHeight, parent ? parent.height - 32 : implicitHeight)
    padding: 24
    background: Rectangle { color: Theme.containerHigh; radius: 28 }
    Overlay.modal: Rectangle { color: "#66000000" }
    contentItem: ColumnLayout {
        spacing: 16
        Txt { text: root.title; font.pixelSize: 22; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: body.implicitHeight
            contentHeight: body.implicitHeight
            clip: true
            ColumnLayout { id: body; width: parent.width; spacing: 12 }
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            Btn { text: root.cancelText; visible: text !== ""; onClicked: root.close() }
            Btn { text: root.confirmText; visible: text !== ""; enabled: root.canConfirm; onClicked: { root.accepted(); root.close() } }
        }
    }
}
