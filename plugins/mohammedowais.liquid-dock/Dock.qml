// Glass Dock: a small, pixel-aligned macOS-style dock for Omarchy / Hyprland.
// Loaded as an Omarchy shell plugin (manifest.json, kind "panel", keepLoaded),
// or standalone through shell.qml with `qs -c glass-dock`.
//
//   ~/.config/glass-dock/pinned   one desktop-file id per line (e.g. org.gnome.Nautilus)
//   ~/.config/glass-dock/aliases  optional "<app-id> <desktop-id>" pairs, for windows
//                                 whose app id doesn't match a desktop file
//
// Right-click an icon to remove it from the dock, or to keep an app that is
// only there because it is running.
//
// ~/.config/glass/level (clear | glass | frosted | solid), if present, sets how
// see-through the dock is.
//
// Colours follow the current Omarchy theme.
//
// All geometry is in whole logical pixels; at 2x scaling every edge lands on
// a physical pixel. Icons are loaded at device resolution (IconImage), so they
// stay sharp instead of being upscaled.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "theme"
import "components"

Item {
  id: root

  // Injected by the Omarchy shell when loaded as a plugin; unused here.
  property string omarchyPath: ""
  property var shell: null
  property var manifest: null

  // Panel lifecycle (`omarchy-shell shell summon|hide <id>`): show or hide the dock.
  property bool opened: revealed
  function open() { revealed = true }
  function close() { revealed = false }

  // ---- Geometry (logical px) ----
  readonly property int iconSize: 34
  readonly property real cellBase: 44
  readonly property int cellGap: 0
  readonly property int padding: 8
  readonly property int radius: 28
  readonly property int bottomMargin: 10
  readonly property int dotSize: 4
  readonly property int pillHeight: 56
  readonly property real labelSpace: 30
  readonly property real liftRoom: 32
  readonly property real maxExtra: 0.55
  readonly property real maxIconScale: 1.55
  readonly property real magRange: cellBase * 3.0
  readonly property real baseRowWidth: cellBase * (items.length + 1) + (items.length > 0 ? 9 : 0)
  readonly property real windowWidth: baseRowWidth + padding * 2 + 130
  readonly property real windowHeight: labelSpace + liftRoom + pillHeight
  readonly property var screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  readonly property real screenW: screen ? screen.width : 1280
  readonly property real screenH: screen ? screen.height : 720

  // Pointer position in capsule-local coordinates. -99999 = pointer away.
  property real pointerInCapsule: -99999
  property bool hovered: false

  // The dock stays out on an empty workspace (the home screen with no app).
  readonly property var activeMonitor: root.screen ? Hyprland.monitorFor(root.screen) : Hyprland.focusedMonitor
  readonly property int activeWorkspaceId: activeMonitor && activeMonitor.activeWorkspace ? activeMonitor.activeWorkspace.id : -1
  readonly property bool workspaceEmpty: {
    var id = root.activeWorkspaceId
    if (!(id > 0)) return false
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      if (toplevels[i].workspace && toplevels[i].workspace.id === id) return false
    }
    return true
  }

  function magFor(index) {
    if (root.pointerInCapsule < -9000) return 0
    var n = root.items.length + 1
    var baseCenter = (index + 0.5 - n / 2) * root.cellBase
    var d = Math.abs(baseCenter - (root.pointerInCapsule - capsule.width / 2))
    if (d >= root.magRange) return 0
    return 0.5 * (1 + Math.cos(Math.PI * d / root.magRange))
  }

  // ---- Theme ----
  property color bg: "#1c1917"
  property color fg: "#f6efe7"
  property color accent: "#e8743b"

  FileView {
    id: themeColors
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    __printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const pick = (key) => {
        const m = text().match(new RegExp("^" + key + "\\s*=\\s*\"(#[0-9a-fA-F]{6})\"", "m"))
        return m ? m[1] : null
      }
      root.bg = pick("background") || root.bg
      root.fg = pick("bright_foreground") || pick("foreground") || root.fg
      root.accent = pick("accent") || root.accent
    }
  }

  // Switching themes replaces the theme directory, which drops the file watch,
  // so re-read the colours periodically as well.
  Timer {
    interval: 2000
    running: true
    repeat: true
    onTriggered: themeColors.reload()
  }

  // ---- Glass level ----
  // ~/.config/glass/level (clear | glass | frosted | solid), written by the
  // `glass-level` command, sets how see-through the dock is. Missing file: glass.
  readonly property var glassAlphas: ({ clear: 0.32, glass: 0.55, frosted: 0.78, solid: 1.0 })
  property real glassAlpha: 0.55

  FileView {
    path: Quickshell.env("HOME") + "/.config/glass/level"
    watchChanges: true
    __printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const alpha = root.glassAlphas[text().trim()]
      root.glassAlpha = alpha !== undefined ? alpha : 0.55
    }
    onLoadFailed: root.glassAlpha = 0.55
  }

  // ---- Pinned apps ----
  // Command for the app-grid button; ~/.config/glass-dock/launcher overrides it
  // (e.g. "omarchy-shell shell toggle io.github.jeocrypto.launchpad").
  property string launcherCommand: "omarchy-menu toggle apps"

  FileView {
    path: root.configDir + "/launcher"
    watchChanges: true
    __printErrors: false
    onFileChanged: reload()
    onLoaded: root.launcherCommand = text().trim() || "omarchy-menu toggle apps"
    onLoadFailed: root.launcherCommand = "omarchy-menu toggle apps"
  }

  // Used until ~/.config/glass-dock/pinned exists
  readonly property var defaultPinned: ["org.gnome.Nautilus", "chromium", "foot"]
  property var pinned: defaultPinned

  readonly property string configDir: Quickshell.env("HOME") + "/.config/glass-dock"

  FileView {
    id: pinnedFile
    path: root.configDir + "/pinned"
    watchChanges: true
    onFileChanged: reload()
    __printErrors: false
    onLoaded: root.pinned = text().split("\n").map(s => s.trim()).filter(s => s && !s.startsWith("#"))
    onLoadFailed: root.pinned = root.defaultPinned
  }

  // Save the pinned list. Comments and blank lines in an existing file are
  // kept; without a file, the defaults are written out first.
  //
  // The save is one owned, time-limited run (BoundedRun): it creates the
  // folder, writes a temporary file and renames it into place. The run always
  // reports back exactly once, also when it could not be started or overran,
  // and only after its processes are gone; a new save is refused until then.
  // The dock's own list changes only when the save succeeded, so a failed save
  // never leaves the dock showing pins that were not written, and it says
  // "Could not save". A temporary file is removed when the save fails; one left
  // by a save that was killed outright is removed by a later save. `flashKey`
  // names the icon that reports the outcome. Returns false when a save is
  // already running.
  function writePinned(change, flashKey, doneMessage) {
    if (pinnedSave.running) return false
    let lines
    try { lines = pinnedFile.text().split("\n") } catch (e) { lines = [] }
    if (lines.filter(l => l.trim() && !l.trim().startsWith("#")).length === 0 && root.pinned === root.defaultPinned)
      lines = root.defaultPinned.slice()
    while (lines.length && lines[lines.length - 1].trim() === "") lines.pop()
    lines = change(lines)
    const content = lines.join("\n") + "\n"
    if (content.length > root.maxPinnedBytes) { root.flash(flashKey, "Too many pinned apps"); return false }
    pinnedSave.pendingPinned = lines.map(l => l.trim()).filter(l => l && !l.startsWith("#"))
    pinnedSave.flashKey = flashKey || ""
    pinnedSave.doneMessage = doneMessage || ""
    return pinnedSave.start(["sh", "-c",
      'dir=$1; tmp=; clean() { [ -n "$tmp" ] && rm -f -- "$tmp"; }; trap clean EXIT; trap "clean; exit 1" TERM INT HUP; ' +
      'mkdir -p -- "$dir" && find "$dir" -maxdepth 1 -name ".pinned.??????" -mmin +1 -delete && ' +
      'tmp=$(mktemp "$dir/.pinned.XXXXXX") && printf %s "$2" > "$tmp" && mv -f -- "$tmp" "$dir/pinned" && tmp=',
      "sh", root.configDir, content])
  }

  readonly property int maxPinnedBytes: 16384

  BoundedRun {
    id: pinnedSave
    property var pendingPinned: []
    property string flashKey: ""
    property string doneMessage: ""
    seconds: 3
    maxBytes: 1024
    onFinished: function(exitCode, output, errors) {
      if (exitCode === 0) {
        root.pinned = pendingPinned
        root.flash(flashKey, doneMessage)
      } else {
        root.flash(flashKey, "Could not save")
      }
    }
  }

  // A short message shown above one icon (by its key).
  property string flashKey: ""
  property string flashMessage: ""
  function flash(key, message) {
    if (!key || !message) return
    flashKey = key
    flashMessage = message
    flashClear.restart()
  }
  Timer { id: flashClear; interval: 1400; onTriggered: { root.flashKey = ""; root.flashMessage = "" } }

  // Map an app id to a desktop entry, with optional user aliases.
  property var aliases: ({})

  // Terminal apps (e.g. omarchy-agent) advertise an --app-id that their
  // window carries instead of their desktop file's name.
  readonly property var terminalEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var e = values[i]
      if (e.runInTerminal || String(e.execString || "").indexOf("--app-id=") >= 0)
        out.push({ id: e.id, execString: e.execString, command: e.command, runInTerminal: e.runInTerminal })
    }
    return out
  }

  // Web apps name their window after the address they opened at.
  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var e = values[i]
      if (String(e.startupClass || "").indexOf("chrome-") === 0)
        out.push({ id: e.id, startupClass: e.startupClass })
    }
    return out
  }

  function claimingEntryId(appId, entries) {
    var id = String(appId || "")
    if (!id) return ""
    var list = entries || []
    var flag = "--app-id=" + id
    for (var i = 0; i < list.length; i++) {
      var words = String(list[i].execString || "").split(/\s+/)
      if (words.indexOf(flag) >= 0) return list[i].id
    }
    if (id.indexOf("org.omarchy.") !== 0) return ""
    var command = id.slice("org.omarchy.".length)
    for (var j = 0; j < list.length; j++) {
      var program = String((list[j].command || [])[0] || "")
      if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
    }
    return ""
  }

  function webAppEntryId(appId, entries) {
    var id = String(appId || "")
    var end = id.indexOf("__")
    // Accept any browser-prefixed window id, not only chrome-.
    if (end <= 0) return ""
    var prefix = id.slice(0, id.indexOf("-") + 1)
    if (["chrome-", "msedge-", "chromium-", "brave-", "opera-", "vivaldi-"].indexOf(prefix) < 0) return ""
    var host = id.slice(0, end + 2)
    var list = entries || []
    for (var i = 0; i < list.length; i++) {
      var sc = String(list[i].startupClass || "")
      if (sc.indexOf(host.replace(prefix, "chrome-")) === 0) return list[i].id
    }
    return ""
  }

  function entryByStartupClass(appId) {
    var id = String(appId || "")
    if (!id) return null
    // Normalize browser prefixes so msedge-... matches chrome-... desktop files.
    var normalized = id.replace(/^(msedge|chromium|brave|opera|vivaldi)-/, "chrome-")
    var values = DesktopEntries.applications.values
    for (var i = 0; i < values.length; i++) {
      var e = values[i]
      var sc = String(e.startupClass || "")
      if (sc === id || sc === normalized) return e
      var scNorm = sc.replace(/^(msedge|chromium|brave|opera|vivaldi)-/, "chrome-")
      if (scNorm === normalized) return e
    }
    return null
  }

  FileView {
    path: root.configDir + "/aliases"
    watchChanges: true
    __printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const map = {}
      for (const line of text().split("\n")) {
        const parts = line.trim().split(/\s+/)
        if (parts.length === 2 && !parts[0].startsWith("#")) map[parts[0]] = parts[1]
      }
      root.aliases = map
    }
  }

  function entryFor(appId) {
    if (!appId) return null
    var key = aliases[appId] || appId
    var entry = DesktopEntries.byId(key) || DesktopEntries.heuristicLookup(key)
    if (entry) return entry
    // Terminal-app windows (freebuff, agy, ...).
    var claimed = claimingEntryId(appId, terminalEntries)
    if (claimed) { entry = DesktopEntries.byId(claimed); if (entry) return entry }
    // Web-app windows (WhatsApp, YouTube, ...).
    claimed = webAppEntryId(appId, webAppEntries)
    if (claimed) { entry = DesktopEntries.byId(claimed); if (entry) return entry }
    // Fallback: match by startup class, normalizing browser prefixes.
    entry = entryByStartupClass(appId)
    if (entry) return entry
    return null
  }

  function entryKey(appId) {
    const e = entryFor(appId)
    return e ? e.id : appId
  }

  // Windows that should never show up in the dock (Omarchy's screensaver, etc.)
  readonly property var ignoredAppIds: /^(org\.omarchy\.screensaver)$/

  // Pinned apps first (in order), then running apps that aren't pinned.
  readonly property var items: {
    const toplevels = ToplevelManager.toplevels.values
    // Re-evaluate once desktop entries finish loading (byId is null until then).
    const _apps = DesktopEntries.applications.values.length
    const out = []
    const seen = {}
    for (const id of pinned) {
      const e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
      if (!e || seen[e.id]) continue
      seen[e.id] = true
      out.push({ key: e.id, entry: e, appId: id, pinned: true })
    }
    for (const t of toplevels) {
      if (ignoredAppIds.test(t.appId)) continue
      const key = entryKey(t.appId)
      if (seen[key]) continue
      seen[key] = true
      out.push({ key: key, entry: entryFor(t.appId), appId: t.appId, pinned: false })
    }
    for (var k = 0; k < out.length; k++) out[k].cellIndex = k + 1
    return out
  }

  function windowsFor(key) {
    return ToplevelManager.toplevels.values.filter(t => !ignoredAppIds.test(t.appId) && entryKey(t.appId) === key)
  }

  // gtk-launch strips a trailing ".desktop" itself, so an id that already ends
  // in it (org.telegram.desktop) needs the suffix spelled out to be found.
  function launch(item) {
    if (!item || !item.key) return
    Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", item.entry ? item.key + ".desktop" : item.key])
  }

  function activate(item) {
    const wins = windowsFor(item.key)
    if (wins.length === 0) {
      launch(item)
    } else {
      // Focus the app; if it's already focused, cycle to its next window.
      const i = wins.findIndex(w => w.activated)
      wins[i >= 0 ? (i + 1) % wins.length : 0].activate()
    }
    root.revealed = false
  }

  // Right-click: keep an app in the dock, or remove it. A removed app that is
  // still running stays visible until it closes, so a slip is easy to undo.
  function togglePinned(item) {
    if (item.pinned) writePinned(lines => lines.filter(l => l.trim() !== item.appId), item.key, "Removed from Dock")
    else writePinned(lines => lines.concat([item.key]), item.key, "Kept in Dock")
  }

  // An icon name taken from a window's app id is used only when it is a plain
  // theme icon name. An app id is chosen by the client, and Qt would load a
  // name that is a path as an image file.
  readonly property var plainIconName: /^[A-Za-z0-9][A-Za-z0-9._+-]{0,127}$/
  function iconNameFor(item) {
    if (item.entry) return item.entry.icon
    return plainIconName.test(String(item.appId || "")) ? item.appId : "application-x-executable"
  }

  // ---- Floating liquid-glass dock ----
  property bool revealed: true

  IpcHandler {
    target: "glass-dock"
    function reveal(): void { root.revealed = true }
    function conceal(): void { root.revealed = false }
    function toggle(): void { root.revealed = !root.revealed }
    function pin(id: string): void {
      const app = String(id || "").trim()
      if (app && root.pinned.indexOf(app) < 0) root.writePinned(lines => lines.concat([app]), root.entryKey(app), "Kept in Dock")
    }
    function pinned(): string { return root.pinned.join("\n") }
    function unpin(id: string): void {
      const app = String(id || "").trim()
      if (app) root.writePinned(lines => lines.filter(l => l.trim() !== app), root.entryKey(app), "Removed from Dock")
    }
  }

  Timer {
    id: hideTimer
    interval: 3000
    repeat: false
    Component.onCompleted: if (!root.workspaceEmpty) restart()
    onTriggered: {
      if (root.workspaceEmpty) { root.revealed = true; return }
      if (!root.hovered && !hotspotHover.hovered) root.revealed = false
    }
  }

  onWorkspaceEmptyChanged: {
    if (root.workspaceEmpty) {
      root.revealed = true
      hideTimer.stop()
    } else if (!root.hovered && !hotspotHover.hovered) {
      hideTimer.restart()
    }
  }

  // Thin invisible strip along the bottom edge: reveals the dock when the
  // pointer approaches the bottom of the screen.
  PanelWindow {
    anchors { left: true; right: true; bottom: true }
    implicitHeight: 6
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glass-dock-hotspot"

    HoverHandler {
      id: hotspotHover
      onHoveredChanged: {
        if (hovered) { root.revealed = true; hideTimer.stop() }
        else if (!root.workspaceEmpty) hideTimer.restart()
      }
    }
  }

  PanelWindow {
    id: dock
    screen: root.screen
    anchors.bottom: true
    margins.bottom: root.bottomMargin
    implicitWidth: root.windowWidth
    implicitHeight: root.windowHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    visible: root.revealed || stage.y < root.windowHeight - 0.5
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glass-dock"
    // Explicit geometry (not Region.item) so the input area follows the
    // slide animation and the magnified width when the dock is revealed.
    mask: Region {
      Region {
        x: Math.round(capsule.x)
        y: Math.round(stage.y + capsule.y)
        width: Math.max(1, Math.round(capsule.width))
        height: Math.max(1, Math.round(capsule.height))
      }
    }

    // Stage wraps the capsule and icons so the hover handler sees the pointer
    // over both (and their children).
    Item {
      id: stage
      x: 0
      y: root.revealed ? 0 : root.windowHeight
      width: parent.width
      height: parent.height
      Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

      HoverHandler {
        id: dockHover
        blocking: false
        onPointChanged: {
          var pt = dockHover.point.position
          root.pointerInCapsule = pt.x - capsule.x
        }
        onHoveredChanged: {
          root.hovered = hovered
          if (hovered) { root.revealed = true; hideTimer.stop() }
          else { root.pointerInCapsule = -99999; if (!root.workspaceEmpty) hideTimer.restart() }
        }
      }

      // Liquid glass capsule (background only). Icons sit above and can grow out.
      Item {
        id: capsule
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      width: Math.max(1, row.width + root.padding * 2)
      height: root.pillHeight

      ClippingRectangle {
        id: glassBg
        anchors.fill: parent
        radius: root.radius
        color: GlassTheme.withAlpha(GlassTheme.surfaceContainer, GlassTheme.panelAlpha)

        Refraction {
          id: refraction
          target: glassBg
          screen: root.screen
          source: root.revealed ? "screen" : "wallpaper"
          windowX: (root.screenW - dock.width) / 2
          windowY: root.screenH - root.bottomMargin - dock.height
          radius: glassBg.radius
          strength: GlassTheme.darkMode ? 0.85 : 0.55
        }

        ShaderEffect {
          anchors.fill: parent
          fragmentShader: Qt.resolvedUrl("shaders/droplet.frag.qsb")
          property vector2d itemSize: Qt.vector2d(width, height)
          property real radius: glassBg.radius
          property real angle: edge.angle
          property real strength: (edge.hovered ? 1.0 : 0.55)
                                  * (GlassTheme.darkMode ? 1.0 : 0.6)
          Behavior on strength { NumberAnimation { duration: GlassTheme.durationLong; easing.type: Easing.OutCubic } }
        }

        Rectangle {
          anchors.fill: parent
          radius: glassBg.radius
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, GlassTheme.darkMode ? 0.06 : 0.16) }
            GradientStop { position: 0.5; color: "transparent" }
          }
        }
      }

      ChromeEdge {
        id: edge
        anchors.fill: parent
        radius: root.radius
        restIntensity: 0.35
        hoverIntensity: 0.75
        bandScale: 1
      }
    }

    // Icons and launcher: siblings of the capsule so they can magnify above it.
    Row {
      id: row
      anchors.horizontalCenter: capsule.horizontalCenter
      anchors.bottom: capsule.bottom
      height: root.pillHeight
      spacing: 0

      DockCell {
        cellIndex: 0
        label: "Apps"
        onActivated: {
          Quickshell.execDetached(["bash", "-lc", root.launcherCommand])
        }

        Grid {
          anchors.centerIn: parent
          anchors.verticalCenterOffset: -3
          columns: 3
          spacing: 3
          scale: 1 + (root.maxIconScale - 1) * parent.mag
          transformOrigin: Item.Bottom
          Repeater {
            model: 9
            Rectangle { width: 5; height: 5; radius: 1.5; color: GlassTheme.accent }
          }
        }
      }

      Item {
        width: 9
        height: root.pillHeight
        Rectangle {
          anchors.centerIn: parent
          width: 1
          height: 26
          radius: 0.5
          color: GlassTheme.withAlpha(GlassTheme.onSurface, 0.18)
        }
      }

      Repeater {
        model: root.items

        DockCell {
          id: dockCell
          required property var modelData
          cellIndex: modelData.cellIndex
          readonly property int windowCount: root.windowsFor(modelData.key).length
          readonly property string appName: modelData.entry ? modelData.entry.name : modelData.appId
          label: appName
          flashKey: modelData.key
          onRightClicked: root.togglePinned(modelData)
          running: windowCount > 0
          onActivated: {
            if (!running) bounceAnim.restart()
            root.activate(modelData)
          }
          onMiddleClicked: root.launch(modelData)

          IconImage {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -3 - bounce
            implicitSize: root.iconSize
            source: Quickshell.iconPath(root.iconNameFor(modelData), "application-x-executable")
            asynchronous: true
            scale: 1 + (root.maxIconScale - 1) * dockCell.mag
            transformOrigin: Item.Bottom
          }

          SequentialAnimation {
            id: bounceAnim
            NumberAnimation { target: dockCell; property: "bounce"; to: 10; duration: 170; easing.type: Easing.OutQuad }
            NumberAnimation { target: dockCell; property: "bounce"; to: 0; duration: 420; easing.type: Easing.OutBounce }
          }
        }
      }
    }
    }
  }

  // One app cell: spring magnification, hover highlight, running dot and label.
  component DockCell: Item {
    id: cell
    property int cellIndex: 0
    property real mag: root.magFor(cellIndex)
    property real bounce: 0
    readonly property alias hovered: cellHover.hovered
    property string label: ""
    property bool running: false
    signal activated()
    signal middleClicked()
    signal rightClicked()
    property string flashKey: ""
    readonly property string flashText: flashKey !== "" && root.flashKey === flashKey ? root.flashMessage : ""

    width: root.cellBase + root.cellBase * root.maxExtra * mag
    height: root.pillHeight

    Behavior on mag {
      enabled: !GlassTheme.reduceMotion
      SpringAnimation { spring: 4.2; damping: 0.38; epsilon: 0.002 }
    }

    Rectangle {
      anchors.centerIn: parent
      anchors.verticalCenterOffset: -3
      width: Math.min(parent.width - 2, root.iconSize * (1 + (root.maxIconScale - 1) * cell.mag) + 8)
      height: width
      radius: 12
      color: GlassTheme.withAlpha(GlassTheme.onSurface, mouse.pressed ? 0.16 : 0.09)
      opacity: cellHover.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    // Running indicator
    Rectangle {
      visible: cell.running
      width: root.dotSize; height: root.dotSize; radius: root.dotSize / 2
      anchors.horizontalCenter: parent.horizontalCenter
      y: parent.height - 6
      color: GlassTheme.withAlpha(GlassTheme.onSurface, 0.78)
    }

    // Glass name label above the hovered icon
    Rectangle {
      visible: (cellHover.hovered && cell.label !== "") || cell.flashText !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      y: -height - 8
      width: Math.max(labelText.implicitWidth + 22, 40)
      height: 24
      radius: 12
      color: GlassTheme.withAlpha(GlassTheme.surfaceContainer, 0.88)
      border.width: 1
      border.color: GlassTheme.withAlpha(GlassTheme.onSurface, 0.16)

      Text {
        id: labelText
        anchors.centerIn: parent
        text: cell.flashText !== "" ? cell.flashText : cell.label
        textFormat: Text.PlainText
        color: GlassTheme.onSurface
        font.family: GlassTheme.fontFamily
        font.pixelSize: 11
      }
    }

    HoverHandler {
      id: cellHover
      cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onClicked: (e) => {
        if (e.button === Qt.RightButton) cell.rightClicked()
        else if (e.button === Qt.MiddleButton) cell.middleClicked()
        else cell.activated()
      }
    }
  }
}
