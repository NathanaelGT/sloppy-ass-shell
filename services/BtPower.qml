pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  property bool powered: false

  function refresh() {
    if (!root.adapter) {
      root.powered = false
      return
    }
    readProc.command = ["busctl", "get-property", "org.bluez", root.adapter.dbusPath, "org.bluez.Adapter1", "Powered"]
    readProc.running = false
    readProc.running = true
  }

  function setPowered(on) {
    if (!root.adapter) {
      return
    }
    Quickshell.execDetached(["busctl", "set-property", "org.bluez", root.adapter.dbusPath, "org.bluez.Adapter1", "Powered", "b", on ? "true" : "false"])
  }

  onAdapterChanged: root.refresh()
  Component.onCompleted: root.refresh()

  Process {
    id: readProc

    stdout: StdioCollector {
      id: readOut

      onStreamFinished: root.powered = readOut.text.trim() === "b true"
    }
  }

  Process {
    id: bluezWatch

    running: true
    command: ["dbus-monitor", "--system", "type='signal',sender='org.bluez',interface='org.freedesktop.DBus.ObjectManager'", "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',arg0='org.bluez.Adapter1'"]

    stdout: SplitParser {
      onRead: line => {
        if (line.startsWith("signal ") && line.includes("interface=org.freedesktop.DBus.")) {
          refreshDebounce.restart()
        }
      }
    }

    onExited: restartTimer.restart()
  }

  Timer {
    id: refreshDebounce

    interval: 200
    onTriggered: root.refresh()
  }

  Timer {
    id: restartTimer

    interval: 5000
    onTriggered: bluezWatch.running = true
  }
}
