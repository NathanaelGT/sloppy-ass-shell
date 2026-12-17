pragma Singleton
import QtQuick
import Quickshell
import "../drivers"

Singleton {
  id: root

  property string trigger: ""
  property bool headphonesConnected: false
  readonly property var headphones: ConnectedDevices.devices.find(device => RedmiHeadphones.matches(device)) || null

  function park(trigger) {
    if (root.trigger !== "") {
      if (trigger === "lock") {
        root.trigger = "lock"
      }
      return
    }
    root.trigger = trigger
    if (root.headphones) {
      RedmiHeadphones.park(root.headphones)
    }
  }

  function restore(trigger) {
    if (root.trigger !== trigger) {
      return
    }
    root.trigger = ""
    if (root.headphones) {
      RedmiHeadphones.unpark(root.headphones)
    }
  }

  onHeadphonesChanged: {
    const connected = !!root.headphones
    if (connected && !root.headphonesConnected && root.trigger === "") {
      RedmiHeadphones.unpark(root.headphones)
    }
    root.headphonesConnected = connected
  }

  Connections {
    target: LockState

    function onSessionLockedChanged() {
      if (!LockState.sessionLocked) {
        root.restore("lock")
      } else if (!LockState.suspending) {
        root.park("lock")
      }
    }

    function onScreenOffChanged() {
      if (!LockState.screenOff) {
        root.restore("screen")
      } else if (!LockState.sessionLocked) {
        root.park("screen")
      }
    }
  }
}
