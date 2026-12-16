pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  property string senderId: ""
  readonly property bool listening: monitorProc.running

  function phoneName(phoneId) {
    const phone = ConnectedDevices.phones.find(p => p.phoneId === phoneId)
    return phone ? phone.name : "phone"
  }

  function localPath(url) {
    const raw = url.replace(/^file:\/\//, "")
    try {
      return decodeURIComponent(raw)
    } catch (e) {
      return raw
    }
  }

  function readLine(line) {
    const signal = line.match(/path=\/modules\/kdeconnect\/devices\/([^/]+)\/share;/)
    if (signal) {
      root.senderId = signal[1]
      return
    }
    const value = line.match(/^\s*string "(.*)"$/)
    if (!value || root.senderId.length === 0) {
      return
    }
    Quickshell.execDetached([Quickshell.shellDir + "/services/phone-share-received.sh", root.phoneName(root.senderId), root.localPath(value[1])])
    root.senderId = ""
  }

  Process {
    id: monitorProc

    running: true
    command: ["stdbuf", "-oL", "dbus-monitor", "--session", "type='signal',interface='org.kde.kdeconnect.device.share',member='shareReceived'"]
    stdout: SplitParser {
      onRead: line => root.readLine(line)
    }
    onExited: restartTimer.restart()
  }

  Timer {
    id: restartTimer

    interval: 5000
    onTriggered: monitorProc.running = true
  }
}
