import QtQuick
import QtQuick.Layouts
import "theme"

Item {
    id: page
    property var app
    property var results: []
    property var recent: backend.searches()
    function run() { results = backend.search(field.text) }
    Connections { target: backend; function onLibraryChanged() { page.run() } }
    function open(item) {
        backend.addSearch(field.text)
        recent = backend.searches()
        if (item.kind === "folder") app.push("LibraryPage.qml", { folder: item.path })
        else {
            var videos = results.filter(i => i.kind === "video").map(i => i.path)
            player.open(videos, videos.indexOf(item.path))
        }
    }
    RowLayout {
        id: header
        width: parent.width
        height: 64
        IconBtn { glyph: "m_arrow_back"; fill: Theme.secondaryContainer; Layout.leftMargin: 12; onClicked: app.pop() }
        Field { id: field; Layout.fillWidth: true; placeholderText: "Search videos and folders"; onTextChanged: page.run(); Component.onCompleted: forceActiveFocus()
            onAccepted: { backend.addSearch(text); page.recent = backend.searches() }
        }
        IconBtn { glyph: "m_close"; Layout.rightMargin: 12; onClicked: field.clear() }
    }
    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        Column {
            anchors { fill: parent; margins: 16 }
            visible: field.text === ""
            spacing: 4
            Txt { text: page.recent.length ? "Recent searches" : ""; color: Theme.primary }
            Repeater {
                model: page.recent
                delegate: Row {
                    required property string modelData
                    Btn { text: parent.modelData; tint: Theme.textColor; onClicked: field.text = parent.modelData }
                    IconBtn { glyph: "m_close"; tip: "Remove from history"; onClicked: { backend.removeSearch(parent.modelData); page.recent = backend.searches() } }
                }
            }
        }
        Txt { anchors.centerIn: parent; text: "No results found"; visible: field.text !== "" && page.results.length === 0 }
        MediaGrid {
            anchors { fill: parent; margins: 8 }
            visible: field.text !== ""
            items: page.results
            onActivated: item => page.open(item)
        }
    }
}
