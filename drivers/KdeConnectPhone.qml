pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  property string ringing: ""
  property string rang: ""
  property string failed: ""
  readonly property bool busy: ringProc.running

  function matches(device) {
    return !!device.phoneId
  }

  function actions(device) {
    return [
      {
        key: "ring",
        label: "Ring",
        glyph: "bell-ringing",
        active: root.rang === device.phoneId,
        busy: root.busy && root.ringing === device.phoneId
      }
    ]
  }

  function status(device) {
    return root.failed === device.phoneId ? "Ring failed" : ""
  }

  function refresh(device) {
  }

  function run(device, key) {
    if (key !== "ring" || root.busy) {
      return false
    }
    root.ringing = device.phoneId
    root.failed = ""
    ringProc.command = ["busctl", "--user", "call", "org.kde.kdeconnect", "/modules/kdeconnect/devices/" + device.phoneId + "/findmyphone", "org.kde.kdeconnect.device.findmyphone", "ring"]
    ringProc.running = true
    return true
  }

  Process {
    id: ringProc

    onExited: code => {
      if (code === 0) {
        root.rang = root.ringing
        rangTimer.restart()
      } else {
        root.failed = root.ringing
      }
    }
  }

  Timer {
    id: rangTimer

    interval: 2500
    onTriggered: root.rang = ""
  }
}
