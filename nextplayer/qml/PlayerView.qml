import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import NextPlayer
import "theme"

Item {
    id: view
    property var app
    readonly property var s: player.state
    readonly property var prefs: backend.prefs
    property bool controls: true
    property bool locked: false
    property string overlay: ""
    property string hud: ""
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    readonly property bool mini: app.mini
    property alias holdControls: overHover.hovered

    readonly property real subtitleLift: controls && !locked && !mini && !overlay && height > 0 ? Math.min(0.45, 150 / height) : 0
    onSubtitleLiftChanged: player.liftSubtitles(subtitleLift)
    function reveal() { controls = true; hideTimer.restart() }
    function show(text) { hud = text; hudTimer.restart() }
    function panel(name) { overlay = name; controls = false }
    function setZoom(z) {
        zoom = Math.max(0.25, Math.min(4, z))
        if (zoom <= 1) { panX = 0; panY = 0 }
        player.setZoom(zoom, panX, panY)
        show(Math.round(zoom * 100) + "%")
    }
    readonly property var modes: [["BEST_FIT", "Best fit", "fit_screen"], ["STRETCH", "Stretch", "aspect_ratio"], ["CROP", "Crop", "crop_landscape"], ["HUNDRED_PERCENT", "100%", "width_wide"]]
    readonly property var mode: modes.find(m => m[0] === prefs.videoZoomMode) || modes[0]
    function cycleMode() {
        var next = modes[(modes.indexOf(mode) + 1) % modes.length]
        backend.setPref("videoZoomMode", next[0])
        player.refresh()
        setZoom(1)
        show(next[1])
    }
    function cycleLoop() {
        var next = { OFF: "ONE", ONE: "ALL", ALL: "OFF" }[prefs.loopMode]
        backend.setPref("loopMode", next)
        show({ OFF: "Loop: Off", ONE: "Loop: One", ALL: "Loop: All" }[next])
    }
    function volume(delta) { player.setVolume(s.volume + delta); show("Volume " + Math.round(Math.max(0, Math.min(prefs.enableVolumeBoost ? 200 : 100, s.volume + delta))) + "%") }
    function seek(delta) { player.seekBy(delta); show((delta > 0 ? "+" : "−") + Math.abs(delta) + " s") }
    function speed(delta) { player.setSpeed(s.speed + delta); show((Math.round((s.speed + delta) * 100) / 100) + "x") }
    function back() {
        if (overlay) overlay = ""
        else if (app.fullscreen) app.toggleFullscreen()
        else if (mini) app.toggleMini()
        else player.stop()
    }
    function key(event) {
        if (locked) { reveal(); return }
        var step = prefs.seekIncrement
        switch (event.key) {
        case Qt.Key_Space: case Qt.Key_K: player.togglePause(); reveal(); break
        case Qt.Key_Left: seek(-step); break
        case Qt.Key_Right: seek(step); break
        case Qt.Key_Up: volume(5); break
        case Qt.Key_Down: volume(-5); break
        case Qt.Key_M: player.toggleMute(); show(s.muted ? "Unmuted" : "Muted"); break
        case Qt.Key_F: app.toggleFullscreen(); break
        case Qt.Key_N: player.step(1); break
        case Qt.Key_P: player.step(-1); break
        case Qt.Key_BracketLeft: speed(-0.1); break
        case Qt.Key_BracketRight: speed(0.1); break
        case Qt.Key_Z: cycleMode(); break
        case Qt.Key_L: locked = true; overlay = ""; reveal(); break
        case Qt.Key_I: panel("info"); break
        case Qt.Key_B: app.playInBackground(); break
        case Qt.Key_Escape: case Qt.Key_Back: back(); break
        default: return
        }
        event.accepted = true
    }
    Connections {
        target: player.state
        function onValueChanged(key, value) {
            if (key === "path") { Qt.callLater(() => player.liftSubtitles(view.subtitleLift)); view.zoom = 1; view.panX = 0; view.panY = 0; view.overlay = ""; view.reveal() }
        }
    }
    Timer { id: hideTimer; interval: view.prefs.controllerAutoHideTimeout * 1000; running: true; onTriggered: if (!view.s.paused && !view.holdControls) view.controls = false; else restart() }
    Timer { id: hudTimer; interval: 900; onTriggered: view.hud = "" }

    Rectangle { anchors.fill: parent; color: "black" }
    MpvVideo { anchors.fill: parent }

    MouseArea {
        id: gestures
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: view.controls || view.overlay ? Qt.ArrowCursor : Qt.BlankCursor
        property point start
        property real startValue
        property real startPanY
        property string kind: ""
        property real oldSpeed: 0
        onPositionChanged: mouse => {
            if (!pressed) { view.reveal(); return }
            if (view.locked || oldSpeed > 0 || !(pressedButtons & Qt.LeftButton)) return
            var dx = mouse.x - start.x, dy = mouse.y - start.y
            if (!kind) {
                if (Math.abs(dx) < 16 && Math.abs(dy) < 16) return
                hold.stop()
                if (view.mini) { kind = "move"; app.startSystemMove() }
                else if (view.prefs.enablePanGesture && view.zoom > 1) { kind = "pan"; startValue = view.panX; startPanY = view.panY }
                else if (Math.abs(dx) > Math.abs(dy)) { kind = view.prefs.useSeekControls ? "seek" : "none"; startValue = view.s.time }
                else if (start.x > width / 2) { kind = view.prefs.enableVolumeSwipeGesture ? "volume" : "none"; startValue = view.s.volume }
                else { kind = view.prefs.enableBrightnessSwipeGesture ? "brightness" : "none"; startValue = view.s.brightness }
            }
            if (kind === "seek") {
                var target = Math.max(0, Math.min(view.s.duration, startValue + dx / width * Math.min(180, view.s.duration)))
                player.seekTo(target); view.show(Theme.time(target))
            } else if (kind === "volume") {
                player.setVolume(startValue - dy / height * 150); view.show("Volume " + Math.round(view.s.volume) + "%")
            } else if (kind === "brightness") {
                player.setBrightness(startValue - dy / height * 100); view.show("Brightness " + Math.round(view.s.brightness))
            } else if (kind === "pan") {
                view.panX = startValue + dx / width / view.zoom; view.panY = startPanY + dy / height / view.zoom
                player.setZoom(view.zoom, view.panX, view.panY)
            }
        }
        onPressed: mouse => {
            view.forceActiveFocus()
            start = Qt.point(mouse.x, mouse.y); kind = ""
            if (mouse.button === Qt.LeftButton && view.prefs.useLongPressControls && !view.locked) hold.restart()
        }
        onReleased: mouse => {
            hold.stop()
            if (oldSpeed > 0) { player.setSpeed(oldSpeed); oldSpeed = 0; view.hud = ""; kind = "held" }
        }
        onClicked: mouse => {
            if (kind) return
            if (mouse.button === Qt.RightButton) { if (!view.locked) view.panel("more"); return }
            if (view.overlay) { view.overlay = ""; return }
            single.restart()
        }
        onDoubleClicked: mouse => {
            single.stop()
            if (view.locked || mouse.button !== Qt.LeftButton) return
            kind = "double"
            var g = view.prefs.doubleTapGesture, third = mouse.x / width
            var canSeek = g === "BOTH" || g === "FAST_FORWARD_AND_REWIND"
            if (view.mini) app.toggleMini()
            else if (canSeek && third < 0.35) view.seek(-view.prefs.seekIncrement)
            else if (canSeek && third > 0.65) view.seek(view.prefs.seekIncrement)
            else if (g === "PLAY_PAUSE" || (g === "BOTH")) player.togglePause()
            else app.toggleFullscreen()
        }
        onWheel: wheel => {
            if (view.locked) return
            var dir = wheel.angleDelta.y > 0 ? 1 : -1
            if (wheel.modifiers & Qt.ControlModifier) { if (view.prefs.useZoomControls) view.setZoom(view.zoom + dir * 0.1) }
            else if (wheel.angleDelta.y !== 0) view.volume(dir * 5)
            else view.seek(wheel.angleDelta.x > 0 ? -5 : 5)
        }
        Timer { id: single; interval: 220; onTriggered: { view.controls = !view.controls; if (view.controls) hideTimer.restart() } }
        Timer { id: hold; interval: 500; onTriggered: { gestures.oldSpeed = view.s.speed; player.setSpeed(view.prefs.longPressControlsSpeed); view.hud = view.prefs.longPressControlsSpeed + "x speed"; hudTimer.stop() } }
    }
    PinchHandler {
        target: null
        enabled: view.prefs.useZoomControls && !view.locked
        property real base: 1
        onActiveChanged: base = view.zoom
        onActiveScaleChanged: if (active) view.setZoom(base * activeScale)
    }
    DropArea { anchors.fill: parent; onDropped: drop => { if (!drop.hasUrls) return; var f = backend.localPath(drop.urls[0].toString()); if (/\.(srt|ass|ssa|vtt|sub)$/i.test(f)) player.addTrack("sub", f); else app.playUrls(drop.urls) } }

    // Legibility scrim behind the controls
    Rectangle { anchors.fill: parent; color: "#33000000"; visible: view.controls && !view.locked }

    Item {
        anchors.fill: parent
        visible: view.controls && !view.locked
        HoverHandler { id: overHover; enabled: false }

        // Top bar
        RowLayout {
            visible: !view.mini
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 8
            PlayerButton { glyph: "arrow_left"; tip: "Back"; onClicked: player.stop() }
            Txt { Layout.fillWidth: true; Layout.leftMargin: 8; text: view.s.title; color: "white"; font.pixelSize: 16; font.weight: Font.Medium }
            PlayerButton {
                glyph: ""
                tip: "Select decoder"
                onClicked: view.panel("decoder")
                Txt { anchors.centerIn: parent; text: view.prefs.decoder; color: "white"; font.weight: Font.Medium }
            }
            PlayerButton { glyph: "playlist"; tip: "Now playing"; onClicked: view.panel("playlist") }
            PlayerButton { glyph: "audio_track"; tip: "Audio track"; onClicked: view.panel("audio") }
            PlayerButton { glyph: "subtitle_track"; tip: "Subtitle track"; onClicked: view.panel("subtitle") }
            PlayerButton { glyph: "m_more_vert"; tip: "More"; onClicked: view.panel("more") }
        }

        // Middle
        Row {
            anchors.centerIn: parent
            spacing: view.mini ? 12 : 48
            PlayerButton { size: view.mini ? 40 : 56; glyph: "skip_prev"; tip: "Previous"; anchors.verticalCenter: parent.verticalCenter; onClicked: player.step(-1) }
            PlayerButton { size: view.mini ? 48 : 72; glyph: view.s.paused || view.s.eof ? "play" : "pause"; tip: "Play/Pause"; onClicked: player.togglePause() }
            PlayerButton { size: view.mini ? 40 : 56; glyph: "skip_next"; tip: "Next"; anchors.verticalCenter: parent.verticalCenter; onClicked: player.step(1) }
        }
        PlayerButton { visible: view.mini; anchors { top: parent.top; right: parent.right; margins: 8 } glyph: "m_close"; tip: "Close"; onClicked: player.stop() }
        PlayerButton { visible: view.mini; anchors { top: parent.top; left: parent.left; margins: 8 } glyph: "pip"; tip: "Back to window"; onClicked: app.toggleMini() }

        // Bottom
        ColumnLayout {
            visible: !view.mini
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Btn {
                    focusPolicy: Qt.NoFocus
                    tint: "white"
                    text: (view.prefs.showRemainingTime ? "-" + Theme.time(view.s.duration - view.s.time) : Theme.time(view.s.time)) + " / " + Theme.time(view.s.duration)
                    onClicked: backend.setPref("showRemainingTime", !view.prefs.showRemainingTime)
                }
                Btn {
                    focusPolicy: Qt.NoFocus
                    tint: "white"
                    visible: view.s.chapters.length > 0
                    text: ((view.s.chapters[view.s.chapter] || {}).title || (view.s.chapter >= 0 ? "Chapter " + (view.s.chapter + 1) : "Chapters")) + "  ›"
                    onClicked: view.panel("chapters")
                }
                Item { Layout.fillWidth: true }
                PlayerButton { glyph: "speed"; tip: "Playback speed"; onClicked: view.panel("speed") }
                PlayerButton { glyph: "screen_rotation"; tip: "Rotate video"; onClicked: player.rotate() }
            }
            Slide {
                id: seekbar
                Layout.fillWidth: true
                tint: Theme.playerAccent
                from: 0
                to: Math.max(1, view.s.duration)
                onMoved: player.seekTo(value)
                Binding { target: seekbar; property: "value"; value: view.s.time; when: !seekbar.pressed; restoreMode: Binding.RestoreNone }
                Repeater {
                    model: view.s.chapters
                    delegate: Rectangle {
                        required property var modelData
                        x: seekbar.leftPadding + modelData.time / seekbar.to * seekbar.availableWidth
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: 6; color: "#99000000"
                    }
                }
            }
            RowLayout {
                spacing: 8
                Layout.alignment: view.prefs.controlButtonsPosition === "RIGHT" ? Qt.AlignRight : Qt.AlignLeft
                PlayerButton { glyph: "lock_open"; tip: "Lock controls"; onClicked: { view.locked = true; view.overlay = ""; view.reveal() } }
                PlayerButton { glyph: view.mode[2]; tip: "Video zoom: " + view.mode[1]; onClicked: view.cycleMode() }
                PlayerButton { glyph: "pip"; tip: "Picture in picture"; onClicked: app.toggleMini() }
                PlayerButton { glyph: "headset"; tip: "Background play"; onClicked: app.playInBackground() }
                PlayerButton { glyph: ({ "OFF": "loop_off", "ONE": "loop_one", "ALL": "loop_all" })[view.prefs.loopMode]; tip: "Loop mode"; onClicked: view.cycleLoop() }
                PlayerButton { glyph: view.prefs.shuffle ? "shuffle_on" : "shuffle"; tip: view.prefs.shuffle ? "Shuffle on" : "Shuffle off"; onClicked: { backend.setPref("shuffle", !view.prefs.shuffle); view.show(view.prefs.shuffle ? "Shuffle on" : "Shuffle off") } }
                PlayerButton { glyph: app.fullscreen ? "m_close" : "fit_screen"; visible: app.fullscreen; tip: "Exit fullscreen"; onClicked: app.toggleFullscreen() }
            }
        }
    }

    PlayerButton { visible: view.locked && view.controls; anchors { top: parent.top; left: parent.left; margins: 24 } glyph: "lock"; tip: "Unlock controls"; onClicked: { view.locked = false; view.reveal() } }

    Rectangle {
        visible: view.hud !== ""
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: view.mini ? 8 : 80 }
        width: hudText.implicitWidth + 32; height: 40; radius: 20; color: "#AA000000"
        Txt { id: hudText; anchors.centerIn: parent; text: view.hud; color: "white"; font.pixelSize: 16 }
    }
    BusyIndicator { anchors.centerIn: parent; running: view.s.buffering }
    Rectangle {
        visible: view.s.error !== ""
        anchors.centerIn: parent
        width: 320; height: 130; radius: 24; color: Theme.containerHigh
        Column {
            anchors.centerIn: parent
            spacing: 12
            Txt { text: view.s.error; anchors.horizontalCenter: parent.horizontalCenter }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                Btn { text: "Exit"; onClicked: player.stop() }
                Btn { text: "Play next video"; visible: view.s.index < view.s.queue.length - 1; onClicked: player.step(1) }
            }
        }
    }

    PlayerPanel {
        view: view
        anchors { top: parent.top; bottom: parent.bottom }
        width: Math.min(420, parent.width * (parent.width < 700 ? 0.8 : 0.45))
        // Animate the fraction shown, not x, so window resizes do not slide the sheet into view.
        property real shown: view.overlay ? 1 : 0
        x: parent.width - width * shown
        visible: shown > 0
        Behavior on shown { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    }
    FileDialog { id: subDialog; nameFilters: ["Subtitles (*.srt *.ass *.ssa *.vtt *.sub)", "All files (*)"]; onAccepted: player.addTrack("sub", backend.localPath(selectedFile.toString())) }
    FileDialog { id: audioDialog; nameFilters: ["Audio (*.mp3 *.m4a *.aac *.flac *.ogg *.opus *.wav *.mka *.ac3 *.dts)", "All files (*)"]; onAccepted: player.addTrack("audio", backend.localPath(selectedFile.toString())) }
    function openSubtitle() { subDialog.open() }
    function openAudio() { audioDialog.open() }
}
