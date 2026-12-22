pragma Singleton
import QtQuick
import Quickshell

Singleton {
  property var openState: ({
      name: "",
      screen: ""
    })
  readonly property string panel: openState.name
  readonly property string screenName: openState.screen
  property string lastPanelScreen: ""
  property string explorerReveal: ""
  property bool deviceDrag: false
  readonly property string targetScreen: openState.screen.length > 0 ? openState.screen : lastPanelScreen
  property var prewarmState: ({
      name: ""
    })
  readonly property string prewarmPanel: prewarmState.name
  property string barHoverScreen: ""
  signal closeCleared(string name, string screen)
  property var clusterWidths: ({})
  property var clusterRights: ({})
  property var statusRights: ({})
  property var barJoins: ({})
  property var pillRects: ({})
  property var pillDrains: ({})
  property real animSlowdown: 1
  property var bannerMetrics: ({})
  property var bannerBell: ({})
  property var closingScreens: ({})
  property var trayItem: null
  property int trayAnchorX: -1
  property int cycleCount: 0
  property var morphState: ({
      from: "",
      to: "",
      screen: ""
    })
  property var morphFrom: null
  property var morphTo: null
  property real morphT: 0
  property bool morphReleased: false
  readonly property var morphExcluded: ["tray", "window-switcher"]
  property var hosts: ({})

  function isClosing(screen) {
    return closingScreens[screen] === true
  }

  function setClosing(screen, closing) {
    const next = Object.assign({}, closingScreens)
    if (closing) {
      next[screen] = true
    } else {
      delete next[screen]
    }
    closingScreens = next
  }

  function setMapValue(map, screen, value) {
    const next = Object.assign({}, map)
    next[screen] = value
    return next
  }

  function mapNumber(map, screen) {
    const value = map[screen]
    return typeof value === "number" ? value : 0
  }

  function setHost(screen, host) {
    hosts = setMapValue(hosts, screen, host)
  }

  function clearHost(screen, host) {
    if (hosts[screen] !== host) {
      return
    }
    const next = Object.assign({}, hosts)
    delete next[screen]
    hosts = next
  }

  function hostFor(screen) {
    return hosts[screen] || null
  }

  function setClusterWidth(screen, width) {
    clusterWidths = setMapValue(clusterWidths, screen, width)
  }

  function clusterWidth(screen) {
    return mapNumber(clusterWidths, screen)
  }

  function setClusterRight(screen, right) {
    clusterRights = setMapValue(clusterRights, screen, right)
  }

  function clusterRight(screen) {
    return mapNumber(clusterRights, screen)
  }

  function setStatusRight(screen, right) {
    statusRights = setMapValue(statusRights, screen, right)
  }

  function statusRight(screen) {
    return mapNumber(statusRights, screen)
  }

  function setBarJoin(name, screen, leftGap, rightGap) {
    barJoins = setMapValue(barJoins, name, {
      screen: screen,
      left: leftGap,
      right: rightGap
    })
  }

  function barGap(screen, side) {
    let gap = Infinity
    for (const name in barJoins) {
      const join = barJoins[name]
      if (join.screen === screen) {
        gap = Math.min(gap, side < 0 ? join.left : join.right)
      }
    }
    return gap
  }

  function setPillRects(screen, rects) {
    pillRects = setMapValue(pillRects, screen, rects)
  }

  function setPillDrain(screen, name, drain) {
    pillDrains = setMapValue(pillDrains, screen + "/" + name, drain)
  }

  function pillDrain(screen, name) {
    return pillDrains[screen + "/" + name] || {
      level: 0,
      alpha: 1,
      square: 0,
      flush: 0
    }
  }

  function pillRect(screen, name) {
    const rects = pillRects[screen]
    return rects && rects[name] ? rects[name] : null
  }

  function setBannerMetrics(screen, metrics) {
    bannerMetrics = setMapValue(bannerMetrics, screen, metrics)
  }

  function bannerMetricsFor(screen) {
    return bannerMetrics[screen] || null
  }

  function setBannerBell(screen, bell) {
    bannerBell = setMapValue(bannerBell, screen, bell)
  }

  function bannerBellFor(screen) {
    return bannerBell[screen] || null
  }

  function toggle(name, screen) {
    if (openOn(name, screen)) {
      close()
    } else {
      open(name, screen)
    }
  }

  function cycle(name, screen) {
    if (LockState.sessionLocked) {
      return
    }
    if (openOn(name, screen)) {
      cycleCount = cycleCount + 1
    } else {
      open(name, screen)
    }
  }

  function setMorph(from, to, screen) {
    morphState = {
      from: from,
      to: to,
      screen: screen
    }
    morphFrom = null
    morphTo = null
    morphT = 0
    morphReleased = false
  }

  function open(name, screen) {
    if (LockState.sessionLocked) {
      return
    }
    const host = hostFor(screen)
    if (host) {
      host.wake()
    }
    if (screen && screen.length > 0) {
      lastPanelScreen = screen
    }
    if (!openOn(name, screen)) {
      const switching = panel !== "" && screenName === screen && !morphExcluded.includes(panel) && !morphExcluded.includes(name)
      setMorph(switching ? panel : "", switching ? name : "", switching ? screen : "")
    }
    openState = {
      name: name,
      screen: screen
    }
    if (host) {
      host.opening = false
    }
  }

  function prewarm(name) {
    if (LockState.sessionLocked) {
      return
    }
    if (name.length === 0 || name === "tray") {
      return
    }
    if (prewarmPanel !== name) {
      prewarmState = {
        name: name
      }
    }
    prewarmTimer.restart()
  }

  function prewarmOn(name) {
    return prewarmPanel === name
  }

  function clearPrewarm() {
    prewarmTimer.stop()
    prewarmState = {
      name: ""
    }
  }

  Timer {
    id: prewarmTimer

    interval: 2500
    onTriggered: if (Panels.panel !== Panels.prewarmPanel) {
      Panels.clearPrewarm()
    }
  }

  function close() {
    setMorph("", "", "")
    openState = {
      name: "",
      screen: ""
    }
  }

  function openTray(item, anchorX, screen) {
    if (openOn("tray", screen) && trayItem === item) {
      close()
      return
    }
    trayItem = item
    trayAnchorX = anchorX
    open("tray", screen)
  }

  function openOn(name, screen) {
    return panel === name && screenName === screen
  }
}
