pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Palette and glass tokens read from the live Omarchy 4 setup:
//   ~/.local/state/omarchy/current/theme/colors.toml  (theme accent/colors)
//   ~/.config/omarchy/shell.toml                      (frosted glass surface)
//   ~/.config/glass/level                             (clear|glass|frosted|solid)
//   $XDG_RUNTIME_DIR/ac-power-hyprland.state          (AC=1, battery=0)
Singleton {
    id: theme

    readonly property string home: Quickshell.env("HOME")
    readonly property string currentDir: home + "/.local/state/omarchy/current"
    readonly property string themeDir: currentDir + "/theme"
    property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""

    property string themeBg: "#121212"
    property string themeFg: "#bebebe"
    property string themeAccent: "#e68e0d"
    property string themeDanger: "#e06c75"
    property string shellBg: ""
    property string shellFg: ""
    property real shellPopupAlpha: -1
    property real shellBarAlpha: -1

    property string glassLevel: "glass"
    property string wallpaperPath: ""
    property string powerState: "1"
    property string batteryPercent: "--"

    readonly property var glassAlphas: ({ clear: 0.32, glass: 0.55, frosted: 0.78, solid: 1.0 })
    readonly property real glassAlpha: glassAlphas[glassLevel] !== undefined ? glassAlphas[glassLevel] : 0.55
    readonly property color background: shellBg !== "" ? shellBg : themeBg
    readonly property color foreground: shellFg !== "" ? shellFg : themeFg
    readonly property color accent: themeAccent
    readonly property color danger: themeDanger
    readonly property real capsuleAlpha: glassAlpha
    readonly property real panelAlpha: shellPopupAlpha >= 0 ? shellPopupAlpha : glassAlpha
    readonly property real barAlpha: shellBarAlpha >= 0 ? shellBarAlpha : glassAlpha
    readonly property bool acOnline: powerState !== "0"
    readonly property bool darkMode: true
    readonly property bool chromeEdges: true
    readonly property bool reduceMotion: false

    readonly property color onSurface: foreground
    readonly property color onSurfaceVariant: withAlpha(foreground, 0.66)
    readonly property color primary: accent
    readonly property color surfaceContainer: background
    readonly property color surfaceContainerHigh: background
    readonly property color outlineVariant: withAlpha(foreground, 0.14)
    readonly property color error: danger
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property string fontFamilyMono: "JetBrainsMono Nerd Font"
    readonly property int labelSize: 11
    readonly property int bodySize: 13
    readonly property int titleSize: 16
    readonly property int durationShort: 120
    readonly property int durationMedium: 200
    readonly property int durationLong: 280
    readonly property int shapeSM: 8
    readonly property int shapeLG: 16
    readonly property int shapeXL: 24

    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function urgencyColor(u) { return u === 2 ? error : (u === 1 ? primary : onSurfaceVariant) }

    function _parseColors(raw) {
        var re = /^([A-Za-z0-9_]+)\s*=\s*"?(#[0-9a-fA-F]{6})"?/;
        var out = {};
        var lines = String(raw || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].trim().match(re);
            if (m) out[m[1]] = m[2];
        }
        if (out.background) theme.themeBg = out.background;
        if (out.bright_foreground) theme.themeFg = out.bright_foreground;
        else if (out.foreground) theme.themeFg = out.foreground;
        if (out.accent) theme.themeAccent = out.accent;
        if (out.red) theme.themeDanger = out.red;
    }

    function _parseShell(raw) {
        var map = {};
        var section = "";
        var lines = String(raw || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i].trim();
            if (!l || l.charAt(0) === "#") continue;
            if (l.charAt(0) === "[") {
                var end = l.indexOf("]");
                if (end > 1) section = l.slice(1, end).trim();
                continue;
            }
            var eq = l.indexOf("=");
            if (eq < 0) continue;
            var k = l.slice(0, eq).trim();
            var v = l.slice(eq + 1).trim();
            if (v.charAt(0) === '"') {
                var q = v.lastIndexOf('"');
                if (q > 0) v = v.slice(1, q);
            }
            map[section + "." + k] = v;
        }
        var bg = map["popups.background"] || map["bar.background"] || "";
        if (/^#[0-9a-fA-F]{6}$/.test(bg)) theme.shellBg = bg;
        var fg = map["popups.text"] || map["bar.text"] || "";
        if (/^#[0-9a-fA-F]{6}$/.test(fg)) theme.shellFg = fg;
        var pa = parseFloat(map["popups.background-alpha"]);
        if (isFinite(pa)) theme.shellPopupAlpha = pa;
        var ba = parseFloat(map["bar.background-alpha"]);
        if (isFinite(ba)) theme.shellBarAlpha = ba;
    }

    FileView {
        id: colorsFile
        path: theme.themeDir + "/colors.toml"
        watchChanges: true
        __printErrors: false
        onLoaded: theme._parseColors(text())
        onFileChanged: reload()
    }

    // Omarchy swaps the theme directory on a theme change, which can drop the
    // watch; re-read periodically as well.
    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: {
            colorsFile.reload()
            shellFile.reload()
        }
    }

    FileView {
        id: shellFile
        path: theme.home + "/.config/omarchy/shell.toml"
        watchChanges: true
        __printErrors: false
        onLoaded: theme._parseShell(text())
        onFileChanged: reload()
    }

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

    Process {
        id: runtimeProc
        running: true
        command: ["sh", "-c", "printf %s \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\""]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = String(text || "").trim();
                if (v !== "") theme.runtimeDir = v;
            }
        }
    }

    FileView {
        id: powerFile
        path: theme.runtimeDir + "/ac-power-hyprland.state"
        watchChanges: true
        __printErrors: false
        onLoaded: theme.powerState = String(text() || "1").trim()
        onLoadFailed: theme.powerState = "1"
        onFileChanged: reload()
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: {
            powerFile.reload()
            batteryFile.reload()
        }
    }

    FileView {
        id: batteryFile
        path: "/sys/class/power_supply/BAT0/capacity"
        watchChanges: true
        __printErrors: false
        onLoaded: {
            var v = String(text() || "").trim();
            theme.batteryPercent = /^[0-9]+$/.test(v) ? v + "%" : "--";
        }
        onLoadFailed: theme.batteryPercent = "--"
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

    Component.onCompleted: {
        colorsFile.reload()
        shellFile.reload()
        glassFile.reload()
        powerFile.reload()
        batteryFile.reload()
    }
}
