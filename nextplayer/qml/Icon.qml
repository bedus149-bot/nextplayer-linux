import QtQuick
import QtQuick.Controls.impl
import "theme"

IconImage {
    property string glyph
    property int size: 24
    source: glyph ? Theme.icon(glyph) : ""
    sourceSize: Qt.size(size, size)
    width: size
    height: size
    color: Theme.textColor
}
