import QtQuick
import Quickshell
import Quickshell.Io
import QtQml.WorkerScript
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "explorer"
  align: "center"
  readonly property int cardOuterWidth: modelData ? Math.round(modelData.width * 0.6) : 1152
  readonly property int cardOuterHeight: modelData ? Math.round(modelData.height * 0.6) : 648
  cardWidth: root.cardOuterWidth - root.shadowPad * 2
  fixedCardHeight: root.cardOuterHeight - root.shadowPad * 2
  exclusiveFocus: true
  forceKeyboard: root.open
  typingActive: root.searchOpen
  popupOpen: root.bookmarkOpen || root.actionOpen
  scrollDriver: root.activeScroll

  readonly property string homeRoot: Quickshell.env("HOME") || ""
  readonly property string startDir: root.homeRoot + "/dev"
  readonly property int rowHeight: Math.round(24 * Theme.scale)
  readonly property string padZeros: "000000000000"
  readonly property int linkTargetChunkSize: 1000

  property string currentPath: ""
  property var currentEntries: []
  property bool currentDenied: false
  property bool loadingCurrent: false
  property bool slowRead: false
  property bool loadingParent: false
  property bool slowParent: false
  property bool loadingPreview: false
  property bool slowPreview: false
  property int selected: -1
  property var parentEntries: []
  property string previewPath: ""
  property var previewEntries: []
  property var currentAll: []
  property var parentAll: []
  property var previewAll: []
  property string previewKind: ""
  property string previewTarget: ""
  property string previewMime: ""
  property int previewLineCount: 0
  property string previewError: ""
  property string previewReason: ""
  property string previewText: ""
  property var previewMeta: ({})
  property string previewImagePath: ""
  property string previewImageState: ""
  property string previewImageSource: ""
  property bool previewTempActive: false
  property int previewGeneration: 0
  property var previewQueued: null
  property var previewJob: null
  property var convertQueued: null
  property bool previewBusy: false
  readonly property int previewMaxBytes: 1048576
  readonly property string previewTempPath: "/tmp/opencode/explorer-preview-" + Quickshell.processId + "-" + (root.screenId.length > 0 ? root.screenId.replace(/[^A-Za-z0-9_-]/g, "_") : "panel") + ".png"
  readonly property var ansiPalette: ["#45475a", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#cba6f7", "#94e2d5", "#bac2de", "#585b70", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#cba6f7", "#94e2d5", "#a6adc8"]
  property string pendingSelectName: ""
  property bool showHidden: true
  property var cursorMemory: ({})
  property string previousPath: ""
  property bool motionPending: false
  property var cache: ({})
  property var readQueue: []
  property bool readBusy: false
  property real readStarted: 0
  property int lastReadMs: 0
  property real parseStart: 0
  property int buildMs: 0
  property int sortMs: 0
  property var sortRequests: ({})
  property int sortSeq: 0
  property int sortToken: 0
  property var sortGroup: null
  property var parseJob: null
  property var linkJob: null
  property string parseText: ""
  property int parsePos: 0
  property var parseEntries: []
  property bool parseDenied: false
  property int parseReadMs: 0
  property var userNames: ({})
  property var groupNames: ({})
  property var selfGids: []
  property int selfUid: -1
  property bool searchOpen: false
  property string searchDraft: ""
  property string searchCommitted: ""
  property var searchMatches: []
  property int searchIndex: -1
  property int searchOriginIndex: -1
  property real searchOriginY: 0
  readonly property string searchQuery: root.searchOpen ? root.searchDraft : root.searchCommitted
  property string sortField: "name"
  property bool sortReverse: false
  property string linemode: "none"
  property string pendingPrefix: ""
  property bool bookmarkOpen: false
  property int bookmarkSelection: 0
  property bool actionOpen: false
  property int actionSelection: 0
  readonly property var pathActions: [
    {
      letter: "c",
      label: "Open in VS Code",
      argv: (path, dir) => ["code", path]
    },
    {
      letter: "t",
      label: "Kitty terminal here",
      argv: (path, dir) => ["kitty", "-d", dir]
    },
    {
      letter: "o",
      label: "Open with default app",
      argv: (path, dir) => ["xdg-open", path]
    },
    {
      letter: "y",
      label: "Copy path",
      argv: (path, dir) => ["wl-copy", path]
    },
    {
      letter: "v",
      label: "Edit in nvim",
      argv: (path, dir) => ["kitty", "-d", dir, "-e", "nvim", path]
    },
    {
      letter: "s",
      label: "Open in Strata",
      argv: (path, dir) => ["strata", dir]
    }
  ]
  property string flashText: ""
  property string dragPath: ""
  property var countCache: ({})
  property var countQueue: []
  property bool countBusy: false
  property SmoothScroll activeScroll: null

  function sortDescending() {
    return (root.sortField === "size" || root.sortField === "mtime") !== root.sortReverse
  }

  function sortLabel() {
    return root.sortField + (root.sortDescending() ? " ↓" : " ↑")
  }

  function rankExtensions(entries) {
    const ranks = new Map()
    const unique = []
    for (let i = 0; i < entries.length; i++) {
      const ext = entries[i].ext
      if (!ranks.has(ext)) {
        ranks.set(ext, 0)
        unique.push(ext)
      }
    }
    unique.sort()
    for (let i = 0; i < unique.length; i++) {
      ranks.set(unique[i], i)
    }
    for (let i = 0; i < entries.length; i++) {
      entries[i].extRank = ranks.get(entries[i].ext)
    }
  }

  function sortList(list, field, reverse) {
    const desc = (field === "size" || field === "mtime") !== reverse
    if (field === "ext" && list.length > 0 && list[0].extRank === undefined) {
      root.rankExtensions(list)
    }
    list.sort((a, b) => {
      if (a.isDir !== b.isDir) {
        return a.isDir ? -1 : 1
      }
      let result = 0
      if (field === "mtime") {
        result = a.mtime - b.mtime
      } else if (field === "size") {
        result = a.size - b.size
      } else if (field === "ext") {
        result = a.extRank - b.extRank
      } else {
        result = a.key < b.key ? -1 : a.key > b.key ? 1 : 0
      }
      if (desc) {
        result = -result
      }
      if (result !== 0) {
        return result
      }
      return a.key === b.key ? (a.name < b.name ? -1 : a.name > b.name ? 1 : 0) : a.key < b.key ? -1 : 1
    })
  }

  function packFor(holder, field) {
    if (!holder.pack) {
      const keys = []
      const names = []
      for (let i = 0; i < holder.source.length; i++) {
        const entry = holder.source[i]
        keys.push(entry.key)
        names.push(entry.name)
      }
      holder.pack = {
        keys: keys.join("\n"),
        names: names.join("\n"),
        values: {}
      }
    }
    const pack = holder.pack
    let values = pack.values[field]
    if (values === undefined) {
      values = ""
      if (field === "mtime" || field === "size" || field === "ext") {
        const list = []
        for (let i = 0; i < holder.source.length; i++) {
          const entry = holder.source[i]
          list.push(field === "mtime" ? entry.mtime : field === "size" ? entry.size : entry.ext)
        }
        values = list.join("\n")
      }
      pack.values[field] = values
    }
    return {
      count: holder.source.length,
      keys: pack.keys,
      names: pack.names,
      values: values
    }
  }

  function requestSort(source, field, reverse, holder, callback) {
    if (!sortWorker.ready || source.length === 0) {
      holder.pack = null
      root.sortList(source, field, reverse)
      callback(source)
      return
    }
    root.sortSeq += 1
    const id = root.sortSeq
    root.sortRequests[id] = {
      source: source,
      callback: callback
    }
    sortWorker.sendMessage({
      id: id,
      field: field,
      reverse: reverse,
      entries: root.packFor(holder, field)
    })
  }

  function finishSortReply(message) {
    const request = root.sortRequests[message.id]
    if (!request) {
      return
    }
    delete root.sortRequests[message.id]
    const source = request.source
    const count = source.length
    const width = message.width
    const order = message.order
    const sorted = new Array(count)
    for (let i = 0; i < count; i++) {
      let value = 0
      const base = i * width
      for (let d = 0; d < width; d++) {
        value = value * 10 + (order.charCodeAt(base + d) - 48)
      }
      sorted[i] = source[value]
    }
    request.callback(sorted)
  }

  function abandonSorts() {
    root.sortToken += 1
    root.sortGroup = null
  }

  function slotListing(slot) {
    if (slot === "current") {
      return root.cache[root.currentPath] || null
    }
    if (slot === "parent") {
      const path = root.parentOf(root.currentPath)
      return path === root.currentPath ? null : root.cache[path] || null
    }
    return root.previewPath.length > 0 ? root.cache[root.previewPath] || null : null
  }

  function deliveryTarget(role, path) {
    if (!root.open) {
      return false
    }
    if (role === "current") {
      return path === root.currentPath
    }
    if (role === "parent") {
      return path === root.parentOf(root.currentPath)
    }
    return path === root.previewPath
  }

  function applyListing(role, listing) {
    if (role === "current") {
      root.applyCurrent(listing)
    } else if (role === "parent") {
      root.parentAll = listing.entries
      root.parentEntries = root.filterEntries(listing.entries)
      root.loadingParent = false
      root.slowParent = false
      parentSlowTimer.stop()
      parentColumn.reveal(root.parentIndex())
    } else if (role === "preview") {
      root.previewAll = listing.entries
      root.previewEntries = root.filterEntries(listing.entries)
      root.loadingPreview = false
      root.slowPreview = false
      previewSlowTimer.stop()
      if (listing.denied) {
        root.previewError = "Permission denied"
        root.previewReason = "permission-denied"
      }
    }
  }

  function sortForDelivery(role, path, listing) {
    if (!listing) {
      return
    }
    const field = root.sortField
    const reverse = root.sortReverse
    if (listing.field === field && listing.reverse === reverse) {
      root.applyListing(role, listing)
      return
    }
    if (!listing.source) {
      listing.source = listing.entries
    }
    root.requestSort(listing.source, field, reverse, listing, sorted => {
      listing.entries = sorted
      listing.field = field
      listing.reverse = reverse
      if (field !== root.sortField || reverse !== root.sortReverse) {
        root.sortForDelivery(role, path, listing)
        return
      }
      if (!root.deliveryTarget(role, path)) {
        return
      }
      root.applyListing(role, listing)
    })
  }

  function applySort() {
    root.sortToken += 1
    const token = root.sortToken
    const entry = root.selectedEntry()
    const selectedName = entry ? entry.name : ""
    const currentListing = root.cache[root.currentPath] || null
    if (currentListing) {
      root.currentAll = currentListing.entries
    }
    const parentPath = root.parentOf(root.currentPath)
    const parentListing = parentPath === root.currentPath ? null : root.cache[parentPath] || null
    if (parentListing) {
      root.parentAll = parentListing.entries
    }
    const previewListing = root.previewPath.length > 0 ? root.cache[root.previewPath] || null : null
    if (previewListing) {
      root.previewAll = previewListing.entries
    }
    const group = {
      token: token,
      selectedName: selectedName,
      field: root.sortField,
      reverse: root.sortReverse,
      pending: 0,
      results: {},
      listings: {}
    }
    root.sortGroup = group
    const jobs = []
    const add = (slot, listing) => {
      if (!listing) {
        return
      }
      group.listings[slot] = listing
      for (let i = 0; i < jobs.length; i++) {
        if (jobs[i].listing === listing) {
          jobs[i].slots.push(slot)
          return
        }
      }
      jobs.push({
        listing: listing,
        slots: [slot]
      })
    }
    add("current", currentListing)
    add("parent", parentListing)
    add("preview", previewListing)
    group.pending = jobs.length
    if (jobs.length === 0) {
      root.finishSortGroup(token)
      return
    }
    for (let i = 0; i < jobs.length; i++) {
      const job = jobs[i]
      if (!job.listing.source) {
        job.listing.source = job.listing.entries
      }
      root.requestSort(job.listing.source, group.field, group.reverse, job.listing, sorted => root.finishSortJob(token, job, sorted))
    }
  }

  function finishSortJob(token, job, sorted) {
    const group = root.sortGroup
    if (!group || group.token !== token) {
      return
    }
    job.listing.entries = sorted
    job.listing.field = group.field
    job.listing.reverse = group.reverse
    for (let i = 0; i < job.slots.length; i++) {
      group.results[job.slots[i]] = sorted
    }
    group.pending -= 1
    if (group.pending === 0) {
      root.finishSortGroup(token)
    }
  }

  function finishSortGroup(token) {
    const group = root.sortGroup
    if (!group || group.token !== token) {
      return
    }
    root.sortGroup = null
    let currentApplied = false
    if (group.results.current !== undefined && root.slotListing("current") === group.listings.current) {
      root.currentAll = group.results.current
      currentApplied = true
    }
    if (group.results.parent !== undefined && root.slotListing("parent") === group.listings.parent) {
      root.parentAll = group.results.parent
    }
    if (group.results.preview !== undefined && root.slotListing("preview") === group.listings.preview) {
      root.previewAll = group.results.preview
    }
    root.currentAll = root.currentAll.slice(0)
    root.parentAll = root.parentAll.slice(0)
    root.previewAll = root.previewAll.slice(0)
    root.currentEntries = root.filterEntries(root.currentAll)
    root.parentEntries = root.filterEntries(root.parentAll)
    root.previewEntries = root.filterEntries(root.previewAll)
    if (currentApplied && group.selectedName.length > 0) {
      const found = root.entryIndex(root.currentEntries, group.selectedName)
      if (found >= 0) {
        root.selected = found
      }
    }
    currentColumn.reveal(root.selected)
    parentColumn.reveal(root.parentIndex())
    root.refreshSearch()
    if (currentApplied) {
      const currentName = root.selectedEntry() ? root.selectedEntry().name : ""
      if (currentName !== group.selectedName) {
        root.schedulePreview()
      }
    }
    root.requestVisibleCounts()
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
          entries.push({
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
          })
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
    root.buildMs = Date.now() - root.parseStart
    const job = root.parseJob
    const denied = root.parseDenied
    const ms = root.parseReadMs
    const field = root.sortField
    const reverse = root.sortReverse
    root.parseText = ""
    root.parseJob = null
    root.parseEntries = []
    const holder = {
      source: entries,
      pack: null
    }
    const sortStart = Date.now()
    root.requestSort(entries, field, reverse, holder, sorted => {
      root.sortMs = Date.now() - sortStart
      root.finishParse(job, sorted, denied, ms, field, reverse, holder)
    })
  }

  function finishParse(job, entries, denied, ms, field, reverse, holder) {
    const paths = []
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i]
      if (entry.isLink && !entry.broken && entry.targetType === "d") {
        paths.push(root.childPath(job.path, entry.name))
      }
    }
    if (paths.length === 0) {
      root.finishRead(job, entries, denied, ms, field, reverse, holder)
      return
    }
    root.linkJob = {
      job: job,
      entries: entries,
      denied: denied,
      ms: ms,
      field: field,
      reverse: reverse,
      holder: holder,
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
      root.finishRead(pending.job, pending.entries, pending.denied, pending.ms, pending.field, pending.reverse, pending.holder)
      return
    }
    const chunk = pending.paths.slice(pending.pos, pending.pos + root.linkTargetChunkSize)
    pending.pos += chunk.length
    statProc.command = ["stat", "-L", "-c", "%a\t%u\t%g\t%n", "--"].concat(chunk)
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
      if (t3 < 0) {
        continue
      }
      targets[root.baseName(line.slice(t3 + 1))] = {
        mode: line.slice(0, t1),
        uid: parseInt(line.slice(t1 + 1, t2)),
        gid: parseInt(line.slice(t2 + 1, t3))
      }
    }
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i]
      const target = targets[entry.name]
      if (entry.isLink && !entry.broken && target) {
        entry.targetMode = target.mode
        entry.targetUid = target.uid
        entry.targetGid = target.gid
      }
    }
  }

  function finishLinkPass(text) {
    const pending = root.linkJob
    if (!pending) {
      return
    }
    root.applyLinkTargets(pending.entries, text)
    root.runLinkChunk()
  }

  function findCommand(path) {
    return ["find", "-H", path, "-mindepth", "1", "-maxdepth", "1", "-printf", "%y\t%Y\t%l\t%s\t%T@\t%m\t%U\t%G\t%f\n"]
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

  function entryPerms(entry) {
    if (entry.isLink && entry.targetMode !== undefined) {
      return {
        mode: entry.targetMode,
        uid: entry.targetUid,
        gid: entry.targetGid
      }
    }
    return {
      mode: entry.mode,
      uid: entry.uid,
      gid: entry.gid
    }
  }

  function entryClassBits(entry) {
    const perms = root.entryPerms(entry)
    const perm = parseInt(perms.mode, 8)
    if (isNaN(perm)) {
      return -1
    }
    if (perms.uid === root.selfUid) {
      return (perm >> 6) & 7
    }
    if (root.selfGids.indexOf(perms.gid) >= 0) {
      return (perm >> 3) & 7
    }
    return perm & 7
  }

  function isEntryReadable(entry) {
    if (!entry || !entry.isDir || root.selfUid === 0 || root.selfUid < 0) {
      return true
    }
    const bits = root.entryClassBits(entry)
    if (bits < 0) {
      return true
    }
    return (bits & 5) === 5
  }

  function entryColor(entry) {
    if (!entry) {
      return Theme.text
    }
    if (entry.broken) {
      return Theme.red
    }
    if (!root.isEntryReadable(entry)) {
      return Theme.overlay
    }
    return entry.isDir ? Theme.primary : Theme.text
  }

  function parentOf(path) {
    if (!path || path === "/") {
      return "/"
    }
    const cut = path.lastIndexOf("/")
    return cut <= 0 ? "/" : path.slice(0, cut)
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

  function fileUri(path) {
    return "file://" + path.split("/").map(encodeURIComponent).join("/")
  }

  function wheelScroll(driver, event) {
    root.activeScroll = driver
    driver.wheel(event)
    event.accepted = true
  }

  function snapScrollAll() {
    parentColumn.scrollDriver.snap()
    currentColumn.scrollDriver.snap()
    previewColumn.scrollDriver.snap()
    textPreviewScroll.snap()
  }

  function scrollStateFor(column) {
    return {
      contentY: Math.round(column.contentY),
      maxScroll: Math.round(column.scrollDriver.maxScroll),
      animating: column.scrollDriver.animating
    }
  }

  function textScrollState() {
    return {
      contentY: Math.round(textPreview.contentY),
      maxScroll: Math.round(textPreviewScroll.maxScroll),
      animating: textPreviewScroll.animating
    }
  }

  function activeScrollName() {
    if (root.activeScroll === currentColumn.scrollDriver) {
      return "current"
    }
    if (root.activeScroll === parentColumn.scrollDriver) {
      return "parent"
    }
    if (root.activeScroll === previewColumn.scrollDriver) {
      return "preview"
    }
    if (root.activeScroll === textPreviewScroll) {
      return "text"
    }
    return ""
  }

  function beginDrag(path) {
    root.dragActive = true
    root.dragPath = path
  }

  function clearDrag() {
    root.dragActive = false
    root.dragPath = ""
  }

  function endDrag() {
    root.clearDrag()
    Panels.close()
  }

  function shortPath() {
    if (root.homeRoot.length > 0 && root.currentPath === root.homeRoot) {
      return "~"
    }
    if (root.homeRoot.length > 0 && root.currentPath.indexOf(root.homeRoot + "/") === 0) {
      return "~" + root.currentPath.slice(root.homeRoot.length)
    }
    return root.currentPath
  }

  function selectedEntry() {
    return root.currentEntries[root.selected] || null
  }

  function parentIndex() {
    const name = root.baseName(root.currentPath)
    for (let i = 0; i < root.parentEntries.length; i++) {
      if (root.parentEntries[i].name === name) {
        return i
      }
    }
    return -1
  }

  function reset() {
    root.abandonSorts()
    root.cache = ({})
    root.readQueue = []
    root.currentEntries = []
    root.parentEntries = []
    root.currentAll = []
    root.parentAll = []
    root.invalidatePreview()
    root.currentPath = ""
    root.selected = -1
    root.loadingCurrent = false
    root.slowRead = false
    root.loadingParent = false
    root.slowParent = false
    root.loadingPreview = false
    root.slowPreview = false
    parentSlowTimer.stop()
    previewSlowTimer.stop()
    root.pendingSelectName = ""
    root.showHidden = true
    root.cursorMemory = ({})
    root.previousPath = ""
    root.motionPending = false
    root.sortField = "name"
    root.sortReverse = false
    root.linemode = "none"
    root.pendingPrefix = ""
    root.bookmarkOpen = false
    root.bookmarkSelection = 0
    root.actionOpen = false
    root.actionSelection = 0
    root.flashText = ""
    root.countCache = ({})
    root.countQueue = []
    root.clearSearch()
  }

  function openAt(path) {
    root.currentPath = path
    root.currentEntries = []
    root.parentEntries = []
    root.invalidatePreview()
    root.selected = -1
    root.currentDenied = false
    root.countQueue = []
    root.loadCurrent("")
    root.loadParent()
  }

  function navigateTo(path, selectName) {
    if (path === root.currentPath) {
      return
    }
    root.rememberCursor()
    root.clearSearch()
    root.previousPath = root.currentPath
    root.currentPath = path
    root.currentEntries = []
    root.currentAll = []
    root.currentDenied = false
    root.parentEntries = []
    root.parentAll = []
    root.selected = -1
    root.invalidatePreview()
    root.motionPending = false
    root.pendingPrefix = ""
    root.countQueue = []
    root.loadCurrent(selectName)
    root.loadParent()
  }

  function loadCurrent(selectName) {
    root.pendingSelectName = selectName
    const hit = root.cache[root.currentPath]
    if (hit) {
      root.deliver("current", root.currentPath, hit)
      return
    }
    root.loadingCurrent = true
    root.slowRead = false
    slowTimer.restart()
    root.enqueueRead(root.currentPath, "current")
  }

  function applyCurrent(listing) {
    root.loadingCurrent = false
    root.slowRead = false
    slowTimer.stop()
    root.currentAll = listing.entries
    root.currentEntries = root.filterEntries(listing.entries)
    root.currentDenied = listing.denied
    let name = root.pendingSelectName
    if (name.length === 0 && root.cursorMemory[root.currentPath]) {
      name = root.cursorMemory[root.currentPath]
    }
    let index = 0
    if (name.length > 0) {
      const found = root.entryIndex(root.currentEntries, name)
      if (found >= 0) {
        index = found
      }
    }
    root.selected = root.currentEntries.length === 0 ? -1 : index
    root.pendingSelectName = ""
    currentColumn.reveal(root.selected)
    root.requestVisibleCounts()
  }

  function entryIndex(entries, name) {
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].name === name) {
        return i
      }
    }
    return -1
  }

  function isHiddenName(name) {
    return name.length > 0 && name.charAt(0) === "."
  }

  function filterEntries(entries) {
    if (root.showHidden) {
      return entries
    }
    const out = []
    for (let i = 0; i < entries.length; i++) {
      if (!root.isHiddenName(entries[i].name)) {
        out.push(entries[i])
      }
    }
    return out
  }

  function rememberCursor() {
    const entry = root.selectedEntry()
    if (root.currentPath.length > 0 && entry) {
      root.cursorMemory[root.currentPath] = entry.name
    }
  }

  function loadParent() {
    const path = root.parentOf(root.currentPath)
    if (path === root.currentPath) {
      root.parentEntries = []
      root.parentAll = []
      root.loadingParent = false
      root.slowParent = false
      parentSlowTimer.stop()
      return
    }
    const hit = root.cache[path]
    if (hit) {
      root.deliver("parent", path, hit)
      return
    }
    root.loadingParent = true
    root.slowParent = false
    parentSlowTimer.restart()
    root.enqueueRead(path, "parent")
  }

  function resetPreview() {
    root.previewKind = ""
    root.previewTarget = ""
    root.previewMime = ""
    root.previewLineCount = 0
    root.previewError = ""
    root.previewReason = ""
    root.previewText = ""
    root.previewMeta = ({})
    root.previewImagePath = ""
    root.previewImageState = ""
    root.previewImageSource = ""
    root.previewTempActive = false
    root.previewEntries = []
    root.previewAll = []
    root.previewPath = ""
    root.loadingPreview = false
    root.slowPreview = false
    previewSlowTimer.stop()
  }

  function invalidatePreview() {
    root.previewGeneration += 1
    root.previewQueued = null
    root.convertQueued = null
    previewTimer.stop()
    root.removePreviewTemp()
    root.resetPreview()
  }

  function schedulePreview() {
    root.invalidatePreview()
    const entry = root.selectedEntry()
    if (!entry) {
      return
    }
    const path = root.childPath(root.currentPath, entry.name)
    root.previewTarget = path
    if (entry.isDir) {
      root.previewKind = "dir"
      root.previewPath = path
    }
    previewTimer.restart()
  }

  function markPreviewDenied() {
    const entry = root.selectedEntry()
    if (!entry) {
      return
    }
    root.previewKind = "dir"
    root.previewTarget = root.childPath(root.currentPath, entry.name)
    root.previewPath = root.previewTarget
    root.previewEntries = []
    root.previewAll = []
    root.previewError = "Permission denied"
    root.previewReason = "permission-denied"
  }

  function markPreviewBroken() {
    const entry = root.selectedEntry()
    if (!entry) {
      return
    }
    root.previewKind = "meta"
    root.previewTarget = root.childPath(root.currentPath, entry.name)
    root.previewMime = ""
    root.previewMeta = {
      size: entry.size,
      mtime: entry.mtime
    }
    if (entry.targetType === "L") {
      root.previewError = "Symlink loop"
      root.previewReason = "symlink-loop"
    } else {
      root.previewError = "Symlink target is missing"
      root.previewReason = "target-missing"
    }
  }

  function loadPreview() {
    const entry = root.selectedEntry()
    if (!entry) {
      return
    }
    const path = root.childPath(root.currentPath, entry.name)
    if (path !== root.previewTarget) {
      return
    }
    if (entry.broken) {
      root.markPreviewBroken()
      return
    }
    if (entry.isDir) {
      if (!root.isEntryReadable(entry)) {
        root.markPreviewDenied()
        return
      }
      root.loadPreviewDir(path)
      return
    }
    root.previewQueued = {
      path: path,
      gen: root.previewGeneration,
      entry: entry
    }
    root.pumpPreview()
  }

  function loadPreviewDir(path) {
    const hit = root.cache[path]
    if (hit) {
      root.previewError = hit.denied ? "Permission denied" : ""
      root.previewReason = hit.denied ? "permission-denied" : ""
      root.deliver("preview", path, hit)
      return
    }
    root.previewEntries = []
    root.previewAll = []
    root.loadingPreview = true
    root.slowPreview = false
    previewSlowTimer.restart()
    root.enqueueRead(path, "preview")
  }

  function mimeCommand(path) {
    const script = "if command -v file >/dev/null 2>&1; then exec file -b --mime-type -- \"$1\"; else exec xdg-mime query filetype \"$1\"; fi"
    return ["sh", "-c", script, "sh", path]
  }

  function pumpPreview() {
    if (root.previewBusy) {
      return
    }
    const job = root.previewQueued
    root.previewQueued = null
    if (!job) {
      return
    }
    if (job.gen !== root.previewGeneration || job.path !== root.previewTarget) {
      root.pumpPreview()
      return
    }
    root.previewBusy = true
    root.previewJob = job
    mimeProc.job = job
    mimeProc.command = root.mimeCommand(job.path)
    mimeProc.running = true
  }

  function finishMime(code, text) {
    const job = root.previewJob
    root.previewBusy = false
    root.previewJob = null
    mimeProc.job = null
    if (job && job.gen === root.previewGeneration && job.path === root.previewTarget) {
      const mime = text.trim().split("\n")[0]
      root.previewMime = mime.length > 0 ? mime : "application/octet-stream"
      root.previewMeta = {
        size: job.entry.size,
        mtime: job.entry.mtime
      }
      if (job.entry.size > root.previewMaxBytes) {
        root.applyMeta(job, "")
      } else if (root.isImageName(job.entry.name) && root.previewMime.indexOf("image/") === 0) {
        const source = root.fileUri(job.path)
        root.previewKind = "image"
        root.previewImagePath = job.path
        root.previewImageSource = "native"
        if (previewImage.source === source && previewImage.status === Image.Error) {
          root.previewImageState = "converting"
          root.requestImageConvert(job.path)
        } else {
          root.previewImageState = previewImage.source === source && previewImage.status === Image.Ready ? "ready" : "loading"
        }
      } else if (code === 0 && root.isTextMime(root.previewMime)) {
        root.startText(job)
        return
      } else {
        root.applyMeta(job, code === 0 ? "" : "Cannot read file type")
      }
    }
    root.pumpPreview()
  }

  function startText(job) {
    root.previewBusy = true
    root.previewJob = job
    batProc.job = job
    batProc.command = ["bat", "--color=always", "--style=plain", "--theme", "Catppuccin Mocha", "--line-range", ":100", "--", job.path]
    batProc.running = true
  }

  function finishText(code, text) {
    const job = root.previewJob
    root.previewBusy = false
    root.previewJob = null
    batProc.job = null
    if (job && job.gen === root.previewGeneration && job.path === root.previewTarget) {
      if (code === 0) {
        root.previewKind = "text"
        root.previewLineCount = root.countLines(text)
        root.previewText = root.ansiToRich(text)
      } else {
        root.applyMeta(job, "Preview failed")
      }
    }
    root.pumpPreview()
  }

  function applyMeta(job, error) {
    root.previewKind = "meta"
    root.previewMeta = {
      size: job.entry.size,
      mtime: job.entry.mtime
    }
    root.previewError = error
  }

  function failImage(path) {
    if (root.previewKind !== "image" || path !== root.previewTarget || root.previewImageState === "converting") {
      return
    }
    if (root.previewImageSource === "converted") {
      root.previewKind = "meta"
      root.previewImageState = "error"
      root.previewError = "Cannot render this image"
      root.previewReason = "image-unsupported"
      root.removePreviewTemp(false)
      return
    }
    root.previewImageState = "converting"
    root.requestImageConvert(path)
  }

  function requestImageConvert(path) {
    root.convertQueued = {
      path: path,
      gen: root.previewGeneration
    }
    root.pumpImageConvert()
  }

  function pumpImageConvert() {
    if (convertProc.running) {
      return
    }
    const job = root.convertQueued
    root.convertQueued = null
    if (!job) {
      return
    }
    if (job.gen !== root.previewGeneration || job.path !== root.previewTarget || root.previewKind !== "image") {
      root.pumpImageConvert()
      return
    }
    convertProc.job = job
    convertProc.command = ["magick", job.path + "[0]", "-thumbnail", "1024x1024>", "png:" + root.previewTempPath]
    root.previewTempActive = true
    convertProc.running = true
  }

  function finishImageConvert(code) {
    const job = convertProc.job
    convertProc.job = null
    if (job && job.gen === root.previewGeneration && job.path === root.previewTarget && root.previewKind === "image") {
      if (code === 0) {
        root.previewImagePath = root.previewTempPath
        root.previewImageSource = "converted"
        root.previewImageState = "loading"
      } else {
        root.previewKind = "meta"
        root.previewImageState = "error"
        root.previewImageSource = ""
        root.previewError = "Cannot render this image"
        root.previewReason = "image-unsupported"
        root.removePreviewTemp(false)
      }
    } else {
      root.removePreviewTemp(true)
    }
    root.pumpImageConvert()
  }

  function stopImageConvert() {
    root.convertQueued = null
    if (convertProc.running) {
      convertProc.running = false
    }
    root.removePreviewTemp(false)
    tempCleanTimer.restart()
  }

  function removePreviewTemp(force) {
    if (!force && !root.previewTempActive) {
      return
    }
    Quickshell.execDetached(["rm", "-f", "--", root.previewTempPath])
    root.previewTempActive = false
  }

  function countLines(text) {
    if (text.length === 0) {
      return 0
    }
    const lines = text.split("\n")
    if (lines[lines.length - 1] === "") {
      lines.pop()
    }
    return lines.length
  }

  function extensionOf(name) {
    const cut = name.lastIndexOf(".")
    return cut < 0 ? "" : name.slice(cut + 1).toLowerCase()
  }

  function isImageName(name) {
    const ext = root.extensionOf(name)
    return ext === "png" || ext === "jpg" || ext === "jpeg" || ext === "webp" || ext === "svg" || ext === "gif"
  }

  function isTextMime(mime) {
    if (mime.indexOf("text/") === 0) {
      return true
    }
    if (mime.indexOf("+xml") >= 0 || mime.indexOf("+json") >= 0) {
      return true
    }
    const exact = {
      "application/json": true,
      "application/javascript": true,
      "application/xml": true,
      "application/x-nix": true,
      "application/x-shellscript": true,
      "application/x-yaml": true,
      "application/toml": true,
      "application/x-python": true,
      "application/x-ruby": true,
      "application/x-perl": true
    }
    return exact[mime] === true
  }

  function formatSize(bytes) {
    if (bytes < 1024) {
      return bytes + " B"
    }
    const units = ["KiB", "MiB", "GiB", "TiB"]
    let value = bytes
    let unit = -1
    do {
      value = value / 1024
      unit += 1
    } while (value >= 1024 && unit < units.length - 1)
    return (value >= 10 ? value.toFixed(0) : value.toFixed(1)) + " " + units[unit]
  }

  function twoDigits(value) {
    return value < 10 ? "0" + value : "" + value
  }

  function formatMtime(seconds) {
    const date = new Date(seconds * 1000)
    const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    const day = root.twoDigits(date.getDate())
    if (date.getFullYear() === new Date().getFullYear()) {
      return months[date.getMonth()] + " " + day + " " + root.twoDigits(date.getHours()) + ":" + root.twoDigits(date.getMinutes())
    }
    return date.getFullYear() + "-" + root.twoDigits(date.getMonth() + 1) + "-" + day
  }

  function humanSize(bytes) {
    if (bytes < 1024) {
      return bytes + "B"
    }
    const units = ["K", "M", "G", "T", "P"]
    let value = bytes
    let unit = -1
    do {
      value = value / 1024
      unit += 1
    } while (value >= 1024 && unit < units.length - 1)
    return (value >= 10 ? value.toFixed(0) : value.toFixed(1)) + units[unit]
  }

  function permissionText(entry) {
    if (!entry) {
      return ""
    }
    const bits = parseInt(entry.mode, 8)
    if (isNaN(bits)) {
      return entry.mode
    }
    const triple = value => {
      let out = ""
      out += value & 4 ? "r" : "-"
      out += value & 2 ? "w" : "-"
      out += value & 1 ? "x" : "-"
      return out
    }
    let out = (entry.isLink ? "l" : entry.isDir ? "d" : "-") + triple((bits >> 6) & 7) + triple((bits >> 3) & 7) + triple(bits & 7)
    if (bits & 2048) {
      out = out.slice(0, 3) + (out.charAt(3) === "x" ? "s" : "S") + out.slice(4)
    }
    if (bits & 1024) {
      out = out.slice(0, 6) + (out.charAt(6) === "x" ? "s" : "S") + out.slice(7)
    }
    if (bits & 512) {
      out = out.slice(0, 9) + (out.charAt(9) === "x" ? "t" : "T") + out.slice(10)
    }
    return out
  }

  function linemodeText(entry, basePath, mode) {
    if (!entry || mode.length === 0 || mode === "none") {
      return ""
    }
    if (mode === "mtime") {
      return root.formatMtime(entry.mtime)
    }
    if (mode === "permissions") {
      return root.permissionText(entry)
    }
    if (mode === "owner") {
      return entry.owner + ":" + entry.group
    }
    if (mode === "size") {
      if (!entry.isDir) {
        return root.humanSize(entry.size)
      }
      const path = basePath.length > 0 ? root.childPath(basePath, entry.name) : ""
      const count = root.countCache[path]
      if (count === undefined) {
        return ""
      }
      return count < 0 ? "?" : "" + count
    }
    return ""
  }

  function setSortKey(key) {
    let field = ""
    if (key === "n" || key === "N") {
      field = "name"
    } else if (key === "m" || key === "M") {
      field = "mtime"
    } else if (key === "s" || key === "S") {
      field = "size"
    } else if (key === "e" || key === "E") {
      field = "ext"
    }
    if (field.length === 0) {
      return false
    }
    root.sortField = field
    root.sortReverse = key === "N" || key === "M" || key === "S" || key === "E"
    root.applySort()
    return true
  }

  function setLinemodeKey(key) {
    let mode = ""
    if (key === "s") {
      mode = "size"
    } else if (key === "m") {
      mode = "mtime"
    } else if (key === "p") {
      mode = "permissions"
    } else if (key === "o") {
      mode = "owner"
    } else if (key === "n") {
      mode = "none"
    }
    if (mode.length === 0) {
      return false
    }
    root.linemode = mode
    root.countQueue = []
    if (mode === "size") {
      root.requestVisibleCounts()
    }
    return true
  }

  function toggleBookmark() {
    const entry = root.selectedEntry()
    if (!entry || !entry.isDir) {
      root.flashBookmarkHint("Only directories can be bookmarked")
      return false
    }
    return Bookmarks.toggle(root.childPath(root.currentPath, entry.name))
  }

  function flashBookmarkHint(text) {
    root.flashText = text
    flashTimer.restart()
  }

  function openBookmarkOverlay() {
    if (root.actionOpen) {
      return false
    }
    root.bookmarkOpen = true
    root.bookmarkSelection = 0
    Bookmarks.refreshExistence()
    return true
  }

  function closeBookmarkOverlay() {
    if (!root.bookmarkOpen) {
      return false
    }
    root.bookmarkOpen = false
    root.disarmExitClose()
    return true
  }

  function setBookmarkOverlay(value) {
    if (root.bookmarkOpen === value) {
      return false
    }
    if (value) {
      root.openBookmarkOverlay()
    } else {
      root.closeBookmarkOverlay()
    }
    return root.bookmarkOpen === value
  }

  function moveBookmarkSelection(delta) {
    if (!root.bookmarkOpen) {
      return false
    }
    const next = Math.max(0, Math.min(Bookmarks.slotCount - 1, root.bookmarkSelection + delta))
    if (next === root.bookmarkSelection) {
      return false
    }
    root.bookmarkSelection = next
    return true
  }

  function reorderBookmark(delta) {
    if (!root.bookmarkOpen) {
      return false
    }
    const moved = Bookmarks.moveAt(root.bookmarkSelection, delta)
    if (moved < 0) {
      return false
    }
    root.bookmarkSelection = moved
    return true
  }

  function deleteBookmark() {
    if (!root.bookmarkOpen) {
      return false
    }
    return Bookmarks.removeAt(root.bookmarkSelection)
  }

  function actionTarget() {
    const entry = root.selectedEntry()
    return entry ? root.childPath(root.currentPath, entry.name) : ""
  }

  function openActionOverlay() {
    const entry = root.selectedEntry()
    if (!entry || root.bookmarkOpen) {
      return false
    }
    root.actionOpen = true
    root.actionSelection = 0
    return true
  }

  function closeActionOverlay() {
    if (!root.actionOpen) {
      return false
    }
    root.actionOpen = false
    root.disarmExitClose()
    return true
  }

  function moveActionSelection(delta) {
    if (!root.actionOpen) {
      return false
    }
    const next = Math.max(0, Math.min(root.pathActions.length - 1, root.actionSelection + delta))
    if (next === root.actionSelection) {
      return false
    }
    root.actionSelection = next
    return true
  }

  function actionArgv(letter) {
    const entry = root.selectedEntry()
    if (!entry) {
      return null
    }
    const path = root.childPath(root.currentPath, entry.name)
    const dir = entry.isDir ? path : root.parentOf(path)
    for (let i = 0; i < root.pathActions.length; i++) {
      const action = root.pathActions[i]
      if (action.letter === letter) {
        return action.argv(path, dir)
      }
    }
    return null
  }

  function runAction(letter) {
    const argv = root.actionArgv(letter)
    if (!argv) {
      return false
    }
    root.actionOpen = false
    Quickshell.execDetached(argv)
    Panels.close()
    return true
  }

  function handleActionKey(text, key) {
    if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      const current = root.pathActions[root.actionSelection]
      if (current) {
        root.runAction(current.letter)
      }
    } else if (text === "j" || key === Qt.Key_Down) {
      root.moveActionSelection(1)
    } else if (text === "k" || key === Qt.Key_Up) {
      root.moveActionSelection(-1)
    } else if (key === Qt.Key_Escape) {
      root.closeActionOverlay()
    } else if (text.length === 1) {
      for (let i = 0; i < root.pathActions.length; i++) {
        if (root.pathActions[i].letter === text) {
          root.runAction(text)
          break
        }
      }
    }
    return true
  }

  function showBookmarkMissing(path) {
    root.invalidatePreview()
    root.previewKind = "bookmark-missing"
    root.previewTarget = path
  }

  function jumpToBookmark(number) {
    const path = Bookmarks.pathAt(number)
    if (path.length === 0 || jumpProc.running) {
      return false
    }
    jumpProc.job = path
    jumpProc.command = ["sh", "-c", "test -d \"$1\"", "sh", path]
    jumpProc.running = true
    return true
  }

  function finishBookmarkJump(code) {
    const path = jumpProc.job
    jumpProc.job = ""
    if (path.length === 0 || !root.open) {
      return
    }
    if (code !== 0) {
      root.showBookmarkMissing(path)
      return
    }
    if (path !== root.currentPath) {
      root.navigateTo(path, "")
    }
  }

  function handleBookmarkKey(text, key) {
    if (text === "j") {
      root.moveBookmarkSelection(1)
    } else if (text === "k") {
      root.moveBookmarkSelection(-1)
    } else if (text === "J") {
      root.reorderBookmark(1)
    } else if (text === "K") {
      root.reorderBookmark(-1)
    } else if (text === "d") {
      root.deleteBookmark()
    } else if (text === "B" || key === Qt.Key_Escape) {
      root.closeBookmarkOverlay()
    }
    return true
  }

  function requestVisibleCounts() {
    if (!root.open || root.linemode !== "size") {
      return
    }
    const start = currentColumn.firstVisible
    const end = Math.min(root.currentEntries.length, start + currentColumn.visibleCount)
    for (let i = start; i < end; i++) {
      const entry = root.currentEntries[i]
      if (!entry || !entry.isDir || !root.isEntryReadable(entry)) {
        continue
      }
      const path = root.childPath(root.currentPath, entry.name)
      if (root.countCache[path] !== undefined || root.countQueue.indexOf(path) >= 0) {
        continue
      }
      if (root.countQueue.length >= 64) {
        break
      }
      root.countQueue.push(path)
    }
    root.pumpCount()
  }

  function pumpCount() {
    if (root.countBusy || root.countQueue.length === 0 || root.linemode !== "size") {
      return
    }
    const path = root.countQueue.shift()
    root.countBusy = true
    countProc.job = path
    countProc.command = ["find", "-H", path, "-mindepth", "1", "-maxdepth", "1", "-printf", "."]
    countProc.running = true
  }

  function finishCount(code, text) {
    const path = countProc.job
    countProc.job = ""
    root.countBusy = false
    if (path) {
      const next = {}
      for (const key in root.countCache) {
        next[key] = root.countCache[key]
      }
      next[path] = code === 0 ? text.length : -1
      root.countCache = next
    }
    if (root.linemode === "size") {
      root.requestVisibleCounts()
    }
  }

  function hexChannel(value) {
    const text = value.toString(16)
    return text.length < 2 ? "0" + text : text
  }

  function rgbHex(r, g, b) {
    return "#" + root.hexChannel(r) + root.hexChannel(g) + root.hexChannel(b)
  }

  function parseHex(color) {
    return [parseInt(color.slice(1, 3), 16), parseInt(color.slice(3, 5), 16), parseInt(color.slice(5, 7), 16)]
  }

  function mixHex(from, to, amount) {
    const a = root.parseHex(from)
    const b = root.parseHex(to)
    return root.rgbHex(Math.round(a[0] + (b[0] - a[0]) * amount), Math.round(a[1] + (b[1] - a[1]) * amount), Math.round(a[2] + (b[2] - a[2]) * amount))
  }

  function ansiPaletteColor(index) {
    return root.ansiPalette[index]
  }

  function ansiColor(index) {
    if (index < 16) {
      return root.ansiPaletteColor(index)
    }
    if (index < 232) {
      const value = index - 16
      const levels = [0, 95, 135, 175, 215, 255]
      return root.rgbHex(levels[Math.floor(value / 36)], levels[Math.floor(value / 6) % 6], levels[value % 6])
    }
    const gray = 8 + (index - 232) * 10
    return root.rgbHex(gray, gray, gray)
  }

  function ansiReset(state) {
    state.fg = ""
    state.bold = false
    state.dim = false
    state.italic = false
    state.underline = false
  }

  function ansiExtended(params, start) {
    const mode = parseInt(params[start])
    if (mode === 5 && start + 1 < params.length) {
      return {
        color: root.ansiColor(parseInt(params[start + 1])),
        next: start + 2
      }
    }
    if (mode === 2 && start + 3 < params.length) {
      return {
        color: root.rgbHex(parseInt(params[start + 1]), parseInt(params[start + 2]), parseInt(params[start + 3])),
        next: start + 4
      }
    }
    return {
      color: "",
      next: params.length
    }
  }

  function ansiApply(state, params) {
    if (params.length === 0) {
      root.ansiReset(state)
      return
    }
    let i = 0
    while (i < params.length) {
      const code = parseInt(params[i])
      if (isNaN(code) || code === 0) {
        root.ansiReset(state)
      } else if (code === 1) {
        state.bold = true
      } else if (code === 2) {
        state.dim = true
      } else if (code === 3) {
        state.italic = true
      } else if (code === 4) {
        state.underline = true
      } else if (code === 22) {
        state.bold = false
        state.dim = false
      } else if (code === 23) {
        state.italic = false
      } else if (code === 24) {
        state.underline = false
      } else if (code >= 30 && code <= 37) {
        state.fg = root.ansiPaletteColor(code - 30)
      } else if (code >= 90 && code <= 97) {
        state.fg = root.ansiPaletteColor(code - 90 + 8)
      } else if (code === 39) {
        state.fg = ""
      } else if (code === 38) {
        const extended = root.ansiExtended(params, i + 1)
        if (extended.color.length > 0) {
          state.fg = extended.color
        }
        i = extended.next - 1
      } else if (code === 48) {
        const extended = root.ansiExtended(params, i + 1)
        i = extended.next - 1
      }
      i += 1
    }
  }

  function ansiWrap(text, state) {
    if (text.length === 0) {
      return ""
    }
    let body = text
    if (state.bold) {
      body = "<b>" + body + "</b>"
    }
    if (state.italic) {
      body = "<i>" + body + "</i>"
    }
    if (state.underline) {
      body = "<u>" + body + "</u>"
    }
    let color = state.fg
    if (state.dim) {
      color = root.mixHex(color.length > 0 ? color : "#cdd6f4", "#1e1e2e", 0.45)
    }
    if (color.length > 0) {
      body = "<font color=\"" + color + "\">" + body + "</font>"
    }
    return body
  }

  function escapeRich(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  }

  function ansiToRich(text) {
    const state = {
      fg: "",
      bold: false,
      dim: false,
      italic: false,
      underline: false
    }
    const length = text.length
    let out = ""
    let run = ""
    let i = 0
    function flush() {
      if (run.length === 0) {
        return
      }
      out += root.ansiWrap(root.escapeRich(run), state)
      run = ""
    }
    while (i < length) {
      const c = text.charAt(i)
      if (c === "\u001b") {
        flush()
        const kind = text.charAt(i + 1)
        if (kind === "[") {
          let end = i + 2
          while (end < length) {
            const code = text.charCodeAt(end)
            if (code >= 0x40 && code <= 0x7e) {
              break
            }
            end += 1
          }
          if (text.charAt(end) === "m") {
            const body = text.slice(i + 2, end)
            root.ansiApply(state, body.length === 0 ? [] : body.split(";"))
          }
          i = end + 1
        } else if (kind === "]") {
          let end = i + 2
          while (end < length) {
            const code = text.charCodeAt(end)
            if (code === 7) {
              end += 1
              break
            }
            if (code === 27 && text.charAt(end + 1) === "\\") {
              end += 2
              break
            }
            end += 1
          }
          i = end
        } else {
          i += 2
        }
        continue
      }
      if (c === "\n") {
        flush()
        out += "\n"
        i += 1
        continue
      }
      if (c === "\r") {
        i += 1
        continue
      }
      if (c === "\t") {
        run += "    "
        i += 1
        continue
      }
      run += c
      i += 1
    }
    flush()
    return "<pre style=\"white-space: pre-wrap; font-family: 'Noto Sans Mono';\">" + out + "</pre>"
  }

  function enqueueRead(path, role) {
    if (root.cache[path]) {
      root.deliver(role, path, root.cache[path])
      return
    }
    for (let i = 0; i < root.readQueue.length; i++) {
      if (root.readQueue[i].path === path && root.readQueue[i].role === role) {
        return
      }
    }
    root.readQueue.push({
      path: path,
      role: role
    })
    root.pumpRead()
  }

  function pumpRead() {
    if (root.readBusy || root.readQueue.length === 0) {
      return
    }
    const job = root.readQueue.shift()
    root.readBusy = true
    root.readStarted = Date.now()
    readProc.job = job
    readProc.command = root.findCommand(job.path)
    readProc.running = true
  }

  function deliver(role, path, listing) {
    if (!root.deliveryTarget(role, path)) {
      return
    }
    root.sortForDelivery(role, path, listing)
  }

  function finishRead(job, entries, denied, ms, field, reverse, holder) {
    root.readBusy = false
    readProc.job = null
    if (!job) {
      root.pumpRead()
      return
    }
    const listing = {
      entries: entries,
      denied: denied,
      field: field,
      reverse: reverse,
      source: holder ? holder.source : entries,
      pack: holder ? holder.pack : null
    }
    root.cache[job.path] = listing
    root.lastReadMs = ms
    root.deliver(job.role, job.path, listing)
    root.pumpRead()
  }

  function moveSelection(delta) {
    const count = root.currentEntries.length
    if (count === 0) {
      return false
    }
    const base = root.selected < 0 ? 0 : root.selected
    root.selected = Math.max(0, Math.min(count - 1, base + delta))
    currentColumn.reveal(root.selected)
    return true
  }

  function goFirst() {
    if (root.currentEntries.length === 0) {
      return false
    }
    root.selected = 0
    currentColumn.reveal(root.selected)
    return true
  }

  function goLast() {
    if (root.currentEntries.length === 0) {
      return false
    }
    root.selected = root.currentEntries.length - 1
    currentColumn.reveal(root.selected)
    return true
  }

  function moveHalfPage(direction) {
    const count = root.currentEntries.length
    if (count === 0) {
      return false
    }
    const step = Math.max(1, Math.floor(currentColumn.viewportRows / 2))
    const base = root.selected < 0 ? 0 : root.selected
    currentColumn.scrollTo(currentColumn.contentY + direction * step * root.rowHeight)
    root.selected = Math.max(0, Math.min(count - 1, base + direction * step))
    currentColumn.reveal(root.selected)
    return true
  }

  function pressG() {
    if (root.motionPending) {
      root.motionPending = false
      root.goFirst()
      return
    }
    root.motionPending = true
  }

  function clearMotion() {
    root.motionPending = false
  }

  function goHome() {
    if (root.homeRoot.length === 0 || root.currentPath === root.homeRoot) {
      return false
    }
    root.navigateTo(root.homeRoot, "")
    return true
  }

  function goPrevious() {
    if (root.previousPath.length === 0 || root.previousPath === root.currentPath) {
      return false
    }
    root.navigateTo(root.previousPath, "")
    return true
  }

  function setShowHidden(value) {
    if (root.showHidden === value) {
      return false
    }
    const name = root.selectedEntry() ? root.selectedEntry().name : ""
    root.showHidden = value
    root.currentEntries = root.filterEntries(root.currentAll)
    root.parentEntries = root.filterEntries(root.parentAll)
    root.previewEntries = root.filterEntries(root.previewAll)
    if (name.length > 0) {
      const found = root.entryIndex(root.currentEntries, name)
      if (found >= 0) {
        root.selected = found
      } else if (root.currentEntries.length === 0) {
        root.selected = -1
      } else {
        root.selected = Math.max(0, Math.min(root.selected, root.currentEntries.length - 1))
      }
    } else if (root.currentEntries.length === 0) {
      root.selected = -1
    } else if (root.selected < 0) {
      root.selected = 0
    }
    currentColumn.reveal(root.selected)
    parentColumn.reveal(root.parentIndex())
    root.refreshSearch()
    return true
  }

  function toggleHidden() {
    return root.setShowHidden(!root.showHidden)
  }

  function enterSelected() {
    const entry = root.selectedEntry()
    if (!entry || !entry.isDir) {
      return false
    }
    if (!root.isEntryReadable(entry)) {
      root.markPreviewDenied()
      return false
    }
    root.navigateTo(root.childPath(root.currentPath, entry.name), "")
    return true
  }

  function goParent() {
    if (root.currentPath === "/" || root.currentPath.length === 0) {
      return false
    }
    const name = root.baseName(root.currentPath)
    root.navigateTo(root.parentOf(root.currentPath), name)
    return true
  }

  function hasUpper(text) {
    for (let i = 0; i < text.length; i++) {
      if (text.charAt(i) !== text.charAt(i).toLowerCase()) {
        return true
      }
    }
    return false
  }

  function computeMatches(query) {
    const out = []
    if (query.length === 0) {
      return out
    }
    const sensitive = root.hasUpper(query)
    const needle = sensitive ? query : query.toLowerCase()
    for (let i = 0; i < root.currentEntries.length; i++) {
      const name = root.currentEntries[i].name
      if ((sensitive ? name : name.toLowerCase()).indexOf(needle) >= 0) {
        out.push(i)
      }
    }
    return out
  }

  function applySearchMatch(position) {
    root.searchIndex = position
    root.selected = root.searchMatches[position]
    currentColumn.reveal(root.selected)
  }

  function restoreSearchOrigin() {
    root.searchIndex = -1
    root.selected = root.searchOriginIndex
    currentColumn.scrollTo(root.searchOriginY)
  }

  function updateSearch() {
    root.searchMatches = root.computeMatches(root.searchDraft)
    if (root.searchDraft.length === 0 || root.searchMatches.length === 0) {
      root.restoreSearchOrigin()
      return
    }
    let position = 0
    for (let i = 0; i < root.searchMatches.length; i++) {
      if (root.searchMatches[i] >= root.searchOriginIndex) {
        position = i
        break
      }
    }
    root.applySearchMatch(position)
  }

  function refreshSearch() {
    root.searchMatches = root.computeMatches(root.searchCommitted)
    root.searchIndex = root.searchMatches.indexOf(root.selected)
  }

  function setSearchDraft(text) {
    if (!root.searchOpen) {
      return
    }
    root.searchDraft = text
    root.updateSearch()
  }

  function beginSearch() {
    if (root.searchOpen) {
      return true
    }
    root.searchOriginIndex = root.selected
    root.searchOriginY = currentColumn.contentY
    root.searchDraft = ""
    root.searchMatches = []
    root.searchIndex = -1
    root.searchOpen = true
    searchInput.text = ""
    Qt.callLater(() => searchInput.forceActiveFocus())
    return true
  }

  function commitSearch() {
    if (!root.searchOpen) {
      return false
    }
    const query = root.searchDraft
    root.searchOpen = false
    root.searchDraft = ""
    if (query.length > 0) {
      root.searchCommitted = query
    }
    root.refreshSearch()
    root.focusKeyCatcher()
    root.disarmExitClose()
    return true
  }

  function cancelSearch() {
    if (!root.searchOpen) {
      return false
    }
    root.searchOpen = false
    root.searchDraft = ""
    root.restoreSearchOrigin()
    root.refreshSearch()
    root.focusKeyCatcher()
    root.disarmExitClose()
    return true
  }

  function stepSearch(direction) {
    if (root.searchOpen || root.searchCommitted.length === 0) {
      return false
    }
    const matches = root.computeMatches(root.searchCommitted)
    root.searchMatches = matches
    if (matches.length === 0) {
      root.searchIndex = -1
      return false
    }
    const count = matches.length
    let position = matches.indexOf(root.selected)
    if (position >= 0) {
      position = (position + direction + count) % count
    } else if (direction > 0) {
      position = 0
      for (let i = 0; i < count; i++) {
        if (matches[i] > root.selected) {
          position = i
          break
        }
      }
    } else {
      position = count - 1
      for (let i = count - 1; i >= 0; i--) {
        if (matches[i] < root.selected) {
          position = i
          break
        }
      }
    }
    root.applySearchMatch(position)
    return true
  }

  function clearSearch() {
    if (root.searchOpen) {
      root.focusKeyCatcher()
      root.disarmExitClose()
    }
    root.searchOpen = false
    root.searchDraft = ""
    root.searchCommitted = ""
    root.searchMatches = []
    root.searchIndex = -1
    root.searchOriginIndex = -1
    root.searchOriginY = 0
  }

  function handleKey(text, ctrl, key) {
    if (root.dragActive) {
      root.endDrag()
      return true
    }
    if (root.actionOpen) {
      return root.handleActionKey(text, key)
    }
    if (root.bookmarkOpen) {
      return root.handleBookmarkKey(text, key)
    }
    if (root.motionPending && text !== "g") {
      root.clearMotion()
    }
    if (root.pendingPrefix.length > 0) {
      const prefix = root.pendingPrefix
      root.pendingPrefix = ""
      if (prefix === "sort") {
        root.setSortKey(text)
      } else {
        root.setLinemodeKey(text)
      }
      return true
    }
    if (ctrl && key === Qt.Key_D) {
      root.moveHalfPage(1)
    } else if (ctrl && key === Qt.Key_U) {
      root.moveHalfPage(-1)
    } else if (key >= Qt.Key_F1 && key <= Qt.Key_F12) {
      root.jumpToBookmark(key - Qt.Key_F1 + 1)
    } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      root.openActionOverlay()
    } else if (text === "g") {
      root.pressG()
    } else if (text === "G") {
      root.goLast()
    } else if (text === "j" || key === Qt.Key_Down) {
      root.moveSelection(1)
    } else if (text === "k" || key === Qt.Key_Up) {
      root.moveSelection(-1)
    } else if (text === "l" || key === Qt.Key_Right) {
      root.enterSelected()
    } else if (text === "h" || key === Qt.Key_Left) {
      root.goParent()
    } else if (text === "~") {
      root.goHome()
    } else if (text === "-") {
      root.goPrevious()
    } else if (text === ".") {
      root.toggleHidden()
    } else if (text === "b") {
      root.toggleBookmark()
    } else if (text === "B") {
      root.openBookmarkOverlay()
    } else if (text === "/") {
      root.beginSearch()
    } else if (text === ",") {
      root.pendingPrefix = "sort"
    } else if (text === "m") {
      root.pendingPrefix = "linemode"
    } else if (text === "n") {
      if (!root.stepSearch(1)) {
        return false
      }
    } else if (text === "N") {
      if (!root.stepSearch(-1)) {
        return false
      }
    } else if (text === "q") {
      Panels.close()
    } else {
      return false
    }
    return true
  }

  function visibleNames() {
    const out = []
    const start = currentColumn.firstVisible
    const end = Math.min(root.currentEntries.length, start + currentColumn.visibleCount)
    for (let i = start; i < end; i++) {
      out.push(root.currentEntries[i].name)
    }
    return out
  }

  function testState() {
    const entry = root.selectedEntry()
    return {
      open: root.open,
      path: root.currentPath,
      selection: root.selected,
      selectedName: entry ? entry.name : "",
      selectedIsDir: entry ? entry.isDir : false,
      selectedIsLink: entry ? entry.isLink : false,
      selectedBroken: entry ? entry.broken : false,
      selectedUnreadable: entry ? !root.isEntryReadable(entry) : false,
      selectedLinkTarget: entry ? entry.linkTarget : "",
      count: root.currentEntries.length,
      loading: root.loadingCurrent,
      slowRead: root.slowRead,
      spinnerVisible: root.loadingCurrent && root.slowRead,
      parentSlow: root.slowParent,
      parentSpinnerVisible: root.loadingParent && root.slowParent,
      previewSlow: root.slowPreview,
      previewSpinnerVisible: root.loadingPreview && root.slowPreview,
      denied: root.currentDenied,
      readMs: root.lastReadMs,
      buildMs: root.buildMs,
      sortMs: root.sortMs,
      hidden: root.showHidden,
      previousPath: root.previousPath,
      motionPending: root.motionPending,
      sort: root.sortField,
      sortReverse: root.sortReverse,
      sortLabel: root.sortLabel(),
      linemode: root.linemode,
      pendingPrefix: root.pendingPrefix,
      bookmarkOpen: root.bookmarkOpen,
      bookmarkSelection: root.bookmarkSelection,
      actionOpen: root.actionOpen,
      actionSelection: root.actionSelection,
      actionPath: root.actionTarget(),
      actionLetters: root.pathActions.map(action => action.letter),
      actionLabels: root.pathActions.map(action => action.label),
      flash: root.flashText,
      searchOpen: root.searchOpen,
      searchQuery: root.searchQuery,
      searchMatches: root.searchMatches,
      searchIndex: root.searchIndex,
      dragActive: root.dragActive,
      dragPath: root.dragPath,
      cursorMemory: root.cursorMemory,
      parentPath: root.parentOf(root.currentPath),
      parentSelection: root.parentIndex(),
      parentCount: root.parentEntries.length,
      previewPath: root.previewPath,
      previewCount: root.previewEntries.length,
      previewKind: root.previewKind,
      previewTarget: root.previewTarget,
      previewMime: root.previewMime,
      previewLineCount: root.previewLineCount,
      previewError: root.previewError,
      previewReason: root.previewReason,
      previewImageState: root.previewImageState,
      previewImageSource: root.previewImageSource,
      viewportRows: currentColumn.viewportRows,
      firstVisible: currentColumn.firstVisible,
      visibleCount: currentColumn.visibleCount,
      contentY: Math.round(currentColumn.contentY),
      contentHeight: Math.round(currentColumn.contentHeight),
      viewportHeight: Math.round(currentColumn.height),
      scrolls: {
        active: root.activeScrollName(),
        parent: root.scrollStateFor(parentColumn),
        current: root.scrollStateFor(currentColumn),
        preview: root.scrollStateFor(previewColumn),
        text: root.textScrollState()
      },
      visible: root.visibleNames()
    }
  }

  function testMove(delta) {
    return root.moveSelection(delta)
  }

  function testSelect(name) {
    const index = root.entryIndex(root.currentEntries, name)
    if (index < 0) {
      return false
    }
    root.selected = index
    currentColumn.reveal(index)
    return true
  }

  function testEnter() {
    return root.enterSelected()
  }

  function testLeave() {
    return root.goParent()
  }

  function testNavigate(path) {
    if (!path || path.charAt(0) !== "/") {
      return false
    }
    root.navigateTo(path, "")
    return true
  }

  function testScrollEnd() {
    currentColumn.scrollToEnd()
    return true
  }

  function testMotion(name) {
    root.clearMotion()
    if (name === "gg") {
      return root.goFirst()
    }
    if (name === "G") {
      return root.goLast()
    }
    if (name === "halfDown") {
      return root.moveHalfPage(1)
    }
    if (name === "halfUp") {
      return root.moveHalfPage(-1)
    }
    return false
  }

  function testHome() {
    return root.goHome()
  }

  function testBack() {
    return root.goPrevious()
  }

  function testHidden(value) {
    root.setShowHidden(value)
    return root.showHidden
  }

  function testSort(key) {
    return root.setSortKey(key)
  }

  function testLinemode(key) {
    return root.setLinemodeKey(key)
  }

  function testBookmark() {
    return root.toggleBookmark()
  }

  function testBookmarkOverlay(value) {
    return root.setBookmarkOverlay(value)
  }

  function testBookmarkMove(delta) {
    return root.moveBookmarkSelection(delta)
  }

  function testBookmarkReorder(delta) {
    return root.reorderBookmark(delta)
  }

  function testBookmarkDelete() {
    return root.deleteBookmark()
  }

  function testBookmarkJump(number) {
    return root.jumpToBookmark(number)
  }

  function testActionOpen() {
    return root.openActionOverlay()
  }

  function testActionMove(delta) {
    return root.moveActionSelection(delta)
  }

  function testActionRun(letter) {
    return root.runAction(letter)
  }

  function testActionClose() {
    return root.closeActionOverlay()
  }

  function testKey(text) {
    return root.handleKey(text, false, 0)
  }

  function testRow(index, column) {
    const target = column ? column : "current"
    let entries = root.currentEntries
    let basePath = root.currentPath
    if (target === "parent") {
      entries = root.parentEntries
      basePath = root.parentOf(root.currentPath)
    } else if (target === "preview") {
      entries = root.previewEntries
      basePath = root.previewPath
    }
    const entry = entries[index]
    if (!entry) {
      return null
    }
    return {
      column: target,
      index: index,
      name: entry.name,
      kind: entry.isDir ? "dir" : "file",
      isLink: entry.isLink,
      linemode: target === "current" ? root.linemodeText(entry, basePath, root.linemode) : "",
      size: entry.size,
      mtime: entry.mtime,
      mode: root.permissionText(entry),
      owner: entry.owner + ":" + entry.group
    }
  }

  function testSearch(query) {
    if (!root.searchOpen) {
      root.beginSearch()
    }
    searchInput.text = query
    return true
  }

  function testSearchCommit() {
    return root.commitSearch()
  }

  function testSearchCancel() {
    return root.cancelSearch()
  }

  function testSearchStep(direction) {
    if (direction !== "n" && direction !== "N") {
      return false
    }
    return root.stepSearch(direction === "N" ? -1 : 1)
  }

  onOpened: {
    root.reset()
    root.openAt(root.startDir)
    root.activeScroll = currentColumn.scrollDriver
    Bookmarks.refreshExistence()
  }

  onOpenChanged: {
    if (!root.open) {
      root.snapScrollAll()
      root.activeScroll = null
      root.abandonSorts()
      root.clearDrag()
      root.invalidatePreview()
      root.stopImageConvert()
    }
  }

  onSelectedChanged: root.schedulePreview()

  Connections {
    target: currentColumn

    function onFirstVisibleChanged() {
      root.requestVisibleCounts()
    }

    function onVisibleCountChanged() {
      root.requestVisibleCounts()
    }
  }

  onKeyPressed: event => {
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    if (root.handleKey(event.text, ctrl, event.key)) {
      event.accepted = true
    }
  }

  WorkerScript {
    id: sortWorker

    source: "ExplorerSortWorker.js"
    onMessage: message => root.finishSortReply(message)
  }

  Timer {
    id: flashTimer

    interval: 2200
    running: false
    onTriggered: root.flashText = ""
  }

  Timer {
    id: previewTimer

    interval: 120
    running: false
    onTriggered: root.loadPreview()
  }

  Timer {
    id: parseTimer

    interval: 0
    running: false
    onTriggered: root.parseChunk()
  }

  Timer {
    id: slowTimer

    interval: 150
    running: false
    onTriggered: if (root.loadingCurrent) {
      root.slowRead = true
    }
  }

  Timer {
    id: parentSlowTimer

    interval: 150
    running: false
    onTriggered: if (root.loadingParent) {
      root.slowParent = true
    }
  }

  Timer {
    id: previewSlowTimer

    interval: 150
    running: false
    onTriggered: if (root.loadingPreview) {
      root.slowPreview = true
    }
  }

  Timer {
    id: tempCleanTimer

    interval: 250
    running: false
    onTriggered: if (!root.open) {
      root.removePreviewTemp(true)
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
    id: jumpProc

    property string job: ""

    running: false
    stdout: StdioCollector {
      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishBookmarkJump(code)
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
      root.beginParse(job, readOut.text, code !== 0, ms)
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
    onExited: root.finishLinkPass(statOut.text)
  }

  Process {
    id: mimeProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: mimeOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishMime(code, mimeOut.text)
  }

  Process {
    id: batProc

    property var job: null

    running: false
    environment: ({
        "COLORTERM": "truecolor"
      })
    stdout: StdioCollector {
      id: batOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishText(code, batOut.text)
  }

  Process {
    id: convertProc

    property var job: null

    running: false
    stdout: StdioCollector {
      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishImageConvert(code)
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

  overlayData: Item {
    id: surface

    anchors.fill: parent

    Text {
      id: pathText

      anchors.left: parent.left
      anchors.right: searchBox.left
      anchors.top: parent.top
      anchors.leftMargin: root.contentPad
      anchors.rightMargin: Theme.gap
      anchors.topMargin: root.contentPad
      height: Math.round(20 * Theme.scale)
      text: root.shortPath()
      color: Theme.subtext
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSize
      font.weight: Font.Medium
      elide: Text.ElideMiddle
      verticalAlignment: Text.AlignVCenter
    }

    Rectangle {
      id: searchBox

      anchors.right: readSpinner.left
      anchors.rightMargin: Theme.gap
      anchors.verticalCenter: pathText.verticalCenter
      width: root.searchOpen ? Math.round(240 * Theme.scale) : 0
      height: Math.round(22 * Theme.scale)
      radius: height / 2
      color: Theme.surface
      visible: root.searchOpen
      border.width: searchInput.activeFocus ? Math.round(1 * Theme.scale) : 0
      border.color: Theme.primary

      Text {
        id: searchSlash

        anchors.left: parent.left
        anchors.leftMargin: Math.round(8 * Theme.scale)
        anchors.verticalCenter: parent.verticalCenter
        text: "/"
        color: Theme.primary
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
      }

      TextInput {
        id: searchInput

        anchors.left: searchSlash.right
        anchors.leftMargin: Math.round(5 * Theme.scale)
        anchors.right: parent.right
        anchors.rightMargin: Math.round(8 * Theme.scale)
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.text
        selectionColor: Theme.primary
        selectedTextColor: Theme.onAccent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        clip: true
        verticalAlignment: TextInput.AlignVCenter
        onTextChanged: root.setSearchDraft(text)
        onAccepted: root.commitSearch()
        Keys.onEscapePressed: event => {
          root.cancelSearch()
          event.accepted = true
        }

        cursorDelegate: Rectangle {
          width: Math.max(1, Math.round(Theme.scale))
          color: Theme.primary
        }

        Text {
          anchors.fill: parent
          visible: searchInput.text.length === 0
          text: "Search"
          color: Theme.overlay
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
          verticalAlignment: TextInput.AlignVCenter
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onClicked: searchInput.forceActiveFocus()
      }
    }

    Spinner {
      id: readSpinner

      anchors.right: parent.right
      anchors.rightMargin: root.contentPad
      anchors.verticalCenter: pathText.verticalCenter
      width: Math.round(14 * Theme.scale)
      height: width
      visible: root.loadingCurrent && root.slowRead
      running: visible
      layer.enabled: visible
      layer.samples: 4
    }

    Item {
      id: columnsArea

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: pathText.bottom
      anchors.bottom: parent.bottom
      anchors.leftMargin: root.contentPad
      anchors.rightMargin: root.contentPad
      anchors.topMargin: Theme.gap
      anchors.bottomMargin: root.contentPad

      Row {
        anchors.fill: parent
        spacing: 0

        ExplorerColumn {
          id: parentColumn

          width: Math.round(columnsArea.width / 8)
          height: parent.height
          entries: root.parentEntries
          cursor: root.parentIndex()
          busy: root.loadingParent && root.slowParent
          emptyText: ""
        }

        Rectangle {
          width: 1
          height: parent.height
          color: Theme.surfaceHigher
        }

        ExplorerColumn {
          id: currentColumn

          width: Math.round(columnsArea.width * 3 / 8)
          height: parent.height
          entries: root.currentEntries
          cursor: root.selected
          clickable: true
          highlightQuery: root.searchQuery
          linemode: root.linemode
          basePath: root.currentPath
          headerLabel: root.sortLabel()
          bookmarkNumber: name => Bookmarks.numberFor(root.childPath(root.currentPath, name))
          emptyText: root.loadingCurrent ? "" : (root.currentDenied ? "Permission denied" : "Empty")
          onRowClicked: index => {
            root.selected = index
            currentColumn.reveal(index)
          }
          onRowActivated: index => {
            root.selected = index
            const entry = root.selectedEntry()
            if (entry && entry.isDir) {
              root.enterSelected()
            } else if (entry) {
              root.openActionOverlay()
            }
          }
        }

        Rectangle {
          width: 1
          height: parent.height
          color: Theme.surfaceHigher
        }

        Item {
          id: previewPane

          readonly property int padding: Math.round(10 * Theme.scale)

          width: columnsArea.width - parentColumn.width - Math.round(columnsArea.width * 3 / 8) - 2
          height: parent.height

          ExplorerColumn {
            id: previewColumn

            anchors.fill: parent
            visible: root.previewKind === "dir"
            entries: root.previewEntries
            cursor: -1
            busy: root.loadingPreview && root.slowPreview
            emptyText: ""
          }

          Text {
            anchors.centerIn: parent
            visible: root.previewKind === "dir" && root.previewError.length > 0
            text: root.previewError
            color: Theme.red
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
          }

          Column {
            anchors.centerIn: parent
            width: parent.width - previewPane.padding * 2
            visible: root.previewKind === "bookmark-missing"
            spacing: Math.round(6 * Theme.scale)

            Text {
              width: parent.width
              text: "Bookmark missing"
              color: Theme.red
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSize
              horizontalAlignment: Text.AlignHCenter
            }

            Text {
              width: parent.width
              text: root.previewTarget
              color: Theme.overlay
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideMiddle
            }
          }

          Flickable {
            id: textPreview

            anchors.fill: parent
            anchors.margins: previewPane.padding
            visible: root.previewKind === "text"
            contentWidth: width
            contentHeight: textBody.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: false

            TextEdit {
              id: textBody

              width: textPreview.width
              height: contentHeight
              text: root.previewText
              textFormat: TextEdit.RichText
              readOnly: true
              selectByMouse: false
              activeFocusOnPress: false
              color: Theme.text
              font.family: "Noto Sans Mono"
              font.pixelSize: Math.round(11 * Theme.scale)
              wrapMode: TextEdit.Wrap
            }
          }

          SmoothScroll {
            id: textPreviewScroll

            target: textPreview
            anchors.fill: textPreview
          }

          MouseArea {
            anchors.fill: textPreview
            acceptedButtons: Qt.NoButton
            visible: textPreview.visible
            onWheel: event => root.wheelScroll(textPreviewScroll, event)
          }

          Item {
            anchors.fill: parent
            anchors.margins: previewPane.padding
            visible: root.previewKind === "image"

            Image {
              id: previewImage

              anchors.fill: parent
              source: root.previewImagePath.length > 0 ? root.fileUri(root.previewImagePath) : ""
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
              sourceSize.width: Math.max(1, Math.round(width * 2))

              onStatusChanged: {
                if (root.previewKind !== "image") {
                  return
                }
                if (status === Image.Loading) {
                  root.previewImageState = "loading"
                } else if (status === Image.Ready) {
                  root.previewImageState = "ready"
                } else if (status === Image.Error) {
                  root.failImage(root.previewTarget)
                } else {
                  root.previewImageState = "null"
                }
              }
            }
          }

          Column {
            anchors.fill: parent
            anchors.margins: previewPane.padding
            visible: root.previewKind === "meta"
            spacing: Math.round(6 * Theme.scale)

            Text {
              width: parent.width
              text: root.baseName(root.previewTarget)
              color: Theme.text
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSize
              font.weight: Font.Medium
              elide: Text.ElideMiddle
            }

            MetaLine {
              label: "Size"
              value: root.previewMeta.size === undefined ? "" : root.formatSize(root.previewMeta.size)
            }

            MetaLine {
              label: "Modified"
              value: root.previewMeta.mtime === undefined ? "" : root.formatMtime(root.previewMeta.mtime)
            }

            MetaLine {
              label: "MIME"
              value: root.previewMime
            }

            Text {
              width: parent.width
              visible: root.previewError.length > 0
              text: root.previewError
              color: Theme.red
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              wrapMode: Text.Wrap
            }
          }
        }
      }
    }

    Rectangle {
      id: bookmarkScrim

      anchors.fill: parent
      visible: root.bookmarkOpen
      color: Qt.rgba(0, 0, 0, 0.55)

      MouseArea {
        anchors.fill: parent
      }
    }

    Rectangle {
      id: bookmarkCard

      anchors.centerIn: parent
      visible: root.bookmarkOpen
      width: Math.min(parent.width - Math.round(80 * Theme.scale), Math.round(560 * Theme.scale))
      height: bookmarkBody.height + Math.round(24 * Theme.scale)
      radius: Theme.rowRadius
      color: Theme.surface
      border.width: Math.round(1 * Theme.scale)
      border.color: Theme.surfaceHigher

      Column {
        id: bookmarkBody

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Math.round(12 * Theme.scale)
        spacing: Math.round(2 * Theme.scale)

        Text {
          width: parent.width
          text: "Bookmarks"
          color: Theme.text
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSize
          font.weight: Font.Medium
        }

        Text {
          width: parent.width
          text: "j/k move · J/K reorder · d delete · Esc close"
          color: Theme.overlay
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
        }

        Repeater {
          model: Bookmarks.slotCount

          delegate: Rectangle {
            id: bookmarkRow

            required property int index

            readonly property string slotPath: Bookmarks.paths[index] || ""

            width: bookmarkBody.width
            height: root.rowHeight
            radius: Theme.rowRadius
            color: bookmarkRow.index === root.bookmarkSelection ? Theme.surfaceHigh : "transparent"

            Text {
              id: bookmarkNumber

              anchors.left: parent.left
              anchors.leftMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: Math.round(28 * Theme.scale)
              text: "F" + (bookmarkRow.index + 1)
              color: Theme.yellow
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              font.weight: Font.Medium
            }

            Text {
              anchors.left: bookmarkNumber.right
              anchors.right: parent.right
              anchors.rightMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              text: bookmarkRow.slotPath.length > 0 ? bookmarkRow.slotPath : "Empty"
              color: bookmarkRow.slotPath.length > 0 ? Theme.text : Theme.overlay
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              elide: Text.ElideMiddle
            }
          }
        }
      }
    }

    Rectangle {
      id: actionScrim

      anchors.fill: parent
      visible: root.actionOpen
      color: Qt.rgba(0, 0, 0, 0.55)

      MouseArea {
        anchors.fill: parent
      }
    }

    Rectangle {
      id: actionCard

      anchors.centerIn: parent
      visible: root.actionOpen
      width: Math.min(parent.width - Math.round(80 * Theme.scale), Math.round(480 * Theme.scale))
      height: actionBody.height + Math.round(24 * Theme.scale)
      radius: Theme.rowRadius
      color: Theme.surface
      border.width: Math.round(1 * Theme.scale)
      border.color: Theme.surfaceHigher

      Column {
        id: actionBody

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Math.round(12 * Theme.scale)
        spacing: Math.round(2 * Theme.scale)

        Text {
          width: parent.width
          text: "Path actions"
          color: Theme.text
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSize
          font.weight: Font.Medium
        }

        Text {
          width: parent.width
          text: root.actionTarget()
          color: Theme.subtext
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
          elide: Text.ElideMiddle
        }

        Text {
          width: parent.width
          text: "j/k move · Enter run · Esc close"
          color: Theme.overlay
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
        }

        Repeater {
          model: root.pathActions

          delegate: Rectangle {
            id: actionRow

            required property var modelData
            required property int index

            width: actionBody.width
            height: root.rowHeight
            radius: Theme.rowRadius
            color: actionRow.index === root.actionSelection ? Theme.surfaceHigh : "transparent"

            Text {
              id: actionLetter

              anchors.left: parent.left
              anchors.leftMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: Math.round(24 * Theme.scale)
              text: actionRow.modelData.letter
              color: Theme.yellow
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              font.weight: Font.Medium
            }

            Text {
              anchors.left: actionLetter.right
              anchors.right: parent.right
              anchors.rightMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              text: actionRow.modelData.label
              color: Theme.text
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              elide: Text.ElideRight
            }
          }
        }
      }
    }

    Rectangle {
      id: flashBanner

      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: root.contentPad
      width: flashLabel.implicitWidth + Math.round(24 * Theme.scale)
      height: Math.round(26 * Theme.scale)
      radius: height / 2
      color: Theme.surfaceHigh
      visible: root.flashText.length > 0

      Text {
        id: flashLabel

        anchors.centerIn: parent
        text: root.flashText
        color: Theme.yellow
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
      }
    }
  }

  component ExplorerColumn: Item {
    id: column

    property var entries: []
    property int cursor: -1
    property bool clickable: false
    property string emptyText: ""
    property string highlightQuery: ""
    property string linemode: ""
    property string basePath: ""
    property string headerLabel: ""
    property bool busy: false
    property var bookmarkNumber: null
    property alias scrollDriver: columnScroll
    signal rowClicked(int index)
    signal rowActivated(int index)

    readonly property int rowHeight: root.rowHeight
    readonly property int headerHeight: headerLabel.length > 0 ? Math.round(20 * Theme.scale) : 0
    readonly property int count: entries ? entries.length : 0
    readonly property int viewportRows: Math.max(1, Math.floor(view.height / rowHeight))
    readonly property int firstVisible: Math.max(0, Math.floor(view.contentY / rowHeight) - 2)
    readonly property int visibleCount: Math.min(Math.max(0, count - firstVisible), Math.ceil(view.height / rowHeight) + 4)
    readonly property real contentY: view.contentY
    readonly property real contentHeight: view.contentHeight
    readonly property var rowStops: {
      const out = []
      const h = column.rowHeight
      for (let i = 0; i < column.count; i++) {
        out.push(i * h)
      }
      return out
    }

    function reveal(index) {
      if (index < 0 || view.height <= 0) {
        return
      }
      columnScroll.snap()
      const top = index * rowHeight
      if (top < view.contentY) {
        view.contentY = top
      } else if (top + rowHeight > view.contentY + view.height) {
        view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, top + rowHeight - view.height))
      }
    }

    function scrollTo(y) {
      columnScroll.snap()
      view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, y))
    }

    function scrollToEnd() {
      columnScroll.snap()
      view.contentY = Math.max(0, view.contentHeight - view.height)
    }

    function escapeHtml(text) {
      return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function rowText(name) {
      if (column.highlightQuery.length === 0 || name.length === 0) {
        return column.escapeHtml(name)
      }
      const sensitive = root.hasUpper(column.highlightQuery)
      const needle = sensitive ? column.highlightQuery : column.highlightQuery.toLowerCase()
      const hay = sensitive ? name : name.toLowerCase()
      let out = ""
      let position = 0
      let hit = hay.indexOf(needle)
      while (hit >= 0) {
        out += column.escapeHtml(name.slice(position, hit))
        out += "<b><font color=\"" + Theme.yellow + "\">" + column.escapeHtml(name.slice(hit, hit + needle.length)) + "</font></b>"
        position = hit + needle.length
        hit = hay.indexOf(needle, position)
      }
      return out + column.escapeHtml(name.slice(position))
    }

    function lineText(entry) {
      if (!entry || column.linemode.length === 0) {
        return ""
      }
      return root.linemodeText(entry, column.basePath, column.linemode)
    }

    function bookmarkSlotFor(name) {
      if (!column.bookmarkNumber) {
        return 0
      }
      return column.bookmarkNumber(name)
    }

    clip: true

    Spinner {
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Math.round(6 * Theme.scale)
      anchors.rightMargin: Math.round(8 * Theme.scale)
      width: Math.round(14 * Theme.scale)
      height: width
      visible: column.busy
      running: visible
      layer.enabled: visible
      layer.samples: 4
      z: 5
    }

    Text {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Math.round(10 * Theme.scale)
      anchors.rightMargin: Math.round(8 * Theme.scale)
      height: column.headerHeight
      visible: column.headerHeight > 0
      text: column.headerLabel
      color: Theme.overlay
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSizeSmall
      font.bold: true
      verticalAlignment: Text.AlignVCenter
    }

    Flickable {
      id: view

      anchors.fill: parent
      anchors.topMargin: column.headerHeight
      contentWidth: width
      contentHeight: column.count * column.rowHeight
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: false
      clip: true

      Repeater {
        model: column.visibleCount

        delegate: Item {
          id: rowItem

          required property int index

          readonly property int entryIndex: column.firstVisible + rowItem.index
          readonly property var entry: column.entries[rowItem.entryIndex]
          readonly property int bookmarkSlot: rowItem.entry ? column.bookmarkSlotFor(rowItem.entry.name) : 0

          y: rowItem.entryIndex * column.rowHeight
          width: view.width
          height: column.rowHeight

          Drag.active: rowHover.drag.active && column.clickable
          Drag.dragType: Drag.Automatic
          Drag.supportedActions: Qt.CopyAction
          Drag.mimeData: rowItem.entry ? ({
              "text/uri-list": root.fileUri(root.childPath(column.basePath, rowItem.entry.name))
            }) : ({})
          Drag.onDragStarted: if (rowItem.entry) {
            root.beginDrag(root.childPath(column.basePath, rowItem.entry.name))
          }
          Drag.onDragFinished: root.endDrag()

          Rectangle {
            anchors.fill: parent
            anchors.leftMargin: Math.round(2 * Theme.scale)
            anchors.rightMargin: Math.round(2 * Theme.scale)
            radius: Theme.rowRadius
            color: rowItem.entryIndex === column.cursor ? Theme.surface : (rowHover.containsMouse ? Theme.surface : "transparent")
          }

          Text {
            anchors.left: parent.left
            anchors.leftMargin: Math.round(10 * Theme.scale)
            anchors.right: bookmarkBadge.visible ? bookmarkBadge.left : (lineField.visible ? lineField.left : parent.right)
            anchors.rightMargin: lineField.visible || bookmarkBadge.visible ? Math.round(6 * Theme.scale) : Math.round(8 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            text: rowItem.entry ? column.rowText(rowItem.entry.name) + (rowItem.entry.isLink ? " →" : "") : ""
            textFormat: column.highlightQuery.length > 0 ? Text.StyledText : Text.PlainText
            color: root.entryColor(rowItem.entry)
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            elide: Text.ElideRight
          }

          Rectangle {
            id: bookmarkBadge

            anchors.right: lineField.visible ? lineField.left : parent.right
            anchors.rightMargin: Math.round(6 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            width: bookmarkBadgeLabel.implicitWidth + Math.round(10 * Theme.scale)
            height: Math.round(16 * Theme.scale)
            radius: height / 2
            color: Theme.surfaceHigh
            visible: rowItem.bookmarkSlot > 0

            Text {
              id: bookmarkBadgeLabel

              anchors.centerIn: parent
              text: "F" + rowItem.bookmarkSlot
              color: Theme.yellow
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              font.weight: Font.Medium
            }
          }

          Text {
            id: lineField

            anchors.right: parent.right
            anchors.rightMargin: Math.round(8 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.round(parent.width * 0.55))
            text: column.lineText(rowItem.entry)
            visible: text.length > 0
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideLeft
          }

          MouseArea {
            id: rowHover

            anchors.fill: parent
            visible: column.clickable
            hoverEnabled: column.clickable
            cursorShape: Qt.PointingHandCursor
            drag.target: dragAnchor
            drag.threshold: 10
            onClicked: column.rowClicked(rowItem.entryIndex)
            onDoubleClicked: column.rowActivated(rowItem.entryIndex)
          }

          Item {
            id: dragAnchor

            width: 1
            height: 1
          }
        }
      }
    }

    SmoothScroll {
      id: columnScroll

      target: view
      snapStops: column.rowStops
      snapRows: 2
      anchors.fill: view
    }

    MouseArea {
      anchors.fill: view
      acceptedButtons: Qt.NoButton
      onWheel: event => root.wheelScroll(columnScroll, event)
    }

    Text {
      anchors.centerIn: parent
      visible: column.count === 0 && column.emptyText.length > 0
      text: column.emptyText
      color: Theme.overlay
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSize
    }
  }

  component MetaLine: Row {
    id: metaRow

    property string label: ""
    property string value: ""

    width: parent ? parent.width : 0
    height: Math.max(labelText.implicitHeight, valueText.implicitHeight)
    spacing: Theme.gap

    Text {
      id: labelText

      width: Math.round(84 * Theme.scale)
      text: metaRow.label
      color: Theme.overlay
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSize
    }

    Text {
      id: valueText

      width: metaRow.width - Math.round(84 * Theme.scale) - metaRow.spacing
      text: metaRow.value
      color: Theme.text
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSize
      wrapMode: Text.Wrap
    }
  }
}
