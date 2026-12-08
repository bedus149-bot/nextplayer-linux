import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme"

// Side sheet for tracks, speed, playlist, chapters, decoder, info and more.
Rectangle {
    id: root
    property var view
    readonly property var s: player.state
    property string kind: ""
    readonly property string wanted: view ? view.overlay : ""
    onWantedChanged: if (wanted) kind = wanted   // keep content while sliding out
    color: Theme.container
    topLeftRadius: 16
    bottomLeftRadius: 16
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

    readonly property var titles: ({ audio: "Select audio track", subtitle: "Select subtitle track", speed: "Select playback speed", playlist: "Now playing", chapters: "Chapters", decoder: "Select decoders", more: "More", info: "Info" })

    function tracks(type) {
        var list = s.tracks.filter(t => t.type === type)
        var rows = list.map(t => ({
            label: [t.title, t.lang].filter(x => !!x).join(" · ") || (type === "audio" ? "Audio " : "Subtitle ") + t.id,
            sub: t.codec || "", on: !!t.selected, run: () => player.selectTrack(type, t.id)
        }))
        if (rows.length) rows.push({ label: "Disable", sub: "", on: !list.some(t => t.selected), run: () => player.selectTrack(type, -1) })
        return rows
    }
    readonly property var rows: {
        switch (kind) {
        case "audio": return tracks("audio")
        case "subtitle": return tracks("sub")
        case "playlist": return s.queue.map((q, i) => ({ label: q.title, sub: "", on: i === s.index, run: () => player.jump(i), move: i }))
        case "chapters": return s.chapters.map((c, i) => ({ label: c.title || "Chapter " + (i + 1), sub: Theme.time(c.time), on: i === s.chapter, run: () => player.setChapter(i) }))
        case "decoder": return [["HW", "Hardware decoding when the GPU supports it"], ["SW", "Software decoding on the CPU"]].map(d => ({
            label: d[0], sub: d[1], on: backend.prefs.decoder === d[0], run: () => { backend.setPref("decoder", d[0]); player.setDecoder() } }))
        case "info": return view && view.overlay === "info" ? player.stats().map(r => ({ label: r.label, sub: r.value, on: false, plain: true })) : []
        case "more": return [
            { label: "Info", sub: "Codecs, resolution, frames", run: () => view.panel("info") },
            { label: "Playback speed", sub: "", run: () => view.panel("speed") },
            { label: "Chapters", sub: s.chapters.length ? s.chapters.length + " chapters" : "None in this video", run: () => view.panel("chapters") },
            { label: "Rename", sub: "", run: () => { if (s.path.indexOf("://") < 0) view.app.rename(s.path) } },
            { label: "Add to playlist", sub: "", run: () => view.app.addToPlaylist([s.path]) },
            { label: s.path.indexOf("://") < 0 ? "Show in file manager" : "Copy link", sub: "", run: () => s.path.indexOf("://") < 0 ? backend.reveal(s.path) : backend.copy(s.path) },
            { label: "Fullscreen", sub: "F", run: () => { view.overlay = ""; view.app.toggleFullscreen() } }]
        }
        return []
    }

    component Stepper: RowLayout {
        property string label
        property string value
        signal less()
        signal more()
        signal reset()
        Layout.fillWidth: true
        Txt { text: parent.label; Layout.fillWidth: true }
        IconBtn { glyph: "remove"; onClicked: parent.less() }
        Btn { text: parent.value; onClicked: parent.reset() }
        IconBtn { glyph: "add"; onClicked: parent.more() }
    }

    ColumnLayout {
        anchors { fill: parent; margins: 16; topMargin: 24 }
        spacing: 8
        RowLayout {
            Txt { Layout.fillWidth: true; Layout.leftMargin: 8; text: root.titles[root.kind] || ""; font.pixelSize: 24 }
            IconBtn { glyph: "m_close"; onClicked: root.view.overlay = "" }
        }
        Btn { visible: root.kind === "audio"; text: "Open local audio"; onClicked: root.view.openAudio() }
        Btn { visible: root.kind === "subtitle"; text: "Open local subtitle"; onClicked: root.view.openSubtitle() }
        Stepper {
            visible: root.kind === "subtitle"
            label: "Delay"
            value: root.s.subDelay.toFixed(1) + " s"
            onLess: player.setSubDelay(root.s.subDelay - 0.1)
            onMore: player.setSubDelay(root.s.subDelay + 0.1)
            onReset: player.setSubDelay(0)
        }
        Stepper {
            visible: root.kind === "audio"
            label: "Delay"
            value: root.s.audioDelay.toFixed(1) + " s"
            onLess: player.setAudioDelay(root.s.audioDelay - 0.1)
            onMore: player.setAudioDelay(root.s.audioDelay + 0.1)
            onReset: player.setAudioDelay(0)
        }
        ColumnLayout {
            visible: root.kind === "speed"
            Layout.fillWidth: true
            spacing: 16
            Stepper {
                label: "Speed"
                value: (Math.round(root.s.speed * 100) / 100) + "x"
                onLess: player.setSpeed(root.s.speed - 0.05)
                onMore: player.setSpeed(root.s.speed + 0.05)
                onReset: player.setSpeed(1)
            }
            Slide { id: speedSlider; Layout.fillWidth: true; from: 0.2; to: 4; value: root.s.speed; onMoved: player.setSpeed(value) }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 3]
                    delegate: Btn { required property real modelData; text: modelData + "x"; filled: Math.abs(root.s.speed - modelData) < 0.01; onClicked: player.setSpeed(modelData) }
                }
            }
        }
        Txt {
            visible: (root.kind === "audio" || root.kind === "subtitle" || root.kind === "chapters") && root.rows.length === 0
            Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone
            color: Theme.textMuted
            text: root.kind === "chapters" ? "This video has no chapters." : "No tracks are available for this video."
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.rows
            ScrollBar.vertical: ScrollBar {}
            delegate: ItemDelegate {
                id: row
                required property var modelData
                width: ListView.view.width
                height: Math.max(52, text.implicitHeight + 16)
                focusPolicy: Qt.NoFocus
                background: Rectangle { radius: 12; color: row.modelData.on ? Theme.secondaryContainer : row.hovered && !row.modelData.plain ? Theme.containerHighest : "transparent" }
                contentItem: RowLayout {
                    ColumnLayout {
                        id: text
                        Layout.fillWidth: true
                        spacing: 0
                        Txt { Layout.fillWidth: true; text: row.modelData.label }
                        Txt { Layout.fillWidth: true; visible: row.modelData.sub !== ""; text: row.modelData.sub; color: Theme.textMuted; font.pixelSize: 12; wrapMode: Text.WrapAnywhere }
                    }
                    IconBtn { size: 32; visible: row.modelData.move !== undefined; glyph: "m_arrow_upward"; enabled: row.modelData.move > 0; onClicked: player.move(row.modelData.move, row.modelData.move - 1) }
                    IconBtn { size: 32; visible: row.modelData.move !== undefined; glyph: "m_arrow_downward"; enabled: row.modelData.move < root.s.queue.length - 1; onClicked: player.move(row.modelData.move, row.modelData.move + 1) }
                }
                onClicked: if (row.modelData.run) row.modelData.run()
            }
        }
    }
}
