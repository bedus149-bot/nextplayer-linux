pragma Singleton
import QtQuick

// Colors from core/ui/theme/Color.kt
QtObject {
    readonly property bool dark: backend.prefs.themeConfig === "ON" || (backend.prefs.themeConfig === "SYSTEM" && systemDark)
    readonly property bool black: dark && backend.prefs.useHighContrastDarkTheme
    readonly property color primary: dark ? "#80D5D2" : "#006A68"
    readonly property color primaryText: dark ? "#003736" : "#FFFFFF"
    readonly property color primaryContainer: dark ? "#00504E" : "#9CF1EE"
    readonly property color primaryContainerText: dark ? "#9CF1EE" : "#00504E"
    readonly property color secondaryContainer: dark ? "#324B4A" : "#CCE8E6"
    readonly property color secondaryContainerText: dark ? "#CCE8E6" : "#324B4A"
    readonly property color surface: black ? "#000000" : dark ? "#0E1514" : "#F4FBF9"
    readonly property color textColor: dark ? "#DDE4E3" : "#161D1C"
    readonly property color textMuted: dark ? "#BEC9C7" : "#3F4948"
    readonly property color outline: dark ? "#889392" : "#6F7978"
    readonly property color outlineVariant: dark ? "#3F4948" : "#BEC9C7"
    readonly property color container: black ? "#101414" : dark ? "#1A2120" : "#E9EFEE"
    readonly property color containerHigh: dark ? "#252B2B" : "#E3E9E8"
    readonly property color containerHighest: dark ? "#2F3635" : "#DDE4E3"
    readonly property color error: dark ? "#FFB4AB" : "#BA1A1A"

    function icon(name) { return assets + "/icons/" + name + ".svg" }
    function time(seconds) {
        var s = Math.max(0, Math.floor(seconds || 0))
        var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
        var pad = n => (n < 10 ? "0" : "") + n
        return (h > 0 ? h + ":" : "") + pad(m) + ":" + pad(s % 60)
    }
    function bytes(n) {
        var units = ["B", "KB", "MB", "GB", "TB"], i = 0
        while (n >= 1024 && i < 4) { n /= 1024; i++ }
        return n.toFixed(i ? 1 : 0) + " " + units[i]
    }
}
