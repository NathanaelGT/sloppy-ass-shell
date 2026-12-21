import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow {
  id: root

  required property var modelData
  property bool shared: true
  readonly property var shownPanels: {
    const kids = root.contentItem.children
    const shown = []
    for (let i = 0; i < kids.length; i++) {
      if (kids[i].shown === true && kids[i].hostMask !== undefined) {
        shown.push(kids[i])
      }
    }
    return shown
  }

  function anyPanel(key, value) {
    return root.shownPanels.some(panel => panel[key] === value)
  }

  screen: modelData
  color: "transparent"
  visible: root.shownPanels.length > 0 || root.shared && !Hypr.fullscreen(root.modelData.name)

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

  Component.onCompleted: if (root.shared) {
    Panels.setHost(root.modelData.name, root)
  }
  Component.onDestruction: Panels.clearHost(root.modelData.name, root)
}
