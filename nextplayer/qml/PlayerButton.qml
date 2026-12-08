import QtQuick

IconBtn {
    tint: "white"
    fill: backend.prefs.hidePlayerButtonsBackground ? "transparent" : "#66000000"
    focusPolicy: Qt.NoFocus
}
