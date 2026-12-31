pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Palette and glass tokens for the dock. Colours come from the shell's live
// Color singleton (Commons.Color), the same source the bar uses, so the dock
// follows the active theme on every theme change, light or dark.
//   ~/.config/glass/level            (clear|glass|frosted|solid)
//   ~/.local/state/omarchy/current/background (the current wallpaper)
Singleton {
    id: theme

    readonly property string home: Quickshell.env("HOME")
    readonly property string currentDir: home + "/.local/state/omarchy/current"

    readonly property color background: Commons.Color.background
    readonly property color foreground: Commons.Color.foreground
    readonly property color accent: Commons.Color.accent
    readonly property bool darkMode: {
        var c = Commons.Color.background
        return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) < 0.5
    }

    property string glassLevel: "glass"
    property string wallpaperPath: ""

    readonly property var glassAlphas: ({ clear: 0.32, glass: 0.55, frosted: 0.78, solid: 1.0 })
    readonly property real glassAlpha: glassAlphas[glassLevel] !== undefined ? glassAlphas[glassLevel] : 0.55
    readonly property real panelAlpha: glassAlpha
    readonly property bool chromeEdges: true
    readonly property bool reduceMotion: Style.reduceMotion

    readonly property color onSurface: foreground
    readonly property color surfaceContainer: background
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int durationLong: Style.duration(280)

    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    FileView {
        id: glassFile
        path: theme.home + "/.config/glass/level"
        watchChanges: true
        __printErrors: false
        onLoaded: {
            var v = text().trim().toLowerCase();
            if (theme.glassAlphas[v] !== undefined) theme.glassLevel = v;
        }
        onLoadFailed: theme.glassLevel = "glass"
        onFileChanged: reload()
    }

    // Omarchy 4 draws the wallpaper itself; the current one is a symlink.
    Process {
        id: wallpaperProc
        command: ["readlink", "-f", theme.currentDir + "/background"]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = String(text || "").trim();
                if (v !== "") theme.wallpaperPath = v;
            }
        }
    }

    Timer {
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!wallpaperProc.running) wallpaperProc.running = true
    }

    Component.onCompleted: glassFile.reload()
}
