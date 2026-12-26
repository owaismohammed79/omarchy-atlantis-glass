import QtQuick
import Quickshell.Wayland
import "../theme"

// Refraction through a rounded glass shape, ported from
// sudarshanmg/liquid-glass components/Refraction.qml.
//   source: "wallpaper"  bends the current Omarchy wallpaper (rest / peek)
//   source: "screen"     live ScreencopyView capture, ONLY while visible
//                        (the open panel). captureSource becomes null as soon
//                        as the panel closes, so the capture stops.
Item {
    id: root

    required property Item target
    required property var screen
    property var source: "wallpaper"
    property real radius: 24
    property real strength: 1
    property real windowX: 0
    property real windowY: 0
    property var follow: null

    anchors.fill: parent

    readonly property bool live: source === "screen"
    readonly property bool wanted: strength > 0.01 && target.visible && target.opacity > 0.01
    readonly property bool activeCapture: live && wanted
    onActiveCaptureChanged: console.log("liquid-glass capture active=" + activeCapture)

    readonly property size screenSize: Qt.size(screen ? screen.width : 1280, screen ? screen.height : 720)
    readonly property var texture: live ? captureTex : (source === "wallpaper" ? wall : source)
    visible: wanted && (live ? capture.hasContent
                       : source === "wallpaper" ? wall.status === Image.Ready : !!source)

    Image {
        id: wall
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        source: (root.source === "wallpaper" && GlassTheme.wallpaperPath !== "")
            ? "file://" + GlassTheme.wallpaperPath : ""
        property real dpr: (root.screen && root.screen.devicePixelRatio) ? root.screen.devicePixelRatio : 1
        sourceSize: Qt.size(Math.round(width * dpr), Math.round(height * dpr))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    ScreencopyView {
        id: capture
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        captureSource: root.live && root.wanted ? root.screen : null
        live: root.live && root.wanted
    }
    ShaderEffectSource {
        id: captureTex
        visible: false
        sourceItem: capture
        live: true
        hideSource: true
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/refract.frag.qsb")
        property variant src: root.texture
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d itemPos: {
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowX; void root.windowY; void root.follow
            const p = root.target.mapToItem(null, 0, 0)
            return Qt.vector2d(p.x + root.windowX, p.y + root.windowY)
        }
        property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        property real radius: root.radius
        property real rim: Math.min(18, Math.min(width, height) * 0.4)
        property real strength: root.strength
        property real rimOnly: root.live ? 1 : 0
    }
}
