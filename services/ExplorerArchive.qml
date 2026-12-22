pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  signal indexed(string archive)
  signal extracted(string path, string file, string error)

  readonly property var compressedTars: [".tar.gz", ".tar.bz2", ".tar.xz", ".tar.zst", ".tgz", ".tbz", ".tbz2", ".txz", ".tzst"]
  readonly property var formats: root.compressedTars.concat([".zip", ".jar", ".7z", ".rar", ".tar", ".iso"])
  readonly property real compressedTarLimit: 256 * 1024 * 1024
  readonly property real extractLimit: 256 * 1024 * 1024
  readonly property string extractRoot: "/tmp/quickshell/explorer-archive-" + Quickshell.processId + "-" + Date.now()
  readonly property var months: ({
      Jan: 0,
      Feb: 1,
      Mar: 2,
      Apr: 3,
      May: 4,
      Jun: 5,
      Jul: 6,
      Aug: 7,
      Sep: 8,
      Oct: 9,
      Nov: 10,
      Dec: 11
    })
  property var archives: ({})
  property var indexQueue: []
  property var parse: null
  property var extractedFiles: ({})
  property var extractQueue: []
  property int extractSeq: 0

  function formatOf(name) {
    const lower = name.toLowerCase()
    return root.formats.find(suffix => lower.endsWith(suffix) && lower.length > suffix.length) || ""
  }

  function browsable(entry, size) {
    if (!entry || entry.isDir || entry.broken) {
      return false
    }
    const format = root.formatOf(entry.name)
    return format.length > 0 && !(root.compressedTars.indexOf(format) >= 0 && size > root.compressedTarLimit)
  }

  function locate(path) {
    for (const archive in root.archives) {
      if (path === archive) {
        return {
          archive: archive,
          inner: ""
        }
      }
      if (path.startsWith(archive + "/")) {
        return {
          archive: archive,
          inner: path.slice(archive.length + 1)
        }
      }
    }
    return null
  }

  function contains(path) {
    return root.locate(path) !== null
  }

  function register(path, size, mtime) {
    const stamp = size + ":" + mtime
    const known = root.archives[path]
    if (known && known.stamp === stamp) {
      return
    }
    root.archives[path] = {
      stamp: stamp,
      state: "pending",
      dirs: Object.create(null),
      error: ""
    }
    root.indexQueue.push(path)
    root.pumpIndex()
  }

  function recordOf(path) {
    const at = root.locate(path)
    return at ? root.archives[at.archive] : null
  }

  function ready(path) {
    const record = root.recordOf(path)
    return record !== null && record.state !== "pending"
  }

  function errorText(path) {
    const record = root.recordOf(path)
    return record ? record.error : ""
  }

  function listing(path) {
    const at = root.locate(path)
    if (!at) {
      return null
    }
    const record = root.archives[at.archive]
    if (record.state !== "ready") {
      return null
    }
    return record.dirs[at.inner] || null
  }

  function pumpIndex() {
    if (indexProc.running || root.parse !== null || root.indexQueue.length === 0) {
      return
    }
    const path = root.indexQueue.shift()
    indexProc.archive = path
    indexProc.command = ["env", "LC_ALL=C.UTF-8", "timeout", "30", "bsdtar", "--numeric-owner", "--passphrase", "x", "-tvf", path]
    indexProc.running = true
  }

  function decodeName(text) {
    let out = ""
    let bytes = ""
    const flush = () => {
      if (bytes.length > 0) {
        try {
          out += decodeURIComponent(bytes)
        } catch (error) {
          out += "�"
        }
        bytes = ""
      }
    }
    const simple = {
      a: "\x07",
      b: "\b",
      f: "\f",
      n: "\n",
      r: "\r",
      t: "\t",
      v: "\v",
      "\\": "\\"
    }
    for (let i = 0; i < text.length; i++) {
      const ch = text.charAt(i)
      if (ch === "\\" && /^[0-7]{3}$/.test(text.substr(i + 1, 3))) {
        const code = parseInt(text.substr(i + 1, 3), 8)
        bytes += "%" + (code < 16 ? "0" : "") + code.toString(16)
        i += 3
        continue
      }
      flush()
      if (ch === "\\" && simple[text.charAt(i + 1)] !== undefined) {
        out += simple[text.charAt(i + 1)]
        i += 1
      } else {
        out += ch
      }
    }
    flush()
    return out
  }

  function parseTime(month, day, clock) {
    const now = new Date()
    if (clock.indexOf(":") < 0) {
      return new Date(parseInt(clock), root.months[month], parseInt(day)).getTime() / 1000
    }
    const parts = clock.split(":")
    const date = new Date(now.getFullYear(), root.months[month], parseInt(day), parseInt(parts[0]), parseInt(parts[1]))
    if (date.getTime() > now.getTime() + 86400000) {
      date.setFullYear(now.getFullYear() - 1)
    }
    return date.getTime() / 1000
  }

  function modeBits(perms, isDir) {
    let bits = 0
    for (let i = 1; i < 10; i++) {
      bits = bits * 2 + (perms.charAt(i) === "-" ? 0 : 1)
    }
    return (bits | (isDir ? 0o500 : 0o400)).toString(8)
  }

  function makeEntry(name, isDir, isLink, linkTarget, size, mtime, perms) {
    return {
      name: name,
      key: ExplorerDir.sortKey(name, isDir),
      isDir: isDir,
      isLink: isLink,
      broken: false,
      targetType: isDir ? "d" : perms.charAt(0) === "p" ? "p" : "f",
      linkTarget: linkTarget,
      uid: ExplorerDir.selfUid,
      gid: -1,
      group: "",
      size: size,
      mtime: mtime,
      mode: root.modeBits(perms, isDir),
      owner: ExplorerDir.ownerName(ExplorerDir.selfUid),
      ext: ExplorerDir.extensionOf(name)
    }
  }

  function ensureDir(maps, dir, mtime) {
    if (maps[dir]) {
      return
    }
    maps[dir] = Object.create(null)
    const cut = dir.lastIndexOf("/")
    const parent = cut < 0 ? "" : dir.slice(0, cut)
    root.ensureDir(maps, parent, mtime)
    const name = dir.slice(cut + 1)
    if (!maps[parent][name]) {
      maps[parent][name] = root.makeEntry(name, true, false, "", 0, mtime, "drwxr-xr-x")
    }
  }

  function addLine(maps, line) {
    const match = /^(\S{10,11})\s+\d+\s+\d+\s+\d+\s+(\d+)\s+([A-Z][a-z]{2})\s+(\d+)\s+(\S+) (.*)$/.exec(line)
    if (!match) {
      return
    }
    const perms = match[1]
    const isLink = perms.charAt(0) === "l" || perms.charAt(0) === "h"
    let raw = match[6]
    let target = ""
    if (isLink) {
      const marker = perms.charAt(0) === "l" ? " -> " : " link to "
      const at = raw.indexOf(marker)
      if (at >= 0) {
        target = root.decodeName(raw.slice(at + marker.length))
        raw = raw.slice(0, at)
      }
    }
    const parts = root.decodeName(raw).split("/").filter(part => part.length > 0 && part !== ".")
    if (parts.length === 0 || parts.indexOf("..") >= 0) {
      return
    }
    const isDir = perms.charAt(0) === "d"
    const mtime = root.parseTime(match[3], match[4], match[5])
    const name = parts.pop()
    const dir = parts.join("/")
    root.ensureDir(maps, dir, mtime)
    if (isDir) {
      root.ensureDir(maps, dir.length > 0 ? dir + "/" + name : name, mtime)
      maps[dir][name] = root.makeEntry(name, true, false, "", 0, mtime, perms)
    } else {
      maps[dir][name] = root.makeEntry(name, false, isLink, target, parseInt(match[2]), mtime, perms)
    }
  }

  function finishIndex(code, text, errors) {
    const maps = Object.create(null)
    maps[""] = Object.create(null)
    root.parse = {
      path: indexProc.archive,
      code: code,
      errors: errors,
      lines: text.split("\n"),
      pos: 0,
      maps: maps
    }
    indexProc.archive = ""
    parseTimer.restart()
  }

  function parseChunk() {
    const job = root.parse
    if (!job) {
      return
    }
    const started = Date.now()
    while (job.pos < job.lines.length) {
      root.addLine(job.maps, job.lines[job.pos])
      job.pos += 1
      if (job.pos % 512 === 0 && Date.now() - started > 10) {
        parseTimer.restart()
        return
      }
    }
    root.parse = null
    const record = root.archives[job.path]
    if (record) {
      const dirs = Object.create(null)
      let count = 0
      for (const dir in job.maps) {
        dirs[dir] = Object.keys(job.maps[dir]).map(name => job.maps[dir][name])
        count += dirs[dir].length
      }
      if (/encrypt|passphrase/i.test(job.errors)) {
        record.state = "error"
        record.error = "Encrypted archive"
      } else if (job.code !== 0 && count === 0) {
        record.state = "error"
        record.error = "Cannot read archive"
      } else {
        record.state = "ready"
        record.dirs = dirs
      }
      root.indexed(job.path)
    }
    root.pumpIndex()
  }

  function extract(path) {
    const at = root.locate(path)
    const record = at ? root.archives[at.archive] : null
    if (!record || record.state !== "ready") {
      root.extracted(path, "", "Cannot extract")
      return
    }
    const key = record.stamp + ":" + path
    if (root.extractedFiles[key]) {
      root.extracted(path, root.extractedFiles[key], "")
      return
    }
    root.extractQueue = root.extractQueue.filter(job => job.path !== path)
    root.extractQueue.push({
      path: path,
      key: key,
      archive: at.archive,
      inner: at.inner
    })
    root.pumpExtract()
  }

  function pumpExtract() {
    if (extractProc.running || root.extractQueue.length === 0) {
      return
    }
    const job = root.extractQueue.pop()
    root.extractQueue = []
    root.extractSeq += 1
    job.dir = root.extractRoot + "/" + root.extractSeq
    extractProc.job = job
    extractProc.command = ["sh", "-c", "mkdir -p -- \"$1\" && cd -- \"$1\" && exec timeout 30 bsdtar --passphrase x -xqf \"$2\" -- \"$3\"", "sh", job.dir, job.archive, job.inner.replace(/[\\*?[]/g, ch => "\\" + ch)]
    extractProc.running = true
  }

  function finishExtract(code, errors) {
    const job = extractProc.job
    extractProc.job = null
    if (job) {
      if (code === 0) {
        const file = job.dir + "/" + job.inner
        root.extractedFiles[job.key] = file
        root.extracted(job.path, file, "")
      } else {
        root.extracted(job.path, "", /encrypt|passphrase/i.test(errors) ? "Encrypted file" : "Cannot extract")
      }
    }
    root.pumpExtract()
  }

  function sourcePath(path) {
    const record = root.recordOf(path)
    const file = record ? root.extractedFiles[record.stamp + ":" + path] : undefined
    return file || path
  }

  function reset() {
    root.archives = {}
    root.indexQueue = []
    root.parse = null
    parseTimer.stop()
    root.extractQueue = []
    root.extractedFiles = {}
    Quickshell.execDetached(["rm", "-rf", "--", root.extractRoot])
  }

  Component.onCompleted: Quickshell.execDetached(["sh", "-c", "for dir in /tmp/quickshell/explorer-archive-*; do base=${dir##*/explorer-archive-}; pid=${base%%-*}; if [ \"$dir\" != \"$2\" ] && { [ \"$pid\" = \"$1\" ] || [ ! -d \"/proc/$pid\" ]; }; then rm -rf -- \"$dir\"; fi; done", "sh", String(Quickshell.processId), root.extractRoot])

  Timer {
    id: parseTimer

    interval: 0
    running: false
    onTriggered: root.parseChunk()
  }

  Process {
    id: indexProc

    property string archive: ""

    running: false
    stdout: StdioCollector {
      id: indexOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      id: indexErr

      waitForEnd: true
    }
    onExited: code => root.finishIndex(code, indexOut.text, indexErr.text)
  }

  Process {
    id: extractProc

    property var job: null

    running: false
    stdout: StdioCollector {
      waitForEnd: true
    }
    stderr: StdioCollector {
      id: extractErr

      waitForEnd: true
    }
    onExited: code => root.finishExtract(code, extractErr.text)
  }
}
