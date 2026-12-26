pragma Singleton
import QtQuick
import "Palettes.js" as Palettes

// Palettes.js holds the colour themes; the chosen one is applied here.
QtObject {
    readonly property bool dark: backend.prefs.themeConfig === "ON" || (backend.prefs.themeConfig === "SYSTEM" && systemDark)
    readonly property bool black: dark && backend.prefs.useHighContrastDarkTheme
    readonly property var themes: Palettes.themes
    readonly property var chosen: themes.find(t => t.key === backend.prefs.colorTheme) || themes[0]
    readonly property var colors: dark ? chosen.dark : chosen.light
    readonly property color primary: colors.primary
    readonly property color primaryText: colors.onPrimary
    readonly property color primaryContainer: colors.primaryContainer
    readonly property color primaryContainerText: colors.onPrimaryContainer
    readonly property color secondaryContainer: colors.secondaryContainer
    readonly property color secondaryContainerText: colors.onSecondaryContainer
    readonly property color tertiary: colors.tertiary
    readonly property color tertiaryContainer: colors.tertiaryContainer
    readonly property color tertiaryContainerText: colors.onTertiaryContainer
    readonly property color surface: black ? "#000000" : colors.surface
    readonly property color textColor: colors.onSurface
    readonly property color textMuted: colors.onSurfaceVariant
    readonly property color outline: colors.outline
    readonly property color outlineVariant: colors.outlineVariant
    readonly property color container: black ? colors.surfaceContainerLow : colors.surfaceContainer
    readonly property color containerHigh: colors.surfaceContainerHigh
    readonly property color containerHighest: colors.surfaceContainerHighest
    readonly property color error: colors.error
    readonly property color playerAccent: chosen.playerAccent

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
