import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow {
  id: root

  required property var modelData
  property bool shared: true
  readonly property var loadedPanels: {
    const kids = root.contentItem.children
    const loaded = []
    for (let i = 0; i < kids.length; i++) {
      if (kids[i].hostMask !== undefined) {
        loaded.push(kids[i])
      }
    }
    return loaded
  }
  readonly property var shownPanels: root.loadedPanels.filter(panel => panel.shown === true)
  readonly property int loadedCount: root.loadedPanels.length
  readonly property bool needed: root.loadedCount > 0 || Panels.barHoverScreen === root.modelData.name || Hypr.focusedScreenName === root.modelData.name
  property bool lingering: false
  property bool opening: false
  property bool recycling: false

  function anyPanel(key, value) {
    return root.shownPanels.some(panel => panel[key] === value)
  }

  function wake() {
    root.opening = true
    root.lingering = true
    if (!root.needed) {
      lingerTimer.restart()
    }
  }

  screen: modelData
  color: "transparent"
  visible: root.shownPanels.length > 0 || root.shared && (root.opening || !root.recycling && (root.needed || root.lingering) && !Hypr.fullscreen(root.modelData.name))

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

  mask: Region {
    regions: root.shownPanels.map(panel => panel.hostMask)
  }
  WlrLayershell.layer: root.anyPanel("hostLayer", WlrLayer.Overlay) ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.keyboardFocus: root.anyPanel("hostKeyboardFocus", WlrKeyboardFocus.Exclusive) ? WlrKeyboardFocus.Exclusive : root.anyPanel("hostKeyboardFocus", WlrKeyboardFocus.OnDemand) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  onNeededChanged: {
    root.lingering = true
    if (root.needed) {
      lingerTimer.stop()
    } else {
      lingerTimer.restart()
    }
  }

  onLoadedCountChanged: {
    root.recycling = false
    recycleTimer.remaps = 0
    recycleTimer.running = root.loadedCount === 0
  }

  Timer {
    id: recycleTimer

    property int remaps: 0

    interval: root.recycling || recycleTimer.remaps === 0 ? 100 : 1500
    repeat: true
    onTriggered: {
      root.recycling = !root.recycling
      if (!root.recycling) {
        recycleTimer.remaps += 1
      }
      recycleTimer.running = recycleTimer.remaps < 2
    }
  }

  Timer {
    id: lingerTimer

    interval: 5000
    onTriggered: root.lingering = false
  }

  Component.onCompleted: if (root.shared) {
    Panels.setHost(root.modelData.name, root)
  }
  Component.onDestruction: Panels.clearHost(root.modelData.name, root)
}
