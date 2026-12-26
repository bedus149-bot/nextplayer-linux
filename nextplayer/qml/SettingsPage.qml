import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "theme"

Item {
    id: page
    property var app
    property string section: ""
    readonly property var prefs: backend.prefs
    property string info: ""

    readonly property var sections: [
        { key: "appearance", glyph: "m_palette", title: "Appearance", sub: "Adjust the app to your liking" },
        { key: "library", glyph: "m_video_library", title: "Media library", sub: "Scan and manage media library" },
        { key: "player", glyph: "m_play_circle", title: "Player", sub: "Player appearance, playback controls" },
        { key: "gestures", glyph: "m_touch_app", title: "Gestures", sub: "Configure player mouse and touch gestures" },
        { key: "audio", glyph: "m_volume_up", title: "Audio", sub: "Audio playback options" },
        { key: "subtitle", glyph: "m_subtitles", title: "Subtitle", sub: "Subtitle appearance, playback options" },
        { key: "general", glyph: "m_tune", title: "General", sub: "User data options" },
        { key: "about", glyph: "m_info", title: "About", sub: "Version, credits, shortcuts" }
    ]

    function sw(key, title, sub) { return { type: "switch", key: key, title: title, sub: sub || "" } }
    function pick(key, title, options, sub) { return { type: "pick", key: key, title: title, options: options, sub: sub || "" } }
    function range(key, title, from, to, step, unit) { return { type: "range", key: key, title: title, from: from, to: to, step: step, unit: unit || "" } }
    function text(key, title, sub) { return { type: "text", key: key, title: title, sub: sub } }
    function action(title, sub, run, removable) { return { type: "action", title: title, sub: sub || "", run: run, removable: !!removable } }

    readonly property var rows: {
        var p = prefs
        switch (section) {
        case "appearance": return [
            { type: "themes", key: "colorTheme", title: "Colour theme", sub: "Material 3 Expressive palettes" },
            pick("themeConfig", "Dark theme", [["SYSTEM", "System Default"], ["OFF", "Off"], ["ON", "On"]]),
            sw("useHighContrastDarkTheme", "High contrast dark theme", "Use pure black background for dark theme")]
        case "library": {
            var rows = [
                sw("markLastPlayedMedia", "Mark last played media", "Mark last played media in home and in each folder"),
                range("newVideoThresholdDays", "Mark newly added media as new", 0, 30, 1, " days"),
                range("thumbnailFramePosition", "Thumbnail frame position", 0, 0.9, 0.01, ""),
                action("Force rescan storage", "Look for new and removed videos", () => backend.rescan()),
                action("Add a video folder", "Folders that are scanned for videos", () => app.pickLibraryFolder())]
            backend.folders().forEach(f => rows.push(action(f, "Scanned folder — click to remove", () => backend.removeLibraryFolder(f), true)))
            rows.push(action("Exclude a folder", "Hide a folder from the media library", () => excludeDialog.open()))
            p.excludeFolders.forEach(f => rows.push(action(f, "Excluded — click to include again", () => backend.includeFolder(f), true)))
            return rows
        }
        case "player": return [
            sw("resume", "Resume", "Continue played videos from the point where you stopped"),
            sw("autoplay", "Autoplay", "Automatically play the next video in the list"),
            sw("rememberSelections", "Remember selections", "Audio track, subtitle track, speed for each file"),
            sw("autoBackgroundPlay", "Background play", "Keep playing in the background when the window is closed"),
            range("defaultPlaybackSpeed", "Default playback speed", 0.2, 4, 0.05, "x"),
            range("controllerAutoHideTimeout", "Controller timeout", 1, 60, 1, " seconds"),
            range("seekIncrement", "Seek increment", 1, 60, 1, " seconds"),
            pick("controlButtonsPosition", "Control buttons alignment", [["LEFT", "Left"], ["RIGHT", "Right"]]),
            sw("hidePlayerButtonsBackground", "Hide button backgrounds", "Plain icons in the player"),
            pick("decoder", "Default decoder", [["HW", "HW"], ["SW", "SW"]], "Hardware or software video decoding")]
        case "gestures": return [
            pick("doubleTapGesture", "Double click gesture", [["BOTH", "Both"], ["PLAY_PAUSE", "Play/Pause"], ["FAST_FORWARD_AND_REWIND", "Seek"], ["NONE", "None"]], "Without this, double click toggles fullscreen"),
            sw("useSeekControls", "Seek gesture", "Drag horizontally to seek"),
            sw("enableVolumeSwipeGesture", "Volume gesture", "Drag vertically on the right half"),
            sw("enableBrightnessSwipeGesture", "Brightness gesture", "Drag vertically on the left half (video brightness)"),
            sw("useZoomControls", "Zoom gesture", "Ctrl + scroll or pinch to zoom the video"),
            sw("enablePanGesture", "Pan gesture", "Drag to move a zoomed video"),
            sw("useLongPressControls", "Long press gesture", "Hold to play faster"),
            range("longPressControlsSpeed", "Long press speed", 1.25, 4, 0.25, "x")]
        case "audio": return [
            text("preferredAudioLanguage", "Preferred audio language", "Language code, for example en, hi, ja"),
            sw("enableVolumeBoost", "Volume boost", "Boost audio volume up to 200%")]
        case "subtitle": return [
            text("preferredSubtitleLanguage", "Preferred subtitle language", "Language code, for example en, hi"),
            text("subtitleTextEncoding", "Subtitle text encoding", "Empty for automatic, or for example cp1252"),
            pick("subtitleFont", "Subtitle font", [["DEFAULT", "Default"], ["SERIF", "Serif"], ["MONOSPACE", "Monospace"]]),
            range("subtitleTextSize", "Subtitle text size", 10, 60, 1, ""),
            sw("subtitleTextBold", "Bold subtitle text"),
            sw("subtitleBackground", "Subtitle background"),
            sw("applyEmbeddedStyles", "Embedded styles", "Apply styles present in ASS/SSA files"),
            range("subtitleOffsetY", "Subtitle height", 0, 0.8, 0.01, "")]
        case "general": return [
            sw("isHistoryPaused", "Turn off watch history", "Stop recording what you watch and where you stopped"),
            action("Clear history", "Forget watched videos and positions", () => ask("Remove all watched videos from history?", () => backend.clearHistory())),
            action("Delete thumbnail cache", "Thumbnails are generated again when needed", () => ask("Are you sure you want to delete all thumbnails?", () => backend.clearThumbnails())),
            action("Export settings", "Save settings to a JSON file", () => exportDialog.open()),
            action("Import settings", "Restore settings from a JSON file", () => importDialog.open()),
            action("Reset settings", "Reset all settings to their default state", () => ask("Reset all settings to their default state?", () => backend.resetPrefs()))]
        case "about": return [
            action("Next Player for Linux", "Version " + info),
            action("Based on Next Player by anilbeesetti", "github.com/anilbeesetti/nextplayer · GPL-3.0", () => Qt.openUrlExternally("https://github.com/anilbeesetti/nextplayer")),
            action("Keyboard shortcuts", "Space play/pause · ← → seek · ↑ ↓ volume · M mute · F fullscreen · N/P next/previous · [ ] speed · Z zoom mode · L lock · I info · B background · Esc back")]
        }
        return []
    }
    function ask(title, run) { confirm.title = title; confirm.run = run; confirm.open() }
    Component.onCompleted: info = backend.version()

    Header {
        id: header
        width: parent.width
        back: true
        title: page.section ? page.sections.find(s => s.key === page.section).title : "Settings"
        onBackClicked: page.section ? page.section = "" : app.pop()
    }
    Panel {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        ListView {
            id: list
            anchors { fill: parent; margins: 12 }
            clip: true
            spacing: 2
            ScrollBar.vertical: ScrollBar {}
            property real keep: 0
            model: page.section ? page.rows : page.sections
            onContentYChanged: if (moving) keep = contentY
            onModelChanged: Qt.callLater(() => { list.contentY = Math.max(list.originY, Math.min(list.keep, list.contentHeight - list.height)) })
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property string type: modelData.type || "section"
                readonly property var value: modelData.key && type !== "section" ? page.prefs[modelData.key] : undefined
                width: ListView.view.width
                height: Math.max(72, content.implicitHeight + 24)
                color: hover.hovered ? Theme.containerHigh : Theme.container
                topLeftRadius: index === 0 ? 16 : 4
                topRightRadius: topLeftRadius
                bottomLeftRadius: index === ListView.view.count - 1 ? 16 : 4
                bottomRightRadius: bottomLeftRadius
                HoverHandler { id: hover }
                TapHandler {
                    enabled: row.type === "section" || row.type === "switch" || row.type === "action"
                    onTapped: {
                        if (row.type === "section") { list.keep = 0; page.section = row.modelData.key }
                        else if (row.type === "switch") backend.setPref(row.modelData.key, !row.value)
                        else if (row.modelData.run) row.modelData.run()
                    }
                }
                RowLayout {
                    id: content
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
                    spacing: 16
                    Rectangle {
                        // Tonal icon badges, cycling through the three accent roles.
                        readonly property var tones: [
                            [Theme.primaryContainer, Theme.primaryContainerText],
                            [Theme.secondaryContainer, Theme.secondaryContainerText],
                            [Theme.tertiaryContainer, Theme.tertiaryContainerText]]
                        visible: row.type === "section"
                        implicitWidth: 44; implicitHeight: 44; radius: 16
                        color: tones[row.index % 3][0]
                        Icon { anchors.centerIn: parent; glyph: row.modelData.glyph || ""; color: parent.tones[row.index % 3][1] }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Txt { Layout.fillWidth: true; text: row.modelData.title; font.pixelSize: 16; elide: Text.ElideMiddle }
                        Txt {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: row.type === "range" ? (Math.round(slider.value * 100) / 100) + row.modelData.unit : row.modelData.sub || ""
                            color: Theme.textMuted; font.pixelSize: 12; wrapMode: Text.Wrap; elide: Text.ElideNone
                        }
                        ThemePicker {
                            Layout.fillWidth: true
                            Layout.topMargin: 8
                            visible: row.type === "themes"
                            value: row.type === "themes" ? row.value : ""
                            onPicked: v => backend.setPref("colorTheme", v)
                        }
                        Slide {
                            id: slider
                            Layout.fillWidth: true
                            visible: row.type === "range"
                            from: row.modelData.from || 0
                            to: row.modelData.to || 1
                            stepSize: row.modelData.step || 0
                            snapMode: Slider.SnapAlways
                            value: row.type === "range" ? row.value : 0
                            onPressedChanged: if (!pressed && row.type === "range") backend.setPref(row.modelData.key, value)
                        }
                    }
                    Toggle { visible: row.type === "switch"; checked: row.value === true; onToggled: backend.setPref(row.modelData.key, !row.value) }
                    Segmented {
                        visible: row.type === "pick"
                        Layout.preferredWidth: Math.min(row.width * 0.6, implicitWidth)
                        options: (row.modelData.options || []).map(o => ({ value: o[0], label: o[1] }))
                        value: row.value
                        onPicked: v => backend.setPref(row.modelData.key, v)
                    }
                    Field {
                        visible: row.type === "text"
                        Layout.preferredWidth: 140
                        text: row.type === "text" ? row.value : ""
                        onEditingFinished: if (row.type === "text" && text !== row.value) backend.setPref(row.modelData.key, text.trim())
                    }
                    Icon { visible: !!row.modelData.removable; glyph: "m_close" }
                }
            }
        }
    }
    Sheet { id: confirm; property var run; onAccepted: run() }
    FolderDialog { id: excludeDialog; onAccepted: backend.excludeFolder(selectedFolder.toString()) }
    FileDialog { id: exportDialog; fileMode: FileDialog.SaveFile; defaultSuffix: "json"; nameFilters: ["JSON (*.json)"]; onAccepted: backend.exportSettings(selectedFile.toString()) }
    FileDialog { id: importDialog; nameFilters: ["JSON (*.json)"]; onAccepted: backend.importSettings(selectedFile.toString()) }
}
