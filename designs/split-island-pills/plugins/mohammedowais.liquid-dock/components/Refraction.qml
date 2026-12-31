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
    // Live capture follows moving content only while the focused workspace has
    // a window; otherwise callers take one frame per event (captureStill()).
    property bool allowLive: true
    // Rows captured from the screen's bottom edge; 0 captures the whole screen.
    property real bandHeight: 0
    readonly property real bandTop: bandHeight > 0 && bandHeight < screenSize.height
        ? screenSize.height - bandHeight : 0

    anchors.fill: parent

    readonly property bool live: source === "screen"
    readonly property bool wanted: strength > 0.01 && target.visible && target.opacity > 0.01
    readonly property bool activeCapture: live && wanted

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
        live: root.live && root.wanted && root.allowLive
    }
    ShaderEffectSource {
        id: captureTex
        visible: false
        sourceItem: capture
        live: true
        hideSource: true
        // The band holds every texel the rim can read: samples stay under 23 px
        // past the shape.
        sourceRect: Qt.rect(0, root.bandTop, root.screenSize.width, root.screenSize.height - root.bandTop)
        samples: 1
    }

    // Zero interval, so a burst of events costs one frame; one is due only
    // when a frame has arrived and the capture is not live.
    Timer {
        id: stillFrame
        interval: 0
        onTriggered: if (capture.captureSource !== null && !capture.live && capture.hasContent) capture.captureFrame()
    }
    function captureStill() { stillFrame.restart() }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/refract.frag.qsb")
        property variant src: root.texture
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d itemPos: {
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowX; void root.windowY; void root.follow
            const p = root.target.mapToItem(null, 0, 0)
            // Band-relative while live: the texture holds the band, not the screen.
            return Qt.vector2d(p.x + root.windowX, p.y + root.windowY - (root.live ? root.bandTop : 0))
        }
        property vector2d screenSize: Qt.vector2d(root.screenSize.width,
            root.screenSize.height - (root.live ? root.bandTop : 0))
        property real radius: root.radius
        property real rim: Math.min(18, Math.min(width, height) * 0.4)
        property real strength: root.strength
        property real rimOnly: root.live ? 1 : 0
    }
}
