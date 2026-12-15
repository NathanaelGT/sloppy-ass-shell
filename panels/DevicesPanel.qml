import QtQuick
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "devices"

  property var rowKeys: []
  property var activeEditor: null

  cancelItem: root.activeEditor

  function syncRowKeys() {
    const keys = ConnectedDevices.devices.map(d => d.key)
    if (keys.join("\n") !== root.rowKeys.join("\n")) {
      root.rowKeys = keys
    }
  }

  function refreshDrivers() {
    for (let i = 0; i < ConnectedDevices.devices.length; i++) {
      const device = ConnectedDevices.devices[i]
      const driver = Drivers.driverFor(device)
      if (driver) {
        driver.refresh(device)
      }
    }
  }

  function batteryGlyph(battery) {
    if (battery.charging) {
      return "battery-charging"
    }
    if (battery.level !== "") {
      return ({
          Full: "battery-4",
          High: "battery-3",
          Normal: "battery-2",
          Low: "battery-1"
        })[battery.level] || "battery"
    }
    if (battery.pct >= 80) {
      return "battery-4"
    }
    if (battery.pct >= 55) {
      return "battery-3"
    }
    if (battery.pct >= 30) {
      return "battery-2"
    }
    if (battery.pct >= 10) {
      return "battery-1"
    }
    return "battery"
  }

  function batteryText(battery) {
    return battery.level !== "" ? battery.level : battery.pct + "%"
  }

  function runAction(key, actionKey) {
    const device = ConnectedDevices.find(key)
    const driver = Drivers.driverFor(device)
    return driver ? driver.run(device, actionKey) : false
  }

  function testDevicesState() {
    return {
      rows: ConnectedDevices.devices.map(d => {
        const driver = Drivers.driverFor(d)
        return {
          key: d.key,
          name: d.name,
          type: d.type,
          battery: d.battery,
          actions: driver ? driver.actions(d) : [],
          status: driver ? driver.status(d) : ""
        }
      }),
      lowBattery: ConnectedDevices.lowBattery,
      editing: root.activeEditor !== null
    }
  }

  Component.onCompleted: root.syncRowKeys()
  onOpenChanged: if (root.open) {
    root.refreshDrivers()
  }
  onCancelRequested: if (root.activeEditor) {
    root.activeEditor.cancel()
  }
  onActiveEditorChanged: if (!root.activeEditor) {
    root.focusKeyCatcher()
  }

  Connections {
    target: ConnectedDevices

    function onDevicesChanged() {
      root.syncRowKeys()
    }
  }

  PanelHeader {
    title: "Devices"
  }

  PlaceholderCard {
    shown: root.rowKeys.length === 0
    icon: "devices"
    text: "No devices connected"
  }

  Column {
    width: parent.width
    spacing: Math.round(6 * Theme.scale)

    Repeater {
      model: root.rowKeys

      delegate: Rectangle {
        id: entry

        required property string modelData

        readonly property var device: ConnectedDevices.find(entry.modelData)
        readonly property var driver: Drivers.driverFor(entry.device)
        readonly property var actions: entry.driver && entry.device ? entry.driver.actions(entry.device) : []
        readonly property string status: entry.driver && entry.device ? entry.driver.status(entry.device) : ""
        readonly property var battery: entry.device ? entry.device.battery : null
        readonly property bool low: ConnectedDevices.isLow(entry.battery)
        readonly property int headerHeight: Math.round(50 * Theme.scale)
        readonly property int actionHeight: entry.actions.length > 0 ? Math.round(36 * Theme.scale) : 0

        Component.onCompleted: if (root.open && entry.driver && entry.device) {
          entry.driver.refresh(entry.device)
        }

        width: parent.width
        height: entry.headerHeight + entry.actionHeight
        radius: Theme.rowRadius
        color: Theme.surface
        antialiasing: true

        Icon {
          id: typeIcon

          anchors.left: parent.left
          anchors.leftMargin: Math.round(14 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)
          name: entry.device ? entry.device.glyph : "devices"
          color: Theme.primary
          font.pixelSize: Theme.iconSizeLarge
        }

        Column {
          anchors.left: typeIcon.right
          anchors.leftMargin: Math.round(12 * Theme.scale)
          anchors.right: batteryRow.left
          anchors.rightMargin: Math.round(10 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)

          EditableLabel {
            id: nameEditor

            width: parent.width
            text: entry.device ? entry.device.name : ""
            bold: true
            onEdited: value => ConnectedDevices.setAlias(entry.modelData, value)
            onEditingChanged: {
              if (editing) {
                root.activeEditor = nameEditor
              } else if (root.activeEditor === nameEditor) {
                root.activeEditor = null
              }
            }
            Component.onDestruction: if (root.activeEditor === nameEditor) {
              root.activeEditor = null
            }
          }

          Text {
            width: parent.width
            text: entry.status !== "" ? entry.status : entry.device ? entry.device.typeLabel : ""
            color: entry.status !== "" ? Theme.red : Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
          }
        }

        Row {
          id: batteryRow

          anchors.right: parent.right
          anchors.rightMargin: Math.round(14 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)
          spacing: Math.round(4 * Theme.scale)
          visible: entry.battery !== null

          Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: entry.battery ? root.batteryGlyph(entry.battery) : ""
            color: entry.low ? Theme.red : Theme.subtext
            font.pixelSize: Theme.iconSize
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: entry.battery ? root.batteryText(entry.battery) : ""
            color: entry.low ? Theme.red : Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
          }
        }

        Row {
          visible: entry.actions.length > 0
          anchors.left: parent.left
          anchors.leftMargin: Math.round(10 * Theme.scale)
          anchors.right: parent.right
          anchors.rightMargin: Math.round(10 * Theme.scale)
          y: entry.headerHeight
          height: Math.round(26 * Theme.scale)
          spacing: Math.round(6 * Theme.scale)

          Repeater {
            model: entry.actions

            delegate: Rectangle {
              id: chip

              required property var modelData

              readonly property bool anyBusy: entry.driver ? entry.driver.busy : false

              width: (parent.width - parent.spacing * (entry.actions.length - 1)) / entry.actions.length
              height: parent.height
              radius: height / 2
              color: chip.modelData.active ? Theme.primary : chipMouse.containsMouse && !chip.anyBusy ? Theme.surfaceHigher : Theme.surfaceHigh
              antialiasing: true

              Behavior on color {
                ColorAnimation {
                  duration: 160
                  easing.type: Easing.OutCubic
                }
              }

              Row {
                anchors.centerIn: parent
                spacing: Math.round(6 * Theme.scale)

                Spinner {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: chip.modelData.busy
                  running: visible
                  color: chip.modelData.active ? Theme.onAccent : Theme.text
                }

                Icon {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: !chip.modelData.busy && chip.modelData.glyph !== ""
                  name: chip.modelData.glyph
                  color: chip.modelData.active ? Theme.onAccent : Theme.text
                  font.pixelSize: Theme.iconSize
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: chip.modelData.label
                  color: chip.modelData.active ? Theme.onAccent : Theme.text
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSizeSmall
                  font.bold: chip.modelData.active
                }
              }

              MouseArea {
                id: chipMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: chip.anyBusy ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: if (!chip.anyBusy) {
                  root.runAction(entry.modelData, chip.modelData.key)
                }
              }
            }
          }
        }
      }
    }
  }
}
