import QtQuick

// Top-attached glass shape in the ziuus / Atlantis style: the top edge runs
// flush against the screen bezel, the left and right borders curve outward
// into that edge with concave fillets, and the bottom is rounded.
import QtQuick.Effects

Item {
  id: root

  property color fillColor: "transparent"
  property color rimColor: "#ffffff"
  property real fillet: 12
  property real bottomRadius: 16
  // Shared live screen texture from the bar window (null while hidden).
  property var captureTexture: null
  property real screenW: 1280
  property real screenH: 720

  onFillColorChanged: canvas.requestPaint()
  onRimColorChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()

  function rgba(c, alpha) {
    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + alpha + ")"
  }

  // White shape used as an alpha mask for the live refraction layer.
  Canvas {
    id: shapeMask
    anchors.fill: parent
    visible: false
    antialiasing: true
    renderTarget: Canvas.FramebufferObject
    onPaint: {
      const ctx = getContext("2d")
      const w = width
      const h = height
      const f = Math.min(root.fillet, w * 0.2, h * 0.45)
      const r = Math.min(root.bottomRadius, (w - f * 2) * 0.45, h - f)
      ctx.reset()
      ctx.beginPath()
      ctx.moveTo(0, 0)
      ctx.lineTo(w, 0)
      ctx.arc(w, f, f, -Math.PI / 2, Math.PI, true)
      ctx.lineTo(w - f, h - r)
      ctx.arc(w - f - r, h - r, r, 0, Math.PI / 2, false)
      ctx.lineTo(f + r, h)
      ctx.arc(f + r, h - r, r, Math.PI / 2, Math.PI, false)
      ctx.lineTo(f, f)
      ctx.arc(0, f, f, 0, -Math.PI / 2, true)
      ctx.closePath()
      ctx.fillStyle = "#ffffffff"
      ctx.fill()
    }
  }

  // Live screen refraction, masked by the curved pill shape.
  ShaderEffect {
    id: refract
    anchors.fill: parent
    visible: false
    fragmentShader: Qt.resolvedUrl("refract.frag.qsb")
    property variant src: root.captureTexture
    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d itemPos: {
      const p = root.mapToItem(null, 0, 0)
      return Qt.vector2d(p.x, p.y)
    }
    property vector2d screenSize: Qt.vector2d(root.screenW, root.screenH)
    property real radius: Math.min(root.bottomRadius, height / 2)
    property real rim: Math.min(18, Math.min(width, height) * 0.4)
    property real strength: 0.85
    property real rimOnly: 1
  }

  ShaderEffectSource {
    id: refractTex
    sourceItem: refract
    live: true
    hideSource: true
    visible: false
  }

  MultiEffect {
    anchors.fill: parent
    visible: root.captureTexture !== null && root.fillColor.a > 0.01
    source: refractTex
    maskEnabled: true
    maskSource: shapeMask
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    antialiasing: true
    renderTarget: Canvas.FramebufferObject

    onPaint: {
      const ctx = getContext("2d")
      const w = width
      const h = height
      const f = Math.min(root.fillet, w * 0.2, h * 0.45)
      const r = Math.min(root.bottomRadius, (w - f * 2) * 0.45, h - f)

      ctx.reset()
      ctx.beginPath()
      // Top edge, attached flush to the screen bezel.
      ctx.moveTo(0, 0)
      ctx.lineTo(w, 0)
      // Right concave fillet into the body's right border.
      ctx.arc(w, f, f, -Math.PI / 2, Math.PI, true)
      // Right border, rounded bottom-right corner.
      ctx.lineTo(w - f, h - r)
      ctx.arc(w - f - r, h - r, r, 0, Math.PI / 2, false)
      // Bottom, rounded bottom-left corner.
      ctx.lineTo(f + r, h)
      ctx.arc(f + r, h - r, r, Math.PI / 2, Math.PI, false)
      // Left border, left concave fillet up into the top edge.
      ctx.lineTo(f, f)
      ctx.arc(0, f, f, 0, -Math.PI / 2, true)
      ctx.closePath()

      // Soft glass tint (same surface alpha as the menu and info pill).
      ctx.fillStyle = root.rgba(root.fillColor, root.fillColor.a)
      ctx.fill()

      // Faint overall sheen (no bright band along the attached top edge).
      const sheen = ctx.createLinearGradient(0, 0, 0, h)
      sheen.addColorStop(0, "rgba(255,255,255,0.02)")
      sheen.addColorStop(0.5, "rgba(255,255,255,0.03)")
      sheen.addColorStop(1, "rgba(255,255,255,0.0)")
      ctx.fillStyle = sheen
      ctx.fill()

      // Rim only on the two sides and bottom; the top edge is left open so
      // there is no border line where the pill meets the screen edge.
      ctx.beginPath()
      ctx.moveTo(w, 0)
      ctx.arc(w, f, f, -Math.PI / 2, Math.PI, true)
      ctx.lineTo(w - f, h - r)
      ctx.arc(w - f - r, h - r, r, 0, Math.PI / 2, false)
      ctx.lineTo(f + r, h)
      ctx.arc(f + r, h - r, r, Math.PI / 2, Math.PI, false)
      ctx.lineTo(f, f)
      ctx.arc(0, f, f, 0, -Math.PI / 2, true)
      const rim = ctx.createLinearGradient(0, 0, 0, h)
      rim.addColorStop(0, root.rgba(root.rimColor, 0.0))
      rim.addColorStop(Math.min(0.35, f / Math.max(1, h)), root.rgba(root.rimColor, 0.30))
      rim.addColorStop(0.7, root.rgba(root.rimColor, 0.22))
      rim.addColorStop(1, root.rgba(root.rimColor, 0.12))
      ctx.strokeStyle = rim
      ctx.lineWidth = 1.1
      ctx.lineJoin = "round"
      ctx.stroke()
    }
  }
}
