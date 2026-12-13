import QtQuick
import Quickshell.Io

QtObject {
  id: root

  signal changed(string path)

  property var paths: []

  readonly property int settleMs: 250
  readonly property int minGapMs: 1000

  property string applied: ""
  property bool restartPending: false
  property var dirty: ({})
  property real lastFlush: 0

  onPathsChanged: syncTimer.restart()

  function sync() {
    const key = root.paths.join("\n")
    if (key === root.applied) {
      return
    }
    root.applied = key
    root.dirty = ({})
    if (watchProc.running) {
      root.restartPending = true
      watchProc.running = false
      return
    }
    root.start()
  }

  function start() {
    if (root.paths.length === 0) {
      return
    }
    watchProc.command = ["inotifywait", "-m", "-q", "-e", "create", "-e", "delete", "-e", "moved_from", "-e", "moved_to", "-e", "close_write", "-e", "attrib", "-e", "delete_self", "-e", "move_self", "--format", "%w", "--"].concat(root.paths)
    watchProc.running = true
  }

  function receive(line) {
    const path = line.length > 1 && line.charAt(line.length - 1) === "/" ? line.slice(0, -1) : line
    if (root.paths.indexOf(path) < 0) {
      return
    }
    root.dirty[path] = true
    if (!flushTimer.running) {
      flushTimer.interval = Math.max(root.settleMs, root.minGapMs - (Date.now() - root.lastFlush))
      flushTimer.start()
    }
  }

  function flush() {
    const batch = root.dirty
    root.dirty = ({})
    root.lastFlush = Date.now()
    for (const path in batch) {
      root.changed(path)
    }
  }

  property Timer syncTimer: Timer {
    interval: 30
    running: false
    onTriggered: root.sync()
  }

  property Timer flushTimer: Timer {
    running: false
    repeat: false
    onTriggered: root.flush()
  }

  property Process watchProc: Process {
    running: false
    stdout: SplitParser {
      onRead: data => root.receive(data)
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: {
      if (root.restartPending) {
        root.restartPending = false
        root.start()
      }
    }
  }
}
