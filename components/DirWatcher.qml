import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  signal changed(string path)

  property var paths: []

  readonly property int settleMs: 250
  readonly property int minGapMs: 1000
  readonly property int maxRetryMs: 30000

  property var dirty: ({})
  property var lost: ({})
  property real lastFlush: 0

  onPathsChanged: syncTimer.start()

  function childPath(path, name) {
    return path === "/" ? "/" + name : path + "/" + name
  }

  function rewatch(path) {
    for (const watcher of root.watchers.instances) {
      if (watcher.modelData === path) {
        watcher.rewatch()
      }
    }
  }

  function markDirty(path) {
    root.dirty[path] = true
    if (!flushTimer.running) {
      flushTimer.interval = Math.max(root.settleMs, root.minGapMs - (Date.now() - root.lastFlush))
      flushTimer.start()
    }
  }

  function receive(path, line) {
    const cut = line.indexOf("/")
    const event = line.slice(0, cut)
    if (/_SELF|UNMOUNT/.test(event)) {
      root.rewatch(path)
    } else if (/CREATE|MOVED_TO/.test(event)) {
      root.rewatch(root.childPath(path, line.slice(cut + 1)))
    }
    root.markDirty(path)
  }

  function flush() {
    const batch = root.dirty
    root.dirty = ({})
    root.lastFlush = Date.now()
    for (const path in batch) {
      if (root.paths.indexOf(path) >= 0) {
        root.changed(path)
      }
    }
  }

  property Timer syncTimer: Timer {
    interval: 30
    running: false
    onTriggered: root.watchers.model = root.paths
  }

  property Timer flushTimer: Timer {
    running: false
    repeat: false
    onTriggered: root.flush()
  }

  property Variants watchers: Variants {
    model: []

    Process {
      id: watcher

      required property string modelData

      function rewatch() {
        root.lost[watcher.modelData] = true
        watcher.running = false
        retryTimer.interval = root.settleMs
        retryTimer.restart()
      }

      property Timer retryTimer: Timer {
        id: retryTimer

        interval: root.settleMs
        running: false
        onTriggered: watcher.running = true
      }

      command: ["inotifywait", "-m", "-e", "create", "-e", "delete", "-e", "moved_from", "-e", "moved_to", "-e", "close_write", "-e", "attrib", "-e", "delete_self", "-e", "move_self", "-e", "unmount", "--format", "%e/%f", "--", watcher.modelData]
      running: true
      stdout: SplitParser {
        onRead: data => root.receive(watcher.modelData, data)
      }
      stderr: SplitParser {
        onRead: data => {
          if (data === "Watches established." && root.lost[watcher.modelData] && !retryTimer.running) {
            delete root.lost[watcher.modelData]
            root.markDirty(watcher.modelData)
          }
        }
      }
      onExited: {
        if (!retryTimer.running) {
          root.lost[watcher.modelData] = true
          retryTimer.interval = Math.min(root.maxRetryMs, retryTimer.interval * 2)
          retryTimer.start()
        }
      }
    }
  }
}
