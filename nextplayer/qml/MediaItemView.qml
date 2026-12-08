import QtQuick
import QtQuick.Layouts
import "theme"

// One folder or video, in list or grid layout.
Item {
    id: root
    property var item
    property bool grid: false
    property bool selected: false
    readonly property var prefs: backend.prefs
    readonly property bool isFolder: item.kind === "folder"
    property string thumb: ""
    signal activated(int modifiers)
    signal menu()
    signal held()

    function loadThumb() { thumb = !isFolder && prefs.showThumbnailField ? backend.thumbnail(item.path) : "" }
    Component.onCompleted: loadThumb()
    onItemChanged: loadThumb()
    Connections {
        target: backend
        function onThumbReady(path, url) { if (path === root.item.path) root.thumb = url }
    }

    readonly property string label: isFolder ? item.name : (prefs.showExtensionField ? item.file : item.name)
    readonly property var chips: {
        var c = []
        if (isFolder) {
            c.push(item.count + (item.count === 1 ? " Video" : " Videos"))
            if (prefs.showSizeField) c.push(Theme.bytes(item.size))
        } else {
            if (prefs.showResolutionField && item.height) c.push(item.height + "p")
            if (prefs.showSizeField) c.push(Theme.bytes(item.size))
        }
        return c
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 12
        color: root.selected ? Theme.secondaryContainer : Theme.textColor
        opacity: root.selected ? 1 : hover.hovered ? 0.06 : 0
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: 8
        columns: root.grid ? 1 : 2
        columnSpacing: 12
        rowSpacing: 6

        Item {
            id: art
            Layout.preferredWidth: root.grid ? root.width - 16 : 128
            Layout.preferredHeight: root.grid ? (root.width - 16) * 0.625 : 80
            Layout.alignment: Qt.AlignTop
            Icon {
                visible: root.isFolder
                anchors.centerIn: parent
                glyph: "folder_thumb"
                size: Math.min(parent.width, parent.height * 1.3)
                color: Theme.containerHighest
            }
            Rectangle {
                visible: !root.isFolder
                anchors.fill: parent
                radius: 8
                color: Theme.containerHighest
                clip: true
                Icon { anchors.centerIn: parent; glyph: "m_movie"; color: Theme.outline; visible: picture.status !== Image.Ready }
                Image { id: picture; anchors.fill: parent; source: root.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Rectangle {
                visible: (root.isFolder ? root.prefs.showFolderDurationField : root.prefs.showDurationField) && root.item.duration > 0
                anchors { right: parent.right; bottom: parent.bottom; margins: root.isFolder ? 10 : 5 }
                width: dur.implicitWidth + 8; height: dur.implicitHeight + 2; radius: 4
                color: "#99000000"
                Txt { id: dur; anchors.centerIn: parent; text: Theme.time(root.item.duration); color: "white"; font.pixelSize: 11 }
            }
            Rectangle {
                visible: !root.isFolder && root.prefs.showPlayedProgress && root.item.progress > 0
                anchors { left: parent.left; bottom: parent.bottom }
                width: parent.width * Math.min(1, root.item.progress || 0); height: 3
                color: Theme.primary
            }
            Rectangle {
                visible: !root.isFolder && !!root.item.isNew
                anchors { left: parent.left; top: parent.top; margins: 5 }
                width: 34; height: 16; radius: 4; color: Theme.primary
                Txt { anchors.centerIn: parent; text: "NEW"; color: Theme.primaryText; font.pixelSize: 10; font.bold: true }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: root.grid ? Qt.AlignTop : Qt.AlignVCenter
            Layout.fillHeight: root.grid
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: root.label
                wrapMode: Text.Wrap
                maximumLineCount: 2
                horizontalAlignment: root.grid ? Text.AlignHCenter : Text.AlignLeft
                color: root.prefs.markLastPlayedMedia && root.item.isLast ? Theme.primary : Theme.textColor
                font.weight: Font.Medium
            }
            Txt {
                Layout.fillWidth: true
                visible: !root.grid && root.prefs.showPathField
                text: root.item.path.indexOf("://") > 0 ? root.item.path : root.isFolder ? root.item.path : root.item.folder
                color: Theme.textMuted
                font.pixelSize: 12
                elide: Text.ElideMiddle
            }
            Row {
                spacing: 4
                Layout.alignment: root.grid ? Qt.AlignHCenter : Qt.AlignLeft
                Repeater {
                    model: root.chips
                    delegate: Rectangle {
                        required property string modelData
                        width: chip.implicitWidth + 8; height: chip.implicitHeight + 2; radius: 4
                        color: Theme.containerHighest
                        Txt { id: chip; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 11 }
                    }
                }
            }
            Item { Layout.fillHeight: true; visible: root.grid }
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property bool wasHeld: false
        onPressed: wasHeld = false
        onPressAndHold: mouse => { if (mouse.button === Qt.LeftButton) { wasHeld = true; root.held() } }
        onClicked: mouse => { if (mouse.button === Qt.RightButton) root.menu(); else if (!wasHeld) root.activated(mouse.modifiers) }
    }
}
