import QtQuick
import "../theme"

// Chrome edge (prismatic rim) ported from sudarshanmg/liquid-glass
// components/ChromeEdge.qml. The light follows the pointer over the parent.
Item {
    id: root
    anchors.fill: parent
    z: 1000
    visible: GlassTheme.chromeEdges

    property real radius: 0
    readonly property bool hovered: _hover ? _hover.hovered : false

    property HoverHandler _hover: null
    property PointHandler _press: null
    Component.onCompleted: {
        if (!root.parent) return
        _hover = Qt.createQmlObject('import QtQuick; HoverHandler { blocking: false }', root.parent, "ChromeEdgeHover")
        _press = Qt.createQmlObject('import QtQuick; PointHandler {}', root.parent, "ChromeEdgePress")
    }
    Connections {
        target: root._hover
        enabled: root.visible
        function onPointChanged() { if (root._hover.hovered) root._aim(root._hover.point.position.x, root._hover.point.position.y) }
        function onHoveredChanged() { if (!root._hover.hovered) root._aimAngle(root._rest) }
    }
    Connections {
        target: root._press
        enabled: root.visible
        function onActiveChanged() {
            if (root._press.active && !GlassTheme.reduceMotion) {
                root._target += 2 * Math.PI
                root.angle = root._target
            }
        }
    }
    property vector4d radii: Qt.vector4d(radius, radius, radius, radius)
    property real restIntensity: 0
    property real hoverIntensity: 0.8 * Math.max(0.3, Math.min(1, 70 / Math.max(1, Math.min(width, height))))
    property real bandScale: Math.min(1, Math.max(0.45, Math.min(width, height) / 160))

    readonly property real _rest: -Math.PI / 4
    property real _target: _rest
    property real angle: _rest
    Behavior on angle {
        enabled: !GlassTheme.reduceMotion
        SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.002 }
    }

    function _aimAngle(a) {
        let d = (a - _target) % (2 * Math.PI)
        if (d > Math.PI) d -= 2 * Math.PI
        if (d < -Math.PI) d += 2 * Math.PI
        _target += d
        angle = _target
    }
    function _aim(x, y) { _aimAngle(Math.atan2(x - width / 2, -(y - height / 2))) }

    ShaderEffect {
        anchors.fill: parent
        anchors.margins: -10
        visible: intensity > 0.005
        fragmentShader: Qt.resolvedUrl("../shaders/chromeedge.frag.qsb")
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d rectPos: Qt.vector2d(10, 10)
        property vector2d rectSize: Qt.vector2d(root.width, root.height)
        property vector4d radii: root.radii
        property real edgeOffset: -0.75
        property real bandScale: root.bandScale
        property real angle: root.angle
        property real echo: 0
        property real bloomOut: GlassTheme.darkMode ? 1 : 0
        property real intensity: (root.hovered ? root.hoverIntensity : root.restIntensity)
                                 * (GlassTheme.darkMode ? 1 : 0.6)
        Behavior on intensity { NumberAnimation { duration: GlassTheme.durationLong; easing.type: Easing.OutCubic } }
        property vector4d occ0: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ1: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ2: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ3: Qt.vector4d(0, 0, 0, 0)
    }
}
