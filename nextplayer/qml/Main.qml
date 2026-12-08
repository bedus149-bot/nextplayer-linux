import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "theme"

ApplicationWindow {
    id: window
    width: 1100
    height: 700
    minimumWidth: mini ? 240 : 480
    minimumHeight: mini ? 135 : 360
    visible: true
    title: player.state.active ? player.state.title + " — Next Player" : "Next Player"
    color: Theme.container
    palette.window: Theme.container
    palette.windowText: Theme.textColor
    palette.text: Theme.textColor
    palette.base: Theme.containerHigh
    palette.button: Theme.containerHigh
    palette.buttonText: Theme.textColor
    palette.highlight: Theme.primary
    palette.highlightedText: Theme.primaryText

    property bool inBackground: false
    property bool mini: false
    readonly property bool fullscreen: visibility === Window.FullScreen
    property rect restoreRect
    property string tab: "home"

    function push(file, props) { props.app = window; stack.push(Qt.resolvedUrl(file), props, StackView.Immediate) }
    function pop() { stack.pop(StackView.Immediate) }
    function home(page) {
        tab = page
        stack.clear(StackView.Immediate)
        push(page === "home" ? "LibraryPage.qml" : "PlaylistsPage.qml", {})
    }
    function toast(text) { toastText.text = text; toastBox.opacity = 1; toastTimer.restart() }
    function toggleFullscreen() { if (mini) toggleMini(); visibility = fullscreen ? Window.Windowed : Window.FullScreen }
    function toggleMini() {
        if (!mini) {
            if (fullscreen) visibility = Window.Windowed
            restoreRect = Qt.rect(x, y, width, height)
            mini = true
            flags = Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
            width = 400; height = 225
            x = Screen.virtualX + Screen.width - width - 24
            y = Screen.virtualY + Screen.height - height - 56
        } else {
            mini = false
            flags = Qt.Window
            x = restoreRect.x; y = restoreRect.y; width = restoreRect.width; height = restoreRect.height
        }
        raise()
    }
    function playInBackground() {
        player.setVideoEnabled(false)
        inBackground = true
        if (hasTray) hide(); else showMinimized()   // without a tray, stay in the taskbar
    }
    function restore() {
        show()   // onVisibilityChanged turns the video back on
        if (visibility === Window.Minimized) showNormal()
        raise(); requestActivate()
    }
    onVisibilityChanged: () => {
        if (inBackground && window.visibility !== Window.Hidden && window.visibility !== Window.Minimized) {
            inBackground = false
            player.setVideoEnabled(true)
        }
    }
    function quitApp() { player.save(); Qt.quit() }
    function playUrls(urls) { var files = []; for (var i = 0; i < urls.length; i++) files.push(backend.localPath(urls[i].toString())); player.open(files, 0) }
    function openFiles() { fileDialog.open() }
    function openUrl() { urlField.text = ""; urlDialog.open(); urlField.forceActiveFocus() }
    function pickLibraryFolder() { folderDialog.open() }
    function addToPlaylist(paths) { if (!paths.length) { toast("No local videos were found in this selection."); return } chooser.paths = paths; chooser.lists = backend.playlists(); newName.text = ""; chooser.open() }
    function rename(path) { renameDialog.path = path; renameField.text = path.split("/").pop().replace(/\.[^.]*$/, ""); renameDialog.open(); renameField.forceActiveFocus() }

    onClosing: close => {
        if (player.state.active && backend.prefs.autoBackgroundPlay && !inBackground) { close.accepted = false; playInBackground() }
        else quitApp()
    }
    Component.onCompleted: home("home")

    RowLayout {
        anchors.fill: parent
        spacing: 0
        visible: !player.state.active
        // Navigation rail
        ColumnLayout {
            Layout.fillHeight: true
            Layout.preferredWidth: 80
            spacing: 12
            Item { height: 56 }
            Repeater {
                model: [["home", "m_home", "Home"], ["playlists", "m_playlist_play", "Playlists"]]
                delegate: ColumnLayout {
                    id: nav
                    required property var modelData
                    Layout.alignment: Qt.AlignHCenter
                    IconBtn { Layout.alignment: Qt.AlignHCenter; size: 48; glyph: nav.modelData[1]; fill: window.tab === nav.modelData[0] ? Theme.secondaryContainer : "transparent"; onClicked: window.home(nav.modelData[0]) }
                    Txt { Layout.alignment: Qt.AlignHCenter; text: nav.modelData[2]; font.pixelSize: 12 }
                }
            }
            Item { Layout.fillHeight: true }
        }
        StackView { id: stack; Layout.fillWidth: true; Layout.fillHeight: true; focus: !player.state.active; clip: true }
    }

    // Kept alive so mpv's render context persists between videos.
    PlayerView {
        id: playerView
        app: window
        anchors.fill: parent
        visible: player.state.active
        focus: player.state.active
        Keys.onPressed: event => playerView.key(event)
        onVisibleChanged: {
            if (visible) { forceActiveFocus(); reveal() }
            else { if (window.mini) window.toggleMini(); if (window.fullscreen) window.toggleFullscreen(); locked = false; overlay = ""; stack.forceActiveFocus() }
        }
    }

    DropArea { anchors.fill: parent; enabled: !player.state.active; onDropped: drop => { if (drop.hasUrls) window.playUrls(drop.urls) } }
    Shortcut { sequence: "Ctrl+O"; onActivated: window.openFiles() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: window.quitApp() }
    Shortcut { sequence: "Ctrl+F"; enabled: !player.state.active; onActivated: window.push("SearchPage.qml", {}) }
    Shortcut { sequence: "Alt+Left"; enabled: !player.state.active && stack.depth > 1; onActivated: window.pop() }

    Connections { target: backend; function onMessage(text) { window.toast(text) } }
    Connections { target: player; function onMessage(text) { window.toast(text) } }

    Rectangle {
        id: toastBox
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 32 }
        width: Math.min(parent.width - 32, toastText.implicitWidth + 32); height: 44; radius: 8
        color: Theme.textColor
        opacity: 0
        visible: opacity > 0
        Txt { id: toastText; anchors.centerIn: parent; width: parent.width - 32; color: Theme.surface; horizontalAlignment: Text.AlignHCenter }
        Behavior on opacity { NumberAnimation { duration: 150 } }
        Timer { id: toastTimer; interval: 3000; onTriggered: toastBox.opacity = 0 }
    }

    FileDialog { id: fileDialog; title: "Open video file to play"; fileMode: FileDialog.OpenFiles; onAccepted: window.playUrls(selectedFiles) }
    FolderDialog { id: folderDialog; onAccepted: backend.addLibraryFolder(selectedFolder.toString()) }
    Sheet {
        id: urlDialog
        title: "Network Stream"
        confirmText: "Play"
        canConfirm: /^(https?|rtsp|rtmp):\/\/\S+$/.test(urlField.text.trim())
        onAccepted: player.open([urlField.text.trim()], 0)
        Txt { text: "Enter a network URL:" }
        Field { id: urlField; Layout.fillWidth: true; placeholderText: "http://example.com/example.mp4"; onAccepted: if (urlDialog.canConfirm) { urlDialog.accepted(); urlDialog.close() } }
    }
    Sheet {
        id: renameDialog
        property string path
        title: "Rename to"
        confirmText: "Rename"
        canConfirm: renameField.text.trim() !== ""
        onAccepted: { if (player.state.active && player.state.path === path) player.stop(); backend.rename(path, renameField.text) }
        Field { id: renameField; Layout.fillWidth: true }
    }
    Sheet {
        id: chooser
        property var paths: []
        property var lists: []
        title: "Add to playlist"
        confirmText: "Create"
        canConfirm: newName.text.trim() !== ""
        onAccepted: backend.createPlaylist(newName.text, paths)
        Repeater {
            model: chooser.lists
            delegate: Btn { required property var modelData; Layout.fillWidth: true; text: modelData.name; onClicked: { backend.addToPlaylist(modelData.id, chooser.paths); chooser.close() } }
        }
        Field { id: newName; Layout.fillWidth: true; placeholderText: "Create new playlist" }
    }
}
