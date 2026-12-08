import QtQuick
import QtQuick.Controls
import "theme"

GridView {
    id: view
    property var items: []
    property bool grid: backend.prefs.mediaLayoutMode === "GRID"
    property var selection: []
    signal activated(var item, int index, int modifiers)
    signal menu(var item, int index)
    signal held(var item)
    model: items.length
    clip: true
    cellWidth: grid ? width / Math.max(1, Math.floor(width / 180)) : width / Math.max(1, Math.floor(width / 520))
    cellHeight: grid ? (cellWidth - 16) * 0.625 + 72 : 96
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}
    delegate: MediaItemView {
        required property int index
        width: view.cellWidth
        height: view.cellHeight
        grid: view.grid
        item: view.items[index] || { path: "", name: "", file: "", kind: "video" }
        selected: view.selection.indexOf(item.path) >= 0
        onActivated: mods => view.activated(item, index, mods)
        onMenu: view.menu(item, index)
        onHeld: view.held(item)
    }
    // Refreshing the list keeps the scroll position.
    property real keep: 0
    onItemsChanged: { var y = contentY; Qt.callLater(() => { view.contentY = Math.max(view.originY, Math.min(y, view.contentHeight - view.height)) }) }
}
