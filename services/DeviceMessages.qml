pragma Singleton
import QtQuick
import Quickshell

Singleton {
  id: root

  property var seen: ({})
  property real clock: Date.now()
  readonly property int showMs: 60000
  readonly property bool counting: Object.values(root.seen).some(entry => root.clock - entry.at < root.showMs)
  readonly property var current: {
    const messages = {}
    for (const device of ConnectedDevices.devices) {
      const driver = Drivers.driverFor(device)
      messages[device.key] = driver ? driver.status(device) : ""
      messages[device.key + "\nnotice"] = driver && driver.notice ? driver.notice(device) : ""
    }
    return messages
  }

  onCurrentChanged: {
    const stale = Object.keys(root.seen).filter(key => root.seen[key].text !== root.current[key])
    if (stale.length > 0) {
      const next = Object.assign({}, root.seen)
      for (const key of stale) {
        delete next[key]
      }
      root.seen = next
    }
  }

  function mark(key, text, visible) {
    const seen = root.seen[key]
    if (seen && seen.text === text) {
      return
    }
    const next = Object.assign({}, root.seen)
    delete next[key]
    if (text !== "" && visible) {
      next[key] = {
        text: text,
        at: Date.now()
      }
      root.clock = Date.now()
    }
    root.seen = next
  }

  function shown(key, text) {
    const seen = root.seen[key]
    return seen && seen.text === text && root.clock - seen.at >= root.showMs ? "" : text
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.counting
    onTriggered: root.clock = Date.now()
  }
}
