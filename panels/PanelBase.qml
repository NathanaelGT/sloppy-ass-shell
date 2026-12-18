import QtQuick
import QtQuick.Effects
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
  property real stemX: 0
  property real stemProgress: 0
  readonly property real stemGap: (Theme.barThickness - Theme.capsuleThickness) / 2
  readonly property int stemTop: Math.floor(Theme.barThickness - root.stemGap)
  property bool slideUnlocked: true
  property bool geometrySettled: true
  property color contentColor: "transparent"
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
  readonly property int morphDuration: 300
  readonly property real morphOutEnd: 0.35
  readonly property real morphInStart: 0.15
  readonly property bool morphActive: morphingOut || morphOwning
  readonly property bool surfaceShown: !morphingIn && !morphOwning && !(morphingOut && (morphOutCard || Panels.morphReleased))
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
  readonly property real morphX: lerp(morphFromRect.x, morphToRect.x, morphEase)
  readonly property real morphY: lerp(morphFromRect.y, morphToRect.y, morphEase)
  readonly property real morphW: lerp(morphFromRect.width, morphToRect.width, morphEase)
  readonly property real morphH: lerp(morphFromRect.height, morphToRect.height, morphEase)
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
  function beginOpen() {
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

  NumberAnimation {
    id: stemInAnim

    target: root
    property: "stemProgress"
    to: 1
    duration: 150
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: stemOutAnim

    target: root
    property: "stemProgress"
    to: 0
    duration: 150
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

    interval: root.stemEnabled ? 420 : 260
    running: false
    onTriggered: if (Panels.isClosing(root.screenId)) {
      Panels.setClosing(root.screenId, false)
    }
  }

  Timer {
    id: stemSlideDelay

    interval: 70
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
    clip: root.attached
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
      visible: root.attached && root.concave && root.cornerRadius > 0 && reveal > 0 && root.surfaceShown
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

      readonly property var fromRect: root.morphFromRect
      readonly property var toRect: root.morphingOut ? root.morphToRect : root.cardRect
      readonly property real boxLeft: Math.min(fromRect.x, toRect.x) - root.shadowPad - root.cornerRadius
      readonly property real boxTop: Math.min(fromRect.y, toRect.y) - clipFrame.y - root.shadowPad
      readonly property real boxRight: Math.max(fromRect.x + fromRect.width, toRect.x + toRect.width) + root.shadowPad + root.cornerRadius
      readonly property real boxBottom: Math.max(fromRect.y + fromRect.height, toRect.y + toRect.height) - clipFrame.y + root.shadowPad

      visible: root.morphOwning || root.morphingIn || (root.morphingOut && root.morphOutCard && !Panels.morphReleased)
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
          cornerRadius: root.morphToRect.concave ? root.cornerRadius : 0
          bottomRadius: root.cornerRadius
          barWidth: root.morphW
          barHeight: root.morphH
        }
      }

      PanelShadow {
        shadowSource: morphShape
      }
    }

    Item {
      id: visual

      x: root.cardX - root.shadowPad
      y: root.open && (root.slideUnlocked || root.morphingIn || root.morphOwning) || root.morphingOut ? (root.attached ? -root.shadowPad : root.restingY - root.shadowPad) : -height
      width: root.cardWidth + root.shadowPad * 2
      height: root.cardHeight + root.shadowPad * 2
      layer.enabled: true
      layer.samples: 4

      onYChanged: {
        if (!root.closePending || !root.attached) {
          return
        }
        if (visual.y > -visual.height + 0.5) {
          return
        }
        root.closePending = false
        Panels.closeCleared(root.panelName, root.screenId)
        if (root.stemEnabled) {
          stemOutAnim.restart()
        }
      }

      Behavior on y {
        enabled: (!root.open || root.slideUnlocked) && !root.morphingIn && !root.morphingOut && !root.morphOwning
        NumberAnimation {
          duration: 220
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
        readonly property real clipLeft: root.morphActive ? Math.max(0, root.morphX - visual.x) : 0
        readonly property real clipTop: root.morphActive ? Math.max(0, root.morphY - visualTop) : 0
        readonly property real clipRight: root.morphActive ? Math.min(visual.width, root.morphX + root.morphW - visual.x) : visual.width
        readonly property real clipBottom: root.morphActive ? Math.min(visual.height, root.morphY + root.morphH - visualTop) : visual.height

        x: clipLeft
        y: clipTop
        width: Math.max(0, clipRight - clipLeft)
        height: Math.max(0, clipBottom - clipTop)
        clip: root.morphActive
        opacity: root.contentOpacity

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

            Rectangle {
              visible: root.contentColor.a > 0
              x: root.contentOuterPad
              y: 0
              width: root.contentWidth
              height: Math.max(0, root.cardHeight - root.contentOuterPad)
              radius: Theme.rowRadius
              topLeftRadius: root.stemRight ? Theme.rowRadius : 0
              topRightRadius: root.stemRight ? 0 : Theme.rowRadius
              color: root.contentColor
              antialiasing: true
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

    visible: root.stemEnabled && root.stemProgress > 0 && !root.topDocked
    x: root.stemX
    y: root.stemTop
    width: Theme.capsuleThickness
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
      radius: Theme.barThickness / 2 * root.stemProgress
      color: stem.fill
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
