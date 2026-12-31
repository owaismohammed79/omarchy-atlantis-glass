import QtQuick
import QtQuick.Effects

// Top-attached glass shape in the ziuus / Atlantis style: the top edge runs
// flush against the screen bezel, the left and right borders curve outward
// into that edge with concave fillets, and the bottom is rounded. A very
// low-opacity tint lets Hyprland's blur do the glass work, with a thin light
// edge and a theme-coloured rim light along the bottom. Colours come from the
// active theme through the bar's binding (Commons.Color), so a theme change
// updates them live.
Item {
  id: root

  property color fillColor: "transparent"
  property color rimColor: "#ffffff"
  property color accentColor: "#ffffff"
  property color accentColor2: "#ffffff"
  property bool lightTheme: false
  property real fillet: 12
  property real bottomRadius: 16
  // Shared live screen texture from the bar window (null while hidden).
  property var captureTexture: null
  // The captured band: its size, and the window row it starts at.
  property real captureW: 1280
  property real captureH: 720
  property real captureTop: 0

  onFillColorChanged: canvas.requestPaint()
  onRimColorChanged: canvas.requestPaint()
  onAccentColorChanged: canvas.requestPaint()
  onAccentColor2Changed: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()

  function rgba(c, alpha) {
    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + alpha + ")"
  }

  // Pill path: top edge flush to the screen, concave fillets into the sides,
  // rounded bottom corners.
  function pillPath(ctx, w, h) {
    const f = Math.min(root.fillet, w * 0.2, h * 0.45)
    const r = Math.min(root.bottomRadius, (w - f * 2) * 0.45, h - f)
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
      ctx.reset()
      root.pillPath(ctx, width, height)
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
      void root.x
      void root.y
      const p = root.mapToItem(null, 0, 0)
      return Qt.vector2d(p.x, p.y - root.captureTop)
    }
    property vector2d screenSize: Qt.vector2d(root.captureW, root.captureH)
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
      if (w <= 0 || h <= 0) return
      const f = Math.min(root.fillet, w * 0.2, h * 0.45)
      const r = Math.min(root.bottomRadius, (w - f * 2) * 0.45, h - f)

      ctx.reset()
      root.pillPath(ctx, w, h)

      // Very low-opacity glass tint; Hyprland's blur does the work.
      ctx.fillStyle = root.rgba(root.fillColor, root.fillColor.a)
      ctx.fill()

      // Sides and bottom only; the top edge runs flush to the screen bezel,
      // so it has no border line.
      function edgePath() {
        ctx.beginPath()
        ctx.moveTo(w, 0)
        ctx.arc(w, f, f, -Math.PI / 2, Math.PI, true)
        ctx.lineTo(w - f, h - r)
        ctx.arc(w - f - r, h - r, r, 0, Math.PI / 2, false)
        ctx.lineTo(f + r, h)
        ctx.arc(f + r, h - r, r, Math.PI / 2, Math.PI, false)
        ctx.lineTo(f, f)
        ctx.arc(0, f, f, 0, -Math.PI / 2, true)
      }

      ctx.save()
      ctx.clip()

      // Soft sheen, strongest at the top like light catching the glass.
      const sheen = ctx.createLinearGradient(0, 0, 0, h)
      sheen.addColorStop(0, root.lightTheme ? "rgba(255,255,255,0.20)" : "rgba(255,255,255,0.08)")
      sheen.addColorStop(0.5, "rgba(255,255,255,0.015)")
      sheen.addColorStop(1, "rgba(255,255,255,0.0)")
      ctx.fillStyle = sheen
      ctx.fillRect(0, 0, w, h)

      // Thin edges: a faint darker outer line so the pill separates from busy
      // wallpaper, then a soft light line just inside it. No thick glass band.
      ctx.lineJoin = "round"
      ctx.strokeStyle = root.lightTheme ? "rgba(0,0,0,0.16)" : "rgba(0,0,0,0.22)"
      ctx.lineWidth = 1.2
      edgePath()
      ctx.stroke()
      const edge = ctx.createLinearGradient(0, 0, 0, h)
      edge.addColorStop(0, "rgba(255,255,255,0.22)")
      edge.addColorStop(0.6, "rgba(255,255,255,0.12)")
      edge.addColorStop(1, "rgba(255,255,255,0.08)")
      ctx.strokeStyle = edge
      ctx.lineWidth = 1
      edgePath()
      ctx.stroke()

      // Theme-coloured rim light along the bottom edge: a soft glow rising
      // into the glass and a thin line along the bottom. Both fade out at the
      // rounded ends so the rim reads as light under the pill, not a border.
      const a1 = root.accentColor
      const a2 = root.accentColor2
      const glow = ctx.createLinearGradient(0, h - 9, 0, h - 1)
      glow.addColorStop(0, root.rgba(a1, 0.0))
      glow.addColorStop(0.65, root.rgba(a2, 0.10))
      glow.addColorStop(1, root.rgba(a2, 0.22))
      ctx.fillStyle = glow
      ctx.fillRect(0, h - 9, w, 8)

      const rim = ctx.createLinearGradient(0, 0, w, 0)
      rim.addColorStop(0, root.rgba(a1, 0.0))
      rim.addColorStop(0.16, root.rgba(a1, 0.55))
      rim.addColorStop(0.5, root.rgba(a2, 0.78))
      rim.addColorStop(0.84, root.rgba(a2, 0.55))
      rim.addColorStop(1, root.rgba(a2, 0.0))
      ctx.fillStyle = rim
      ctx.fillRect(0, h - 1.5, w, 1.5)
      ctx.restore()
    }
  }
}
