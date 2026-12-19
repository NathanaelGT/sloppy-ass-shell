import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"

PanelWindow {
  id: root

  property var modelData

  property string panelName: ""
  property string align: "right"
  property int horizontalOffset: 0
  property string vertical: "top"
  property bool attached: true
  property bool concave: true
  property int topMargin: Theme.barThickness
  property int cardWidth: Theme.panelWidth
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
  property bool stemEnabled: false
  property bool stemRight: false
  property var stemPill: null
  property real stemX: stemPill ? stemPill.x : 0
  property real stemWidth: stemPill ? stemPill.width : Theme.capsuleThickness
  property real stemProgress: 0
  readonly property real stemGap: (Theme.barThickness - Theme.capsuleThickness) / 2
  readonly property int stemTop: Math.floor(Theme.barThickness - root.stemGap)
  property bool slideUnlocked: true
  property bool geometrySettled: true
  property color contentColor: "transparent"
  property color contentBorderColor: "transparent"
  property int contentInset: 0
  property int contentOuterPad: contentPad
  property bool closePending: false
  property bool morphingOut: false
  property bool morphingIn: false
  property bool morphOwning: false
  property bool morphOutCard: false
  property var morphFreeze: null
  property real morphOutFrom: 1
  property int morphHandoffFrames: 0
  readonly property int morphDuration: Math.round(300 * Panels.animSlowdown)
  readonly property real morphOutEnd: 0.35
  readonly property real morphInStart: 0.15
  readonly property bool cardDeployed: open && (slideUnlocked || morphingIn || morphOwning) || morphingOut
  readonly property bool growMode: attached && stemEnabled && contentBorderColor.a > 0
  property real growT: growMode && cardDeployed ? 1 : 0
  readonly property real flareSplit: 0.2
  readonly property real growStart: 0.08
  readonly property real flareT: growMode ? Math.min(stemProgress, smoothstep(growT / flareSplit)) : stemProgress
  readonly property real growP: smoothstep((growT - growStart) / (1 - growStart))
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
  readonly property string morphPeer: Panels.morphState.screen !== screenId || panelName === "" ? "" : Panels.morphState.from === panelName ? Panels.morphState.to : Panels.morphState.to === panelName ? Panels.morphState.from : ""
  readonly property bool wellMorph: growMode && stemPill !== null && (morphingOut || morphingIn || morphOwning) && morphPeer !== "" && Panels.pillRect(screenId, morphPeer) !== null
  readonly property real neck: !wellMorph ? (growMode && cardDeployed ? 1 : 0) : morphingOut ? neckFrom * (1 - smoothstep(Panels.morphT / neckZip)) : neckFrom + (1 - neckFrom) * smoothstep((Panels.morphT - (1 - neckZip)) / neckZip)
  readonly property real neckZ: clamp01(neck / neckZip)
  readonly property bool morphWellDrawn: wellMorph && !topDocked && (morphOwning || morphingOut && !Panels.morphReleased)
  readonly property var pillDrainState: growMode && panelName !== "" && stemPill ? (wellMorph ? ({
        level: 0.001,
        alpha: 1 - neck,
        square: neckZ
      }) : ({
        level: (liquidTop - stemPill.y) / stemPill.height,
        alpha: liquidAlpha,
        square: clamp01((liquidTop - stemPill.y) / 2)
      })) : null
  readonly property bool growActive: growMode && growT < 1 && !morphingIn && !morphOwning && !morphingOut
  readonly property real stemFlare: Theme.barThickness / 2
  readonly property real growRoom: Math.min(stemFlare + Theme.rowRadius, liquidDepth)
  readonly property real growX: lerp(stemX - contentOuterPad - (stemRight ? growRoom : 0), cardX, growP)
  readonly property real growW: lerp(stemWidth + contentOuterPad * 2 + growRoom, cardWidth, growP)
  readonly property real growInsetX: (contentOuterPad - Math.min(liquidDepth, contentOuterPad)) * (1 - growP)
  readonly property real liquidReach: liquidDepth + Math.min(liquidDepth, contentOuterPad)
  readonly property real growH: Math.max(cardHeight * growP, Math.min(cardHeight, liquidReach))
  readonly property real growShift: growActive ? growH - cardHeight : 0
  readonly property real wellLeft: (growActive ? growX - cardX : 0) + contentOuterPad
  readonly property real wellRight: (growActive ? growX + growW - cardX : cardWidth) - contentOuterPad
  readonly property real wellBottom: (growActive ? growH : cardHeight) - contentOuterPad
  readonly property real wellAvail: Math.max(0, stemRight ? stemX - cardX - wellLeft : cardX + wellRight - stemX - stemWidth)
  readonly property real wellTopCorner: growMode ? Math.max(0, Math.min(Theme.rowRadius, wellAvail - filletRadius, wellBottom / 2)) : Math.min(Theme.rowRadius, wellAvail)
  readonly property real connectionBottom: wellBottom > 0 ? dockY + wellBottom : stemPill ? Math.max(stemPill.y + stemPill.height, liquidBottom) : 0
  readonly property real connectionBottomCorner: Math.max(dropRadius, Theme.rowRadius)
  readonly property real connectionNearCorner: wellBottom > 0 ? Math.max(0, Math.min(connectionBottomCorner, wellBottom - wellTopCornerY)) : connectionBottomCorner
  readonly property real connectionNear: wellBottom > 0 ? cardX + (stemRight ? wellLeft : wellRight) : stemPill ? (stemRight ? stemPill.x : stemPill.x + stemPill.width) : 0
  readonly property real wellTopCornerY: growActive ? Math.max(wellTopCorner, Math.min(Theme.rowRadius, wellBottom / 2)) : wellTopCorner
  readonly property real flareReach: Math.max(0, Math.min(stemFlare, wellAvail - Math.min(Theme.rowRadius, wellAvail / 2)))
  readonly property real filletRadius: growMode ? Math.min(stemFlare * flareT, flareReach) : Math.min(stemFlare * stemProgress, wellAvail - wellTopCorner)
  readonly property bool morphActive: morphingOut || morphOwning || growActive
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
  readonly property real contentOpacity: morphingIn ? 0 : morphOwning ? clamp01((Panels.morphT - morphInStart) / (1 - morphInStart)) : morphingOut ? morphOutFrom * (1 - clamp01(Panels.morphT / morphOutEnd)) : 1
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
  function flareCurve(near, inset) {
    const s = root.stemRight ? 1 : -1
    const u = root.flareT
    const k = 0.5523
    const flareX = root.flareReach * u
    const flareY = root.stemFlare * u
    return {
      foot: root.dockY + inset * (2 * u - 1),
      footX: near - s * flareX,
      handleX: near - s * flareX * (1 - k),
      sideX: near + s * inset,
      handleY: root.dockY - flareY * (1 - k),
      sideY: root.dockY - flareY
    }
  }
  function connectionPath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const hw = Theme.panelWellBorderWidth / 2
    const s = root.stemRight ? 1 : -1
    const cw = root.stemRight ? 1 : 0
    const arc = (r, x, y, sweep) => ` A ${Math.max(r - hw, 0.01)} ${Math.max(r - hw, 0.01)} 0 0 ${sweep} ${x} ${y}`
    const top = pill.y
    const pillRadius = Math.min(Theme.capsuleRadius, pill.height / 2)
    const near = root.stemRight ? pill.x : pill.x + pill.width
    const far = root.stemRight ? pill.x + pill.width : pill.x
    const flare = root.flareCurve(near, hw)
    let d = `M ${near + s * hw} ${top + pillRadius}`
    d += arc(pillRadius, near + s * pillRadius, top + hw, cw)
    d += ` L ${far - s * pillRadius} ${top + hw}`
    d += arc(pillRadius, far - s * hw, top + pillRadius, cw)
    if (root.wellBottom > 0) {
      const wellTop = root.dockY
      const wellBottom = root.connectionBottom
      const wellNear = root.connectionNear
      const bottomCorner = root.connectionBottomCorner
      const nearCorner = root.connectionNearCorner
      const topCorner = root.wellTopCorner
      const topCornerY = root.wellTopCornerY
      d += ` L ${far - s * hw} ${wellBottom - bottomCorner}`
      d += arc(bottomCorner, far - s * bottomCorner, wellBottom - hw, cw)
      d += ` L ${wellNear + s * nearCorner} ${wellBottom - hw}`
      d += arc(nearCorner, wellNear + s * hw, wellBottom - nearCorner, cw)
      d += ` L ${wellNear + s * hw} ${wellTop + topCornerY}`
      d += topCorner > hw ? ` A ${topCorner - hw} ${Math.max(topCornerY - hw, 0.01)} 0 0 ${cw} ${wellNear + s * topCorner} ${wellTop + hw}` : ` L ${wellNear + s * hw} ${wellTop + hw}`
    } else {
      const bottom = root.connectionBottom
      const bottomCorner = root.connectionBottomCorner
      d += ` L ${far - s * hw} ${bottom - bottomCorner}`
      d += arc(bottomCorner, far - s * bottomCorner, bottom - hw, cw)
      d += ` L ${near + s * bottomCorner} ${bottom - hw}`
      d += arc(bottomCorner, near + s * hw, bottom - bottomCorner, cw)
      const ledge = Math.max(0, Math.min(Theme.rowRadius, bottom - bottomCorner - flare.foot, root.flareReach * root.flareT))
      if (bottom - bottomCorner < flare.foot || ledge <= 0) {
        return d + " Z"
      }
      d += ` L ${near + s * hw} ${flare.foot + ledge}`
      d += ` A ${ledge} ${ledge} 0 0 ${1 - cw} ${near + s * hw - s * ledge} ${flare.foot}`
    }
    d += ` L ${flare.footX} ${flare.foot}`
    d += ` C ${flare.handleX} ${flare.foot} ${flare.sideX} ${flare.handleY} ${flare.sideX} ${flare.sideY}`
    return d + " Z"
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
  function connectionFillPath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const bw = Theme.panelWellBorderWidth
    const s = root.stemRight ? 1 : -1
    const top = pill.y
    const pillRadius = Math.min(Theme.capsuleRadius, pill.height / 2)
    const near = root.stemRight ? pill.x : pill.x + pill.width
    const far = root.stemRight ? pill.x + pill.width : pill.x
    const flare = root.flareCurve(near, 0)
    let d = `M ${near} ${top + pillRadius} L ${near} ${flare.sideY}`
    d += ` C ${near} ${flare.handleY} ${flare.handleX} ${flare.foot} ${flare.footX} ${flare.foot}`
    d += ` L ${far} ${flare.foot}`
    d += ` L ${far} ${top + pillRadius} L ${far - s * bw} ${top + pillRadius}`
    d += ` L ${far - s * bw} ${top + pill.height}`
    d += ` L ${near + s * bw} ${top + pill.height}`
    d += ` L ${near + s * bw} ${top + pillRadius}`
    return d + " Z"
  }
  function contentRisePath() {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const top = root.dockY - root.contentRise
    const near = root.stemRight ? pill.x : pill.x + pill.width
    const far = root.stemRight ? pill.x + pill.width : pill.x
    const flare = root.flareCurve(near, 0)
    let d = `M ${near} ${top} L ${near} ${Math.max(top, flare.sideY)}`
    d += ` C ${near} ${flare.handleY} ${flare.handleX} ${flare.foot} ${flare.footX} ${flare.foot}`
    d += ` L ${far} ${flare.foot} L ${far} ${top}`
    return d + " Z"
  }
  function svgArc(rx, ry, x, y, sweep) {
    return rx > 0.01 && ry > 0.01 ? ` A ${rx} ${ry} 0 0 ${sweep} ${x} ${y}` : ` L ${x} ${y}`
  }
  function wellCornerRadius(rightSide) {
    const center = root.morphX + root.morphW / 2
    let radius = Theme.rowRadius
    for (const name of [root.panelName, root.morphPeer]) {
      const pill = Panels.pillRect(root.screenId, name)
      if (pill && (pill.x + pill.width / 2 > center) === rightSide) {
        radius = Math.min(radius, Theme.rowRadius * (1 - Panels.pillDrain(root.screenId, name).square))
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
  function neckPath(fill) {
    const pill = root.stemPill
    if (!pill) {
      return ""
    }
    const k = 0.5523
    const hw = Theme.panelWellBorderWidth / 2
    const s = root.stemRight ? 1 : -1
    const convex = root.stemRight ? 1 : 0
    const concave = 1 - convex
    const zip = root.neckZ
    const flare = root.smoothstep((root.neck - root.neckZip) / (1 - root.neckZip))
    const pillRadius = Math.max(0, Math.min(Theme.capsuleRadius, pill.height / 2) - hw)
    const nearX = (root.stemRight ? pill.x : pill.x + pill.width) + s * hw
    const farX = (root.stemRight ? pill.x + pill.width : pill.x) - s * hw
    const pillTop = pill.y + hw
    const pillBottom = pill.y + pill.height - hw
    const wellTop = root.dockY + hw
    const gap = wellTop - pillBottom
    const pillCorner = Math.max(0, Math.min(Theme.capsuleRadius, pill.height / 2) * (1 - zip) - hw)
    const wellCorner = Math.max(0, Theme.rowRadius * (1 - zip) - hw)
    const farCorner = Math.max(pillCorner, wellCorner)
    const farInset = farCorner + Math.min(gap / 2, farCorner)
    const bridgeFar = farX - s * farInset
    const topFillet = gap / 2 * (1 - zip)
    const bridgeNear = root.lerp(bridgeFar, nearX + s * (pillCorner + topFillet), zip)
    const flareHeight = root.lerp(gap - topFillet, root.stemFlare + hw, flare)
    const flareTop = wellTop - flareHeight
    const footX = bridgeNear - s * flareHeight
    const coverY = wellTop + hw + 0.5
    let d = fill ? `M ${footX} ${coverY} L ${footX} ${wellTop}` : `M ${footX} ${wellTop}`
    d += ` C ${bridgeNear - s * flareHeight * (1 - k)} ${wellTop} ${bridgeNear} ${flareTop + flareHeight * k} ${bridgeNear} ${flareTop}`
    if (flareTop < pillBottom + topFillet - 0.01) {
      d += fill ? ` L ${nearX} ${pillBottom}` : ""
    } else {
      d += ` L ${bridgeNear} ${pillBottom + topFillet}`
      d += root.svgArc(topFillet, topFillet, bridgeNear - s * topFillet, pillBottom, concave)
      if (!fill) {
        d += ` L ${nearX + s * pillCorner} ${pillBottom}`
        d += root.svgArc(pillCorner, pillCorner, nearX, pillBottom - pillCorner, convex)
      }
    }
    if (fill) {
      d += ` L ${farX - s * pillCorner} ${pillBottom}`
    } else {
      d += ` L ${nearX} ${pillTop + pillRadius}`
      d += root.svgArc(pillRadius, pillRadius, nearX + s * pillRadius, pillTop, convex)
      d += ` L ${farX - s * pillRadius} ${pillTop}`
      d += root.svgArc(pillRadius, pillRadius, farX, pillTop + pillRadius, convex)
      d += ` L ${farX} ${pillBottom - pillCorner}`
      d += root.svgArc(pillCorner, pillCorner, farX - s * pillCorner, pillBottom, convex)
    }
    const topReach = farInset - pillCorner
    const bottomReach = farInset - wellCorner
    d += root.svgArc(topReach, Math.min(topReach, gap / 2), bridgeFar, pillBottom + Math.min(topReach, gap / 2), concave)
    d += ` L ${bridgeFar} ${wellTop - Math.min(bottomReach, gap / 2)}`
    d += root.svgArc(bottomReach, Math.min(bottomReach, gap / 2), farX - s * wellCorner, wellTop, concave)
    return fill ? d + ` L ${farX - s * wellCorner} ${coverY} Z` : d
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
    open = true
    if (Panels.isClosing(root.screenId) && !root.morphingIn) {
      Panels.setClosing(root.screenId, false)
    }
    stemOutAnim.stop()
    stemInAnim.restart()
    root.geometrySettled = false
    geometrySettleTimer.restart()
    geometryHoldTimer.restart()
    root.slideUnlocked = false
    if (root.stemEnabled) {
      stemSlideDelay.restart()
    }
    if (root.shown) {
      root.maybeOpened()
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

  screen: modelData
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
  readonly property bool exitCloseActive: open && dismissOnBackdrop && !root.dragActive
  readonly property bool exitCloseHold: cardHovered || Panels.barHoverScreen === screenId || popupOpen || root.dragActive || (root.scrollDriver ? root.scrollDriver.dragActive : false) || (root.typingActive && root.ownerFocused)
  readonly property bool keepOpen: exitCloseHold || (root.scrollDriver ? root.scrollDriver.animating : false)

  color: "transparent"
  readonly property bool shown: requested || closeDelay.running || morphingOut
  visible: panelName !== "" || shown

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
  exclusiveZone: 0
  aboveWindows: true
  focusable: true

  mask: !root.shown || root.morphingOut || root.morphingIn || root.morphOwning ? emptyMask : !root.dragActive && (root.popupOpen || root.typingActive) ? fullMask : cardMask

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

  WlrLayershell.layer: !shown || surfaceUnmapped ? WlrLayer.Top : morphingOut ? WlrLayer.Overlay : (morphingIn || morphOwning) && !topDocked ? WlrLayer.Top : exclusiveFocus || topDocked ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.keyboardFocus: !root.shown ? WlrKeyboardFocus.None : (root.exclusiveFocus || root.exclusiveKeyboard) && (root.ownerFocused || root.forceKeyboard) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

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

  Behavior on growT {
    enabled: !root.morphingIn && !root.morphingOut && !root.morphOwning && !root.morphedAway
    NumberAnimation {
      duration: 400 * Panels.animSlowdown
      easing.type: Easing.Linear
    }
  }

  onGrowTChanged: if (root.growMode && root.growT <= 0) {
    root.finishClose()
  }

  onPillDrainStateChanged: if (root.pillDrainState) {
    Panels.setPillDrain(root.screenId, root.panelName, root.pillDrainState.level, root.pillDrainState.alpha, root.pillDrainState.square)
  }

  NumberAnimation {
    id: stemInAnim

    target: root
    property: "stemProgress"
    to: 1
    duration: 150 * Panels.animSlowdown
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: stemOutAnim

    target: root
    property: "stemProgress"
    to: 0
    duration: 150 * Panels.animSlowdown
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
      if (!root.open || !root.dismissOnBackdrop) {
        return
      }
      if (Hypr.focusedWorkspaceName === root.workspaceAtOpen) {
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

    interval: Math.round((root.stemEnabled ? 420 : 260) * Panels.animSlowdown)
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

    interval: 40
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
          duration: 220 * Panels.animSlowdown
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
              topLeftRadius: root.stemRight ? root.wellTopCorner : 0
              topRightRadius: root.stemRight ? 0 : root.wellTopCorner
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
              bottomLeftRadius: Math.min(root.stemRight ? root.connectionNearCorner : root.connectionBottomCorner, width / 2, height / 2)
              bottomRightRadius: Math.min(root.stemRight ? root.connectionBottomCorner : root.connectionNearCorner, width / 2, height / 2)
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
    id: stem

    visible: root.stemEnabled && !root.growMode && root.stemProgress > 0 && !root.topDocked
    x: root.stemX
    y: root.stemTop
    width: root.stemWidth
    height: (Theme.barThickness - root.stemTop) * root.stemProgress

    property color fill: root.requested ? Theme.capsuleHover : Theme.capsuleFill

    Behavior on fill {
      ColorAnimation {
        duration: 120
      }
    }

    Rectangle {
      anchors.fill: parent
      color: stem.fill
      antialiasing: true
    }

    InnerFillet {
      x: root.stemRight ? -radius + 1 : stem.width - 1
      y: stem.height - radius
      mirror: !root.stemRight
      radius: root.filletRadius
      color: stem.fill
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

    readonly property real wellNear: root.cardX + (root.stemRight ? root.wellLeft : root.wellRight)
    readonly property real side: root.stemRight ? 1 : -1

    visible: connectionReveal.visible && root.growActive && root.wellTopCorner > Theme.panelWellBorderWidth / 2
    width: root.width
    height: root.height
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Theme.base
      strokeColor: "transparent"

      PathSvg {
        path: `M ${wellCornerPatch.wellNear} ${root.dockY + root.wellTopCornerY} L ${wellCornerPatch.wellNear} ${root.dockY} L ${wellCornerPatch.wellNear + wellCornerPatch.side * root.wellTopCorner} ${root.dockY} A ${root.wellTopCorner} ${root.wellTopCornerY} 0 0 ${root.stemRight ? 0 : 1} ${wellCornerPatch.wellNear} ${root.dockY + root.wellTopCornerY} Z`
      }
    }
  }

  Shape {
    id: dropCorners

    readonly property real far: root.stemPill ? (root.stemRight ? root.stemPill.x + root.stemPill.width : root.stemPill.x) : 0
    readonly property real edgeLeft: Math.min(far, root.connectionNear)
    readonly property real edgeRight: Math.max(far, root.connectionNear)
    readonly property real dropBottom: root.connectionBottom
    readonly property real rLeft: root.stemRight ? root.connectionNearCorner : root.connectionBottomCorner
    readonly property real rRight: root.stemRight ? root.connectionBottomCorner : root.connectionNearCorner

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
    preferredRendererType: Shape.CurveRenderer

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
    preferredRendererType: Shape.CurveRenderer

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
      if (event.key === Qt.Key_Escape && !root.popupOpen && !root.captureEscape) {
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
