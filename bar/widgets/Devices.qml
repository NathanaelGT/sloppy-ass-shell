import QtQuick
import "../../theme"
import "../../components"
import "../../services"

BarButton {
  id: root

  property var screen
  panelKey: "devices"
  drainScreen: root.screen.name

  active: Panels.openOn("devices", root.screen.name)

  onClicked: Panels.toggle("devices", root.screen.name)

  DropArea {
    anchors.fill: parent
    onEntered: drag => {
      drag.accepted = drag.hasUrls
      if (drag.hasUrls) {
        Panels.deviceDrag = true
        Panels.open("devices", root.screen.name)
      }
    }
    onExited: Panels.deviceDrag = false
    onDropped: Panels.deviceDrag = false
  }
  onHoveredChanged: if (root.hovered) {
    Drivers.refreshAll(ConnectedDevices.devices)
  }

  Icon {
    anchors.centerIn: parent
    name: "devices"
    color: Theme.text
    font.pixelSize: Theme.iconSizeLarge
  }

  Rectangle {
    visible: ConnectedDevices.lowBattery
    anchors.right: parent.right
    anchors.rightMargin: Math.round(6 * Theme.scale)
    anchors.top: parent.top
    anchors.topMargin: Math.round(5 * Theme.scale)
    width: Math.round(7 * Theme.scale)
    height: width
    radius: width / 2
    color: Theme.red
  }
}
