import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "theme"

Item {
    id: page
    property var app
    property var lists: backend.playlists()
    Connections { target: backend; function onPlaylistsChanged() { page.lists = backend.playlists() } }

    Header {
        id: header
        width: parent.width
        title: "Playlists"
        IconBtn { glyph: "m_add"; tip: "Create playlist"; onClicked: createMenu.popup() }
        IconBtn { glyph: "m_settings"; tip: "Settings"; onClicked: app.push("SettingsPage.qml", {}) }
    }
    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        Column {
            anchors.centerIn: parent
            visible: page.lists.length === 0
            spacing: 8
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "No playlists yet"; font.pixelSize: 18 }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Create a local playlist or add an M3U source to start watching."; color: Theme.textMuted }
            Btn { anchors.horizontalCenter: parent.horizontalCenter; filled: true; text: "Create playlist"; onClicked: createMenu.popup() }
        }
        ListView {
            anchors { fill: parent; margins: 8 }
            clip: true
            model: page.lists
            delegate: ItemDelegate {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 72
                background: Rectangle { radius: 12; color: row.hovered ? Theme.container : "transparent" }
                contentItem: RowLayout {
                    spacing: 16
                    Rectangle { width: 56; height: 56; radius: 12; color: Theme.secondaryContainer; Icon { anchors.centerIn: parent; glyph: "m_playlist_play"; color: Theme.secondaryContainerText } }
                    Column {
                        Layout.fillWidth: true
                        Txt { text: row.modelData.name; font.weight: Font.Medium; width: parent.width }
                        Txt { text: (row.modelData.source ? "M3U" : "Local") + "  ·  " + row.modelData.count + " Videos"; color: Theme.textMuted; font.pixelSize: 12 }
                    }
                    IconBtn { glyph: "m_more_vert"; onClicked: { rowMenu.list = row.modelData; rowMenu.popup() } }
                }
                onClicked: app.push("PlaylistPage.qml", { pid: row.modelData.id })
            }
        }
    }
    Menu2 {
        id: createMenu
        actions: [
            { label: "Create local playlist", run: () => name.ask("", "") },
            { label: "Add M3U playlist from URL", run: () => { url.text = ""; urlDialog.open() } },
            { label: "Add M3U playlist from file", run: () => m3uFile.open() }
        ]
    }
    Menu2 {
        id: rowMenu
        property var list: ({ id: "", name: "", source: "" })
        actions: [
            { label: "Rename playlist", run: () => name.ask(list.id, list.name) },
            { label: "Refresh playlist", run: () => { if (list.source) backend.importM3u(list.source, list.id); else app.toast("Only M3U playlists can be refreshed") } },
            { label: "Delete playlist", run: () => { del.list = list; del.open() } }
        ]
    }
    Sheet {
        id: name
        property string pid
        function ask(id, current) { pid = id; field.text = current; open(); field.forceActiveFocus() }
        title: pid ? "Rename playlist" : "Create playlist"
        confirmText: pid ? "Save" : "Create"
        canConfirm: field.text.trim() !== ""
        onAccepted: pid ? backend.renamePlaylist(pid, field.text) : backend.createPlaylist(field.text, [])
        Field { id: field; Layout.fillWidth: true; placeholderText: "Playlist name"; onAccepted: if (name.canConfirm) { name.accepted(); name.close() } }
    }
    Sheet {
        id: urlDialog
        title: "Add M3U playlist from URL"
        confirmText: "Save"
        canConfirm: url.text.trim() !== ""
        onAccepted: backend.importM3u(url.text, "")
        Field { id: url; Layout.fillWidth: true; placeholderText: "M3U URL" }
    }
    Sheet {
        id: del
        property var list: ({ id: "", name: "" })
        title: "Delete “" + list.name + "” and its saved order?"
        confirmText: "Delete"
        onAccepted: backend.deletePlaylist(list.id)
    }
    FileDialog { id: m3uFile; nameFilters: ["Playlists (*.m3u *.m3u8)", "All files (*)"]; onAccepted: backend.importM3u(selectedFile.toString(), "") }
}
