pragma Singleton
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property string file: "$HOME/.local/state/quickshell/explorer.json"
  readonly property int slotCount: 12

  property var paths: []
  property var exists: ({})
  property bool loaded: false
  property var existJobPaths: []
  property bool existQueued: false

  function emptySlots() {
    const list = []
    for (let i = 0; i < root.slotCount; i++) {
      list.push("")
    }
    return list
  }

  function normalize(raw) {
    const list = root.emptySlots()
    const source = raw && typeof raw.length === "number" ? raw : []
    for (let i = 0; i < root.slotCount && i < source.length; i++) {
      list[i] = typeof source[i] === "string" ? source[i] : ""
    }
    return list
  }

  function seed() {
    const list = root.emptySlots()
    const home = Quickshell.env("HOME") || ""
    if (home.length > 0) {
      list[0] = home + "/dev"
    }
    root.paths = list
    root.save()
    root.refreshExistence()
  }

  function count() {
    let total = 0
    for (let i = 0; i < root.paths.length; i++) {
      if (root.paths[i].length > 0) {
        total += 1
      }
    }
    return total
  }

  function pathAt(number) {
    if (number < 1 || number > root.slotCount) {
      return ""
    }
    return root.paths[number - 1] || ""
  }

  function numberFor(path) {
    for (let i = 0; i < root.paths.length; i++) {
      if (root.paths[i] === path) {
        return i + 1
      }
    }
    return 0
  }

  function toggle(path) {
    if (path.length === 0) {
      return false
    }
    const list = root.paths.slice()
    const index = list.indexOf(path)
    if (index >= 0) {
      list.splice(index, 1)
      list.push("")
      root.paths = list
      root.save()
      root.refreshExistence()
      return true
    }
    const free = list.indexOf("")
    if (free < 0) {
      return false
    }
    list[free] = path
    root.paths = list
    root.save()
    root.refreshExistence()
    return true
  }

  function removeAt(index) {
    if (index < 0 || index >= root.slotCount || root.paths[index].length === 0) {
      return false
    }
    const list = root.paths.slice()
    list.splice(index, 1)
    list.push("")
    root.paths = list
    root.save()
    root.refreshExistence()
    return true
  }

  function moveAt(index, delta) {
    if (index < 0 || index >= root.slotCount || root.paths[index].length === 0) {
      return -1
    }
    const last = root.count() - 1
    const target = Math.max(0, Math.min(last, index + delta))
    if (target === index) {
      return -1
    }
    const list = root.paths.slice()
    const value = list.splice(index, 1)[0]
    list.splice(target, 0, value)
    root.paths = list
    root.save()
    return target
  }

  function dump() {
    const out = []
    for (let i = 0; i < root.slotCount; i++) {
      const path = root.paths[i] || ""
      out.push({
        number: i + 1,
        path: path,
        exists: path.length > 0 ? root.exists[path] === true : false
      })
    }
    return out
  }

  function quote(text) {
    return "'" + text.replace(/'/g, "'\\''") + "'"
  }

  function refreshExistence() {
    root.existQueued = true
    root.pumpExistence()
  }

  function pumpExistence() {
    if (existProc.running || !root.existQueued) {
      return
    }
    root.existQueued = false
    const paths = []
    for (let i = 0; i < root.paths.length; i++) {
      const path = root.paths[i]
      if (path.length > 0 && paths.indexOf(path) < 0) {
        paths.push(path)
      }
    }
    root.existJobPaths = paths
    if (paths.length === 0) {
      root.exists = ({})
      return
    }
    const quoted = []
    for (let i = 0; i < paths.length; i++) {
      quoted.push(root.quote(paths[i]))
    }
    const script = "for p in " + quoted.join(" ") + "; do if test -d \"$p\"; then printf '1\\n'; else printf '0\\n'; fi; done"
    existProc.command = ["bash", "-lc", script]
    existProc.running = true
  }

  function finishExistence(code, text) {
    const paths = root.existJobPaths
    root.existJobPaths = []
    if (code === 0) {
      const lines = text.split("\n")
      const next = {}
      for (let i = 0; i < paths.length; i++) {
        next[paths[i]] = lines[i] === "1"
      }
      root.exists = next
    }
    root.pumpExistence()
  }

  function save() {
    const data = JSON.stringify({
      slots: root.paths
    })
    const escaped = data.replace(/'/g, "'\\''")
    Quickshell.execDetached(["bash", "-lc", "mkdir -p \"$(dirname " + file + ")\"; printf '%s' '" + escaped + "' > \"" + file + ".$$\" && mv \"" + file + ".$$\" \"" + file + "\""])
  }

  Process {
    id: readProc

    running: true
    command: ["bash", "-lc", "test -e " + root.file + " && cat " + root.file + " || printf '__missing__'"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (text.trim() === "__missing__") {
          root.loaded = true
          root.seed()
          return
        }
        try {
          const data = JSON.parse(text)
          root.paths = root.normalize(data.slots)
        } catch (e) {
          root.paths = root.emptySlots()
        }
        root.loaded = true
        root.refreshExistence()
      }
    }
  }

  Process {
    id: existProc

    running: false
    stdout: StdioCollector {
      id: existOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishExistence(code, existOut.text)
  }
}
