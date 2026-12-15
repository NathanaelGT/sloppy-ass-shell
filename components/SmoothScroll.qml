import QtQuick
import "../theme"

Item {
  id: root

  property Flickable target: null
  property int step: Math.round(60 * Theme.scale)
  property int hideDelay: 800
  property real hintOpacity: 0
  property real pendingPx: 0
  property real animTarget: 0
  property real vel: 0
  property int glideDir: 0
  property real lastWheelMs: 0
  property bool dragActive: false
  readonly property bool animating: stepAnim.running || glideAnim.running || jumpAnim.running || jumpFracAnim.running || reboundAnim.running
  property int dragIndex: -1
  property real jumpFraction: 0
  property bool jumpArmed: false
  property real lastFraction: 0
  property var snapStops: []
  property real snapSlack: 0
  property int snapRows: 2
  property real pendingRows: 0

  readonly property real maxScroll: target ? Math.max(0, target.contentHeight - target.height) : 0
  readonly property real visibleFrac: target && target.contentHeight > 0 ? Math.min(1, target.height / target.contentHeight) : 1
  readonly property bool listTarget: target !== null && target.positionViewAtIndex !== undefined
  property real listFraction: 0
  readonly property real scrollFraction: root.listTarget ? root.listFraction : (root.maxScroll > 0 ? Math.max(0, Math.min(1, target.contentY / root.maxScroll)) : 0)
  readonly property real thumbHeight: Math.max(Math.round(28 * Theme.scale), root.height * root.visibleFrac)
  readonly property real thumbTravel: Math.max(0, root.height - root.thumbHeight)
  readonly property real thumbY: root.thumbTravel * root.scrollFraction
  readonly property var restStops: {
    const out = []
    for (let i = 0; i < root.snapStops.length; i++) {
      if (root.snapStops[i] <= root.maxScroll + 0.5) {
        out.push(root.snapStops[i])
      }
    }
    if (out.length > 0 && out[out.length - 1] < root.maxScroll - root.snapSlack - 0.5) {
      out.push(root.maxScroll)
    }
    return out
  }

  function snapping() {
    return root.restStops.length > 0
  }

  function stopIndex(y) {
    const stops = root.restStops
    let best = 0
    for (let i = 1; i < stops.length; i++) {
      if (Math.abs(stops[i] - y) < Math.abs(stops[best] - y)) {
        best = i
      }
    }
    return best
  }

  function nearestStop(y) {
    return root.restStops[root.stopIndex(y)]
  }

  function settleToStop() {
    const t = root.target
    if (!t || !root.snapping() || stepAnim.running || glideAnim.running) {
      return
    }
    const at = root.nearestStop(Math.max(0, Math.min(root.maxScroll, t.contentY)))
    if (Math.abs(at - t.contentY) < 0.5) {
      return
    }
    reboundAnim.stop()
    root.animTarget = at
    stepAnim.to = at
    stepAnim.restart()
  }

  function bump() {
    root.hintOpacity = 1
    fadeTimer.restart()
  }

  function overClamp(raw, base) {
    if (root.listTarget && raw < 0) {
      return 0
    }
    const depth = Math.min(Theme.scrollOvershootCap, Math.abs(root.vel) * Theme.scrollOvershootVelMs)
    let lo = -depth
    let hi = root.maxScroll + depth
    if (base <= 0) {
      lo = 0
    } else if (raw < 0) {
      lo = -Math.min(depth, base)
    }
    if (base >= root.maxScroll) {
      hi = root.maxScroll
    } else if (raw > root.maxScroll) {
      hi = root.maxScroll + Math.min(depth, root.maxScroll - base)
    }
    return Math.max(lo, Math.min(hi, raw))
  }

  function stepRunning() {
    return stepAnim.running
  }

  function animRunning() {
    return root.animating
  }

  function startRebound(pos) {
    reboundAnim.to = Math.max(0, Math.min(root.maxScroll, pos))
    reboundAnim.restart()
  }

  function chainStopped() {
    healBounds()
  }

  function healBounds() {
    const t = root.target
    if (!t || root.dragActive) {
      return
    }
    if (t.contentY < 0 || t.contentY > root.maxScroll) {
      if (!stepAnim.running && !glideAnim.running && !jumpAnim.running && !reboundAnim.running && !jumpFracAnim.running) {
        startRebound(t.contentY)
      }
      return
    }
    if (!reboundAnim.running && t.positionViewAtIndex !== undefined && (t.contentY <= 0 || t.contentY >= root.maxScroll)) {
      t.forceLayout()
      const first = t.contentY <= 0 ? t.itemAtIndex(0) : null
      if (first && Math.abs(first.y) > 1 && t.resetLayout !== undefined) {
        t.resetLayout()
      }
    }
  }

  function isNotchEvent(event) {
    const a = event.angleDelta.y
    const p = event.pixelDelta.y
    return event.phase === 0 && a !== 0 && a % 120 === 0 && Math.abs(p) * 8 === Math.abs(a)
  }

  function wheel(event) {
    const t = root.target
    if (!t || root.maxScroll <= 0) {
      return
    }
    root.jumpArmed = false
    jumpFracAnim.stop()
    endSeek.stop()
    if (isNotchEvent(event)) {
      root.notch(event.angleDelta.y)
      return
    }
    if (event.pixelDelta.y !== 0) {
      root.pendingPx = 0
      reboundAnim.stop()
      stepAnim.stop()
      glideAnim.stop()
      jumpAnim.stop()
      const before = t.contentY
      const applied = root.overClamp(before - event.pixelDelta.y, before)
      t.contentY = applied
      root.trackVelocity(applied - before)
      if (applied < 0 || applied > root.maxScroll) {
        root.startRebound(applied)
      }
      root.bump()
      return
    }
    root.notch(event.angleDelta.y)
  }

  function trackVelocity(movePx) {
    if (movePx === 0) {
      return
    }
    const now = Date.now()
    const dt = root.lastWheelMs > 0 ? Math.min(now - root.lastWheelMs, Theme.scrollVelocityWindowMs) : Theme.scrollVelocityWindowMs
    root.lastWheelMs = now
    const dir = movePx > 0 ? 1 : -1
    if (dir !== root.glideDir) {
      root.vel = 0
      root.glideDir = dir
    }
    const instV = Math.abs(movePx) / Math.max(dt, 1)
    root.vel += (instV - root.vel) * Theme.scrollVelocityBlend
    glideArm.restart()
  }

  function startGlide() {
    root.lastWheelMs = 0
    const t = root.target
    if (!t || root.maxScroll <= 0 || root.vel < Theme.scrollGlideMinVelocity) {
      root.vel = 0
      root.settleToStop()
      return
    }
    const base = stepAnim.running ? root.animTarget : t.contentY
    const cap = t.height * Theme.scrollGlideMaxFrac
    const extra = Math.max(-cap, Math.min(cap, root.vel * root.glideDir * Theme.scrollGlideTauMs))
    const want = root.snapping() ? root.nearestStop(base + extra) : root.overClamp(base + extra, base)
    root.vel = 0
    if (Math.abs(want - base) < 1) {
      return
    }
    reboundAnim.stop()
    glideAnim.stop()
    stepAnim.stop()
    root.animTarget = want
    glideAnim.to = want
    glideAnim.restart()
  }

  function notch(delta) {
    if (!root.target || root.maxScroll <= 0 || delta === 0) {
      return
    }
    root.bump()
    glideAnim.stop()
    jumpAnim.stop()
    const stepPx = -delta * root.step * Theme.scrollMultiplier / 120
    root.pendingPx += stepPx
    if (root.snapping()) {
      root.pendingRows += -delta * root.snapRows / 120
    }
    root.trackVelocity(stepPx)
    root.syncStep()
  }

  function syncStep() {
    const t = root.target
    const base = stepAnim.running ? root.animTarget : t.contentY
    if (root.snapping()) {
      root.pendingPx = 0
      const rows = root.pendingRows < 0 ? Math.ceil(root.pendingRows) : Math.floor(root.pendingRows)
      root.pendingRows -= rows
      const stops = root.restStops
      const at = stops[Math.max(0, Math.min(stops.length - 1, root.stopIndex(base) + rows))]
      if (rows === 0 || at === base) {
        return
      }
      reboundAnim.stop()
      glideAnim.stop()
      stepAnim.stop()
      root.animTarget = at
      stepAnim.to = at
      stepAnim.restart()
      return
    }
    const want = root.overClamp(base + root.pendingPx, base)
    root.pendingPx = 0
    if (want === base) {
      if ((base < 0 || base > root.maxScroll) && !stepAnim.running && !glideAnim.running) {
        root.startRebound(base)
      }
      return
    }
    reboundAnim.stop()
    glideAnim.stop()
    stepAnim.stop()
    root.animTarget = want
    stepAnim.to = want
    stepAnim.restart()
  }

  function snap() {
    root.pendingPx = 0
    root.pendingRows = 0
    root.vel = 0
    root.lastWheelMs = 0
    root.jumpArmed = false
    glideArm.stop()
    glideAnim.stop()
    stepAnim.stop()
    jumpAnim.stop()
    jumpFracAnim.stop()
    reboundAnim.stop()
    endSeek.stop()
  }

  function currentFraction() {
    if (root.listTarget) {
      return root.listFraction
    }
    return root.maxScroll > 0 ? Math.max(0, Math.min(1, root.target.contentY / root.maxScroll)) : 0
  }

  function updateListFraction() {
    const t = root.target
    if (!t || t.positionViewAtIndex === undefined || t.count <= 1) {
      return
    }
    if (t.contentY <= 0) {
      root.listFraction = 0
      return
    }
    const last = t.itemAtIndex(t.count - 1)
    if (last && last.y + last.height <= t.contentY + t.height + 0.5) {
      root.listFraction = 1
      return
    }
    let index = -1
    for (let y = 1; y < 48 && index < 0; y += 4) {
      index = t.indexAt(0, t.contentY + y)
    }
    if (index >= 0) {
      root.listFraction = index / (t.count - 1)
    }
  }

  function applyFraction(frac) {
    const t = root.target
    const f = Math.max(0, Math.min(1, frac))
    root.lastFraction = f
    if (t.positionViewAtIndex === undefined) {
      t.contentY = f * root.maxScroll
      return
    }
    if (t.count <= 0) {
      return
    }
    if (f >= 1) {
      root.dragIndex = -1
      const last = t.itemAtIndex(t.count - 1)
      if (last) {
        t.contentY = Math.max(0, Math.min(root.maxScroll, last.y + last.height - t.height))
        return
      }
      t.positionViewAtIndex(t.count - 1, ListView.Visible)
      endSeek.restart()
      return
    }
    const index = Math.round(f * (t.count - 1))
    if (index === root.dragIndex) {
      return
    }
    root.dragIndex = index
    t.positionViewAtIndex(index, ListView.Beginning)
  }

  function positionTo(frac) {
    if (!root.target) {
      return
    }
    root.snap()
    root.applyFraction(frac)
    root.bump()
  }

  function beginDrag() {
    root.snap()
    root.dragIndex = -1
  }

  function jumpTo(frac) {
    const t = root.target
    if (!t || frac === null || frac === undefined || root.maxScroll <= 0) {
      return
    }
    root.snap()
    root.dragIndex = -1
    root.bump()
    const target = Math.max(0, Math.min(1, frac))
    if (t.positionViewAtIndex === undefined) {
      root.animTarget = target * root.maxScroll
      jumpAnim.to = root.animTarget
      jumpAnim.restart()
      return
    }
    root.jumpArmed = false
    root.jumpFraction = root.currentFraction()
    root.jumpArmed = true
    jumpFracAnim.from = root.jumpFraction
    jumpFracAnim.to = target
    jumpFracAnim.restart()
  }

  onJumpFractionChanged: if (root.jumpArmed) {
    root.applyFraction(root.jumpFraction)
  }

  Connections {
    target: root.target

    function onContentYChanged() {
      root.updateListFraction()
      root.bump()
    }

    function onContentHeightChanged() {
      root.updateListFraction()
      root.healBounds()
    }
  }

  NumberAnimation {
    id: stepAnim

    target: root.target
    property: "contentY"
    duration: 220
    easing.type: Easing.OutCubic
    onStopped: root.chainStopped()
  }

  NumberAnimation {
    id: glideAnim

    target: root.target
    property: "contentY"
    duration: Theme.scrollGlideDurationMs
    easing.type: Easing.OutCubic
    onStopped: root.chainStopped()
  }

  NumberAnimation {
    id: jumpAnim

    target: root.target
    property: "contentY"
    duration: 220
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: jumpFracAnim

    target: root
    property: "jumpFraction"
    duration: 220
    easing.type: Easing.OutCubic
    onStopped: if (root.jumpArmed) {
      root.jumpArmed = false
      root.applyFraction(root.jumpFraction)
    }
  }

  Timer {
    id: endSeek

    interval: 50
    onTriggered: {
      const t = root.target
      if (!t || root.lastFraction < 1 || t.positionViewAtIndex === undefined || t.count <= 0) {
        return
      }
      const last = t.itemAtIndex(t.count - 1)
      if (last) {
        t.contentY = Math.max(0, Math.min(root.maxScroll, last.y + last.height - t.height))
      }
    }
  }

  NumberAnimation {
    id: reboundAnim

    target: root.target
    property: "contentY"
    duration: Theme.scrollOvershootMs
    easing.type: Easing.OutCubic
    onStopped: root.healBounds()
  }

  Timer {
    id: glideArm

    interval: Theme.scrollGlideIdleMs
    running: false
    onTriggered: root.startGlide()
  }

  Behavior on hintOpacity {
    NumberAnimation {
      duration: 180
    }
  }

  Timer {
    id: fadeTimer

    interval: root.hideDelay
    running: false
    onTriggered: root.hintOpacity = 0
  }
}
