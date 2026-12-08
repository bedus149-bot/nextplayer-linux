import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme"

Item {
    id: page
    property var app
    property string pid
    property var items: []
    property bool reordering: false
    property string name: ""
    function reload() {
        items = backend.playlistItems(pid)
        var p = backend.playlists().find(l => l.id === page.pid)
        name = p ? p.name : "This playlist is no longer available."
    }
    Component.onCompleted: reload()
    Connections { target: backend; function onPlaylistsChanged() { page.reload() } }
    Connections { target: player; function onClosed() { page.reload() } }
    function play(index) { player.open(items.map(i => i.path), index, backend.playlistTitles(pid)) }

    Header {
        id: header
        width: parent.width
        back: true
        title: page.name
        onBackClicked: app.pop()
        IconBtn { glyph: "m_play_arrow"; tip: "Play all"; enabled: page.items.length > 0; onClicked: page.play(0) }
        IconBtn { glyph: page.reordering ? "m_check" : "m_drag_handle"; tip: page.reordering ? "Finish reordering" : "Reorder playlist"; onClicked: page.reordering = !page.reordering }
    }
    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        Column {
            anchors.centerIn: parent
            visible: page.items.length === 0
            spacing: 8
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "This playlist is empty"; font.pixelSize: 18 }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Select videos in Home and choose Add to playlist."; color: Theme.textMuted }
        }
        ListView {
            anchors { fill: parent; margins: 8 }
            clip: true
            model: page.items
            ScrollBar.vertical: ScrollBar {}
            delegate: RowLayout {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 96
                MediaItemView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    item: row.modelData
                    onActivated: page.play(row.index)
                }
                IconBtn { visible: page.reordering; glyph: "m_arrow_upward"; enabled: row.index > 0; onClicked: backend.movePlaylistItem(page.pid, row.index, row.index - 1) }
                IconBtn { visible: page.reordering; glyph: "m_arrow_downward"; enabled: row.index < page.items.length - 1; onClicked: backend.movePlaylistItem(page.pid, row.index, row.index + 1) }
                IconBtn { glyph: "m_close"; tip: "Remove video"; onClicked: backend.removeFromPlaylist(page.pid, row.index) }
            }
        }
    }
}
