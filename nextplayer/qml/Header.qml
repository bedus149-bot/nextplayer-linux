import QtQuick
import QtQuick.Layouts
import "theme"

RowLayout {
    id: root
    property string title
    property bool back: false
    default property alias actions: row.data
    signal backClicked()
    height: 64
    spacing: 8
    IconBtn { visible: root.back; glyph: "m_arrow_back"; fill: Theme.secondaryContainer; Layout.leftMargin: 12; onClicked: root.backClicked() }
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: root.back ? 4 : 20
        text: root.title
        font.pixelSize: 22
        font.weight: root.back ? Font.Normal : Font.DemiBold
    }
    Row { id: row; spacing: 4; Layout.rightMargin: 12 }
}
