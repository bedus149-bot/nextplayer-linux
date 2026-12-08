import QtQuick
import "theme"

Item {
    id: page
    property var app
    property var items: backend.history()
    Connections { target: backend; function onLibraryChanged() { page.items = backend.history() } }
    Connections { target: player; function onClosed() { page.items = backend.history() } }
    Header {
        id: header
        width: parent.width
        back: true
        title: "History"
        onBackClicked: app.pop()
        IconBtn { glyph: "m_delete"; tip: "Clear history"; onClicked: confirm.open() }
    }
    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        Txt { anchors.centerIn: parent; text: backend.prefs.isHistoryPaused ? "Watch history is turned off" : "No watch history"; visible: page.items.length === 0 }
        MediaGrid { anchors { fill: parent; margins: 8 } items: page.items; onActivated: item => player.open([item.path], 0) }
    }
    Sheet { id: confirm; title: "Remove all watched videos from history?"; confirmText: "Clear all"; onAccepted: backend.clearHistory() }
}
