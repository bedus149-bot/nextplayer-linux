import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme"

Item {
    id: page
    property var app
    property string folder: ""
    property var selection: []
    property var items: []
    readonly property bool selecting: selection.length > 0

    function reload() { items = backend.browse(folder) }
    Component.onCompleted: reload()
    Connections {
        target: backend
        function onLibraryChanged() { page.reload() }
        function onPrefsChanged() { page.reload() }
    }
    Connections { target: player; function onClosed() { page.reload() } }

    function videosOf(list) {
        var out = []
        for (var i = 0; i < list.length; i++)
            out = out.concat(list[i].kind === "folder" ? backend.videosUnder(list[i].path) : [list[i].path])
        return out
    }
    function chosen() { return items.filter(i => selection.indexOf(i.path) >= 0) }
    function toggle(path) {
        var s = selection.slice(), at = s.indexOf(path)
        if (at < 0) s.push(path); else s.splice(at, 1)
        selection = s
    }
    function open(item) {
        if (item.kind === "folder") {
            app.push("LibraryPage.qml", { folder: item.path })
        } else {
            var videos = items.filter(i => i.kind === "video").map(i => i.path)
            player.open(videos, videos.indexOf(item.path))
        }
    }

    Header {
        id: header
        width: parent.width
        back: page.folder !== "" || page.selecting
        title: page.selecting ? page.selection.length + " / " + page.items.length + " Selected"
             : page.folder ? page.folder.split("/").pop() : "Next Player"
        onBackClicked: page.selecting ? page.selection = [] : app.pop()
        IconBtn { visible: page.selecting; glyph: "m_select_all"; tip: "Select all"; onClicked: page.selection = page.items.map(i => i.path) }
        IconBtn { visible: page.selecting; glyph: "m_play_arrow"; tip: "Play"; onClicked: { var v = page.videosOf(page.chosen()); page.selection = []; player.open(v, 0) } }
        IconBtn { visible: page.selecting; glyph: "m_playlist_add"; tip: "Add to playlist"; onClicked: app.addToPlaylist(page.videosOf(page.chosen())) }
        IconBtn { visible: page.selecting; glyph: "m_delete"; tip: "Move to trash"; onClicked: trashDialog.ask(page.selection) }
        IconBtn { visible: !page.selecting; glyph: "m_search"; tip: "Search"; onClicked: app.push("SearchPage.qml", {}) }
        IconBtn { visible: !page.selecting; glyph: "m_history"; tip: "History"; onClicked: app.push("HistoryPage.qml", {}) }
        IconBtn { visible: !page.selecting; glyph: "m_dashboard"; tip: "Quick Settings"; onClicked: quick.open() }
        IconBtn { visible: !page.selecting; glyph: "m_settings"; tip: "Settings"; onClicked: app.push("SettingsPage.qml", {}) }
    }

    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        MediaGrid {
            anchors.fill: parent
            anchors.margins: 8
            items: page.items
            selection: page.selection
            onActivated: (item, index, mods) => (page.selecting || mods & Qt.ControlModifier) ? page.toggle(item.path) : page.open(item)
            onHeld: item => page.toggle(item.path)
            onMenu: item => { itemMenu.item = item; itemMenu.popup() }
        }
        Column {
            anchors.centerIn: parent
            spacing: 12
            visible: page.items.length === 0
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: backend.scanning ? "Scanning storage…" : "No videos found"; font.pixelSize: 18 }
            Btn { anchors.horizontalCenter: parent.horizontalCenter; filled: true; text: "Add a video folder"; visible: !backend.scanning; onClicked: app.pickLibraryFolder() }
        }
    }

    // Play button: resumes the last video, or offers to open one.
    AbstractButton {
        id: fab
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
        width: 56; height: 56
        background: Rectangle { radius: 16; color: Theme.primaryContainer }
        contentItem: Item { Icon { anchors.centerIn: parent; glyph: "m_play_arrow"; color: Theme.primaryContainerText } }
        onClicked: fabMenu.popup(fab, -164, -fabMenu.implicitHeight - 8)
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    Menu2 {
        id: fabMenu
        actions: [
            { label: "Recently played", run: () => { var p = backend.lastPlayed(); if (p) player.open([p], 0); else app.toast("No watch history") } },
            { label: "Open local video", run: () => app.openFiles() },
            { label: "Open network stream", run: () => app.openUrl() },
            { label: "Add a video folder", run: () => app.pickLibraryFolder() }
        ]
    }
    Menu2 {
        id: itemMenu
        property var item: ({ path: "", kind: "video", name: "" })
        actions: [
            { label: "Play", run: () => item.kind === "folder" ? player.open(backend.videosUnder(item.path), 0) : page.open(item) },
            { label: "Select", run: () => page.toggle(item.path) },
            { label: "Add to playlist", run: () => app.addToPlaylist(page.videosOf([item])) },
            { label: "Rename", run: () => { if (item.kind === "video") app.rename(item.path); else app.toast("Rename folders in your file manager") } },
            { label: "Show in file manager", run: () => backend.reveal(item.path) },
            { label: "Properties", run: () => props.show(item) },
            { label: "Move to trash", run: () => trashDialog.ask([item.path]) }
        ]
    }
    Sheet {
        id: trashDialog
        property var paths: []
        function ask(p) { paths = p.slice(); open() }
        title: "Move to trash"
        confirmText: "Move to trash"
        onAccepted: { page.selection = []; backend.trash(paths) }
        Txt { Layout.fillWidth: true; wrapMode: Text.Wrap; text: trashDialog.paths.length + " item(s) will be moved to trash. Folders include everything inside them."; elide: Text.ElideNone }
    }
    Sheet {
        id: props
        property var rows: []
        function show(i) {
            var r = [["Name", i.kind === "folder" ? i.name : i.file], ["Path", i.path], ["Size", Theme.bytes(i.size)], ["Duration", Theme.time(i.duration)]]
            if (i.height) r.push(["Resolution", i.width + " × " + i.height])
            rows = r; open()
        }
        title: "Properties"
        cancelText: ""
        Repeater {
            model: props.rows
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 0
                Txt { text: parent.modelData[0]; color: Theme.primary; font.pixelSize: 12 }
                Txt { Layout.fillWidth: true; text: parent.modelData[1]; wrapMode: Text.WrapAnywhere }
            }
        }
    }
    QuickSettings { id: quick }
}
