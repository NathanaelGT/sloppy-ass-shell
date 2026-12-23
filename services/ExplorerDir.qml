pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  signal countReady(string path, int count)
  signal countsProgressed
  signal probeReady(string path, int count)

  readonly property string padZeros: "000000000000"
  readonly property int linkTargetChunkSize: 1000
  readonly property int countQueueLimit: 64
  readonly property int probeLimit: 20001
  readonly property int timeoutSeconds: 15
  readonly property var timeoutExitCodes: [9, 124, 137]

  property var userNames: ({})
  property var groupNames: ({})
  property var selfGids: []
  property int selfUid: -1

  property var readQueue: []
  property var activeJob: null
  property bool readBusy: false
  property real readStarted: 0
  property real parseStart: 0
  property var parseJob: null
  property string parseText: ""
  property int parsePos: 0
  property var parseEntries: []
  property bool parseDenied: false
  property int parseReadMs: 0
  property var linkJob: null

  property var countQueue: []
  property bool countBusy: false

  property var probeQueue: []
  property bool probeBusy: false

  property var headQueue: []
  property var headLatest: []
  property int headSeq: 0
  property var archiveWaits: []

  function bounded(command) {
    return ["timeout", "-k", "1", String(root.timeoutSeconds)].concat(command)
  }

  function timedOut(code) {
    return root.timeoutExitCodes.indexOf(code) >= 0
  }

  function request(path, role, owner) {
    if (ExplorerArchive.contains(path)) {
      root.archiveRequest({
        kind: "read",
        path: path,
        owner: owner
      })
      return
    }
    const active = root.activeJob
    if (active && active.owner === owner && active.path === path) {
      return
    }
    for (let i = 0; i < root.readQueue.length; i++) {
      const queued = root.readQueue[i]
      if (queued.owner === owner && queued.path === path) {
        if (role !== "preload") {
          queued.role = role
        }
        return
      }
    }
    root.readQueue.push({
      path: path,
      role: role,
      owner: owner
    })
    root.pumpRead()
  }

  function archiveRequest(job) {
    if (!ExplorerArchive.ready(job.path)) {
      root.archiveWaits.push(job)
      return
    }
    const listing = ExplorerArchive.listing(job.path)
    Qt.callLater(() => {
      if (job.kind === "probe") {
        root.probeReady(job.path, listing ? Math.min(listing.length, root.probeLimit - 1) : 0)
      } else {
        job.owner.receiveRead?.(job.path, listing ? listing.slice() : [], listing === null, 0, 0, false)
      }
    })
  }

  function serveArchiveWaits() {
    const waits = root.archiveWaits
    root.archiveWaits = []
    waits.forEach(job => {
      if (ExplorerArchive.contains(job.path)) {
        root.archiveRequest(job)
      }
    })
  }

  function clearReadQueue() {
    root.readQueue = []
  }

  function cancelRole(owner, role) {
    root.readQueue = root.readQueue.filter(job => job.owner !== owner || job.role !== role)
    root.headQueue = root.headQueue.filter(job => job.owner !== owner || job.role !== role)
    root.headLatest = root.headLatest.filter(entry => entry.owner !== owner || entry.role !== role)
    if (headProc.job && headProc.job.owner === owner && headProc.job.role === role) {
      headProc.job.canceled = true
    }
  }

  function requestProbe(path, urgent) {
    if (ExplorerArchive.contains(path)) {
      root.archiveRequest({
        kind: "probe",
        path: path
      })
      return
    }
    if (probeProc.job === path) {
      return
    }
    const at = root.probeQueue.indexOf(path)
    if (at >= 0) {
      if (!urgent || at === 0) {
        return
      }
      root.probeQueue.splice(at, 1)
    }
    if (urgent) {
      root.probeQueue.unshift(path)
    } else {
      root.probeQueue.push(path)
    }
    root.pumpProbe()
  }

  function requestHead(path, role, owner, count, reverse, hidden) {
    if (ExplorerArchive.contains(path)) {
      return
    }
    root.headSeq += 1
    const seq = root.headSeq
    root.headQueue = root.headQueue.filter(job => job.owner !== owner || job.role !== role)
    root.headLatest = root.headLatest.filter(entry => entry.owner !== owner || entry.role !== role)
    root.headLatest.push({
      owner: owner,
      role: role,
      seq: seq
    })
    root.headQueue.push({
      path: path,
      role: role,
      owner: owner,
      count: count,
      reverse: reverse,
      hidden: hidden,
      seq: seq
    })
    root.pumpHead()
  }

  function headCurrent(job) {
    if (!job || job.canceled === true) {
      return false
    }
    for (let i = 0; i < root.headLatest.length; i++) {
      const entry = root.headLatest[i]
      if (entry.owner === job.owner && entry.role === job.role) {
        return entry.seq === job.seq
      }
    }
    return false
  }

  function headCommand(job) {
    return [Quickshell.shellDir + "/services/explorer-head.sh", job.path, String(job.count), job.hidden ? "1" : "0", job.reverse ? "r" : ""]
  }

  function pumpHead() {
    if (headProc.job || root.headQueue.length === 0) {
      return
    }
    const job = root.headQueue.shift()
    headProc.job = job
    headProc.command = root.bounded(root.headCommand(job))
    headProc.running = true
  }

  function finishHead(text, timedOut) {
    const job = headProc.job
    headProc.job = null
    if (job && root.headCurrent(job)) {
      const entries = []
      const size = text.length
      let pos = 0
      while (pos < size) {
        let end = text.indexOf("\n", pos)
        if (end < 0) {
          end = size
        }
        const entry = end > pos ? root.entryAt(text, pos, end) : null
        if (entry) {
          entries.push(entry)
        }
        pos = end + 1
      }
      job.owner.receiveHead?.(job.role, job.path, entries, job.reverse, job.hidden, timedOut)
    }
    root.pumpHead()
  }

  function clearProbeQueue() {
    root.probeQueue = []
  }

  function pumpProbe() {
    if (root.probeBusy || root.probeQueue.length === 0) {
      return
    }
    const path = root.probeQueue.shift()
    root.probeBusy = true
    probeProc.job = path
    probeProc.command = root.bounded(["sh", "-c", "find -H \"$1\" -mindepth 1 -maxdepth 1 -printf . 2>/dev/null | head -c " + root.probeLimit + " | wc -c", "sh", path])
    probeProc.running = true
  }

  function finishProbe(text) {
    const path = probeProc.job
    probeProc.job = ""
    root.probeBusy = false
    const count = parseInt(text.trim())
    root.probeReady(path, isNaN(count) ? -1 : count)
    root.pumpProbe()
  }

  function finishRead(job, entries, denied, ms, buildMs, timedOut) {
    root.activeJob = null
    root.readBusy = false
    job.owner.receiveRead?.(job.path, entries, denied, ms, buildMs, timedOut)
    root.pumpRead()
  }

  function pumpRead() {
    if (root.readBusy || root.readQueue.length === 0) {
      return
    }
    let next = 0
    for (let i = 0; i < root.readQueue.length; i++) {
      if (root.readQueue[i].role !== "preload") {
        next = i
        break
      }
    }
    const job = root.readQueue.splice(next, 1)[0]
    root.activeJob = job
    root.readBusy = true
    root.readStarted = Date.now()
    readProc.job = job
    readProc.command = root.bounded(root.findCommand(job.path))
    readProc.running = true
  }

  function findCommand(path) {
    return ["find", "-H", path, "-ignore_readdir_race", "-mindepth", "1", "-maxdepth", "1", "-printf", "%y\t%Y\t%l\t%s\t%T@\t%m\t%U\t%G\t%f\n"]
  }

  function sortKey(name, isDir) {
    const lower = name.toLowerCase()
    const padded = lower.replace(/[0-9]+/g, digits => {
      const number = digits.replace(/^0+/, "") || "0"
      if (number.length >= root.padZeros.length) {
        return number
      }
      return root.padZeros.slice(0, root.padZeros.length - number.length) + number
    })
    return (isDir ? "0" : "1") + padded
  }

  function extensionOf(name) {
    const cut = name.lastIndexOf(".")
    return cut < 0 ? "" : name.slice(cut + 1).toLowerCase()
  }

  function baseName(path) {
    if (!path || path === "/") {
      return "/"
    }
    return path.slice(path.lastIndexOf("/") + 1)
  }

  function childPath(path, name) {
    return path === "/" ? "/" + name : path + "/" + name
  }

  function ownerName(uid) {
    return root.userNames[uid] || uid
  }

  function groupName(gid) {
    return root.groupNames[gid] || gid
  }

  function parsePasswd(text) {
    const names = {}
    const lines = text.split("\n")
    for (let i = 0; i < lines.length; i++) {
      const parts = lines[i].split(":")
      if (parts.length >= 3 && parts[0].length > 0) {
        names[parts[2]] = parts[0]
      }
    }
    root.userNames = names
  }

  function parseGroup(text) {
    const names = {}
    const lines = text.split("\n")
    for (let i = 0; i < lines.length; i++) {
      const parts = lines[i].split(":")
      if (parts.length >= 3 && parts[0].length > 0) {
        names[parts[2]] = parts[0]
      }
    }
    root.groupNames = names
  }

  function parseSelfStatus(text) {
    const lines = text.split("\n")
    const gids = []
    for (let i = 0; i < lines.length; i++) {
      if (lines[i].indexOf("Uid:") === 0) {
        const parts = lines[i].split(/\s+/)
        if (parts.length >= 3) {
          root.selfUid = parseInt(parts[2])
        }
      } else if (lines[i].indexOf("Gid:") === 0) {
        const parts = lines[i].split(/\s+/)
        if (parts.length >= 4) {
          gids.push(parseInt(parts[3]))
        }
      } else if (lines[i].indexOf("Groups:") === 0) {
        const parts = lines[i].slice(7).trim().split(/\s+/)
        for (let j = 0; j < parts.length; j++) {
          const gid = parseInt(parts[j])
          if (!isNaN(gid)) {
            gids.push(gid)
          }
        }
      }
    }
    root.selfGids = gids
  }

  function beginParse(job, text, denied, ms) {
    root.parseJob = job
    root.parseText = text
    root.parsePos = 0
    root.parseEntries = []
    root.parseDenied = denied
    root.parseReadMs = ms
    root.parseStart = Date.now()
    parseTimer.restart()
  }

  function entryAt(text, pos, end) {
    const t1 = text.indexOf("\t", pos)
    const t2 = t1 < 0 ? -1 : text.indexOf("\t", t1 + 1)
    const t3 = t2 < 0 ? -1 : text.indexOf("\t", t2 + 1)
    const t4 = t3 < 0 ? -1 : text.indexOf("\t", t3 + 1)
    const t5 = t4 < 0 ? -1 : text.indexOf("\t", t4 + 1)
    const t6 = t5 < 0 ? -1 : text.indexOf("\t", t5 + 1)
    const t7 = t6 < 0 ? -1 : text.indexOf("\t", t6 + 1)
    const t8 = t7 < 0 ? -1 : text.indexOf("\t", t7 + 1)
    if (t8 >= 0 && t8 < end) {
      const name = text.slice(t8 + 1, end)
      const type = text.slice(pos, t1)
      const linkTarget = text.slice(t2 + 1, t3)
      const targetType = text.slice(t1 + 1, t2)
      const isLink = type === "l"
      const isDir = isLink ? targetType === "d" : type === "d"
      const uid = parseInt(text.slice(t6 + 1, t7))
      const gid = parseInt(text.slice(t7 + 1, t8))
      const key = root.sortKey(name, isDir)
      return {
        name: name,
        key: key,
        isDir: isDir,
        isLink: isLink,
        broken: isLink && (targetType === "N" || targetType === "L"),
        targetType: targetType,
        linkTarget: linkTarget,
        uid: uid,
        gid: gid,
        group: root.groupName(gid),
        size: parseInt(text.slice(t3 + 1, t4)),
        mtime: parseFloat(text.slice(t4 + 1, t5)),
        mode: text.slice(t5 + 1, t6),
        owner: root.ownerName(uid),
        ext: root.extensionOf(name)
      }
    }
    return null
  }

  function parseChunk() {
    const text = root.parseText
    const entries = root.parseEntries
    const size = text.length
    const tickStart = Date.now()
    let lines = 0
    let pos = root.parsePos
    while (pos < size) {
      let end = text.indexOf("\n", pos)
      if (end < 0) {
        end = size
      }
      if (end > pos) {
        const entry = root.entryAt(text, pos, end)
        if (entry) {
          entries.push(entry)
        }
      }
      pos = end + 1
      lines += 1
      if (lines >= 2048 && Date.now() - tickStart > 10) {
        break
      }
    }
    root.parsePos = pos
    if (pos < size) {
      parseTimer.restart()
      return
    }
    const buildMs = Date.now() - root.parseStart
    const job = root.parseJob
    const denied = root.parseDenied
    const ms = root.parseReadMs
    root.parseText = ""
    root.parseJob = null
    root.parseEntries = []
    root.finishParse(job, entries, denied, ms, buildMs)
  }

  function finishParse(job, entries, denied, ms, buildMs) {
    const paths = []
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i]
      if (entry.isLink && !entry.broken) {
        paths.push(root.childPath(job.path, entry.name))
      }
    }
    if (paths.length === 0) {
      root.finishRead(job, entries, denied, ms, buildMs, false)
      return
    }
    root.linkJob = {
      job: job,
      entries: entries,
      denied: denied,
      ms: ms,
      buildMs: buildMs,
      paths: paths,
      pos: 0
    }
    root.runLinkChunk()
  }

  function runLinkChunk() {
    const pending = root.linkJob
    if (!pending) {
      return
    }
    if (pending.pos >= pending.paths.length) {
      root.linkJob = null
      root.finishRead(pending.job, pending.entries, pending.denied, pending.ms, pending.buildMs, false)
      return
    }
    const chunk = pending.paths.slice(pending.pos, pending.pos + root.linkTargetChunkSize)
    pending.pos += chunk.length
    statProc.command = root.bounded(["stat", "-L", "-c", "%a\t%u\t%g\t%.9Y\t%s\t%n", "--"].concat(chunk))
    statProc.running = true
  }

  function applyLinkTargets(entries, text) {
    const targets = {}
    const lines = text.split("\n")
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i]
      if (line.length === 0) {
        continue
      }
      const t1 = line.indexOf("\t")
      const t2 = t1 < 0 ? -1 : line.indexOf("\t", t1 + 1)
      const t3 = t2 < 0 ? -1 : line.indexOf("\t", t2 + 1)
      const t4 = t3 < 0 ? -1 : line.indexOf("\t", t3 + 1)
      const t5 = t4 < 0 ? -1 : line.indexOf("\t", t4 + 1)
      if (t5 < 0) {
        continue
      }
      const name = line.slice(t5 + 1)
      targets[root.baseName(name)] = {
        mode: line.slice(0, t1),
        uid: parseInt(line.slice(t1 + 1, t2)),
        gid: parseInt(line.slice(t2 + 1, t3)),
        mtime: parseFloat(line.slice(t3 + 1, t4)),
        size: parseInt(line.slice(t4 + 1, t5))
      }
    }
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i]
      const target = targets[entry.name]
      if (entry.isLink && !entry.broken && target) {
        entry.targetMode = target.mode
        entry.targetUid = target.uid
        entry.targetGid = target.gid
        entry.contentMtime = target.mtime
        entry.contentSize = target.size
      }
    }
  }

  function finishLinkPass(text, timedOut) {
    const pending = root.linkJob
    if (!pending) {
      return
    }
    if (timedOut) {
      root.linkJob = null
      root.finishRead(pending.job, [], true, pending.ms, pending.buildMs, true)
      return
    }
    root.applyLinkTargets(pending.entries, text)
    root.runLinkChunk()
  }

  function requestCounts(paths) {
    for (let i = 0; i < paths.length; i++) {
      const path = paths[i]
      if (ExplorerArchive.contains(path)) {
        const listing = ExplorerArchive.listing(path)
        if (listing) {
          root.countReady(path, listing.length)
        }
        continue
      }
      if (root.countQueue.indexOf(path) >= 0) {
        continue
      }
      if (root.countQueue.length >= root.countQueueLimit) {
        break
      }
      root.countQueue.push(path)
    }
    root.pumpCount()
  }

  function clearCountQueue() {
    root.countQueue = []
  }

  function pumpCount() {
    if (root.countBusy || root.countQueue.length === 0) {
      return
    }
    const path = root.countQueue.shift()
    root.countBusy = true
    countProc.job = path
    countProc.command = root.bounded(["find", "-H", path, "-mindepth", "1", "-maxdepth", "1", "-printf", "."])
    countProc.running = true
  }

  function finishCount(code, text) {
    const path = countProc.job
    countProc.job = ""
    root.countBusy = false
    if (path) {
      root.countReady(path, code === 0 ? text.length : -1)
    }
    root.countsProgressed()
  }

  Timer {
    id: parseTimer

    interval: 0
    running: false
    onTriggered: root.parseChunk()
  }

  Connections {
    target: ExplorerArchive

    function onIndexed(archive) {
      root.serveArchiveWaits()
    }
  }

  Process {
    id: countProc

    property string job: ""

    running: false
    stdout: StdioCollector {
      id: countOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishCount(code, countOut.text)
  }

  Process {
    id: headProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: headOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => {
      const timedOut = root.timedOut(code)
      root.finishHead(timedOut ? "" : headOut.text, timedOut)
    }
  }

  Process {
    id: probeProc

    property string job: ""

    running: false
    stdout: StdioCollector {
      id: probeOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishProbe(root.timedOut(code) ? "" : probeOut.text)
  }

  Process {
    id: readProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: readOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => {
      const job = readProc.job
      const ms = Date.now() - root.readStarted
      if (root.timedOut(code)) {
        root.finishRead(job, [], true, ms, 0, true)
        return
      }
      root.beginParse(job, readOut.text, code !== 0 && readOut.text.length === 0, ms)
    }
  }

  Process {
    id: statProc

    running: false
    stdout: StdioCollector {
      id: statOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishLinkPass(statOut.text, root.timedOut(code))
  }

  FileView {
    path: "/etc/passwd"
    watchChanges: false
    printErrors: false
    onLoaded: root.parsePasswd(text())
  }

  FileView {
    path: "/etc/group"
    watchChanges: false
    printErrors: false
    onLoaded: root.parseGroup(text())
  }

  FileView {
    path: "/proc/self/status"
    watchChanges: false
    printErrors: false
    onLoaded: root.parseSelfStatus(text())
  }
}
