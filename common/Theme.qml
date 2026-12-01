pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours, font and icons shared by the hypr-bits programs.
//
// On Omarchy the colours come from the current theme
// (~/.local/state/omarchy/current/theme/colors.toml) and are read again each
// time a window opens, so they follow theme switches.  Anywhere else, or for
// a colour a theme doesn't set, Tokyo Night is used.
Singleton {
    id: theme

    property var c: ({})

    readonly property bool light: c.mode === "light"
    readonly property color bg: c.background || "#1a1b26"
    readonly property color bgDark: c.dark_background || "#16161e"
    readonly property color fg: c.foreground || "#a9b1d6"
    readonly property color fgBright: c.bright_foreground || "#c0caf5"
    readonly property color dim: c.dark_foreground || "#565f89"
    readonly property color accent: c.accent || "#7aa2f7"
    readonly property color alert: c.red || "#f7768e"

    // ink colours for drawing: the theme's own, then black and white
    readonly property var palette: [
        accent,
        c.cyan || "#7dcfff",
        c.green || "#9ece6a",
        c.yellow || "#e0af68",
        c.orange || "#ff9e64",
        c.red || "#f7768e",
        c.magenta || "#bb9af7",
        fgBright,
        fg,
        dim,
        "#16161e",
        "#ffffff"
    ]

    // a Nerd Font, for the icons (Omarchy ships this one)
    readonly property string font: "JetBrainsMono Nerd Font"

    function alpha(col, a) {
        return Qt.rgba(col.r, col.g, col.b, a)
    }

    // Nerd Font glyph by code point
    function g(cp) {
        return String.fromCodePoint(cp)
    }
    readonly property string check: g(0xf00c)
    readonly property string chevronLeft: g(0xf053)
    readonly property string chevronRight: g(0xf054)

    // where the programs keep their state (notes, ...)
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME")
        || Quickshell.env("HOME") + "/.local/state") + "/hypr-bits"

    // read the Omarchy theme again (called when a window opens)
    function refresh() {
        colors.reload()
    }

    FileView {
        id: colors
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
            + "/omarchy/current/theme/colors.toml"
        printErrors: false
        onLoaded: {
            const o = {}
            for (const line of text().split("\n")) {
                const m = line.match(/^\s*([A-Za-z_]+)\s*=\s*"([^"]*)"/)
                if (m)
                    o[m[1]] = m[2]
            }
            theme.c = o
        }
        onLoadFailed: theme.c = ({})
    }
}
