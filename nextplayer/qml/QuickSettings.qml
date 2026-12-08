import QtQuick
import QtQuick.Layouts
import "theme"

Sheet {
    id: root
    title: "Quick Settings"
    confirmText: "Done"
    cancelText: ""
    readonly property var prefs: backend.prefs

    component Label: Txt { color: Theme.textMuted }
    component Line: Rectangle { Layout.fillWidth: true; height: 1; color: Theme.outlineVariant }

    Label { text: "Media view mode" }
    Segmented {
        Layout.fillWidth: true
        value: root.prefs.mediaViewMode
        options: [{ value: "TREE", label: "Tree" }, { value: "FOLDERS", label: "Folders" }, { value: "VIDEOS", label: "Videos" }]
        onPicked: v => backend.setPref("mediaViewMode", v)
    }
    Label { text: "Media Layout" }
    Segmented {
        Layout.fillWidth: true
        value: root.prefs.mediaLayoutMode
        options: [{ value: "LIST", label: "List" }, { value: "GRID", label: "Grid" }]
        onPicked: v => backend.setPref("mediaLayoutMode", v)
    }
    Line {}
    Label { text: "Sort" }
    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: [["TITLE", "m_title", "Title"], ["LENGTH", "m_straighten", "Duration"], ["DATE", "m_calendar_month", "Date"], ["SIZE", "m_compare_arrows", "Size"], ["PATH", "m_location_on", "Location"]]
            delegate: ColumnLayout {
                id: option
                required property var modelData
                readonly property bool on: root.prefs.sortBy === modelData[0]
                Layout.fillWidth: true
                IconBtn {
                    Layout.alignment: Qt.AlignHCenter
                    glyph: option.modelData[1]
                    fill: option.on ? Theme.primary : Theme.containerHighest
                    tint: option.on ? Theme.primaryText : Theme.textColor
                    onClicked: backend.setPref("sortBy", option.modelData[0])
                }
                Txt { Layout.alignment: Qt.AlignHCenter; text: option.modelData[2]; font.pixelSize: 11 }
            }
        }
    }
    Segmented {
        Layout.fillWidth: true
        value: root.prefs.sortOrder
        readonly property var names: ({ TITLE: ["A-Z", "Z-A"], PATH: ["A-Z", "Z-A"], LENGTH: ["Shortest", "Longest"], DATE: ["Oldest", "Newest"], SIZE: ["Smallest", "Largest"] })[root.prefs.sortBy]
        options: [{ value: "ASCENDING", label: "↑ " + names[0] }, { value: "DESCENDING", label: "↓ " + names[1] }]
        onPicked: v => backend.setPref("sortOrder", v)
    }
    Line {}
    Label { text: "Fields" }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [["showDurationField", "Duration"], ["showFolderDurationField", "Folder duration"], ["showExtensionField", "Extension"], ["showPathField", "Path"], ["showPlayedProgress", "Played progress"], ["showResolutionField", "Resolution"], ["showSizeField", "Size"], ["showThumbnailField", "Thumbnail"]]
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: root.prefs[modelData[0]]
                width: text.implicitWidth + 24; height: 32; radius: 8
                color: on ? Theme.secondaryContainer : "transparent"
                border.color: on ? Theme.primary : Theme.outlineVariant
                Txt { id: text; anchors.centerIn: parent; text: (chip.on ? "● " : "○ ") + chip.modelData[1]; font.pixelSize: 12 }
                TapHandler { onTapped: backend.setPref(chip.modelData[0], !chip.on) }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
}
