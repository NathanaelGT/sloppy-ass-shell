import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"

Item {
  id: root

  property var modelData

  property string panelName: ""
  property string align: "right"
  property bool pillWell: false
  property int horizontalOffset: pillWell && align === "right" ? Math.round(Panels.statusRight(screenId) + contentOuterPad - width + edge) : 0
  property string vertical: "top"
  property bool attached: true
  property bool concave: true
  property int topMargin: Theme.barThickness
  property int cardWidth: Theme.panelWidth + wellWidthBonus
  readonly property int wellWidthBonus: pillWell ? 2 * (contentOuterPad + contentInset - contentPad) : 0
  property int maxCardHeight: (modelData ? modelData.height : 10000) - Theme.barThickness - Math.round(40 * Theme.scale)
  property bool externalRequested: false
  property bool exclusiveFocus: false
  property bool exclusiveKeyboard: false
  property bool forceKeyboard: false
  property bool ownerFocused: false
  property bool typingActive: false
  property bool dismissOnBackdrop: true
  property bool autoFocusKeyCatcher: true
  property var cancelItem: null
  property bool animateCardHeight: false
  property bool animateCardWidth: false
  property bool stemEnabled: pillWell
  property var stemPill: pillWell ? Panels.pillRect(screenId, panelName) : null
  property real stemX: stemPill ? stemPill.x : 0
  property real stemWidth: stemPill ? stemPill.width : Theme.capsuleThickness
  property real stemProgress: 0
  property bool slideUnlocked: true
  property bool geometrySettled: true
  property size settledSize: Qt.size(0, 0)
  property color contentColor: pillWell ? Theme.panelWell : "transparent"
  property color contentBorderColor: pillWell ? Theme.panelWellBorder : "transparent"
  property int contentInset: pillWell ? 18 : 0
  property int contentOuterPad: pillWell ? 8 : contentPad
  property bool closePending: false
  property bool morphingOut: false
  property bool morphingIn: false
  property bool morphOwning: false
  property bool morphOutCard: false
  property var morphFreeze: null
  property real morphOutFrom: 1
  property int morphHandoffFrames: 0
  readonly property int morphDuration: Math.round(200 * Panels.animSlowdown)
  readonly property real morphFadeEnd: 0.7
  readonly property bool cardDeployed: open && (slideUnlocked || morphingIn || morphOwning) || morphingOut
  readonly property bool growMode: attached && stemEnabled && contentBorderColor.a > 0
  property real growT: 0
  readonly property real growTarget: growMode && cardDeployed ? 1 : 0
  readonly property bool growAnimates: !morphingIn && !morphingOut && !morphOwning && !morphedAway
  readonly property int growLeadMs: 16
  readonly property real growReferenceSize: 1400
  readonly property int growDuration: Math.round(Math.max(147, Math.min(267, 267 * Math.sqrt(Math.hypot(cardWidth, cardHeight) / growReferenceSize))) * Panels.animSlowdown)
  readonly property real flareSplit: 0.2
  readonly property real growStart: 0.08
  readonly property real flareT: growMode ? Math.min(stemProgress, smoothstep(growT / flareSplit)) : stemProgress
  readonly property real growP: 1 - Math.pow(1 - clamp01((growT - growStart) / (1 - growStart)), 3)
  readonly property real drainT: Math.pow(growT / 0.4, 1.5)
  readonly property real liquidTop: stemPill ? stemPill.y + (dockY + Theme.barThickness - stemPill.y) * drainT : 0
  readonly property real liquidBottom: stemPill ? liquidTop + stemPill.height : 0
  readonly property real liquidDepth: Math.max(0, liquidBottom - dockY)
  readonly property real liquidAlpha: Math.pow(1 - clamp01(growT / 0.6), 2)
  readonly property real liquidFeather: stemPill ? Theme.panelDrainFeather * stemPill.height : 1
  readonly property real liquidKnee: liquidTop - (1 - liquidAlpha) * liquidFeather
  readonly property real pillSquare: smoothstep(growT / 0.2)
  readonly property real dropRadius: stemPill ? Math.min(Theme.capsuleRadius, stemPill.height / 2) * (1 - pillSquare) : 0
  property bool morphedAway: false
  property real neckFrom: 0
  readonly property real neckZip: 0.6
  readonly property real neckCloseSpan: 0.3
  readonly property real neckOpenStart: 0.05
  readonly property string morphPeer: Panels.morphState.screen !== screenId || panelName === "" ? "" : Panels.morphState.from === panelName ? Panels.morphState.to : Panels.morphState.to === panelName ? Panels.morphState.from : ""
  readonly property bool wellMorph: growMode && stemPill !== null && (morphingOut || morphingIn || morphOwning) && morphPeer !== "" && Panels.pillRect(screenId, morphPeer) !== null
  readonly property real neckCover: stemPill ? clamp01((Math.min(stemPill.x + stemPill.width, morphX + morphW - contentOuterPad) - Math.max(stemPill.x, morphX + contentOuterPad)) / stemPill.width) : 0
  readonly property real neck: !wellMorph ? (growMode && cardDeployed ? 1 : 0) : neckCover * (morphingOut ? neckFrom * (1 - smoothstep(Panels.morphT / neckCloseSpan)) : neckFrom + (1 - neckFrom) * easeOut((Panels.morphT - neckOpenStart) / (1 - neckOpenStart)))
  readonly property real neckZ: clamp01(neck / neckZip)
  readonly property bool morphWellDrawn: wellMorph && !topDocked && (morphOwning || morphingOut && !Panels.morphReleased)
  readonly property var pillDrainState: growMode && panelName !== "" && stemPill ? (wellMorph ? ({
        level: 0.001,
        alpha: 1 - neck,
        square: neckZ,
        flush: flushSide(1) ? 1 : flushSide(-1) ? -1 : 0
      }) : ({
        level: (liquidTop - stemPill.y) / stemPill.height,
        alpha: liquidAlpha,
        square: clamp01((liquidTop - stemPill.y) / 2),
        flush: flushSide(1) ? 1 : flushSide(-1) ? -1 : 0
      })) : null
  readonly property bool growActive: growMode && growT < 1 && !morphingIn && !morphOwning && !morphingOut
  readonly property real stemFlare: Theme.barThickness / 2
  readonly property real growRoom: Math.min(stemFlare + Theme.rowRadius, liquidDepth)
  readonly property real growRoomLeft: flushSide(-1) ? 0 : growRoom
  readonly property real growRoomRight: flushSide(1) ? 0 : growRoom
  readonly property real growX: lerp(stemX - contentOuterPad - growRoomLeft, cardX, growP)
  readonly property real growW: lerp(stemWidth + contentOuterPad * 2 + growRoomLeft + growRoomRight, cardWidth, growP)
  readonly property real growInsetX: (contentOuterPad - Math.min(liquidDepth, contentOuterPad)) * (1 - growP)
  readonly property real liquidReach: liquidDepth + Math.min(liquidDepth, contentOuterPad)
  readonly property real growH: Math.max(cardHeight * growP, Math.min(cardHeight, liquidReach))
  readonly property real growShift: growActive ? growH - cardHeight : 0
  readonly property real wellLeft: (growActive ? growX - cardX : 0) + contentOuterPad
  readonly property real wellRight: (growActive ? growX + growW - cardX : cardWidth) - contentOuterPad
  readonly property real wellBottom: (growActive ? growH : cardHeight) - contentOuterPad
  readonly property real connectionBottom: wellBottom > 0 ? dockY + wellBottom : stemPill ? Math.max(stemPill.y + stemPill.height, liquidBottom) : 0
  readonly property real connectionBottomCorner: Math.max(dropRadius, Theme.rowRadius)
  readonly property bool morphActive: morphingOut || morphOwning || growActive
  readonly property real barEdgeInset: screenId === "eDP-1" ? 0 : Theme.barMargin
  readonly property bool barJoinable: attached && concave && shown && !topDocked && !morphingIn
  readonly property real barGapLeft: barJoinable ? Math.max(0, (morphActive ? morphX : cardX) - barEdgeInset) : Infinity
  readonly property real barGapRight: barJoinable ? Math.max(0, width - barEdgeInset - (morphActive ? morphX + morphW : cardX + cardWidth)) : Infinity
  readonly property real contentRise: growActive && stemPill ? shadowPad : 0
  readonly property bool surfaceShown: !growActive && !morphingIn && !morphOwning && !(morphingOut && (morphOutCard || Panels.morphReleased))
  readonly property var cardRect: ({
      x: cardX,
      y: attached ? dockY : restingY,
      width: cardWidth,
      height: cardHeight,
      concave: attached && concave
    })
  readonly property var morphFromRect: Panels.morphFrom || cardRect
  readonly property var morphToRect: Panels.morphTo || morphFromRect
  readonly property real morphEase: 1 - Math.pow(1 - Panels.morphT, 3)
  readonly property real morphX: growActive ? growX + growInsetX : lerp(morphFromRect.x, morphToRect.x, morphEase)
  readonly property real morphY: growActive ? cardRect.y : lerp(morphFromRect.y, morphToRect.y, morphEase)
  readonly property real morphW: growActive ? growW - growInsetX * 2 : lerp(morphFromRect.width, morphToRect.width, morphEase)
  readonly property real morphH: growActive ? growH : lerp(morphFromRect.height, morphToRect.height, morphEase)
  readonly property real morphFade: smoothstep(Panels.morphT / morphFadeEnd)
  readonly property real contentOpacity: morphingIn ? 0 : morphOwning ? morphFade : morphingOut ? morphOutFrom * (1 - morphFade) : 1
  property SmoothScroll scrollDriver: scrollerScroll
  readonly property alias scrollerItem: scroller
  default property alias cardData: bodyColumn.data
  property alias headerData: headerColumn.data
  property alias overlayData: overlayArea.data
  property alias gutterData: gutterStrip.data

  signal opened
  property bool openedFired: false
  function maybeOpened() {
    if (root.openedFired) {
      return
    }
    root.openedFired = true
    if (root.autoFocusKeyCatcher) {
      keyCatcher.forceActiveFocus()
    }
    root.opened()
  }
  function lerp(from, to, t) {
    return from + (to - from) * t
  }
  function clamp01(value) {
    return Math.max(0, Math.min(1, value))
  }
  function smoothstep(value) {
    const t = root.clamp01(value)
    return t * t * (3 - 2 * t)
  }
  function easeOut(value) {
    const t = root.clamp01(value)
    return 1 - (1 - t) * (1 - t)
  }
  function tryStartMorphIn() {
    if (!root.morphingIn || !root.geometrySettled || !Panels.morphFrom) {
      return
    }
    Panels.morphTo = root.cardRect
    Panels.morphT = 0
    root.morphOwning = true
    root.morphingIn = false
    root.morphHandoffFrames = 2
    morphAnim.restart()
  }
  function stopMorph() {
    morphAnim.stop()
    root.morphingOut = false
    root.morphOwning = false
    root.morphOutCard = false
  }
  function beginMorphOut() {
    root.morphedAway = true
    root.morphOutCard = root.morphFreeze !== null
    Panels.morphFrom = root.morphFreeze || root.cardRect
    root.morphFreeze = null
    root.morphingOut = true
    root.openedFired = false
    open = false
    root.ownerFocused = false
    root.closePending = false
    root.slideUnlocked = true
    if (root.attached) {
      Panels.setClosing(root.screenId, true)
    }
    stemSlideDelay.stop()
    if (root.stemEnabled) {
      stemOutAnim.restart()
    }
    Panels.closeCleared(root.panelName, root.screenId)
  }
  function flushSide(side) {
    const pill = root.stemPill
    if (!pill) {
      return false
    }
    const pillEdge = side < 0 ? pill.x : pill.x + pill.width
    const wellEdge = side < 0 ? root.cardX + root.contentOuterPad : root.cardX + root.cardWidth - root.contentOuterPad
    return Math.abs(pillEdge - wellEdge) < 1.5
  }
  function pillEdge(side) {
    const pill = root.stemPill
    return pill ? (side < 0 ? pill.x : pill.x + pill.width) : 0
  }
  function sideAvail(side) {
    return Math.max(0, side < 0 ? root.stemX - root.cardX - root.wellLeft : root.cardX + root.wellRight - root.stemX - root.stemWidth)
  }
  function sideFlareReach(side) {
    const avail = root.sideAvail(side)
    return Math.max(0, Math.min(root.stemFlare, avail - Math.min(Theme.rowRadius, avail / 2)))
  }
  function sideTopCorner(side) {
    if (root.flushSide(side)) {
      return 0
    }
    const fillet = Math.min(root.stemFlare * root.flareT, root.sideFlareReach(side))
    return Math.max(0, Math.min(Theme.rowRadius, root.sideAvail(side) - fillet, root.wellBottom / 2))
  }
  function sideTopCornerY(side) {
    const corner = root.sideTopCorner(side)
    return root.growActive ? Math.max(corner, Math.min(Theme.rowRadius, root.wellBottom / 2)) : corner
  }
  function sideBottomCorner(side) {
    const corner = root.connectionBottomCorner
    return root.flushSide(side) || root.wellBottom <= 0 ? corner : Math.max(0, Math.min(corner, root.wellBottom - root.sideTopCornerY(side)))
  }
  function sideWellEdge(side) {
    return root.flushSide(side) || root.wellBottom <= 0 ? root.pillEdge(side) : root.cardX + (side < 0 ? root.wellLeft : root.wellRight)
  }
  function flareCurve(side, inset) {
    const near = root.pillEdge(side)
    const u = root.flareT
    const k = 0.5523
    const flareX = root.sideFlareReach(side) * u
    const flareY = root.stemFlare * u
    return {
      foot: root.dockY + inset * (2 * u - 1),
      footX: near + side * flareX,
      handleX: near + side * flareX * (1 - k),
      sideX: near - side * inset,
      handleY: root.dockY - flareY * (1 - k),
      sideY: root.dockY - flareY
    }
  }
  function emitSegments(segments) {
    let d = ""
    for (const segment of segments) {
      if (segment.c === "L") {
        d += ` L ${segment.p[0]} ${segment.p[1]}`
      } else if (segment.c === "A") {
        d += root.svgArc(segment.rx, segment.ry, segment.p[0], segment.p[1], segment.sweep)
      } else {
        d += ` C ${segment.c1[0]} ${segment.c1[1]} ${segment.c2[0]} ${segment.c2[1]} ${segment.p[0]} ${segment.p[1]}`
      }
    }
    return d
  }
  function reverseChain(chain) {
    const points = [chain.start].concat(chain.segments.map(segment => segment.p))
    const segments = []
    for (let i = chain.segments.length - 1; i >= 0; i--) {
      const segment = chain.segments[i]
      if (segment.c === "L") {
        segments.push({
          c: "L",
          p: points[i]
        })
      } else if (segment.c === "A") {
        segments.push({
          c: "A",
          rx: segment.rx,
          ry: segment.ry,
          sweep: 1 - segment.sweep,
          p: points[i]
        })
      } else {
        segments.push({
          c: "C",
          c1: segment.c2,
          c2: segment.c1,
          p: points[i]
        })
      }
    }
    return {
      start: points[points.length - 1],
      segments: segments
    }
  }
  function pillTopPath(inset, radius) {
    const pill = root.stemPill
    const arc = Math.max(radius - inset, 0)
    let d = root.svgArc(arc, arc, pill.x + radius, pill.y + inset, 1)
    d += ` L ${pill.x + pill.width - radius} ${pill.y + inset}`
    return d + root.svgArc(arc, arc, pill.x + pill.width - inset, pill.y + radius, 1)
  }
  function connectionSide(side) {
    const pill = root.stemPill
    const hw = Theme.panelWellBorderWidth / 2
    const inward = -side
    const sweep = value => side < 0 ? value : 1 - value
    const pillRadius = Math.min(Theme.capsuleRadius, pill.height / 2)
    const pillX = root.pillEdge(side) + inward * hw
    const bottom = root.connectionBottom
    const flare = root.flareCurve(side, hw)
    const flareSegments = [
      {
        c: "L",
        p: [flare.footX, flare.foot]
      },
      {
        c: "C",
        c1: [flare.handleX, flare.foot],
        c2: [flare.sideX, flare.handleY],
        p: [flare.sideX, flare.sideY]
      }
    ]
    const segments = []
    let start
    if (root.wellBottom > 0) {
      const edge = root.sideWellEdge(side)
      const edgeX = edge + inward * hw
      const corner = root.sideBottomCorner(side)
      start = [edge + inward * corner, bottom - hw]
      segments.push({
        c: "A",
        rx: corner - hw,
        ry: corner - hw,
        sweep: sweep(1),
        p: [edgeX, bottom - corner]
      })
      if (!root.flushSide(side)) {
        const topCorner = root.sideTopCorner(side)
        const topCornerY = root.sideTopCornerY(side)
        segments.push({
          c: "L",
          p: [edgeX, root.dockY + topCornerY]
        })
        segments.push(topCorner > hw ? {
          c: "A",
          rx: topCorner - hw,
          ry: Math.max(topCornerY - hw, 0.01),
          sweep: sweep(1),
          p: [edge + inward * topCorner, root.dockY + hw]
        } : {
          c: "L",
          p: [edgeX, root.dockY + hw]
        })
        segments.push(...flareSegments)
      }
    } else {
      const corner = root.connectionBottomCorner
      start = [root.pillEdge(side) + inward * corner, bottom - hw]
      segments.push({
        c: "A",
        rx: corner - hw,
        ry: corner - hw,
        sweep: sweep(1),
        p: [pillX, bottom - corner]
      })
      const ledge = Math.max(0, Math.min(Theme.rowRadius, bottom - corner - flare.foot, root.sideFlareReach(side) * root.flareT))
      if (!root.flushSide(side) && bottom - corner >= flare.foot && ledge > 0) {
        segments.push({
          c: "L",
          p: [pillX, flare.foot + ledge]
        })
        segments.push({
          c: "A",
          rx: ledge,
          ry: ledge,
          sweep: sweep(0),
          p: [pillX - inward * ledge, flare.foot]
        })
        segments.push(...flareSegments)
      }
    }
    segments.push({
      c: "L",
      p: [pillX, pill.y + pillRadius]
    })
    return {
      start: start,
      segments: segments
    }
  }
  function connectionPath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const hw = Theme.panelWellBorderWidth / 2
    const left = root.connectionSide(-1)
    const right = root.reverseChain(root.connectionSide(1))
    let d = `M ${left.start[0]} ${left.start[1]}` + root.emitSegments(left.segments)
    d += root.pillTopPath(hw, Math.min(Theme.capsuleRadius, pill.height / 2))
    return d + root.emitSegments(right.segments) + " Z"
  }
  function liquidStopY(slab, pointY) {
    return Math.max(slab.slabTop, Math.min(slab.slabTop + slab.height, pointY))
  }
  function liquidStop(slab, pointY) {
    return (liquidStopY(slab, pointY) - slab.slabTop) / Math.max(1, slab.height)
  }
  function liquidShade(slab, pointY) {
    const drop = root.stemPill ? root.stemPill.color : root.contentColor
    const reach = clamp01((liquidStopY(slab, pointY) - root.liquidTop + root.liquidFeather) / root.liquidFeather)
    return Qt.tint(root.contentColor, Qt.rgba(drop.r, drop.g, drop.b, drop.a * Math.min(root.liquidAlpha, reach)))
  }
  function flareDescent(top) {
    const pill = root.stemPill
    const left = pill.x
    const right = pill.x + pill.width
    const leftFlare = root.flareCurve(-1, 0)
    const rightFlare = root.flareCurve(1, 0)
    let d = ""
    if (root.flushSide(-1)) {
      d += ` L ${left} ${leftFlare.foot}`
    } else {
      d += ` L ${left} ${Math.max(top, leftFlare.sideY)} C ${left} ${leftFlare.handleY} ${leftFlare.handleX} ${leftFlare.foot} ${leftFlare.footX} ${leftFlare.foot}`
    }
    if (root.flushSide(1)) {
      d += ` L ${right} ${rightFlare.foot}`
    } else {
      d += ` L ${rightFlare.footX} ${rightFlare.foot} C ${rightFlare.handleX} ${rightFlare.foot} ${right} ${rightFlare.handleY} ${right} ${Math.max(top, rightFlare.sideY)}`
    }
    return d
  }
  function connectionFillPath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const bw = Theme.panelWellBorderWidth
    const top = pill.y + Math.min(Theme.capsuleRadius, pill.height / 2)
    const left = pill.x
    const right = pill.x + pill.width
    let d = `M ${left} ${top}` + root.flareDescent(top)
    d += ` L ${right} ${top} L ${right - bw} ${top} L ${right - bw} ${pill.y + pill.height}`
    d += ` L ${left + bw} ${pill.y + pill.height} L ${left + bw} ${top}`
    return d + " Z"
  }
  function contentRisePath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const top = root.dockY - root.contentRise
    return `M ${pill.x} ${top}` + root.flareDescent(top) + ` L ${pill.x + pill.width} ${top} Z`
  }
  function wellCornerPatchPath() {
    let d = ""
    for (const side of [-1, 1]) {
      const corner = root.sideTopCorner(side)
      if (root.flushSide(side) || corner <= Theme.panelWellBorderWidth / 2) {
        continue
      }
      const cornerY = root.sideTopCornerY(side)
      const edge = root.cardX + (side < 0 ? root.wellLeft : root.wellRight)
      d += `M ${edge} ${root.dockY + cornerY} L ${edge} ${root.dockY} L ${edge - side * corner} ${root.dockY} A ${corner} ${cornerY} 0 0 ${side < 0 ? 0 : 1} ${edge} ${root.dockY + cornerY} Z `
    }
    return d
  }
  function svgArc(rx, ry, x, y, sweep) {
    return rx > 0.01 && ry > 0.01 ? ` A ${rx} ${ry} 0 0 ${sweep} ${x} ${y}` : ` L ${x} ${y}`
  }
  function wellCornerRadius(rightSide) {
    let radius = Theme.rowRadius
    for (const name of [root.panelName, root.morphPeer]) {
      const drain = Panels.pillDrain(root.screenId, name)
      if (drain.flush === (rightSide ? 1 : -1)) {
        radius = Math.min(radius, Theme.rowRadius * (1 - drain.square))
      }
    }
    return radius
  }
  function flushWellEdge(rightSide, edge) {
    for (const name of [root.panelName, root.morphPeer]) {
      const pill = Panels.pillRect(root.screenId, name)
      const pillEdge = pill ? (rightSide ? pill.x + pill.width : pill.x) : edge
      if (Math.abs(pillEdge - edge) < 1) {
        return pillEdge
      }
    }
    return edge
  }
  function morphWellPath() {
    const hw = Theme.panelWellBorderWidth / 2
    const left = root.flushWellEdge(false, root.morphX + root.contentOuterPad) + hw
    const right = root.flushWellEdge(true, root.morphX + root.morphW - root.contentOuterPad) - hw
    const top = root.morphY + hw
    const bottom = root.morphY + root.morphH - root.contentOuterPad - hw
    const topLeft = Math.max(0, root.wellCornerRadius(false) - hw)
    const topRight = Math.max(0, root.wellCornerRadius(true) - hw)
    const low = Math.max(0, Theme.rowRadius - hw)
    let d = `M ${left} ${top + topLeft}`
    d += root.svgArc(topLeft, topLeft, left + topLeft, top, 1)
    d += ` L ${right - topRight} ${top}`
    d += root.svgArc(topRight, topRight, right, top + topRight, 1)
    d += ` L ${right} ${bottom - low}`
    d += root.svgArc(low, low, right - low, bottom, 1)
    d += ` L ${left + low} ${bottom}`
    d += root.svgArc(low, low, left, bottom - low, 1)
    return d + " Z"
  }
  function neckFarInset() {
    const pill = root.stemPill
    const hw = Theme.panelWellBorderWidth / 2
    const gap = root.dockY - pill.y - pill.height + Theme.panelWellBorderWidth
    const pillCorner = Math.max(0, Math.min(Theme.capsuleRadius, pill.height / 2) * (1 - root.neckZ) - hw)
    const wellCorner = Math.max(0, Theme.rowRadius * (1 - root.neckZ) - hw)
    const farCorner = Math.max(pillCorner, wellCorner)
    return {
      pillCorner: pillCorner,
      wellCorner: wellCorner,
      inset: farCorner + Math.min(gap / 2, farCorner),
      gap: gap
    }
  }
  function neckSide(side, fill) {
    const pill = root.stemPill
    const k = 0.5523
    const hw = Theme.panelWellBorderWidth / 2
    const inward = -side
    const sweep = value => side < 0 ? value : 1 - value
    const far = root.neckFarInset()
    const pillRadius = Math.min(Theme.capsuleRadius, pill.height / 2)
    const edgeX = root.pillEdge(side) + inward * hw
    const pillBottom = pill.y + pill.height - hw
    const wellTop = root.dockY + hw
    const gap = far.gap
    const segments = []
    const pillCornerSegments = fill ? [] : [
      {
        c: "A",
        rx: far.pillCorner,
        ry: far.pillCorner,
        sweep: sweep(1),
        p: [edgeX, pillBottom - far.pillCorner]
      },
      {
        c: "L",
        p: [edgeX, pill.y + pillRadius]
      }
    ]
    if (root.flushSide(side)) {
      const bridge = edgeX + inward * far.inset
      const topReach = far.inset - far.pillCorner
      const bottomReach = far.inset - far.wellCorner
      segments.push({
        c: "A",
        rx: bottomReach,
        ry: Math.min(bottomReach, gap / 2),
        sweep: sweep(0),
        p: [bridge, wellTop - Math.min(bottomReach, gap / 2)]
      })
      segments.push({
        c: "L",
        p: [bridge, pillBottom + Math.min(topReach, gap / 2)]
      })
      segments.push({
        c: "A",
        rx: topReach,
        ry: Math.min(topReach, gap / 2),
        sweep: sweep(0),
        p: [edgeX + inward * far.pillCorner, pillBottom]
      })
      segments.push(...pillCornerSegments)
      return {
        start: [edgeX + inward * far.wellCorner, wellTop],
        segments: segments
      }
    }
    const flare = root.smoothstep((root.neck - root.neckZip) / (1 - root.neckZip))
    const topFillet = gap / 2 * (1 - root.neckZ)
    const anchor = root.flushSide(-side) ? root.pillEdge(-side) + side * (hw + far.inset) : pill.x + pill.width / 2
    const bridge = root.lerp(anchor, edgeX + inward * (far.pillCorner + topFillet), root.neckZ)
    const flareHeight = root.lerp(gap - topFillet, root.stemFlare + hw, flare)
    const flareTop = wellTop - flareHeight
    segments.push({
      c: "C",
      c1: [bridge + side * flareHeight * (1 - k), wellTop],
      c2: [bridge, flareTop + flareHeight * k],
      p: [bridge, flareTop]
    })
    if (flareTop < pillBottom + topFillet - 0.01) {
      segments.push({
        c: "L",
        p: fill ? [edgeX, pillBottom] : [edgeX, pill.y + pillRadius]
      })
    } else {
      segments.push({
        c: "L",
        p: [bridge, pillBottom + topFillet]
      })
      segments.push({
        c: "A",
        rx: topFillet,
        ry: topFillet,
        sweep: sweep(0),
        p: [bridge - inward * topFillet, pillBottom]
      })
      if (!fill) {
        segments.push({
          c: "L",
          p: [edgeX + inward * far.pillCorner, pillBottom]
        })
        segments.push(...pillCornerSegments)
      }
    }
    return {
      start: [bridge + side * flareHeight, wellTop],
      segments: segments
    }
  }
  function neckPath(fill) {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const hw = Theme.panelWellBorderWidth / 2
    const coverY = root.dockY + Theme.panelWellBorderWidth + 0.5
    const left = root.neckSide(-1, fill)
    const rightChain = root.neckSide(1, fill)
    const right = root.reverseChain(rightChain)
    let d = fill ? `M ${left.start[0]} ${coverY} L ${left.start[0]} ${left.start[1]}` : `M ${left.start[0]} ${left.start[1]}`
    d += root.emitSegments(left.segments)
    d += fill ? ` L ${right.start[0]} ${right.start[1]}` : root.pillTopPath(hw, Math.min(Theme.capsuleRadius, pill.height / 2))
    d += root.emitSegments(right.segments)
    return fill ? d + ` L ${rightChain.start[0]} ${coverY} Z` : d
  }
  function finishClose() {
    if (!root.closePending || !root.attached) {
      return
    }
    root.closePending = false
    Panels.closeCleared(root.panelName, root.screenId)
    if (root.stemEnabled) {
      stemOutAnim.restart()
    }
  }
  function beginOpen() {
    root.morphedAway = false
    closeDelay.stop()
    root.stopMorph()
    root.morphingIn = root.panelName !== "" && Panels.morphState.to === root.panelName && Panels.morphState.screen === root.screenId
    root.ownerFocused = Hypr.focusedScreenName === root.screenId
    root.slideUnlocked = false
    open = true
    if (Panels.isClosing(root.screenId) && !root.morphingIn) {
      Panels.setClosing(root.screenId, false)
    }
    stemOutAnim.stop()
    stemInAnim.restart()
    root.geometrySettled = false
    geometrySettleTimer.restart()
    geometryHoldTimer.restart()
    if (root.stemEnabled) {
      stemSlideDelay.restart()
    }
    if (root.shown) {
      root.maybeOpened()
    }
    if (root.cardWidth === root.settledSize.width && root.cardHeight === root.settledSize.height) {
      geometrySettleTimer.stop()
      geometryHoldTimer.stop()
      root.geometrySettled = true
    }
    root.tryStartMorphIn()
  }
  function tryUnlockSlide() {
    if (!root.geometrySettled) {
      return
    }
    if (root.stemEnabled && stemSlideDelay.running) {
      return
    }
    root.slideUnlocked = true
  }
  Component.onCompleted: {
    root.trackedScreenId = root.screenId
    if (requested) {
      beginOpen()
    }
  }
  signal scrolled
  signal keyPressed(var event)
  signal keyReleased(var event)
  signal cancelRequested
  signal contentClicked(var globalPos)

  property var host: Panels.hostFor(screenId)
  parent: host ? host.contentItem : null
  anchors.fill: parent
  z: morphingOut ? 2 : requested ? 1 : 0
  readonly property string screenId: modelData ? modelData.name : ""
  readonly property int edge: screenId === "eDP-1" ? Theme.cardRadius : Theme.barMargin + (attached ? Theme.menuRightInset : 0)
  readonly property bool requested: panelName === "" ? externalRequested : (Panels.panel === panelName && Panels.screenName === screenId)
  property string trackedScreenId: ""
  property bool surfaceUnmapped: true

  onScreenIdChanged: {
    const previous = root.trackedScreenId
    root.trackedScreenId = root.screenId
    root.surfaceUnmapped = true
    if (root.panelName === "" || previous === "" || previous === root.screenId) {
      return
    }
    Panels.closeCleared(root.panelName, previous)
    if (root.attached) {
      Panels.setClosing(previous, false)
    }
  }

  property bool open: false
  property string windowAtOpen: ""
  property string workspaceAtOpen: ""
  property bool exitCloseArmed: false
  property bool cardHovered: false
  property bool popupOpen: false
  property bool captureEscape: false
  property bool dragActive: false
  property bool dragClosePending: false
  readonly property bool exitCloseActive: open && dismissOnBackdrop && !root.dragActive
  readonly property bool exitCloseHold: cardHovered || Panels.barHoverScreen === screenId || popupOpen || root.dragActive || (root.scrollDriver ? root.scrollDriver.dragActive : false) || (root.typingActive && root.ownerFocused)
  readonly property bool keepOpen: exitCloseHold || (root.scrollDriver ? root.scrollDriver.animating : false)

  readonly property bool shown: requested || closeDelay.running || morphingOut
  visible: panelName !== "" || shown

  readonly property Region hostMask: !root.shown || root.morphingOut || root.morphingIn || root.morphOwning ? emptyMask : !root.dragActive && (root.popupOpen || root.typingActive) ? fullMask : cardMask

  Region {
    id: emptyMask
  }

  Region {
    id: cardMask

    readonly property real cardTop: clipFrame.y + visual.y + root.shadowPad

    x: root.cardX - root.cornerRadius
    y: Math.max(clipFrame.y, cardTop)
    width: root.cardWidth + root.cornerRadius * 2
    height: Math.max(0, cardTop + root.cardHeight - y)
    radius: root.cornerRadius
  }

  Region {
    id: fullMask

    x: 0
    y: 0
    width: root.width
    height: root.height
  }

  readonly property int hostLayer: !shown || surfaceUnmapped ? WlrLayer.Top : morphingOut ? WlrLayer.Overlay : (morphingIn || morphOwning) && !topDocked ? WlrLayer.Top : exclusiveFocus || topDocked ? WlrLayer.Overlay : WlrLayer.Top
  readonly property int hostKeyboardFocus: !root.shown ? WlrKeyboardFocus.None : (root.exclusiveFocus || root.exclusiveKeyboard) && (root.ownerFocused || root.forceKeyboard) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

  readonly property int shadowPad: Theme.shadowPad
  readonly property int contentPad: Math.round(14 * Theme.scale)
  readonly property bool topDocked: attached && Hypr.fullscreen(screenId)
  readonly property int dockY: topDocked ? 0 : Theme.barThickness
  readonly property int cornerRadius: attached ? Math.min(Theme.cardRadius, edge) : Theme.cardRadius
  readonly property int headerHeight: headerColumn.implicitHeight
  property int fixedCardHeight: 0
  property int cardHeight: fixedCardHeight > 0 ? Math.min(fixedCardHeight, maxCardHeight) : Math.min(bodyColumn.implicitHeight + (root.headerHeight > 0 ? root.headerHeight + Theme.gap : 0) + contentPad + contentOuterPad + contentInset, maxCardHeight)

  Behavior on cardHeight {
    enabled: root.animateCardHeight && root.geometrySettled
    NumberAnimation {
      duration: 220
      easing.type: Easing.OutCubic
    }
  }

  Behavior on cardWidth {
    enabled: root.animateCardWidth && root.geometrySettled
    NumberAnimation {
      duration: 220
      easing.type: Easing.OutCubic
    }
  }

  onGrowTargetChanged: root.syncGrow()

  function syncGrow() {
    growAnim.stop()
    if (root.growAnimates) {
      const opening = root.growTarget === 1 && root.growT === 0
      const lead = opening ? root.growLeadMs / root.growDuration : 0
      if (opening) {
        root.growT = lead
      }
      growAnim.to = root.growTarget
      growAnim.duration = Math.round(root.growDuration * (1 - lead))
      growAnim.restart()
    } else {
      root.growT = root.growTarget
    }
  }

  NumberAnimation {
    id: growAnim

    target: root
    property: "growT"
    easing.type: Easing.Linear
  }

  onGrowTChanged: if (root.growMode && root.growT <= 0) {
    root.finishClose()
  }

  onBarGapLeftChanged: root.publishBarJoin()
  onBarGapRightChanged: root.publishBarJoin()

  function publishBarJoin() {
    if (root.panelName !== "") {
      Panels.setBarJoin(root.panelName, root.screenId, root.barGapLeft, root.barGapRight)
    }
  }

  onPillDrainStateChanged: if (root.pillDrainState) {
    Panels.setPillDrain(root.screenId, root.panelName, root.pillDrainState)
  }

  NumberAnimation {
    id: stemInAnim

    target: root
    property: "stemProgress"
    to: 1
    duration: 100 * Panels.animSlowdown
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: stemOutAnim

    target: root
    property: "stemProgress"
    to: 0
    duration: 100 * Panels.animSlowdown
    easing.type: Easing.OutCubic
  }
  readonly property int cardX: align === "center" ? Math.round((width - cardWidth) / 2) + horizontalOffset : align === "left" ? edge + horizontalOffset : width - cardWidth - edge + horizontalOffset
  readonly property int restingY: vertical === "center" ? Math.round(((modelData ? modelData.height : 0) - cardHeight) / 2) : topMargin
  readonly property int contentWidth: cardWidth - contentOuterPad * 2
  readonly property int contentInnerWidth: contentWidth - contentInset * 2
  readonly property real contentHeight: bodyColumn.implicitHeight
  readonly property real viewportHeight: scroller.height
  readonly property real viewportY: scroller.y
  readonly property real scrollY: scroller.contentY

  function ensureVisible(y, height, margin) {
    scrollerScroll.snap()
    const viewH = scroller.height
    const maxY = Math.max(0, scroller.contentHeight - viewH)
    const pad = margin === undefined ? Math.round(8 * Theme.scale) : margin
    let target = scroller.contentY
    if (y - pad < target) {
      target = y - pad
    } else if (y + height + pad > target + viewH) {
      target = y + height + pad - viewH
    }
    scroller.contentY = Math.max(0, Math.min(maxY, target))
  }

  function ensureVisibleItem(item, margin) {
    const p = item.mapToItem(scroller.contentItem, 0, 0)
    ensureVisible(p.y, item.height, margin)
  }

  function scrollToTop() {
    scrollerScroll.snap()
    scroller.contentY = 0
  }

  function focusKeyCatcher() {
    keyCatcher.forceActiveFocus()
  }

  function disarmExitClose() {
    exitTimer.stop()
    root.exitCloseArmed = false
  }

  function hitCancelTarget(lx, ly) {
    const target = root.cancelItem
    if (!target) {
      return false
    }
    const point = target.mapToItem(contentClip, 0, 0)
    return point && lx >= point.x && lx <= point.x + target.width && ly >= point.y && ly <= point.y + target.height
  }

  function targetPressAt(lx, ly) {
    const target = root.cancelItem
    if (!target) {
      return
    }
    const point = target.mapToItem(contentClip, 0, 0)
    if (point) {
      target.testPressAt(lx - point.x, ly - point.y)
    }
  }

  function testDispatch(x, y) {
    if (!root.cancelItem) {
      return "idle"
    }
    const origin = contentClip.mapToItem(null, 0, 0)
    if (root.hitCancelTarget(x - origin.x, y - origin.y)) {
      root.targetPressAt(x - origin.x, y - origin.y)
      return "passthrough"
    }
    root.cancelRequested()
    return "cancelled"
  }

  function testRect() {
    const point = visual.mapToItem(null, 0, 0)
    if (!point) {
      return null
    }
    return {
      x: point.x,
      y: point.y,
      width: visual.width,
      height: visual.height
    }
  }

  onRequestedChanged: {
    if (requested) {
      beginOpen()
    } else if (root.panelName !== "" && Panels.morphState.from === root.panelName && Panels.morphState.screen === root.screenId) {
      root.beginMorphOut()
    } else {
      root.openedFired = false
      open = false
      root.ownerFocused = false
      if (root.attached && root.panelName !== "") {
        Panels.setClosing(root.screenId, true)
      }
      closeDelay.restart()
      if (!root.slideUnlocked) {
        root.slideUnlocked = true
        stemSlideDelay.stop()
        if (root.stemEnabled) {
          stemOutAnim.restart()
          root.closePending = false
          Panels.closeCleared(root.panelName, root.screenId)
        }
      }
    }
  }

  onOpenChanged: {
    root.dragClosePending = false
    root.closePending = !root.open
    if (root.panelName !== "") {
      if (root.open) {
        TestDriver.register(root.panelName, root.screenId, root)
      } else {
        TestDriver.unregister(root.panelName, root.screenId)
      }
    }
    if (root.open) {
      root.windowAtOpen = Hypr.activeWindowAddress
      root.workspaceAtOpen = Hypr.focusedWorkspaceName
    }
    if (!root.open) {
      root.exitCloseArmed = false
      root.cardHovered = false
      exitTimer.stop()
    }
  }

  onDragActiveChanged: if (!root.dragActive && root.dragClosePending) {
    root.dragClosePending = false
    if (root.open && root.dismissOnBackdrop && Hypr.focusedWorkspaceName !== root.workspaceAtOpen) {
      Panels.close()
    }
  }

  Connections {
    target: Panels

    function onMorphStateChanged() {
      root.neckFrom = root.neck
      root.morphHandoffFrames = 0
      root.morphingIn = false
      root.morphOutFrom = root.contentOpacity
      root.morphFreeze = root.morphOwning && Panels.morphState.from === root.panelName ? {
        x: root.morphX,
        y: root.morphY,
        width: root.morphW,
        height: root.morphH,
        concave: root.cardRect.concave
      } : null
      root.stopMorph()
    }

    function onMorphTChanged() {
      if (root.morphingOut && Panels.morphT >= 1) {
        root.stopMorph()
      }
    }

    function onMorphFromChanged() {
      root.tryStartMorphIn()
    }
  }

  Connections {
    target: root.host

    function onVisibleChanged() {
      if (root.host.visible) {
        root.surfaceUnmapped = true
      }
    }
  }

  Connections {
    target: keyCatcher.Window.window
    enabled: root.surfaceUnmapped

    function onFrameSwapped() {
      root.surfaceUnmapped = false
    }
  }

  Connections {
    target: keyCatcher.Window.window
    enabled: root.morphHandoffFrames > 0

    function onFrameSwapped() {
      root.morphHandoffFrames = root.morphHandoffFrames - 1
      if (root.morphHandoffFrames === 0) {
        Panels.morphReleased = true
      }
    }
  }

  NumberAnimation {
    id: morphAnim

    target: Panels
    property: "morphT"
    from: 0
    to: 1
    duration: root.morphDuration
    onFinished: {
      root.morphOwning = false
      if (root.attached && Panels.isClosing(root.screenId)) {
        Panels.setClosing(root.screenId, false)
      }
    }
  }

  onExitCloseHoldChanged: if (root.exitCloseHold) {
    root.exitCloseArmed = true
  }

  onKeepOpenChanged: {
    if (root.keepOpen) {
      exitTimer.stop()
    } else if (root.exitCloseArmed && root.exitCloseActive) {
      exitTimer.restart()
    }
  }

  Connections {
    target: Hypr

    function onActiveWindowAddressChanged() {
      if (!root.open || !root.dismissOnBackdrop || root.dragActive) {
        return
      }
      if (Hypr.activeWindowAddress === root.windowAtOpen) {
        return
      }
      Panels.close()
    }

    function onFocusedWorkspaceNameChanged() {
      if (!root.open || !root.dismissOnBackdrop || root.dragActive) {
        root.dragClosePending = root.open && root.dismissOnBackdrop && root.dragActive && Hypr.focusedWorkspaceName !== root.workspaceAtOpen
        return
      }
      if (Hypr.focusedWorkspaceName === root.workspaceAtOpen) {
        root.dragClosePending = false
        return
      }
      Panels.close()
    }
  }

  Timer {
    id: cardResizeGrace

    interval: 120
  }

  Timer {
    id: exitTimer

    interval: 180
    running: false
    onTriggered: if (root.exitCloseActive && !root.keepOpen && !root.dragActive) {
      Panels.close()
    }
  }

  onShownChanged: {
    if (root.shown) {
      root.maybeOpened()
    } else if (root.scrollDriver) {
      root.scrollDriver.snap()
      root.scrollDriver.dragActive = false
      root.scrollDriver.hintOpacity = 0
      root.scrollDriver.lastFraction = 0
    }
  }

  Timer {
    id: closeDelay

    interval: root.stemEnabled ? root.growDuration + Math.round(20 * Panels.animSlowdown) : Math.round(173 * Panels.animSlowdown)
    running: false
    onTriggered: if (Panels.isClosing(root.screenId)) {
      Panels.setClosing(root.screenId, false)
    }
  }

  Timer {
    id: stemSlideDelay

    interval: root.growMode ? 0 : 70
    running: false
    onTriggered: root.tryUnlockSlide()
  }

  Timer {
    id: geometrySettleTimer

    interval: 16
    running: false
    onTriggered: {
      root.geometrySettled = true
      root.tryUnlockSlide()
    }
  }

  Timer {
    id: geometryHoldTimer

    interval: 500
    running: false
    onTriggered: {
      root.geometrySettled = true
      root.tryUnlockSlide()
    }
  }

  onCardHeightChanged: {
    cardResizeGrace.restart()
    if (root.open && !root.geometrySettled) {
      geometrySettleTimer.restart()
    }
  }

  onCardWidthChanged: if (root.open && !root.geometrySettled) {
    geometrySettleTimer.restart()
  }

  onCardRectChanged: if (root.morphOwning) {
    Panels.morphTo = root.cardRect
  }

  onGeometrySettledChanged: {
    if (root.geometrySettled) {
      root.settledSize = Qt.size(root.cardWidth, root.cardHeight)
    }
    root.tryUnlockSlide()
    root.tryStartMorphIn()
  }

  MouseArea {
    id: backdrop

    anchors.fill: parent
    onClicked: if (root.dismissOnBackdrop && !root.popupOpen) {
      Panels.close()
    }
    onWheel: event => {
      if (root.open && !root.popupOpen && root.scrollDriver) {
        root.scrollDriver.wheel(event)
      }
      event.accepted = true
    }
  }

  Item {
    id: clipFrame

    x: 0
    y: root.attached ? root.dockY : 0
    width: root.width
    height: root.attached ? root.height - root.dockY : root.height
    clip: root.attached && !root.growActive
    visible: root.shown

    Item {
      id: concaveLead

      readonly property real slideFrac: visual.height > root.shadowPad ? Math.max(0, Math.min(1, (visual.y + visual.height) / (visual.height - root.shadowPad))) : 1
      readonly property real reveal: Math.max(0, Math.min(1, (slideFrac - 0.1) / 0.25))

      x: root.cardX - root.cornerRadius
      y: 0
      width: root.cardWidth + root.cornerRadius * 2
      height: root.cornerRadius
      clip: true
      visible: root.attached && root.concave && root.cornerRadius > 0 && reveal > 0 && root.surfaceShown && !root.growActive
      opacity: reveal
      layer.enabled: true
      layer.samples: 4

      BarSurface {
        surfaceColor: Theme.base
        edgeMargin: root.cornerRadius
        cornerRadius: root.cornerRadius
        leftCornerMax: root.barGapLeft / 2
        rightCornerMax: root.barGapRight / 2
        barWidth: root.cardWidth
        barHeight: root.cardHeight
        width: parent.width
        height: root.cardHeight
      }
    }

    Item {
      id: morphCard

      readonly property var fromRect: root.growActive ? root.cardRect : root.morphFromRect
      readonly property var toRect: root.morphingOut && !root.growActive ? root.morphToRect : root.cardRect
      readonly property real boxLeft: Math.min(fromRect.x, toRect.x) - root.shadowPad - root.cornerRadius
      readonly property real boxTop: Math.min(fromRect.y, toRect.y) - clipFrame.y - (root.growActive ? 0 : root.shadowPad)
      readonly property real boxRight: Math.max(fromRect.x + fromRect.width, toRect.x + toRect.width) + root.shadowPad + root.cornerRadius
      readonly property real boxBottom: Math.max(fromRect.y + fromRect.height, toRect.y + toRect.height) - clipFrame.y + root.shadowPad

      visible: root.growActive && root.growH > 0 || root.morphOwning || root.morphingIn || (root.morphingOut && root.morphOutCard && !Panels.morphReleased)
      opacity: root.morphingIn ? 0.001 : 1
      x: boxLeft
      y: boxTop
      width: boxRight - boxLeft
      height: boxBottom - boxTop
      layer.enabled: true
      layer.samples: 4

      Item {
        id: morphShape

        anchors.fill: parent
        visible: false

        BarSurface {
          x: root.morphX - root.cornerRadius - morphCard.x
          y: root.morphY - clipFrame.y - morphCard.y
          width: root.morphW + root.cornerRadius * 2
          height: root.morphH
          surfaceColor: Theme.base
          edgeMargin: root.cornerRadius
          cornerRadius: !(root.growActive ? root.cardRect : root.morphToRect).concave ? 0 : root.growActive ? Math.min(root.cornerRadius * root.growP * root.growP, root.morphH / 2) : root.cornerRadius
          bottomRadius: root.growActive ? Math.min(root.cornerRadius, root.morphH / 2) : root.cornerRadius
          leftCornerMax: root.barGapLeft / 2
          rightCornerMax: root.barGapRight / 2
          barWidth: root.morphW
          barHeight: root.morphH
        }
      }

      PanelShadow {
        shadowSource: morphShape
      }

      Rectangle {
        visible: root.wellMorph
        x: root.morphX + root.contentOuterPad - morphCard.x
        y: root.morphY - clipFrame.y - morphCard.y
        width: Math.max(0, root.morphW - root.contentOuterPad * 2)
        height: Math.max(0, root.morphH - root.contentOuterPad)
        radius: Theme.rowRadius
        topLeftRadius: root.wellCornerRadius(false)
        topRightRadius: root.wellCornerRadius(true)
        color: root.contentColor
        antialiasing: true
      }
    }

    Item {
      id: visual

      x: root.cardX - root.shadowPad
      y: root.cardDeployed || root.growMode && root.shown ? (root.attached ? -root.shadowPad : root.restingY - root.shadowPad) : -height
      width: root.cardWidth + root.shadowPad * 2
      height: root.cardHeight + root.shadowPad * 2
      layer.enabled: true
      layer.samples: 4

      onYChanged: if (visual.y <= -visual.height + 0.5) {
        root.finishClose()
      }

      Behavior on y {
        enabled: (!root.open || root.slideUnlocked) && !root.morphingIn && !root.morphingOut && !root.morphOwning
        NumberAnimation {
          duration: 147 * Panels.animSlowdown
          easing.type: Easing.OutCubic
        }
      }

      HoverHandler {
        onHoveredChanged: {
          if (!hovered && cardResizeGrace.running) {
            root.exitCloseArmed = false
          }
          root.cardHovered = hovered
        }
      }

      BarSurface {
        id: concaveSurface

        x: root.shadowPad - root.cornerRadius
        y: root.shadowPad
        width: root.cardWidth + root.cornerRadius * 2
        height: root.cardHeight
        surfaceColor: Theme.base
        edgeMargin: root.cornerRadius
        cornerRadius: root.cornerRadius
        leftCornerMax: root.barGapLeft / 2
        rightCornerMax: root.barGapRight / 2
        barWidth: root.cardWidth
        barHeight: root.cardHeight
        visible: false
      }

      Rectangle {
        id: roundedSurface

        x: root.shadowPad
        y: root.shadowPad
        width: root.cardWidth
        height: root.cardHeight
        radius: root.cornerRadius
        topLeftRadius: root.attached ? 0 : root.cornerRadius
        topRightRadius: root.attached ? 0 : root.cornerRadius
        color: Theme.base
        antialiasing: true
        visible: false
      }

      PanelShadow {
        visible: root.surfaceShown
        shadowSource: root.attached && root.concave ? concaveSurface : roundedSurface
      }

      MouseArea {
        anchors.fill: parent
        onClicked: if (root.dismissOnBackdrop && !root.popupOpen) {
          Panels.close()
        }
      }

      Item {
        id: contentFrame

        readonly property real visualTop: clipFrame.y + visual.y
        readonly property real growInset: root.growActive ? root.contentOuterPad : 0
        readonly property real clipLeft: root.growActive ? Math.max(0, root.cardX + root.wellLeft - visual.x) : root.morphActive ? Math.max(0, root.morphX - visual.x) : 0
        readonly property real clipTop: root.morphActive ? Math.max(0, root.morphY - root.contentRise - visualTop) : 0
        readonly property real dockLocal: root.dockY - visualTop - clipTop
        readonly property real clipRight: root.growActive ? Math.min(visual.width, root.cardX + root.wellRight - visual.x) : root.morphActive ? Math.min(visual.width, root.morphX + root.morphW - visual.x) : visual.width
        readonly property real clipBottom: root.morphActive ? Math.min(visual.height, root.morphY + root.morphH - growInset - visualTop) : visual.height

        x: clipLeft
        y: clipTop
        width: Math.max(0, clipRight - clipLeft)
        height: Math.max(0, clipBottom - clipTop)
        clip: root.morphActive
        opacity: root.contentOpacity
        layer.enabled: root.contentRise > 0
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: contentRiseMask
          maskSpreadAtMin: 1
          maskThresholdMin: 0.5
        }

        Item {
          id: contentSource

          x: -contentFrame.x
          y: -contentFrame.y
          width: visual.width
          height: visual.height

          Item {
            id: contentClip

            x: root.shadowPad
            y: root.shadowPad
            width: root.cardWidth
            height: root.cardHeight
            clip: true
            transform: Translate {
              y: root.growShift
            }

            Rectangle {
              visible: root.contentColor.a > 0 && !(root.wellMorph && !root.surfaceShown)
              x: root.wellLeft
              y: -root.growShift
              width: Math.max(0, root.wellRight - root.wellLeft)
              height: Math.max(0, root.wellBottom)
              radius: Theme.rowRadius
              topLeftRadius: root.growMode ? root.sideTopCorner(-1) : radius
              topRightRadius: root.growMode ? root.sideTopCorner(1) : radius
              color: root.contentColor
              antialiasing: true
            }

            Rectangle {
              id: liquid

              readonly property real slabTop: Math.max(root.liquidTop - root.liquidFeather, root.dockY)

              visible: root.growMode && root.stemPill !== null && root.liquidAlpha > 0 && root.liquidDepth > 0 && !root.topDocked
              x: root.wellLeft
              y: slabTop - root.dockY - root.growShift
              width: Math.max(1, root.wellRight - root.wellLeft)
              height: Math.max(1, Math.max(root.dockY + root.wellBottom, root.liquidBottom) - slabTop)
              bottomLeftRadius: Math.min(root.sideBottomCorner(-1), width / 2, height / 2)
              bottomRightRadius: Math.min(root.sideBottomCorner(1), width / 2, height / 2)
              antialiasing: true
              gradient: Gradient {
                GradientStop {
                  position: 0
                  color: root.liquidShade(liquid, liquid.slabTop)
                }
                GradientStop {
                  position: root.liquidStop(liquid, root.liquidKnee)
                  color: root.liquidShade(liquid, root.liquidKnee)
                }
                GradientStop {
                  position: root.liquidStop(liquid, root.liquidTop)
                  color: root.liquidShade(liquid, root.liquidTop)
                }
                GradientStop {
                  position: 1
                  color: root.liquidShade(liquid, liquid.slabTop + liquid.height)
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              onWheel: event => {
                if (root.open && !root.popupOpen && root.scrollDriver) {
                  root.scrollDriver.wheel(event)
                }
                event.accepted = true
              }
            }

            MouseArea {
              anchors.fill: parent
              onPressed: mouse => {
                root.contentClicked(mapToItem(null, mouse.x, mouse.y))
                mouse.accepted = false
              }
            }

            Flickable {
              id: scroller

              anchors.left: contentClip.left
              anchors.right: contentClip.right
              anchors.bottom: contentClip.bottom
              anchors.leftMargin: root.contentOuterPad + root.contentInset
              anchors.rightMargin: root.contentOuterPad + root.contentInset
              anchors.bottomMargin: root.contentOuterPad + root.contentInset
              anchors.top: headerArea.visible ? headerArea.bottom : contentClip.top
              anchors.topMargin: headerArea.visible ? Theme.gap : root.contentPad
              contentWidth: width
              contentHeight: bodyColumn.implicitHeight
              flickableDirection: Flickable.VerticalFlick
              boundsBehavior: Flickable.StopAtBounds
              interactive: false
              clip: true
              layer.enabled: true
              layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: scrollerMask
              }
              onContentYChanged: root.scrolled()

              Column {
                id: bodyColumn

                width: scroller.width
                spacing: Theme.gap
              }
            }

            MouseArea {
              id: topShield

              anchors.left: contentClip.left
              anchors.right: contentClip.right
              anchors.top: contentClip.top
              anchors.bottom: scroller.top
              visible: !root.popupOpen
              onPressed: mouse => root.contentClicked(mapToItem(null, mouse.x, mouse.y))
              onClicked: if (root.dismissOnBackdrop && !root.popupOpen) {
                Panels.close()
              }
              onWheel: event => {
                if (root.open && !root.popupOpen && root.scrollDriver) {
                  root.scrollDriver.wheel(event)
                }
                event.accepted = true
              }
            }

            MouseArea {
              id: bottomShield

              anchors.left: contentClip.left
              anchors.right: contentClip.right
              anchors.top: scroller.bottom
              anchors.bottom: contentClip.bottom
              visible: !root.popupOpen
              onPressed: mouse => root.contentClicked(mapToItem(null, mouse.x, mouse.y))
              onClicked: if (root.dismissOnBackdrop && !root.popupOpen) {
                Panels.close()
              }
              onWheel: event => {
                if (root.open && !root.popupOpen && root.scrollDriver) {
                  root.scrollDriver.wheel(event)
                }
                event.accepted = true
              }
            }

            Item {
              id: headerArea

              anchors.top: contentClip.top
              anchors.left: contentClip.left
              anchors.right: contentClip.right
              anchors.topMargin: root.contentPad
              anchors.leftMargin: root.contentOuterPad + root.contentInset
              anchors.rightMargin: root.contentOuterPad + root.contentInset
              height: root.headerHeight
              visible: root.headerHeight > 0
              clip: true

              Column {
                id: headerColumn

                width: parent.width
                spacing: Theme.gap
              }
            }

            TopCutCorners {
              visible: root.contentColor.a > 0 && root.scrollY > 0
              x: scroller.x
              y: scroller.y
              width: scroller.width
              color: root.contentColor
              z: 100
            }

            Item {
              id: scrollerMask

              x: scroller.x
              y: scroller.y
              width: scroller.width
              height: scroller.height
              visible: false
              layer.enabled: true

              Rectangle {
                anchors.fill: parent
                radius: Theme.rowRadius
                color: "white"
                antialiasing: true
              }
            }

            SmoothScroll {
              id: scrollerScroll

              target: scroller
              anchors.fill: scroller
            }

            Item {
              id: overlayArea

              anchors.fill: parent
              z: 10
            }

            MouseArea {
              anchors.fill: parent
              visible: root.cancelItem !== null && root.cancelItem !== undefined
              hoverEnabled: true
              propagateComposedEvents: true
              cursorShape: containsMouse && root.hitCancelTarget(mouseX, mouseY) ? Qt.IBeamCursor : Qt.ArrowCursor
              onPressed: mouse => {
                if (root.hitCancelTarget(mouse.x, mouse.y)) {
                  mouse.accepted = false
                }
              }
              onClicked: mouse => {
                if (root.hitCancelTarget(mouse.x, mouse.y)) {
                  mouse.accepted = false
                  return
                }
                root.cancelRequested()
              }
            }
          }

          Item {
            id: gutterStrip

            x: root.shadowPad + root.cardWidth - Math.max(Theme.scrollThumbStrip, root.contentOuterPad + root.contentInset)
            y: root.shadowPad
            width: Theme.scrollThumbStrip
            height: root.cardHeight
            transform: Translate {
              y: root.growShift
            }

            ScrollGutter {
              track: scrollerScroll

              y: scroller.y
              height: scroller.height
            }
          }
        }
      }
    }
  }

  Item {
    id: connectionReveal

    z: -1

    readonly property bool clipped: root.liquidBottom < root.dockY + Theme.panelWellBorderWidth

    visible: root.growMode && !root.wellMorph && root.stemPill !== null && root.liquidTop > root.stemPill.y && !root.topDocked
    width: root.width
    height: clipped ? Math.max(1, root.liquidBottom) : root.height
    layer.enabled: clipped
    layer.samples: 4

    Shape {
      id: connectionFill

      width: root.width
      height: root.height
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
          id: connectionShade

          readonly property real slabTop: root.liquidTop - root.liquidFeather
          readonly property real height: Math.max(1, root.liquidKnee - slabTop)

          x1: 0
          y1: slabTop
          x2: 0
          y2: slabTop + height

          GradientStop {
            position: 0
            color: root.liquidShade(connectionShade, connectionShade.slabTop)
          }
          GradientStop {
            position: 1
            color: root.liquidShade(connectionShade, connectionShade.slabTop + connectionShade.height)
          }
        }

        PathSvg {
          path: root.connectionFillPath()
        }
      }
    }
  }

  Rectangle {
    id: liquidGap

    z: -1

    readonly property real slabTop: root.stemPill ? Math.max(root.liquidTop - root.liquidFeather, root.stemPill.y + root.stemPill.height) : 0

    visible: root.growMode && !root.wellMorph && root.stemPill !== null && root.liquidAlpha > 0 && root.liquidTop > root.stemPill.y && height > 0 && !root.topDocked
    x: root.stemPill ? root.stemPill.x : 0
    y: slabTop
    width: root.stemPill ? root.stemPill.width : 0
    height: Math.max(0, Math.min(root.dockY, root.liquidBottom) - slabTop)
    antialiasing: true
    gradient: Gradient {
      GradientStop {
        position: 0
        color: root.liquidShade(liquidGap, liquidGap.slabTop)
      }
      GradientStop {
        position: root.liquidStop(liquidGap, root.liquidKnee)
        color: root.liquidShade(liquidGap, root.liquidKnee)
      }
      GradientStop {
        position: root.liquidStop(liquidGap, root.liquidTop)
        color: root.liquidShade(liquidGap, root.liquidTop)
      }
      GradientStop {
        position: 1
        color: root.liquidShade(liquidGap, liquidGap.slabTop + liquidGap.height)
      }
    }
  }

  Shape {
    id: wellCornerPatch

    visible: connectionReveal.visible && root.growActive
    width: root.width
    height: root.height
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Theme.base
      strokeColor: "transparent"

      PathSvg {
        path: root.wellCornerPatchPath()
      }
    }
  }

  Shape {
    id: dropCorners

    readonly property real edgeLeft: root.sideWellEdge(-1)
    readonly property real edgeRight: root.sideWellEdge(1)
    readonly property real dropBottom: root.connectionBottom
    readonly property real rLeft: root.sideBottomCorner(-1)
    readonly property real rRight: root.sideBottomCorner(1)

    visible: connectionReveal.visible && root.growActive
    width: root.width
    height: root.height
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Theme.base
      strokeColor: "transparent"

      PathSvg {
        path: `M ${dropCorners.edgeLeft - 1} ${dropCorners.dropBottom - dropCorners.rLeft} L ${dropCorners.edgeLeft} ${dropCorners.dropBottom - dropCorners.rLeft} A ${dropCorners.rLeft} ${dropCorners.rLeft} 0 0 0 ${dropCorners.edgeLeft + dropCorners.rLeft} ${dropCorners.dropBottom} L ${dropCorners.edgeLeft + dropCorners.rLeft} ${dropCorners.dropBottom + 1} L ${dropCorners.edgeLeft - 1} ${dropCorners.dropBottom + 1} Z M ${dropCorners.edgeRight + 1} ${dropCorners.dropBottom - dropCorners.rRight} L ${dropCorners.edgeRight} ${dropCorners.dropBottom - dropCorners.rRight} A ${dropCorners.rRight} ${dropCorners.rRight} 0 0 1 ${dropCorners.edgeRight - dropCorners.rRight} ${dropCorners.dropBottom} L ${dropCorners.edgeRight - dropCorners.rRight} ${dropCorners.dropBottom + 1} L ${dropCorners.edgeRight + 1} ${dropCorners.dropBottom + 1} Z`
      }
    }
  }

  Shape {
    id: connectionOutline

    visible: connectionReveal.visible
    opacity: root.contentOpacity * (1 - root.liquidAlpha)
    width: root.width
    height: root.height
    layer.enabled: visible
    layer.samples: 4

    ShapePath {
      fillColor: "transparent"
      strokeColor: root.contentBorderColor
      strokeWidth: Theme.panelWellBorderWidth

      PathSvg {
        path: root.connectionPath()
      }
    }
  }

  Shape {
    id: morphWellOutline

    visible: root.morphWellDrawn
    width: root.width
    height: root.height
    layer.enabled: visible
    layer.samples: 4

    ShapePath {
      fillColor: "transparent"
      strokeColor: root.contentBorderColor
      strokeWidth: Theme.panelWellBorderWidth

      PathSvg {
        path: root.morphWellPath()
      }
    }
  }

  Shape {
    id: neckShape

    visible: root.wellMorph && root.neck > 0.001 && !root.topDocked
    opacity: root.smoothstep(root.neck / 0.35)
    width: root.width
    height: root.height
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: "transparent"
      fillGradient: LinearGradient {
        x1: 0
        y1: root.stemPill ? root.stemPill.y + root.stemPill.height : 0
        x2: 0
        y2: root.dockY
        GradientStop {
          position: 0
          color: root.stemPill ? Qt.tint(root.stemPill.color, Qt.rgba(root.contentColor.r, root.contentColor.g, root.contentColor.b, root.contentColor.a * root.neck)) : root.contentColor
        }
        GradientStop {
          position: 1
          color: root.contentColor
        }
      }

      PathSvg {
        path: neckShape.visible ? root.neckPath(true) : ""
      }
    }

    ShapePath {
      fillColor: "transparent"
      strokeColor: root.contentBorderColor
      strokeWidth: Theme.panelWellBorderWidth

      PathSvg {
        path: neckShape.visible ? root.neckPath(false) : ""
      }
    }
  }

  Item {
    id: contentRiseMask

    visible: false
    width: contentFrame.width
    height: contentFrame.height
    layer.enabled: root.contentRise > 0

    Shape {
      x: -visual.x - contentFrame.x
      y: -contentFrame.visualTop - contentFrame.clipTop
      width: root.width
      height: root.height
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
          x1: 0
          y1: root.dockY - root.contentRise
          x2: 0
          y2: root.dockY
          GradientStop {
            position: 0
            color: "transparent"
          }
          GradientStop {
            position: 1
            color: "white"
          }
        }

        PathSvg {
          path: root.contentRisePath()
        }
      }
    }

    Rectangle {
      y: Math.max(0, contentFrame.dockLocal)
      width: parent.width
      height: Math.max(0, parent.height - y)
      color: "white"
    }
  }

  Item {
    id: keyCatcher

    anchors.fill: parent
    focus: root.autoFocusKeyCatcher
    Keys.onPressed: event => {
      if (event.key === Qt.Key_Escape && event.isAutoRepeat) {
        event.accepted = true
      } else if (event.key === Qt.Key_Escape && !root.popupOpen && !root.captureEscape) {
        Panels.close()
        event.accepted = true
      } else if (event.key === Qt.Key_Escape && (root.popupOpen || root.captureEscape)) {
        root.keyPressed(event)
        if (!event.accepted) {
          Panels.close()
          event.accepted = true
        }
      } else {
        root.keyPressed(event)
      }
    }
    Keys.onReleased: event => root.keyReleased(event)
  }
}
