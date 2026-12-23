import QtQuick
import Quickshell
import Quickshell.Io
import QtQml.WorkerScript
import "../theme"
import "../components"
import "../services"
import "../drivers"

PanelBase {
  id: root

  panelName: "explorer"
  align: "center"
  readonly property int cardOuterHeight: modelData ? Math.round(modelData.height * 0.6) : 648
  cardWidth: modelData ? modelData.width - Theme.barMargin * 2 : 1280
  concave: root.screenId === "eDP-1"
  fixedCardHeight: root.cardOuterHeight - root.shadowPad * 2
  exclusiveFocus: true
  forceKeyboard: root.open
  typingActive: root.searchOpen
  popupOpen: root.bookmarkOpen || root.actionOpen || root.zoxideOpen
  captureEscape: root.previewKeys
  cancelItem: tableFilterInput.activeFocus ? tableFilterBox : null
  onCancelRequested: {
    root.applyTableFilter()
    root.focusKeyCatcher()
    root.disarmExitClose()
  }
  scrollDriver: root.activeScroll

  readonly property string homeRoot: Quickshell.env("HOME") || ""
  readonly property string startDir: root.homeRoot + "/dev"
  readonly property int rowHeight: Math.round(24 * Theme.scale)

  property string currentPath: ""
  property var currentEntries: []
  property bool currentDenied: false
  property bool currentTimedOut: false
  property bool loadingCurrent: false
  property bool slowRead: false
  property bool loadingParent: false
  property bool slowParent: false
  property bool parentRefreshed: false
  property bool loadingPreview: false
  property bool slowPreview: false
  property int selected: -1
  property var parentEntries: []
  property string previewPath: ""
  property var previewEntries: []
  property var previewTables: []
  property int tableHover: -1
  property int tableSelection: 0
  property int tableColumn: 0
  property bool previewFocused: false
  readonly property bool previewIsPdf: root.previewKind === "image" && root.previewImageSource === "thumb" && root.previewMime === "application/pdf"
  readonly property bool previewKeys: root.previewFocused && (root.previewKind === "text" || root.previewKind === "sqlite" || root.previewIsPdf)
  readonly property int tableRowHeight: Math.round(40 * Theme.scale)
  readonly property var tableStops: root.previewTables.map((table, i) => i * root.tableRowHeight)
  property var tableOpen: null
  property int tableIndex: -1
  property int tablePage: 0
  property var tableRows: []
  property bool tableHasMore: false
  property int tableTotal: -1
  property int tableSort: -1
  property bool tableDesc: false
  property string tableFilter: ""
  property var tableAfters: []
  property bool tableLoading: false
  property string tableError: ""
  property int tableSeq: 0
  property var tableWidths: []
  readonly property int tableCursorThreshold: 100000
  readonly property bool tableCursor: root.tableOpen !== null && root.tableOpen.type !== "view" && (root.tableOpen.count < 0 || root.tableOpen.count >= root.tableCursorThreshold)
  readonly property int tableCellHeight: Math.round(26 * Theme.scale)
  readonly property int tableCellPad: Math.round(8 * Theme.scale)
  readonly property int previewEdgeRows: 1000000000
  readonly property var tableCellStops: root.tableRows.map((row, i) => i * root.tableCellHeight)
  readonly property bool tablePinned: root.tableOpen !== null && root.tableOpen.columns.length > 1 && root.tableOpen.columns[0].pk > 0
  readonly property int tablePinWidth: root.tablePinned ? root.tableColumnWidth(0) : 0
  readonly property var tableOffsets: {
    const out = []
    let x = 0
    const count = root.tableOpen ? root.tableOpen.columns.length : 0
    for (let i = 0; i < count; i++) {
      out.push(x)
      x += root.tableColumnWidth(i)
    }
    return out
  }
  property var currentAll: []
  property var parentAll: []
  property var previewAll: []
  property string previewKind: ""
  property string previewTarget: ""
  property string previewMime: ""
  property int previewLineCount: 0
  property int previewLineLimit: 0
  property int previewTotalLines: -1
  readonly property int textCountBytes: 102400
  property bool loadingMoreText: false
  property int textPendingLine: -1
  readonly property int textLineHeight: Math.ceil(textMetrics.height)
  readonly property int textVisibleLines: Math.max(1, Math.floor(previewPane.height / root.textLineHeight))
  readonly property int textBufferLines: 4
  readonly property int textMoreLines: 100
  readonly property int textScrollLines: 3
  readonly property string textLineNumbers: {
    const out = []
    for (let i = 1; i <= root.previewLineCount; i++) {
      out.push(i)
    }
    return out.join("\n")
  }
  readonly property var textLineStops: {
    const out = []
    for (let i = 0; i <= root.previewLineCount; i++) {
      out.push(i * root.textLineHeight)
    }
    return out
  }
  property string previewError: ""
  property string previewReason: ""
  property string previewText: ""
  property var previewMeta: ({})
  readonly property string previewPlaceholder: {
    if (root.previewKind === "text" && root.previewLineCount === 0) {
      return "Empty file"
    }
    if (root.previewKind === "sqlite" && root.previewTables.length === 0) {
      return "No tables"
    }
    if (root.previewKind === "dir" && root.previewError.length === 0 && root.previewEntries.length === 0 && root.previewPath.length > 0) {
      return root.loadingPreview || previewTimer.running ? "Loading…" : "Empty"
    }
    return ""
  }
  property string previewImagePath: ""
  property string previewImageState: ""
  property string previewImageSource: ""
  property var previewEntry: null
  property int previewGeneration: 0
  readonly property int previewMaxBytes: 1048576
  readonly property int pdfMaxBytes: 209715200
  readonly property string sqliteMime: "application/vnd.sqlite3"
  property string pendingSelectName: ""
  property bool showHidden: true
  property var cursorMemory: ({})
  property string previousPath: ""
  property bool motionPending: false
  property var cache: ({})
  property int lastReadMs: 0
  property int buildMs: 0
  property int sortMs: 0
  property var sortRequests: ({})
  property int sortSeq: 0
  readonly property int sortChunkChars: 4000000
  property int sortToken: 0
  property var sortGroup: null
  property bool openerHeld: false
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
  property bool actionOnCurrent: false
  property bool phoneMenu: false
  readonly property int zoxideLimit: 4
  property bool zoxideOpen: false
  property string zoxideDraft: ""
  property var zoxideResults: []
  property int zoxideSelection: 0
  property string zoxideStatus: ""
  property bool zoxideAcceptPending: false
  readonly property var sortKeys: ({
      n: "name",
      m: "mtime",
      s: "size",
      e: "ext"
    })
  readonly property var linemodeKeys: ({
      s: "size",
      m: "mtime",
      p: "permissions",
      o: "owner",
      n: "none"
    })
  readonly property var motions: ({
      gg: () => root.goFirst(),
      G: () => root.goLast(),
      halfDown: () => root.moveHalfPage(1),
      halfUp: () => root.moveHalfPage(-1)
    })
  readonly property var pathActions: [
    {
      letter: "c",
      icon: "brand-vscode",
      label: "Open in VS Code",
      argv: (path, dir) => ["code", path]
    },
    {
      letter: "t",
      icon: "terminal",
      label: "Kitty terminal here",
      argv: (path, dir) => ["kitty", "-d", dir]
    },
    {
      letter: "o",
      icon: "external-link",
      label: "Open with default app",
      argv: (path, dir) => ["xdg-open", path]
    },
    {
      letter: "y",
      icon: "copy",
      label: "Copy path",
      argv: (path, dir) => ["wl-copy", path]
    },
    {
      letter: "v",
      icon: "pencil",
      label: "Edit in nvim",
      argv: (path, dir) => ["kitty", "-d", dir, "-e", "nvim", path]
    },
    {
      letter: "s",
      icon: "app-window",
      label: "Open in Strata",
      argv: (path, dir) => ["strata", dir]
    },
    {
      letter: "p",
      icon: "upload",
      label: "Send to phone",
      phones: true
    }
  ]
  property string flashText: ""
  property string dragPath: ""
  property var countCache: ({})
  property var freshCounts: ({})
  property var probeCache: ({})
  property var readStamps: ({})
  property var watchedPaths: []
  property string previewStamp: ""
  property string previewImageStamp: ""
  property int previewPages: 1
  property var previewPageFiles: []
  property int pdfPagePending: 0
  readonly property var pageStops: {
    const out = []
    for (let i = 0; i < root.previewPages; i++) {
      out.push(i * pageView.height)
    }
    return out
  }
  property int selectionDirection: 1
  property int lastSelected: -1
  property var preloadImages: []
  readonly property int preloadReach: 4
  readonly property int preloadReachFast: 14
  readonly property int fastScrollGapMs: 220
  property real lastMoveAt: 0
  property bool fastScroll: false
  readonly property int preloadDirItems: 2000
  readonly property int largeDirItems: 20000
  readonly property int headDirItems: 5000
  property var headCache: ({})
  property var hoverTarget: null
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

  function chunkLines(list) {
    const chunks = []
    let lines = []
    let size = 0
    for (let i = 0; i < list.length; i++) {
      const text = String(list[i])
      if (size + text.length + 1 > root.sortChunkChars && lines.length > 0) {
        chunks.push(lines.join("\n"))
        lines = []
        size = 0
      }
      lines.push(text)
      size += text.length + 1
    }
    chunks.push(lines.join("\n"))
    return chunks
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
        keys: root.chunkLines(keys),
        names: root.chunkLines(names),
        values: {}
      }
    }
    const pack = holder.pack
    let values = pack.values[field]
    if (values === undefined) {
      values = [""]
      if (field === "mtime" || field === "size" || field === "ext") {
        const list = []
        for (let i = 0; i < holder.source.length; i++) {
          const entry = holder.source[i]
          list.push(field === "mtime" ? entry.mtime : field === "size" ? entry.size : entry.ext)
        }
        values = root.chunkLines(list)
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

  function entryFor(path) {
    const parent = root.parentOf(path)
    const listing = parent === path ? null : root.cache[parent]
    if (!listing) {
      return null
    }
    const list = listing.source || listing.entries
    if (list.length > root.largeDirItems) {
      return null
    }
    const name = root.baseName(path)
    for (let i = 0; i < list.length; i++) {
      if (list[i].name === name) {
        return list[i]
      }
    }
    return null
  }

  function stampFor(path) {
    const entry = root.entryFor(path)
    return entry ? root.stampMtime(entry) : null
  }

  function stampMtime(entry) {
    if (!entry.isLink) {
      return entry.mtime
    }
    return entry.contentMtime === undefined ? null : entry.contentMtime
  }

  function validListing(path) {
    const listing = root.cache[path]
    if (!listing) {
      return null
    }
    if (listing.watched && !listing.timedOut) {
      return listing
    }
    const entry = root.entryFor(path)
    if (entry && listing.stamp !== null && root.stampMtime(entry) === listing.stamp) {
      return listing
    }
    delete root.cache[path]
    return null
  }

  function stampOf(entry) {
    return previewCache.contentMtime(entry) + ":" + previewCache.contentSize(entry)
  }

  function isLargeListing(path) {
    const listing = root.cache[path]
    return (listing !== undefined && (listing.source || listing.entries).length > root.largeDirItems) || root.probeCache[path] > root.largeDirItems
  }

  function watchTargets() {
    const out = []
    if (!root.open || root.currentPath.length === 0) {
      return out
    }
    const add = path => {
      const listing = root.cache[path]
      if (path.length > 0 && out.indexOf(path) < 0 && !root.isLargeListing(path) && !(listing && listing.denied) && !ExplorerArchive.contains(path)) {
        out.push(path)
      }
    }
    add(root.currentPath)
    add(root.parentOf(root.currentPath))
    if (root.previewKind === "dir" && root.previewError.length === 0) {
      add(root.previewPath)
    }
    return out
  }

  function updateWatch() {
    const targets = root.watchTargets()
    for (const key in root.cache) {
      const listing = root.cache[key]
      if (targets.indexOf(key) < 0) {
        listing.watched = false
      } else if (!listing.watched && root.validListing(key)) {
        listing.watched = true
        if (key === root.previewPath) {
          root.requestRead(key, "preview")
        }
      }
    }
    root.watchedPaths = targets
    dirWatcher.paths = targets
  }

  function refreshDir(path) {
    if (!root.open) {
      return
    }
    delete root.cache[path]
    if (path === root.currentPath) {
      root.freshCounts = ({})
      root.loadCurrent(root.pendingSelectName)
    } else if (path === root.parentOf(root.currentPath)) {
      root.parentRefreshed = true
      root.loadParent()
    } else if (path === root.previewPath && root.previewKind === "dir") {
      root.loadPreviewDir(path)
    }
  }

  function releaseCaches() {
    preloadTimer.stop()
    preloadSettleTimer.stop()
    root.preloadImages = []
    root.cache = ({})
    root.readStamps = ({})
    root.probeCache = ({})
    root.headCache = ({})
    previewCache.clear()
    ExplorerArchive.reset()
    root.updateWatch()
  }

  function keepNear(map, path) {
    const kept = {}
    for (const key in map) {
      if (key === path || root.parentOf(key) === path) {
        kept[key] = map[key]
      }
    }
    return kept
  }

  function purgeCaches(path) {
    const parent = root.parentOf(path)
    for (const key in root.cache) {
      if (key !== path && key !== parent && root.parentOf(key) !== path) {
        delete root.cache[key]
      }
    }
    previewCache.purgeExcept(path)
    root.probeCache = root.keepNear(root.probeCache, path)
    root.headCache = root.keepNear(root.headCache, path)
    root.readStamps = ({})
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
      return path !== root.currentPath && path === root.parentOf(root.currentPath)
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
      const parentRefreshed = root.parentRefreshed
      root.parentRefreshed = false
      const entry = (root.currentDenied || root.currentTimedOut) && (!root.currentTimedOut || parentRefreshed) ? root.entryFor(root.currentPath) : null
      if (entry && entry.isDir && root.isEntryReadable(entry)) {
        root.refreshDir(root.currentPath)
      }
    } else if (role === "preview") {
      root.previewAll = listing.entries
      root.previewEntries = root.filterEntries(listing.entries)
      preloadTimer.restart()
      root.loadingPreview = false
      root.slowPreview = false
      previewSlowTimer.stop()
      if (listing.denied) {
        root.previewError = root.deniedText(root.previewPath, listing.timedOut)
        root.previewReason = ExplorerArchive.contains(root.previewPath) ? "archive-error" : (listing.timedOut ? "timed-out" : "permission-denied")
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
    const currentName = root.selectedEntry() ? root.selectedEntry().name : ""
    const previewUnlisted = root.previewKind === "dir" && !root.cache[root.previewPath]
    if (previewUnlisted || (currentApplied && currentName !== group.selectedName)) {
      root.schedulePreview()
    }
    root.requestVisibleCounts()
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
    if (perms.uid === ExplorerDir.selfUid) {
      return (perm >> 6) & 7
    }
    if (ExplorerDir.selfGids.indexOf(perms.gid) >= 0) {
      return (perm >> 3) & 7
    }
    return perm & 7
  }

  function opensAsDir(entry) {
    return entry.isDir || (entry.targetType === "f" && ExplorerArchive.browsable(entry, previewCache.contentSize(entry)) && !ExplorerArchive.contains(root.currentPath))
  }

  function registerArchive(path, entry) {
    if (!entry.isDir && root.opensAsDir(entry)) {
      ExplorerArchive.register(path, previewCache.contentSize(entry), previewCache.contentMtime(entry))
    }
  }

  function deniedText(path, timedOut) {
    return ExplorerArchive.errorText(path) || (timedOut ? "Timed out" : "Permission denied")
  }

  function isEntryReadable(entry) {
    if (!entry || !entry.isDir || ExplorerDir.selfUid === 0 || ExplorerDir.selfUid < 0) {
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
    pageScroll.snap()
    tableScroll.snap()
    tableGridScroll.snap()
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
    if (root.activeScroll === pageScroll) {
      return "pages"
    }
    if (root.activeScroll === tableScroll) {
      return "tables"
    }
    return ""
  }

  function beginDrag(path) {
    if (ExplorerArchive.contains(path)) {
      return
    }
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

  function shortPath(path) {
    if (root.homeRoot.length > 0 && path === root.homeRoot) {
      return "~"
    }
    if (root.homeRoot.length > 0 && path.indexOf(root.homeRoot + "/") === 0) {
      return "~" + path.slice(root.homeRoot.length)
    }
    return path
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
    root.readStamps = ({})
    previewCache.clear()
    ExplorerDir.clearReadQueue()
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
    root.parentRefreshed = false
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
    root.actionOnCurrent = false
    root.phoneMenu = false
    root.closeZoxideOverlay()
    root.flashText = ""
    root.countCache = ({})
    root.freshCounts = ({})
    root.probeCache = ({})
    root.headCache = ({})
    ExplorerDir.clearCountQueue()
    ExplorerDir.clearProbeQueue()
    root.clearSearch()
  }

  function takeReveal() {
    const reveal = Panels.explorerReveal
    if (reveal.length === 0) {
      return false
    }
    Panels.explorerReveal = ""
    root.cursorMemory[root.parentOf(reveal)] = root.baseName(reveal)
    root.openAt(root.parentOf(reveal))
    return true
  }

  function openAt(path) {
    root.currentPath = path
    root.currentEntries = []
    root.freshCounts = ({})
    root.parentEntries = []
    root.invalidatePreview()
    root.selected = -1
    root.currentDenied = false
    root.currentTimedOut = false
    root.parentRefreshed = false
    ExplorerDir.clearCountQueue()
    root.loadCurrent("")
    root.loadParent()
  }

  function cancelReads() {
    ExplorerDir.cancelRole(root, "current")
    ExplorerDir.cancelRole(root, "parent")
    ExplorerDir.cancelRole(root, "preview")
    ExplorerDir.cancelRole(root, "preload")
  }

  function navigateTo(path, selectName) {
    if (path === root.currentPath) {
      return
    }
    const seed = root.previewPath === path ? root.previewAll : []
    root.cancelReads()
    root.purgeCaches(path)
    root.rememberCursor()
    root.clearSearch()
    root.previousPath = root.currentPath
    root.currentPath = path
    root.currentEntries = []
    root.currentAll = []
    root.freshCounts = ({})
    root.currentDenied = false
    root.currentTimedOut = false
    root.parentEntries = []
    root.parentAll = []
    root.selected = -1
    root.parentRefreshed = false
    root.invalidatePreview()
    root.motionPending = false
    root.pendingPrefix = ""
    ExplorerDir.clearCountQueue()
    root.updateWatch()
    root.loadCurrent(selectName, seed)
    root.loadParent()
  }

  function loadCurrent(selectName, seed) {
    root.pendingSelectName = selectName
    const hit = root.validListing(root.currentPath)
    if (hit) {
      root.deliver("current", root.currentPath, hit)
      return
    }
    root.loadingCurrent = true
    root.slowRead = false
    slowTimer.restart()
    if (seed && seed.length > 0) {
      root.receiveHead("current", root.currentPath, seed, root.sortReverse, root.showHidden, false)
    } else if (root.selected < 0 && root.wantsHead(root.currentPath)) {
      root.requestHead(root.currentPath, "current", currentColumn)
    }
    root.enqueueRead(root.currentPath, "current")
  }

  function wantsHead(path) {
    return root.sortField === "name" && root.probeCache[path] > root.headDirItems
  }

  function requestHead(path, role, column) {
    ExplorerDir.requestHead(path, role, root, column.viewportRows * 2, root.sortReverse, root.showHidden)
  }

  function validHead(path) {
    const record = root.headCache[path]
    return record && root.sortField === "name" && record.reverse === root.sortReverse && record.hidden === root.showHidden ? record.entries : null
  }

  function receiveHead(role, path, entries, reverse, hidden, timedOut) {
    if (role !== "current" && !timedOut) {
      root.headCache[path] = {
        entries: entries,
        reverse: reverse,
        hidden: hidden
      }
    }
    if (role === "preload" || !root.deliveryTarget(role, path)) {
      return
    }
    if (role === "current") {
      if (!root.loadingCurrent || root.selected >= 0 || entries.length === 0) {
        return
      }
      root.currentAll = entries
      root.currentEntries = root.filterEntries(entries)
      const name = root.pendingSelectName.length > 0 ? root.pendingSelectName : (root.cursorMemory[path] || "")
      root.selected = Math.max(0, root.entryIndex(root.currentEntries, name))
      currentColumn.reveal(root.selected)
    } else if (role === "preview") {
      if (!root.loadingPreview) {
        return
      }
      root.previewAll = entries
      root.previewEntries = root.filterEntries(entries)
      preloadTimer.restart()
      if (root.probeCache[path] > root.largeDirItems) {
        root.loadingPreview = false
        root.slowPreview = false
        previewSlowTimer.stop()
        if (timedOut) {
          root.previewError = "Timed out"
          root.previewReason = "timed-out"
        }
      }
    }
  }

  function applyCurrent(listing) {
    const live = root.selectedEntry()
    root.loadingCurrent = false
    root.slowRead = false
    slowTimer.stop()
    root.currentAll = listing.entries
    root.currentEntries = root.filterEntries(listing.entries)
    root.currentDenied = listing.denied
    root.currentTimedOut = listing.timedOut
    let name = live ? live.name : root.pendingSelectName
    if (name.length === 0 && root.cursorMemory[root.currentPath]) {
      name = root.cursorMemory[root.currentPath]
    }
    let index = 0
    if (name.length > 0) {
      const found = root.entryIndex(root.currentEntries, name)
      if (found >= 0) {
        index = found
      } else if (live) {
        index = Math.min(root.selected, root.currentEntries.length - 1)
      }
    }
    root.selected = root.currentEntries.length === 0 ? -1 : index
    root.pendingSelectName = ""
    const shown = root.selectedEntry()
    if (shown && root.previewKind !== "bookmark-missing" && !root.previewMatches(shown)) {
      root.schedulePreview()
    }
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
    const hit = root.validListing(path)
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
    root.previewStamp = ""
    root.previewMime = ""
    root.previewLineCount = 0
    root.previewTotalLines = -1
    root.previewLineLimit = 0
    root.loadingMoreText = false
    root.textPendingLine = -1
    root.previewError = ""
    root.previewReason = ""
    root.previewText = ""
    root.previewMeta = ({})
    root.previewImagePath = ""
    root.previewImageState = ""
    root.previewImageSource = ""
    root.previewImageStamp = ""
    root.previewPages = 1
    root.previewPageFiles = []
    root.pdfPagePending = 0
    root.previewEntry = null
    root.previewEntries = []
    root.previewTables = []
    root.closeTable()
    root.previewFocused = false
    root.previewAll = []
    root.previewPath = ""
    root.loadingPreview = false
    root.slowPreview = false
    previewSlowTimer.stop()
  }

  function invalidatePreview() {
    root.previewGeneration += 1
    ExplorerDir.cancelRole(root, "preview")
    ExplorerPreview.clearPending()
    ExplorerPreview.clearConvertQueue()
    previewTimer.stop()
    ExplorerPreview.discardTemp()
    root.resetPreview()
  }

  function previewMatches(entry) {
    return root.previewTarget === root.childPath(root.currentPath, entry.name) && root.previewStamp === root.stampOf(entry)
  }

  function schedulePreview() {
    root.invalidatePreview()
    const entry = root.selectedEntry()
    if (!entry || !root.opensAsDir(entry)) {
      root.updateWatch()
    }
    if (!entry) {
      return
    }
    const path = root.childPath(root.currentPath, entry.name)
    root.previewTarget = path
    root.previewStamp = root.stampOf(entry)
    if (entry.broken) {
      root.markPreviewBroken()
      return
    }
    if (root.opensAsDir(entry)) {
      root.registerArchive(path, entry)
      root.previewKind = "dir"
      root.previewPath = path
      if (!root.isEntryReadable(entry)) {
        root.markPreviewDenied()
        return
      }
      if (root.validListing(path) || root.validHead(path)) {
        root.loadPreview()
        return
      }
    } else {
      const record = previewCache.get(path, entry)
      if (record) {
        root.applyCachedPreview(path, entry, record)
        return
      }
    }
    previewTimer.restart()
  }

  function applyCachedPreview(path, entry, record) {
    root.previewEntry = entry
    root.previewMime = record.mime
    root.previewMeta = {
      size: previewCache.contentSize(entry),
      mtime: previewCache.contentMtime(entry)
    }
    if (record.kind === "text") {
      root.previewKind = "text"
      root.previewLineCount = record.lineCount
      root.previewTotalLines = record.totalLines
      root.previewLineLimit = record.lineLimit
      root.previewText = record.text
      root.loadMoreText()
    } else if (record.kind === "image") {
      root.showNativeImage(path)
    } else if (record.kind === "thumb") {
      root.showThumb(record)
    } else if (record.kind === "sqlite") {
      root.showTables(record.tables)
    } else {
      root.previewKind = "meta"
      root.previewError = record.error
    }
  }

  function imageUrl(path, stamp) {
    return root.fileUri(ExplorerArchive.sourcePath(path)) + (stamp.length > 0 ? "?m=" + stamp : "")
  }

  function showNativeImage(path) {
    root.previewImageStamp = String(previewCache.contentMtime(root.previewEntry))
    root.previewKind = "image"
    root.previewImageSource = "native"
    root.previewImagePath = path
    if (previewImage.status === Image.Error) {
      root.previewImageState = "converting"
      root.requestImageConvert(path)
    } else {
      root.previewImageState = previewImage.status === Image.Ready ? "ready" : "loading"
    }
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
      root.previewTarget = ""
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
    if (root.opensAsDir(entry)) {
      if (!root.isEntryReadable(entry)) {
        root.markPreviewDenied()
        return
      }
      root.loadPreviewDir(path)
      return
    }
    root.previewEntry = entry
    const archived = ExplorerArchive.contains(path)
    if (entry.targetType !== "f" || (archived && (entry.isLink || entry.size > ExplorerArchive.extractLimit))) {
      root.applyMeta({
        path: path,
        gen: root.previewGeneration,
        entry: entry
      }, entry.targetType === "?" ? "Cannot read file type" : "")
      return
    }
    if (archived) {
      ExplorerArchive.extract(path)
      return
    }
    ExplorerPreview.requestMime(path, root.previewGeneration)
  }

  function loadPreviewDir(path) {
    const hit = root.validListing(path)
    if (hit) {
      root.previewError = hit.denied ? root.deniedText(path, false) : ""
      root.previewReason = hit.denied ? (ExplorerArchive.contains(path) ? "archive-error" : "permission-denied") : ""
      root.updateWatch()
      root.loadingPreview = true
      root.deliver("preview", path, hit)
      return
    }
    root.previewEntries = []
    root.previewAll = []
    const probed = root.probeCache[path]
    const head = root.validHead(path)
    if (head) {
      root.loadingPreview = true
      root.receiveHead("preview", path, head, root.sortReverse, root.showHidden, false)
      if (probed > root.largeDirItems) {
        root.updateWatch()
        return
      }
    }
    if (probed === undefined || probed < 0) {
      root.loadingPreview = true
      root.slowPreview = false
      previewSlowTimer.restart()
      ExplorerDir.requestProbe(path, true)
      return
    }
    if (probed > root.largeDirItems && root.sortField !== "name") {
      root.loadingPreview = false
      root.slowPreview = false
      previewSlowTimer.stop()
      root.previewError = "Large directory (more than " + root.formatCount(root.largeDirItems) + " items). Press l to open."
      root.previewReason = "large-directory"
      root.updateWatch()
      return
    }
    root.loadingPreview = true
    root.slowPreview = false
    previewSlowTimer.restart()
    root.updateWatch()
    if (!head && root.wantsHead(path)) {
      root.requestHead(path, "preview", previewColumn)
    }
    if (probed <= root.largeDirItems) {
      root.enqueueRead(path, "preview")
    }
  }

  function finishExtract(path, file, error) {
    const entry = root.previewEntry
    if (!entry || path !== root.previewTarget) {
      return
    }
    if (error.length > 0) {
      root.applyMeta({
        path: path,
        gen: root.previewGeneration,
        entry: entry
      }, error)
      return
    }
    ExplorerPreview.requestMime(path, root.previewGeneration)
  }

  function receiveProbe(path, count) {
    root.probeCache[path] = count
    preloadTimer.restart()
    if (root.open && root.previewKind === "dir" && root.previewTarget === path && root.previewPath === path) {
      if (count < 0) {
        root.applyListing("preview", {
          entries: [],
          denied: true,
          timedOut: true
        })
        root.updateWatch()
      } else {
        root.loadPreviewDir(path)
      }
    }
  }

  function preloadOrder() {
    const ahead = root.fastScroll ? root.preloadReachFast : root.preloadReach
    const behind = root.fastScroll ? 1 : root.preloadReach
    const out = []
    for (let step = 1; step <= Math.max(ahead, behind); step++) {
      if (step <= ahead) {
        out.push(root.selectionDirection * step)
      }
      if (step <= behind) {
        out.push(-root.selectionDirection * step)
      }
    }
    return out
  }

  function schedulePreloads() {
    ExplorerPreview.clearPreloads()
    ExplorerDir.cancelRole(root, "preload")
    const images = []
    if (root.open && root.selected >= 0) {
      root.preloadLanding(images)
      const indexes = []
      const add = index => {
        if (index >= 0 && index < root.currentEntries.length && index !== root.selected && indexes.indexOf(index) < 0) {
          indexes.push(index)
        }
      }
      const pointer = currentColumn.pointerRow
      if (pointer >= 0) {
        add(pointer)
        for (let step = 1; step <= 4; step++) {
          add(pointer + step)
          add(pointer - step)
        }
      }
      const deltas = root.preloadOrder()
      for (let i = 0; i < deltas.length; i++) {
        add(root.selected + deltas[i])
      }
      for (let i = 0; i < indexes.length; i++) {
        root.preloadRow(root.currentPath, root.currentEntries[indexes[i]], images)
      }
    }
    root.preloadImages = images
  }

  function preloadRow(dir, entry, images) {
    if (!entry || entry.broken || !root.isEntryReadable(entry)) {
      return
    }
    const path = root.childPath(dir, entry.name)
    if (ExplorerArchive.browsable(entry, 0) || ExplorerArchive.contains(path)) {
      return
    }
    if (entry.isDir) {
      root.preloadDir(path, entry)
    } else {
      root.preloadFile(path, entry, images)
    }
  }

  function hoverRow(dir, entry) {
    root.hoverTarget = entry ? {
      dir: dir,
      entry: entry
    } : null
    hoverTimer.restart()
  }

  function preloadHovered() {
    const target = root.hoverTarget
    if (!root.open || !target) {
      return
    }
    const images = root.preloadImages.slice()
    root.preloadRow(target.dir, target.entry, images)
    root.preloadImages = images
  }

  function flushPreview() {
    if (previewTimer.running) {
      previewTimer.stop()
      root.loadPreview()
    }
  }

  function clickRow(index) {
    root.previewFocused = false
    root.selected = index
    currentColumn.reveal(index)
    root.flushPreview()
  }

  function clickParentRow(index) {
    const entry = root.parentEntries[index]
    const parent = root.parentOf(root.currentPath)
    if (!entry || root.childPath(parent, entry.name) === root.currentPath) {
      return
    }
    root.navigateTo(parent, entry.name)
    root.flushPreview()
  }

  function clickPreviewRow(index) {
    const entry = root.previewEntries[index]
    if (!entry || root.previewKind !== "dir") {
      return
    }
    root.navigateTo(root.previewPath, entry.name)
    root.flushPreview()
  }

  function landingEntry() {
    if (root.previewKind !== "dir" || root.previewError.length > 0 || root.previewEntries.length === 0) {
      return null
    }
    const index = root.entryIndex(root.previewEntries, root.cursorMemory[root.previewPath] || "")
    return root.previewEntries[Math.max(0, index)]
  }

  function preloadLanding(images) {
    const entry = root.landingEntry()
    if (!entry || entry.broken || !root.isEntryReadable(entry)) {
      return
    }
    const path = root.childPath(root.previewPath, entry.name)
    if (ExplorerArchive.browsable(entry, 0) || ExplorerArchive.contains(path)) {
      return
    }
    if (entry.isDir) {
      root.preloadDir(path, entry)
      if (root.wantsHead(path) && !root.validHead(path)) {
        root.requestHead(path, "preload", previewColumn)
      }
    } else {
      root.preloadFile(path, entry, images)
    }
  }

  function preloadDir(path, entry) {
    if (root.validListing(path)) {
      return
    }
    const probed = root.probeCache[path]
    if (probed === undefined) {
      ExplorerDir.requestProbe(path, false)
    } else if (probed >= 0 && probed <= root.preloadDirItems) {
      root.requestRead(path, "preload")
    }
  }

  function preloadFile(path, entry, images) {
    if (entry.targetType !== "f") {
      return
    }
    if (previewCache.contentSize(entry) <= root.previewMaxBytes && root.isImageName(entry.name)) {
      images.push(root.imageUrl(path, String(previewCache.contentMtime(entry))))
    }
    if (previewCache.peek(path, entry)) {
      return
    }
    ExplorerPreview.requestMime(path, {
      preload: true,
      path: path,
      entry: entry
    }, true)
  }

  function finishPreloadMime(token, code, text) {
    const entry = token.entry
    const mime = text.trim().split("\n")[0] || "application/octet-stream"
    token.mime = mime
    const small = previewCache.contentSize(entry) <= root.previewMaxBytes
    if (small && root.isImageName(entry.name) && mime.indexOf("image/") === 0) {
      previewCache.put(token.path, entry, {
        kind: "image",
        mime: mime
      })
    } else if (root.thumbSource(mime, entry).length > 0) {
      root.requestThumb(root.thumbSource(mime, entry), token.path, token, true)
    } else if (mime === root.sqliteMime) {
      ExplorerPreview.requestSqlite(token.path, token, true)
    } else if (!small || (code === 0 && !root.isTextMime(mime))) {
      previewCache.put(token.path, entry, {
        kind: "meta",
        mime: mime,
        error: ""
      })
    } else if (code === 0) {
      ExplorerPreview.requestText(token.path, token, true, root.textFirstLines(), previewCache.contentSize(entry) < root.textCountBytes)
    }
  }

  function finishPreloadText(token, code, text, lines, total) {
    if (code === 0) {
      previewCache.put(token.path, token.entry, {
        kind: "text",
        mime: token.mime,
        lineCount: root.countLines(text),
        lineLimit: lines,
        totalLines: total,
        text: ansiText.toRich(text)
      })
    }
  }

  function textFirstLines() {
    return root.textVisibleLines + root.textBufferLines
  }

  function loadMoreText() {
    if (root.previewKind !== "text" || root.loadingMoreText || root.previewLineCount < root.previewLineLimit) {
      return
    }
    const shown = Math.ceil((textPreview.contentY + textPreview.height) / root.textLineHeight)
    if (root.previewLineLimit - shown >= root.textBufferLines) {
      return
    }
    root.loadingMoreText = true
    ExplorerPreview.requestText(root.previewTarget, root.previewGeneration, false, Math.max(root.previewLineLimit, shown) + root.textMoreLines)
  }

  function finishMime(token, path, code, text) {
    if (token && token.preload) {
      root.finishPreloadMime(token, code, text)
      return
    }
    const entry = root.previewEntry
    if (!entry || token !== root.previewGeneration || path !== root.previewTarget) {
      return
    }
    const job = {
      path: path,
      gen: token,
      entry: entry
    }
    const mime = text.trim().split("\n")[0]
    root.previewMime = mime.length > 0 ? mime : "application/octet-stream"
    root.previewMeta = {
      size: previewCache.contentSize(entry),
      mtime: previewCache.contentMtime(entry)
    }
    if (root.thumbSource(root.previewMime, entry).length > 0) {
      root.requestThumb(root.thumbSource(root.previewMime, entry), path, token, false)
    } else if (root.previewMime === root.sqliteMime) {
      ExplorerPreview.requestSqlite(path, token, false)
    } else if (previewCache.contentSize(entry) > root.previewMaxBytes) {
      root.applyMeta(job, "")
    } else if (root.isImageName(entry.name) && root.previewMime.indexOf("image/") === 0) {
      previewCache.put(path, entry, {
        kind: "image",
        mime: root.previewMime
      })
      root.showNativeImage(path)
    } else if (code === 0 && root.isTextMime(root.previewMime)) {
      ExplorerPreview.requestText(path, token, false, root.textFirstLines(), previewCache.contentSize(entry) < root.textCountBytes)
    } else {
      root.applyMeta(job, code === 0 ? "" : "Cannot read file type")
    }
  }

  function finishText(token, path, code, text, lines, total) {
    if (token && token.preload) {
      root.finishPreloadText(token, code, text, lines, total)
      return
    }
    const entry = root.previewEntry
    if (!entry || token !== root.previewGeneration || path !== root.previewTarget) {
      return
    }
    root.loadingMoreText = false
    const pendingLine = root.textPendingLine
    root.textPendingLine = -1
    if (code === 0) {
      root.previewKind = "text"
      root.previewLineCount = root.countLines(text)
      root.previewLineLimit = lines
      if (total >= 0) {
        root.previewTotalLines = total
      }
      root.previewText = ansiText.toRich(text)
      previewCache.put(path, entry, {
        kind: "text",
        mime: root.previewMime,
        lineCount: root.previewLineCount,
        lineLimit: lines,
        totalLines: root.previewTotalLines,
        text: root.previewText
      })
      root.loadMoreText()
      if (pendingLine >= 0) {
        root.scrollTextTo(pendingLine)
      }
    } else if (root.previewKind === "text") {
      return
    } else {
      root.applyMeta({
        path: path,
        gen: token,
        entry: entry
      }, "Preview failed")
    }
  }

  function tableColumnsText(table) {
    const names = table.columns.map(column => {
      const name = column.name.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
      return column.pk > 0 ? "<font color=\"" + Theme.primary + "\">" + name + "</font>" : name
    })
    return (table.type === "view" ? "view · " : "") + names.join(", ")
  }

  function openTable(index) {
    root.tableOpen = root.previewTables[index]
    root.tableIndex = index
    root.tableSelection = index
    root.tableColumn = 0
    root.previewFocused = true
    root.tableSort = -1
    root.tableDesc = false
    root.tableFilter = ""
    tableFilterInput.text = ""
    tableFilterTimer.stop()
    root.tableWidths = []
    root.tableRows = []
    root.tableHasMore = false
    root.tableTotal = root.tableOpen.count
    root.tableError = ""
    root.goTablePage(0)
  }

  function closeTable() {
    if (root.tableOpen === null) {
      return false
    }
    if (tableFilterInput.activeFocus) {
      root.focusKeyCatcher()
      root.disarmExitClose()
    }
    root.tableSeq += 1
    ExplorerTable.cancel()
    tableFilterTimer.stop()
    root.tableOpen = null
    root.tableRows = []
    root.tableLoading = false
    root.tableError = ""
    return true
  }

  function goTablePage(page) {
    if (page === 0) {
      root.tableAfters = [null]
    }
    root.tablePage = page
    root.tableSeq += 1
    root.tableLoading = true
    root.tableError = ""
    const table = root.tableOpen
    ExplorerTable.request({
      owner: root,
      seq: root.tableSeq,
      withCount: !root.tableCursor && (root.tableFilter.length > 0 || table.count < 0)
    }, ExplorerArchive.sourcePath(root.previewTarget), {
      table: table,
      sort: root.tableSort,
      desc: root.tableDesc,
      filter: root.tableFilter,
      cursor: root.tableCursor,
      after: root.tableCursor ? root.tableAfters[page] : null,
      offset: page * ExplorerTable.pageSize,
      withCount: !root.tableCursor && (root.tableFilter.length > 0 || table.count < 0)
    })
  }

  function sortTable(column) {
    if (root.tableSort !== column) {
      root.tableSort = column
      root.tableDesc = false
    } else if (!root.tableDesc) {
      root.tableDesc = true
    } else {
      root.tableSort = -1
      root.tableDesc = false
    }
    root.goTablePage(0)
  }

  function applyTableFilter() {
    tableFilterTimer.stop()
    if (root.tableOpen === null || tableFilterInput.text === root.tableFilter) {
      return
    }
    root.tableFilter = tableFilterInput.text
    root.goTablePage(0)
  }

  function tableColumnWidth(index) {
    return root.tableWidths[index] || Math.round(80 * Theme.scale)
  }

  function tableColumnX(index) {
    return root.tablePinned && index === 0 ? tableGrid.contentX : (root.tableOffsets[index] || 0)
  }

  function numericColumn(column) {
    return /INT|REAL|FLOA|DOUB|NUM|DEC/i.test(column.type || "")
  }

  function tableCellText(value, type) {
    if (type === "null") {
      return "NULL"
    }
    if (type === "blob") {
      return "BLOB " + root.formatSize(value)
    }
    return String(value).replace(/\n/g, "↵").replace(/[\x00-\x1f\x7f]/g, " ")
  }

  function finishTableRows(token, code, rows) {
    if (token.owner !== root || token.seq !== root.tableSeq || root.tableOpen === null) {
      return
    }
    root.tableLoading = false
    if (code !== 0) {
      root.tableError = code === 124 ? "Timed out" : "Cannot read table"
      root.tableRows = []
      root.tableHasMore = false
      return
    }
    const size = ExplorerTable.pageSize
    const page = rows.slice(0, size)
    const columns = root.tableOpen.columns
    root.tableHasMore = rows.length > size
    if (token.withCount) {
      root.tableTotal = page.length > 0 ? page[0].n : root.tablePage * size
    } else {
      root.tableTotal = root.tableOpen.count
    }
    if (root.tableCursor && page.length > 0) {
      const last = page[page.length - 1]
      const afters = root.tableAfters.slice(0, root.tablePage + 1)
      afters.push({
        sort: last.s,
        keys: Object.keys(last).filter(key => /^k\d+$/.test(key)).sort((a, b) => parseInt(a.slice(1)) - parseInt(b.slice(1))).map(key => last[key])
      })
      root.tableAfters = afters
    }
    const maxWidth = 240 * Theme.scale
    const widths = columns.map((column, i) => Math.max((root.tableWidths[i] || 0) - root.tableCellPad * 2, tableMetrics.advanceWidth(column.name + " ↓")))
    root.tableRows = page.map(row => columns.map((column, i) => {
        const text = root.tableCellText(row["v" + i], row["t" + i])
        if (widths[i] < maxWidth) {
          widths[i] = Math.max(widths[i], tableMetrics.advanceWidth(text.slice(0, 80)))
        }
        return {
          text: text,
          type: row["t" + i]
        }
      }))
    root.tableWidths = widths.map(width => Math.ceil(Math.min(maxWidth, Math.max(48 * Theme.scale, width)) + root.tableCellPad * 2))
    tableGridScroll.snap()
    tableGrid.contentY = 0
  }

  function tablePageButtons() {
    const size = ExplorerTable.pageSize
    const pages = Math.max(1, Math.ceil(root.tableTotal / size))
    const current = root.tablePage
    const wanted = [0, pages - 1, current - 1, current, current + 1].filter(page => page >= 0 && page < pages)
    const unique = wanted.filter((page, i) => wanted.indexOf(page) === i).sort((a, b) => a - b)
    const out = []
    unique.forEach((page, i) => {
      if (i > 0 && page - unique[i - 1] > 1) {
        out.push(-1)
      }
      out.push(page)
    })
    return out
  }

  function tableRangeText() {
    if (root.tableRows.length === 0) {
      return ""
    }
    const first = root.tablePage * ExplorerTable.pageSize + 1
    const range = root.formatCount(first) + "–" + root.formatCount(first + root.tableRows.length - 1)
    return root.tableCursor || root.tableTotal < 0 ? range : range + " of " + root.formatCount(root.tableTotal)
  }

  function showTables(tables) {
    root.previewKind = "sqlite"
    root.previewTables = tables
    root.tableHover = -1
    root.tableSelection = 0
    tableScroll.snap()
    tableView.contentY = 0
  }

  function finishSqlite(token, path, code, tables) {
    if (token && token.preload) {
      if (code === 0) {
        previewCache.put(token.path, token.entry, {
          kind: "sqlite",
          mime: token.mime,
          tables: tables
        })
      }
      return
    }
    const entry = root.previewEntry
    if (!entry || token !== root.previewGeneration || path !== root.previewTarget) {
      return
    }
    if (code !== 0) {
      root.applyMeta({
        path: path,
        gen: token,
        entry: entry
      }, "Cannot read database")
      return
    }
    previewCache.put(path, entry, {
      kind: "sqlite",
      mime: root.previewMime,
      tables: tables
    })
    root.showTables(tables)
  }

  function applyMeta(job, error) {
    root.previewKind = "meta"
    root.previewMeta = {
      size: previewCache.contentSize(job.entry),
      mtime: previewCache.contentMtime(job.entry)
    }
    root.previewError = error
    if (error.length === 0) {
      previewCache.put(job.path, job.entry, {
        kind: "meta",
        mime: root.previewMime,
        error: ""
      })
    }
  }

  function failImage(path) {
    if (root.previewKind !== "image" || path !== root.previewTarget || root.previewImageState === "converting") {
      return
    }
    if (root.previewImageSource === "converted" || root.previewImageSource === "thumb") {
      root.previewKind = "meta"
      root.previewImageState = "error"
      root.previewError = "Cannot render this image"
      root.previewReason = "image-unsupported"
      ExplorerPreview.discardTemp()
      return
    }
    root.previewImageState = "converting"
    root.requestImageConvert(path)
  }

  function requestImageConvert(path) {
    ExplorerPreview.convert(path, root.previewGeneration, root.screenId)
  }

  function thumbSource(mime, entry) {
    if (mime === "application/pdf" && previewCache.contentSize(entry) <= root.pdfMaxBytes) {
      return "pdf"
    }
    if (mime.indexOf("font/") === 0) {
      return "font"
    }
    return mime.indexOf("video/") === 0 ? "video" : ""
  }

  function requestThumb(source, path, token, preload, page) {
    const ratio = root.modelData ? root.modelData.devicePixelRatio : 1
    ExplorerPreview.requestThumb(source, path, token, preload, Math.round(previewImage.width * ratio), Math.round(previewImage.height * ratio), page)
  }

  function thumbRecord(mime, file, pages) {
    return {
      kind: "thumb",
      mime: mime,
      file: file,
      pages: pages,
      pageFiles: [file]
    }
  }

  function showThumb(record) {
    root.previewKind = "image"
    root.previewImageSource = "thumb"
    root.previewImagePath = record.file
    root.previewImageState = previewImage.status === Image.Ready ? "ready" : "loading"
    root.previewPages = record.pages
    root.previewPageFiles = record.pageFiles.slice()
    pageScroll.snap()
    pageView.contentY = 0
    root.requestPdfPages()
  }

  function requestPdfPages() {
    if (root.previewKind !== "image" || root.previewImageSource !== "thumb" || root.previewPages <= 1 || root.pdfPagePending > 0 || pageView.height <= 0) {
      return
    }
    const first = Math.floor(pageView.contentY / pageView.height)
    const last = Math.min(root.previewPages - 1, first + 2)
    for (let i = Math.max(0, first); i <= last; i++) {
      if (root.previewPageFiles[i] === undefined) {
        root.pdfPagePending = i + 1
        root.requestThumb("pdf", root.previewTarget, root.previewGeneration, false, i + 1)
        return
      }
    }
  }

  function finishPdfPage(token, path, code, file, page) {
    const entry = root.previewEntry
    const record = entry && token === root.previewGeneration && path === root.previewTarget ? previewCache.peek(path, entry) : null
    if (token === root.previewGeneration) {
      root.pdfPagePending = 0
    }
    if (!record) {
      if (code === 0) {
        ExplorerPreview.discardThumb(file)
      }
      return
    }
    record.pageFiles[page - 1] = file
    const files = root.previewPageFiles.slice()
    files[page - 1] = file
    root.previewPageFiles = files
    root.requestPdfPages()
  }

  function finishThumb(token, path, code, file, page, pages) {
    if (token && token.preload) {
      root.finishPreloadThumb(token, code, file, pages)
      return
    }
    if (page > 1) {
      root.finishPdfPage(token, path, code, file, page)
      return
    }
    const entry = root.previewEntry
    if (!entry || token !== root.previewGeneration || path !== root.previewTarget) {
      if (code === 0) {
        ExplorerPreview.discardThumb(file)
      }
      return
    }
    if (code !== 0) {
      root.applyMeta({
        path: path,
        gen: token,
        entry: entry
      }, "Cannot render this " + ({
          video: "video",
          pdf: "PDF",
          font: "font"
        })[root.thumbSource(root.previewMime, entry)])
      return
    }
    const record = root.thumbRecord(root.previewMime, file, pages)
    previewCache.put(path, entry, record)
    root.showThumb(record)
  }

  function finishPreloadThumb(token, code, file, pages) {
    if (code !== 0) {
      return
    }
    if (previewCache.peek(token.path, token.entry)) {
      ExplorerPreview.discardThumb(file)
      return
    }
    previewCache.put(token.path, token.entry, root.thumbRecord(token.mime, file, pages))
  }

  function finishImageConvert(token, path, tempPath, ok) {
    if (token === root.previewGeneration && path === root.previewTarget && root.previewKind === "image") {
      if (ok) {
        root.previewImagePath = tempPath
        root.previewImageSource = "converted"
        root.previewImageState = "loading"
      } else {
        root.previewKind = "meta"
        root.previewImageState = "error"
        root.previewImageSource = ""
        root.previewError = "Cannot render this image"
        root.previewReason = "image-unsupported"
        ExplorerPreview.discardTemp()
      }
    } else {
      ExplorerPreview.discardTempNow()
    }
  }

  function stopImageConvert() {
    ExplorerPreview.stopConvert()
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
      "application/yaml": true,
      "application/toml": true,
      "application/x-python": true,
      "application/x-ruby": true,
      "application/x-perl": true
    }
    return exact[mime] === true
  }

  function itemCountText(count) {
    return root.formatCount(count) + (count === 1 ? " item" : " items")
  }

  function selectedSizeText(entry, path) {
    if (!entry.isDir) {
      return root.formatSize(previewCache.contentSize(entry))
    }
    if (root.probeCache[path] > root.largeDirItems) {
      return "over " + root.itemCountText(root.largeDirItems)
    }
    return ""
  }

  function previewPositionText(entry, path) {
    if (root.previewTarget !== path) {
      return ""
    }
    if (root.previewKind === "text" && root.previewTotalLines > 0) {
      return (Math.floor(textPreview.contentY / root.textLineHeight) + 1) + "/" + root.formatCount(root.previewTotalLines)
    }
    if (root.previewKind === "dir" && root.opensAsDir(entry) && root.previewReason === "" && !root.loadingPreview && root.previewEntries.length > 0 && !(root.probeCache[path] > root.largeDirItems)) {
      const row = previewColumn.pointerRow >= 0 && previewColumn.pointerRow < root.previewEntries.length ? previewColumn.pointerRow : Math.floor(previewColumn.contentY / root.rowHeight)
      return (row + 1) + "/" + root.formatCount(root.previewEntries.length)
    }
    if (root.previewKind === "sqlite" && root.previewTables.length > 0) {
      const hovered = root.tableHover >= 0 && root.tableHover < root.previewTables.length ? root.tableHover : Math.floor(tableView.contentY / root.tableRowHeight)
      const row = root.tableOpen !== null ? root.tableIndex : (root.previewKeys ? root.tableSelection : hovered)
      return (row + 1) + "/" + root.formatCount(root.previewTables.length)
    }
    if (root.previewIsPdf && pageView.height > 0) {
      return (Math.floor(pageView.contentY / pageView.height + 0.5) + 1) + "/" + root.previewPages
    }
    return ""
  }

  function selectedInfoText() {
    const entry = root.selectedEntry()
    if (!entry) {
      return ""
    }
    const path = root.childPath(root.currentPath, entry.name)
    const parts = [root.previewPositionText(entry, path), root.selectedSizeText(entry, path), root.formatMtime(previewCache.contentMtime(entry))]
    return parts.filter(part => part.length > 0).join("  ·  ")
  }

  function formatCount(count) {
    return String(count).replace(/\B(?=(\d{3})+(?!\d))/g, ",")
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
    const field = root.sortKeys[key.toLowerCase()]
    if (typeof field !== "string") {
      return false
    }
    root.sortField = field
    root.sortReverse = key !== key.toLowerCase()
    root.applySort()
    return true
  }

  function setLinemodeKey(key) {
    const mode = root.linemodeKeys[key]
    if (typeof mode !== "string") {
      return false
    }
    root.linemode = mode
    ExplorerDir.clearCountQueue()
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
    if (ExplorerArchive.contains(root.currentPath)) {
      root.flashBookmarkHint("Folders inside an archive cannot be bookmarked")
      return false
    }
    return Bookmarks.toggle(root.childPath(root.currentPath, entry.name))
  }

  function flashBookmarkHint(text) {
    root.flashText = text
    flashTimer.restart()
  }

  function openBookmarkOverlay() {
    if (root.actionOpen || root.zoxideOpen) {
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
    if (root.actionOnCurrent) {
      return root.currentPath
    }
    const entry = root.selectedEntry()
    return entry ? root.childPath(root.currentPath, entry.name) : ""
  }

  function actionIsDir() {
    if (root.actionOnCurrent) {
      return true
    }
    const entry = root.selectedEntry()
    return !!entry && entry.isDir && !entry.broken
  }

  function openActionOverlay(onCurrent) {
    if (root.bookmarkOpen || root.zoxideOpen || ExplorerArchive.contains(root.currentPath)) {
      return false
    }
    const useCurrent = onCurrent || (root.currentEntries.length === 0 && !root.loadingCurrent)
    const entry = root.selectedEntry()
    if (!useCurrent && (!entry || (!entry.isDir && root.opensAsDir(entry)))) {
      return false
    }
    root.actionOnCurrent = useCurrent
    root.actionOpen = true
    root.actionSelection = 0
    root.phoneMenu = false
    return true
  }

  function closeActionOverlay() {
    if (!root.actionOpen) {
      return false
    }
    root.actionOpen = false
    root.actionOnCurrent = false
    root.phoneMenu = false
    root.disarmExitClose()
    return true
  }

  function moveActionSelection(delta) {
    if (!root.actionOpen) {
      return false
    }
    const count = root.phoneMenu ? ConnectedDevices.phones.length : root.pathActions.length
    const next = Math.max(0, Math.min(count - 1, root.actionSelection + delta))
    if (next === root.actionSelection) {
      return false
    }
    root.actionSelection = next
    return true
  }

  function actionFor(letter) {
    for (let i = 0; i < root.pathActions.length; i++) {
      if (root.pathActions[i].letter === letter) {
        return root.pathActions[i]
      }
    }
    return null
  }

  function actionArgv(letter) {
    const path = root.actionTarget()
    const action = root.actionFor(letter)
    if (path.length === 0 || !action || !action.argv) {
      return null
    }
    const dir = root.actionIsDir() ? path : root.parentOf(path)
    return action.argv(path, dir)
  }

  function runAction(letter) {
    const action = root.actionFor(letter)
    if (action && action.phones) {
      return root.openPhoneMenu()
    }
    const argv = root.actionArgv(letter)
    if (!argv) {
      return false
    }
    root.actionOpen = false
    Hypr.launch(argv, "")
    Panels.close()
    return true
  }

  function openPhoneMenu() {
    if (!root.actionOpen || root.phoneMenu) {
      return false
    }
    root.phoneMenu = true
    root.actionSelection = 0
    ConnectedDevices.refresh()
    return true
  }

  function sendToPhone(index) {
    const phone = ConnectedDevices.phones[index]
    if (!root.phoneMenu || !phone || !phone.reachable || !KdeConnectPhone.share(phone, root.actionTarget())) {
      return false
    }
    root.closeActionOverlay()
    root.flashText = "Sending to " + phone.name
    flashTimer.restart()
    return true
  }

  function handlePhoneKey(text, key) {
    if (key >= Qt.Key_F1 && key <= Qt.Key_F12) {
      root.sendToPhone(key - Qt.Key_F1)
    } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      root.sendToPhone(root.actionSelection)
    } else if (text === "j" || key === Qt.Key_Down) {
      root.moveActionSelection(1)
    } else if (text === "k" || key === Qt.Key_Up) {
      root.moveActionSelection(-1)
    } else if (key === Qt.Key_Escape) {
      root.closeActionOverlay()
    }
    return true
  }

  function handleActionKey(text, key) {
    if (root.phoneMenu) {
      return root.handlePhoneKey(text, key)
    }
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
    } else if (text.length === 1 && root.actionFor(text)) {
      root.runAction(text)
    }
    return true
  }

  function openZoxideOverlay() {
    if (root.zoxideOpen || root.bookmarkOpen || root.actionOpen || root.searchOpen) {
      return false
    }
    root.zoxideDraft = ""
    root.zoxideResults = []
    root.zoxideSelection = 0
    root.zoxideStatus = ""
    root.zoxideAcceptPending = false
    zoxideCard.inputText = ""
    root.openerHeld = true
    root.zoxideOpen = true
    root.queryZoxide()
    Qt.callLater(() => zoxideCard.focusInput())
    return true
  }

  function closeZoxideOverlay() {
    if (!root.zoxideOpen) {
      return false
    }
    root.zoxideOpen = false
    root.focusKeyCatcher()
    root.disarmExitClose()
    return true
  }

  function setZoxideDraft(text) {
    if (!root.zoxideOpen) {
      return
    }
    root.zoxideDraft = text
    root.zoxideAcceptPending = false
    root.queryZoxide()
  }

  function queryZoxide() {
    if (zoxideProc.running) {
      return
    }
    const words = root.zoxideDraft.split(/\s+/).filter(word => word.length > 0)
    zoxideProc.job = root.zoxideDraft
    zoxideProc.command = ["zoxide", "query", "--list", "--exclude", root.currentPath, "--"].concat(words)
    zoxideProc.exitCode = -1
    zoxideProc.running = true
  }

  function finishZoxideQuery(code, text) {
    if (!root.zoxideOpen) {
      return
    }
    if (zoxideProc.job !== root.zoxideDraft) {
      root.queryZoxide()
      return
    }
    root.zoxideResults = code === 0 ? text.split("\n").filter(path => path.length > 0).slice(0, root.zoxideLimit) : []
    root.zoxideSelection = 0
    root.zoxideStatus = code === 0 ? "No matches" : "zoxide could not run"
    if (root.zoxideAcceptPending) {
      root.zoxideAcceptPending = false
      root.pickZoxide(0)
    }
  }

  function moveZoxideSelection(delta) {
    const next = Math.max(0, Math.min(root.zoxideResults.length - 1, root.zoxideSelection + delta))
    if (!root.zoxideOpen || next === root.zoxideSelection) {
      return false
    }
    root.zoxideSelection = next
    return true
  }

  function pickZoxide(index) {
    const path = root.zoxideResults[index]
    if (!root.zoxideOpen || !path) {
      return false
    }
    root.closeZoxideOverlay()
    Quickshell.execDetached(["zoxide", "add", "--", path])
    root.navigateTo(path, "")
    return true
  }

  function acceptZoxide() {
    if (root.zoxideOpen && zoxideProc.running) {
      root.zoxideAcceptPending = true
      return true
    }
    return root.pickZoxide(root.zoxideSelection)
  }

  function handleZoxideKey(key) {
    if (key === Qt.Key_Escape) {
      root.closeZoxideOverlay()
    } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      root.acceptZoxide()
    } else if (key === Qt.Key_Down) {
      root.moveZoxideSelection(1)
    } else if (key === Qt.Key_Up) {
      root.moveZoxideSelection(-1)
    } else if (key >= Qt.Key_F1 && key <= Qt.Key_F12) {
      root.pickZoxide(key - Qt.Key_F1)
    } else {
      return false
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
    const paths = []
    for (let i = start; i < end; i++) {
      const entry = root.currentEntries[i]
      if (!entry || !entry.isDir || !root.isEntryReadable(entry)) {
        continue
      }
      const path = root.childPath(root.currentPath, entry.name)
      if (root.freshCounts[path]) {
        continue
      }
      paths.push(path)
    }
    ExplorerDir.requestCounts(paths)
  }

  function receiveCount(path, count) {
    const next = {}
    for (const key in root.countCache) {
      next[key] = root.countCache[key]
    }
    next[path] = count
    root.countCache = next
    root.freshCounts[path] = true
  }

  function enqueueRead(path, role) {
    const hit = root.validListing(path)
    if (hit) {
      root.deliver(role, path, hit)
      return
    }
    root.requestRead(path, role)
  }

  function requestRead(path, role) {
    root.readStamps[path] = root.stampFor(path)
    ExplorerDir.request(path, role, root)
  }

  function shownRows(path) {
    if (root.deliveryTarget("current", path) && root.currentEntries.length > 0) {
      return root.currentAll
    }
    if (root.deliveryTarget("parent", path) && root.parentEntries.length > 0) {
      return root.parentAll
    }
    return []
  }

  function receiveRead(path, entries, denied, readMs, buildMs, timedOut) {
    const shown = timedOut ? root.shownRows(path) : []
    if (shown.length > 0) {
      entries = shown
      denied = false
      if (path === root.currentPath) {
        root.flashText = "Timed out. This list may be incomplete."
        flashTimer.restart()
      }
    }
    root.buildMs = buildMs
    const field = root.sortField
    const reverse = root.sortReverse
    const holder = {
      source: entries,
      pack: null
    }
    const sortStart = Date.now()
    root.requestSort(entries, field, reverse, holder, sorted => {
      root.sortMs = Date.now() - sortStart
      root.finishRead(path, sorted, denied, readMs, field, reverse, holder, timedOut)
    })
  }

  function deliver(role, path, listing) {
    if (!root.deliveryTarget(role, path)) {
      return
    }
    root.sortForDelivery(role, path, listing)
  }

  function finishRead(path, entries, denied, ms, field, reverse, holder, timedOut) {
    const listing = {
      entries: entries,
      denied: denied,
      timedOut: timedOut,
      field: field,
      reverse: reverse,
      source: holder ? holder.source : entries,
      pack: holder ? holder.pack : null
    }
    const stamp = root.readStamps[path]
    listing.stamp = stamp === undefined || timedOut ? null : stamp
    delete root.readStamps[path]
    root.cache[path] = listing
    listing.watched = root.watchTargets().indexOf(path) >= 0
    root.lastReadMs = ms
    root.updateWatch()
    const slots = ["current", "parent", "preview"]
    for (let i = 0; i < slots.length; i++) {
      if (root.deliveryTarget(slots[i], path)) {
        root.deliver(slots[i], path, listing)
      }
    }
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

  function runMotion(name) {
    const motion = root.motions[name]
    return motion ? motion() : false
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
    const shown = root.selectedEntry()
    const previewMoved = shown && root.previewKind !== "bookmark-missing" && !root.previewMatches(shown)
    const previewUnlisted = root.previewKind === "dir" && !root.cache[root.previewPath]
    if (previewMoved || previewUnlisted) {
      root.schedulePreview()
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
    if (!entry || !root.opensAsDir(entry)) {
      return false
    }
    if (!root.isEntryReadable(entry)) {
      root.markPreviewDenied()
      return false
    }
    const path = root.childPath(root.currentPath, entry.name)
    root.registerArchive(path, entry)
    if (ExplorerArchive.errorText(path).length > 0) {
      return false
    }
    root.navigateTo(path, "")
    return true
  }

  function focusPreview() {
    const entry = root.selectedEntry()
    if (!entry || root.previewTarget !== root.childPath(root.currentPath, entry.name)) {
      return false
    }
    root.previewFocused = true
    if (!root.previewKeys) {
      root.previewFocused = false
      return false
    }
    if (root.previewKind === "sqlite" && root.tableOpen === null) {
      root.tableSelection = Math.max(0, Math.min(root.previewTables.length - 1, Math.floor(tableView.contentY / root.tableRowHeight)))
    }
    return true
  }

  function scrollFlick(flick, driver, y) {
    driver.snap()
    flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), y))
  }

  function stepFlick(flick, driver, unit, rows) {
    if (unit <= 0) {
      return
    }
    root.scrollFlick(flick, driver, Math.round(flick.contentY / unit) * unit + rows * unit)
  }

  function moveTableSelection(delta) {
    const count = root.previewTables.length
    if (count === 0) {
      return
    }
    root.tableSelection = Math.max(0, Math.min(count - 1, root.tableSelection + delta))
    const top = root.tableSelection * root.tableRowHeight
    if (top < tableView.contentY) {
      root.scrollFlick(tableView, tableScroll, top)
    } else if (top + root.tableRowHeight > tableView.contentY + tableView.height) {
      root.scrollFlick(tableView, tableScroll, top + root.tableRowHeight - tableView.height)
    }
  }

  function moveTableColumn(delta) {
    const count = root.tableOpen.columns.length
    root.tableColumn = Math.max(0, Math.min(count - 1, root.tableColumn + delta))
    if (root.tablePinned && root.tableColumn === 0) {
      return
    }
    const left = root.tableOffsets[root.tableColumn]
    const right = left + root.tableColumnWidth(root.tableColumn)
    let x = tableGrid.contentX
    if (left < x + root.tablePinWidth) {
      x = left - root.tablePinWidth
    } else if (right > x + tableGrid.width) {
      x = right - tableGrid.width
    }
    tableGrid.contentX = Math.max(0, Math.min(Math.max(0, tableGrid.contentWidth - tableGrid.width), x))
  }

  function scrollTextTo(line) {
    const target = Math.max(0, Math.min(line, root.previewTotalLines > 0 ? root.previewTotalLines : root.previewLineLimit))
    const wanted = target + root.textVisibleLines
    if (wanted > root.previewLineLimit && root.previewLineCount >= root.previewLineLimit && !root.loadingMoreText) {
      root.textPendingLine = target
      root.loadingMoreText = true
      ExplorerPreview.requestText(root.previewTarget, root.previewGeneration, false, root.previewTotalLines > 0 ? Math.min(root.previewTotalLines, wanted + root.textMoreLines) : wanted + root.textMoreLines)
    }
    root.scrollFlick(textPreview, textPreviewScroll, target * root.textLineHeight)
  }

  function movePreview(rows) {
    root.textPendingLine = -1
    if (root.tableOpen !== null) {
      root.stepFlick(tableGrid, tableGridScroll, root.tableCellHeight, rows)
    } else if (root.previewKind === "sqlite") {
      root.moveTableSelection(rows)
    } else if (root.previewKind === "text") {
      root.scrollTextTo(Math.round(textPreview.contentY / root.textLineHeight) + rows)
    } else {
      root.stepFlick(pageView, pageScroll, pageView.height, rows)
    }
  }

  function previewHalfPage() {
    if (root.tableOpen !== null) {
      return Math.max(1, Math.floor(tableGrid.height / root.tableCellHeight / 2))
    }
    if (root.previewKind === "sqlite") {
      return Math.max(1, Math.floor(tableView.height / root.tableRowHeight / 2))
    }
    if (root.previewKind === "text") {
      return Math.max(1, Math.floor(root.textVisibleLines / 2))
    }
    return 1
  }

  function handlePreviewKey(text, ctrl, key) {
    const table = root.tableOpen !== null
    const list = root.previewKind === "sqlite" && !table && root.previewTables.length > 0
    if (key === Qt.Key_Escape) {
      root.previewFocused = false
    } else if (ctrl && key === Qt.Key_D) {
      root.movePreview(root.previewHalfPage())
    } else if (ctrl && key === Qt.Key_U) {
      root.movePreview(-root.previewHalfPage())
    } else if (text === "g") {
      if (root.motionPending) {
        root.motionPending = false
        root.movePreview(-root.previewEdgeRows)
      } else {
        root.motionPending = true
      }
    } else if (text === "G") {
      root.movePreview(root.previewEdgeRows)
    } else if (text === "j" || key === Qt.Key_Down) {
      root.movePreview(1)
    } else if (text === "k" || key === Qt.Key_Up) {
      root.movePreview(-1)
    } else if (text === "h" || key === Qt.Key_Left) {
      if (table && root.tableColumn > 0) {
        root.moveTableColumn(-1)
      } else if (table) {
        root.closeTable()
      } else {
        root.previewFocused = false
      }
    } else if (text === "l" || key === Qt.Key_Right) {
      if (table) {
        root.moveTableColumn(1)
      } else if (list) {
        root.openTable(root.tableSelection)
      }
    } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      if (list) {
        root.openTable(root.tableSelection)
      }
    } else if (table && text === "s") {
      root.sortTable(root.tableColumn)
    } else if (table && text === "[") {
      if (root.tablePage > 0) {
        root.goTablePage(root.tablePage - 1)
      }
    } else if (table && text === "]") {
      if (root.tableHasMore) {
        root.goTablePage(root.tablePage + 1)
      }
    } else if (table && text === "/") {
      tableFilterInput.forceActiveFocus()
    } else if (text === "q") {
      Panels.close()
    } else {
      return false
    }
    return true
  }

  function goParent() {
    if (root.closeTable()) {
      return true
    }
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
    root.openerHeld = true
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

  function runsOnce(key) {
    return key === Qt.Key_Return || key === Qt.Key_Enter || (key >= Qt.Key_F1 && key <= Qt.Key_F12)
  }

  function handleKey(text, ctrl, key, shift) {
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
    if (root.zoxideOpen) {
      root.handleZoxideKey(key)
      return true
    }
    if (root.motionPending && text !== "g") {
      root.clearMotion()
    }
    if (root.previewKeys) {
      return root.handlePreviewKey(text, ctrl, key)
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
      root.runMotion("halfDown")
    } else if (ctrl && key === Qt.Key_U) {
      root.runMotion("halfUp")
    } else if (key >= Qt.Key_F1 && key <= Qt.Key_F12) {
      root.jumpToBookmark(key - Qt.Key_F1 + 1)
    } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      root.openActionOverlay(shift)
    } else if (text === "g") {
      root.pressG()
    } else if (text === "G") {
      root.runMotion("G")
    } else if (text === "j" || key === Qt.Key_Down) {
      root.moveSelection(1)
    } else if (text === "k" || key === Qt.Key_Up) {
      root.moveSelection(-1)
    } else if (text === "l" || key === Qt.Key_Right) {
      if (!root.enterSelected()) {
        root.focusPreview()
      }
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
    } else if (text === "z") {
      root.openZoxideOverlay()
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
      actionCommands: root.pathActions.map(action => root.actionArgv(action.letter)),
      phoneMenu: root.phoneMenu,
      phones: ConnectedDevices.phones.map(phone => ({
            name: phone.name,
            reachable: phone.reachable,
            route: phone.route
          })),
      zoxideOpen: root.zoxideOpen,
      zoxideQuery: root.zoxideDraft,
      zoxideResults: root.zoxideResults,
      zoxideSelection: root.zoxideSelection,
      zoxideStatus: root.zoxideStatus,
      zoxideBusy: zoxideProc.running,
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
      previewLineLimit: root.previewLineLimit,
      textVisibleLines: root.textVisibleLines,
      textLineHeight: root.textLineHeight,
      textBodyHeight: Math.round(textBody.height),
      textContentY: Math.round(textPreview.contentY),
      previewPlaceholder: root.previewPlaceholder,
      previewError: root.previewError,
      previewReason: root.previewReason,
      previewImageState: root.previewImageState,
      previewImageSource: root.previewImageSource,
      viewportRows: currentColumn.viewportRows,
      firstVisible: currentColumn.firstVisible,
      pointerRow: currentColumn.pointerRow,
      visibleCount: currentColumn.visibleCount,
      contentY: Math.round(currentColumn.contentY),
      contentHeight: Math.round(currentColumn.contentHeight),
      viewportHeight: Math.round(currentColumn.height),
      scrolls: {
        active: root.activeScrollName(),
        parent: root.scrollStateFor(parentColumn),
        current: root.scrollStateFor(currentColumn),
        preview: root.scrollStateFor(previewColumn),
        text: root.textScrollState(),
        pages: {
          contentY: Math.round(pageView.contentY),
          maxScroll: Math.round(pageScroll.maxScroll),
          animating: pageScroll.animating
        },
        tables: {
          contentY: Math.round(tableView.contentY),
          maxScroll: Math.round(tableScroll.maxScroll),
          animating: tableScroll.animating
        },
        grid: {
          contentY: Math.round(tableGrid.contentY),
          maxScroll: Math.round(tableGridScroll.maxScroll),
          animating: tableGridScroll.animating
        }
      },
      previewTables: root.previewTables,
      tableHover: root.tableHover,
      previewFocused: root.previewKeys,
      tableSelection: root.tableSelection,
      table: root.tableOpen === null ? null : {
        name: root.tableOpen.name,
        page: root.tablePage,
        cursor: root.tableCursor,
        sort: root.tableSort,
        desc: root.tableDesc,
        filter: root.tableFilter,
        total: root.tableTotal,
        hasMore: root.tableHasMore,
        loading: root.tableLoading,
        error: root.tableError,
        range: root.tableRangeText(),
        rows: root.tableRows.map(row => row.map(cell => cell.text)),
        widths: root.tableWidths,
        column: root.tableColumn,
        contentX: Math.round(tableGrid.contentX)
      },
      previewPages: root.previewPages,
      previewTotalLines: root.previewTotalLines,
      selectedInfo: root.selectedInfoText(),
      previewPagesLoaded: root.previewPageFiles.filter(file => file).length,
      visible: root.visibleNames()
    }
  }

  function testCacheState() {
    const listings = {}
    for (const key in root.cache) {
      const listing = root.cache[key]
      listings[key] = {
        count: listing.source ? listing.source.length : listing.entries.length,
        stamp: listing.stamp,
        watched: listing.watched
      }
    }
    return {
      listings: listings,
      previews: previewCache.paths(),
      previewHits: previewCache.hits,
      previewMisses: previewCache.misses,
      preloadImages: root.preloadImages,
      probes: root.probeCache,
      heads: Object.keys(root.headCache),
      watched: root.watchedPaths,
      readQueue: ExplorerDir.readQueue.map(job => job.role + ":" + job.path),
      previewQueue: ExplorerPreview.jobQueue.map(job => job.kind + ":" + job.path + (job.preload ? ":preload" : ""))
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

  function testTableOpen(name) {
    const index = root.previewTables.findIndex(table => table.name === name)
    if (index < 0) {
      return false
    }
    root.openTable(index)
    return true
  }

  function testTableSort(column) {
    if (root.tableOpen === null || column < 0 || column >= root.tableOpen.columns.length) {
      return false
    }
    root.sortTable(column)
    return true
  }

  function testTablePage(page) {
    if (root.tableOpen === null || page < 0 || (root.tableCursor && page >= root.tableAfters.length)) {
      return false
    }
    root.goTablePage(page)
    return true
  }

  function testTableFilter(text) {
    if (root.tableOpen === null) {
      return false
    }
    tableFilterInput.text = text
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
    return root.runMotion(name)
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
    return root.openActionOverlay(false)
  }

  function testActionOpenCurrent() {
    return root.openActionOverlay(true)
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

  function testPhoneSend(index) {
    return root.sendToPhone(index)
  }

  function testZoxide(query) {
    if (!root.zoxideOpen && !root.openZoxideOverlay()) {
      return false
    }
    zoxideCard.inputText = query
    return true
  }

  function testZoxideMove(delta) {
    return root.moveZoxideSelection(delta)
  }

  function testZoxideAccept() {
    return root.acceptZoxide()
  }

  function testZoxidePick(index) {
    return root.pickZoxide(index)
  }

  function testZoxideClose() {
    return root.closeZoxideOverlay()
  }

  function testKey(text) {
    return root.handleKey(text, false, 0, false)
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
    if (!root.takeReveal()) {
      root.openAt(root.startDir)
    }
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
      root.releaseCaches()
    }
  }

  onSelectedChanged: {
    if (root.selected !== root.lastSelected) {
      root.selectionDirection = root.selected >= root.lastSelected ? 1 : -1
      root.lastSelected = root.selected
    }
    const now = Date.now()
    root.fastScroll = now - root.lastMoveAt < root.fastScrollGapMs
    root.lastMoveAt = now
    const entry = root.selectedEntry()
    if (!entry || !root.previewMatches(entry)) {
      root.schedulePreview()
    }
    preloadSettleTimer.restart()
    if (root.fastScroll && !preloadTimer.running) {
      preloadTimer.start()
    }
  }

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
    if (event.isAutoRepeat && root.runsOnce(event.key)) {
      event.accepted = true
      return
    }
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    const shift = (event.modifiers & Qt.ShiftModifier) !== 0
    if (root.handleKey(event.text, ctrl, event.key, shift)) {
      event.accepted = true
    }
  }

  WorkerScript {
    id: sortWorker

    source: "ExplorerSortWorker.js"
    onMessage: message => root.finishSortReply(message)
  }

  AnsiText {
    id: ansiText
  }

  PreviewCache {
    id: previewCache

    pinnedPath: root.previewTarget
    onDropped: record => {
      if (record.kind === "thumb") {
        record.pageFiles.forEach(file => {
          if (file) {
            ExplorerPreview.discardThumb(file)
          }
        })
      }
    }
  }

  DirWatcher {
    id: dirWatcher

    onChanged: path => root.refreshDir(path)
  }

  Connections {
    target: ExplorerDir

    function onCountReady(path, count) {
      root.receiveCount(path, count)
    }

    function onCountsProgressed() {
      root.requestVisibleCounts()
    }

    function onProbeReady(path, count) {
      root.receiveProbe(path, count)
    }
  }

  Connections {
    target: Panels

    function onExplorerRevealChanged() {
      if (root.open) {
        root.takeReveal()
      }
    }
  }

  Connections {
    target: ExplorerPreview

    function onMimeReady(token, path, code, text) {
      root.finishMime(token, path, code, text)
    }

    function onTextReady(token, path, code, text, lines, total) {
      root.finishText(token, path, code, text, lines, total)
    }

    function onSqliteReady(token, path, code, tables) {
      root.finishSqlite(token, path, code, tables)
    }

    function onThumbReady(token, path, code, file, page, pages) {
      root.finishThumb(token, path, code, file, page, pages)
    }

    function onConvertReady(token, path, tempPath, ok) {
      root.finishImageConvert(token, path, tempPath, ok)
    }
  }

  Connections {
    target: ExplorerArchive

    function onExtracted(path, file, error) {
      root.finishExtract(path, file, error)
    }
  }

  Connections {
    target: ExplorerTable

    function onRowsReady(token, code, rows) {
      root.finishTableRows(token, code, rows)
    }
  }

  Timer {
    id: flashTimer

    interval: 2200
    running: false
    onTriggered: root.flashText = ""
  }

  Timer {
    id: preloadTimer

    interval: 40
    running: false
    onTriggered: root.schedulePreloads()
  }

  Timer {
    id: preloadSettleTimer

    interval: 150
    running: false
    onTriggered: root.schedulePreloads()
  }

  Item {
    visible: false

    Repeater {
      model: root.preloadImages

      Image {
        required property string modelData

        width: 1
        height: 1
        source: modelData
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectFit
        sourceSize.width: Math.max(1, Math.round(previewImage.width * 2))
      }
    }
  }

  Timer {
    id: hoverTimer

    interval: 80
    running: false
    onTriggered: root.preloadHovered()
  }

  Timer {
    id: pointerTimer

    interval: 80
    running: false
    onTriggered: root.schedulePreloads()
  }

  FontMetrics {
    id: tableMetrics

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSizeSmall
  }

  Timer {
    id: tableFilterTimer

    interval: 300
    running: false
    onTriggered: root.applyTableFilter()
  }

  Timer {
    id: previewTimer

    interval: 120
    running: false
    onTriggered: root.loadPreview()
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
    id: zoxideProc

    property string job: ""
    property int exitCode: -1

    running: false
    stdout: StdioCollector {
      id: zoxideOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => {
      zoxideProc.exitCode = code
    }
    onRunningChanged: {
      if (!zoxideProc.running) {
        root.finishZoxideQuery(zoxideProc.exitCode, zoxideOut.text)
      }
    }
  }

  overlayData: Item {
    id: surface

    anchors.fill: parent

    Text {
      id: pathText

      anchors.left: parent.left
      anchors.right: infoText.left
      anchors.top: parent.top
      anchors.leftMargin: root.contentPad
      anchors.rightMargin: Theme.gap
      anchors.topMargin: root.contentPad
      height: Math.round(20 * Theme.scale)
      text: root.shortPath(root.currentPath)
      color: Theme.subtext
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSize
      font.weight: Font.Medium
      elide: Text.ElideMiddle
      verticalAlignment: Text.AlignVCenter
    }

    Text {
      id: infoText

      anchors.right: searchBox.left
      anchors.rightMargin: Theme.gap
      anchors.verticalCenter: pathText.verticalCenter
      text: root.selectedInfoText()
      color: Theme.overlay
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSizeSmall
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
        Keys.onPressed: event => {
          if (event.isAutoRepeat && root.openerHeld) {
            event.accepted = true
          } else {
            root.openerHeld = false
          }
        }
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

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onClicked: mouse => {
          if (mouse.button === Qt.BackButton) {
            root.goParent()
          } else {
            root.enterSelected()
          }
        }
      }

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

          width: Math.round(columnsArea.width / 8) - previewPane.padding
          height: parent.height
          entries: root.parentEntries
          cursor: root.parentIndex()
          busy: root.loadingParent && root.slowParent
          emptyText: ""
          clickable: true
          basePath: root.parentOf(root.currentPath)
          onRowClicked: index => root.clickParentRow(index)
        }

        Item {
          width: previewPane.padding
          height: parent.height
        }

        Rectangle {
          width: 1
          height: parent.height
          color: Theme.surfaceHigher
        }

        Item {
          width: previewPane.padding
          height: parent.height
        }

        ExplorerColumn {
          id: currentColumn

          width: Math.round(columnsArea.width * 3 / 8) - previewPane.padding * 2
          height: parent.height
          entries: root.currentEntries
          cursor: root.selected
          clickable: true
          highlightQuery: root.searchQuery
          linemode: root.linemode
          basePath: root.currentPath
          headerLabel: root.sortLabel()
          bookmarkNumber: name => Bookmarks.numberFor(root.childPath(root.currentPath, name))
          emptyText: root.loadingCurrent ? "" : (root.currentDenied ? root.deniedText(root.currentPath, root.currentTimedOut) : "Empty")
          onRowClicked: index => root.clickRow(index)
          onPointerRowChanged: {
            if (pointerRow >= 0) {
              pointerTimer.restart()
            }
          }
          onRowActivated: index => {
            root.selected = index
            const entry = root.selectedEntry()
            if (entry && entry.isDir) {
              root.enterSelected()
            } else if (entry) {
              root.openActionOverlay(false)
            }
          }
        }

        Item {
          width: previewPane.padding
          height: parent.height
        }

        Rectangle {
          width: 1
          height: parent.height
          color: root.previewKeys ? Theme.primary : Theme.surfaceHigher
        }

        Item {
          id: previewPane

          readonly property int padding: Math.round(10 * Theme.scale)

          width: columnsArea.width - Math.round(columnsArea.width / 8) - Math.round(columnsArea.width * 3 / 8) - 2
          height: parent.height

          ExplorerColumn {
            id: previewColumn

            anchors.fill: parent
            visible: root.previewKind === "dir"
            entries: root.previewEntries
            cursor: -1
            busy: root.loadingPreview && root.slowPreview
            emptyText: ""
            clickable: true
            basePath: root.previewPath
            onRowClicked: index => root.clickPreviewRow(index)
            onRowHovered: index => root.hoverRow(root.previewPath, root.previewEntries[index])
          }

          Text {
            anchors.centerIn: parent
            visible: root.previewPlaceholder.length > 0
            text: root.previewPlaceholder
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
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
              text: root.shortPath(root.previewTarget)
              color: Theme.overlay
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideMiddle
            }
          }

          Flickable {
            id: textPreview

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: previewPane.padding
            anchors.rightMargin: previewPane.padding
            height: root.textVisibleLines * root.textLineHeight
            visible: root.previewKind === "text"
            contentWidth: width
            contentHeight: textBody.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: false
            onContentYChanged: root.loadMoreText()

            Text {
              id: textGutter

              width: Math.max(implicitWidth, Math.ceil(textMetrics.advanceWidth("0000")))
              text: root.textLineNumbers
              textFormat: Text.PlainText
              color: Theme.overlay
              font: textBody.font
              lineHeightMode: Text.FixedHeight
              lineHeight: root.textLineHeight
              horizontalAlignment: Text.AlignRight
            }

            TextEdit {
              id: textBody

              x: textGutter.width + Math.round(10 * Theme.scale)
              width: textPreview.width - x
              height: contentHeight
              text: root.previewText
              textFormat: TextEdit.RichText
              readOnly: true
              selectByMouse: false
              activeFocusOnPress: false
              color: Theme.text
              font.family: "Noto Sans Mono"
              font.pixelSize: Math.round(11 * Theme.scale)
              wrapMode: TextEdit.NoWrap
            }

            FontMetrics {
              id: textMetrics

              font: textBody.font
            }
          }

          SmoothScroll {
            id: textPreviewScroll

            target: textPreview
            snapStops: root.textLineStops
            snapRows: root.textScrollLines
            anchors.fill: textPreview
          }

          MouseArea {
            anchors.fill: textPreview
            acceptedButtons: Qt.NoButton
            visible: textPreview.visible
            onWheel: event => root.wheelScroll(textPreviewScroll, event)
          }

          Flickable {
            id: tableView

            anchors.fill: parent
            visible: root.previewKind === "sqlite" && root.tableOpen === null
            contentWidth: width
            contentHeight: root.previewTables.length * root.tableRowHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: false

            Repeater {
              model: root.previewTables

              delegate: Item {
                id: tableRow

                required property var modelData
                required property int index

                y: tableRow.index * root.tableRowHeight
                width: tableView.width
                height: root.tableRowHeight

                Rectangle {
                  id: tableCard

                  anchors.fill: parent
                  anchors.leftMargin: previewPane.padding
                  anchors.rightMargin: Math.round(2 * Theme.scale)
                  radius: Theme.rowRadius
                  color: tableHoverArea.containsMouse || (root.previewKeys && root.tableSelection === tableRow.index) ? Theme.surface : "transparent"
                }

                Text {
                  id: tableName

                  anchors.left: tableCard.left
                  anchors.right: tableCount.left
                  anchors.leftMargin: previewPane.padding
                  anchors.rightMargin: Math.round(8 * Theme.scale)
                  anchors.top: parent.top
                  anchors.topMargin: Math.round(4 * Theme.scale)
                  text: tableRow.modelData.name
                  color: Theme.text
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSize
                  elide: Text.ElideRight
                }

                Text {
                  id: tableCount

                  anchors.right: parent.right
                  anchors.rightMargin: previewPane.padding
                  anchors.baseline: tableName.baseline
                  text: tableRow.modelData.count < 0 ? "…" : root.formatCount(tableRow.modelData.count) + (tableRow.modelData.count === 1 ? " row" : " rows")
                  color: Theme.overlay
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSizeSmall
                }

                Text {
                  anchors.left: tableName.left
                  anchors.right: parent.right
                  anchors.rightMargin: previewPane.padding
                  anchors.top: tableName.bottom
                  text: root.tableColumnsText(tableRow.modelData)
                  textFormat: Text.StyledText
                  color: Theme.overlay
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSizeSmall
                  elide: Text.ElideRight
                }

                MouseArea {
                  id: tableHoverArea

                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.openTable(tableRow.index)
                  onContainsMouseChanged: {
                    if (containsMouse) {
                      root.tableHover = tableRow.index
                    } else if (root.tableHover === tableRow.index) {
                      root.tableHover = -1
                    }
                  }
                }
              }
            }
          }

          SmoothScroll {
            id: tableScroll

            target: tableView
            snapStops: root.tableStops
            snapRows: 2
            anchors.fill: tableView
          }

          MouseArea {
            anchors.fill: tableView
            acceptedButtons: Qt.NoButton
            visible: tableView.visible
            onWheel: event => root.wheelScroll(tableScroll, event)
          }

          Item {
            id: tableBrowser

            anchors.fill: parent
            visible: root.previewKind === "sqlite" && root.tableOpen !== null

            Item {
              id: tableHeader

              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: previewPane.padding
              anchors.rightMargin: previewPane.padding
              height: Math.round(36 * Theme.scale)

              IconButton {
                id: tableBack

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron-left"
                size: Math.round(26 * Theme.scale)
                onClicked: root.closeTable()
              }

              Text {
                anchors.left: tableBack.right
                anchors.leftMargin: Math.round(6 * Theme.scale)
                anchors.right: tableFilterBox.left
                anchors.rightMargin: Math.round(8 * Theme.scale)
                anchors.verticalCenter: parent.verticalCenter
                text: root.tableOpen ? root.tableOpen.name : ""
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                elide: Text.ElideRight
              }

              Rectangle {
                id: tableFilterBox

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(180 * Theme.scale)
                height: Math.round(26 * Theme.scale)
                radius: height / 2
                color: Theme.surface
                border.width: tableFilterInput.activeFocus ? Math.round(1 * Theme.scale) : 0
                border.color: Theme.primary

                TextInput {
                  id: tableFilterInput

                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Math.round(10 * Theme.scale)
                  anchors.rightMargin: Math.round(10 * Theme.scale)
                  anchors.verticalCenter: parent.verticalCenter
                  color: Theme.text
                  selectionColor: Theme.primary
                  selectedTextColor: Theme.onAccent
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSizeSmall
                  clip: true
                  verticalAlignment: TextInput.AlignVCenter
                  onTextChanged: tableFilterTimer.restart()
                  onAccepted: {
                    root.applyTableFilter()
                    root.focusKeyCatcher()
                    root.disarmExitClose()
                  }
                  Keys.onEscapePressed: event => {
                    if (text.length > 0) {
                      text = ""
                      root.applyTableFilter()
                    } else if (root.previewKeys) {
                      root.focusKeyCatcher()
                      root.disarmExitClose()
                    } else {
                      Panels.close()
                    }
                    event.accepted = true
                  }

                  cursorDelegate: Rectangle {
                    width: Math.max(1, Math.round(Theme.scale))
                    visible: tableFilterInput.activeFocus
                    color: Theme.primary
                  }

                  Text {
                    anchors.fill: parent
                    visible: tableFilterInput.text.length === 0
                    text: "Filter"
                    color: Theme.overlay
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    verticalAlignment: TextInput.AlignVCenter
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.IBeamCursor
                  onClicked: tableFilterInput.forceActiveFocus()
                }
              }
            }

            Item {
              id: tableColumns

              anchors.top: tableHeader.bottom
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: previewPane.padding
              anchors.rightMargin: previewPane.padding
              height: root.tableCellHeight
              clip: true

              Item {
                x: -tableGrid.contentX
                width: tableGrid.contentWidth
                height: root.tableCellHeight

                Repeater {
                  model: root.tableOpen ? root.tableOpen.columns : []

                  delegate: Rectangle {
                    id: columnHead

                    required property var modelData
                    required property int index

                    x: root.tableColumnX(columnHead.index)
                    z: root.tablePinned && columnHead.index === 0 ? 1 : 0
                    width: root.tableColumnWidth(columnHead.index)
                    height: root.tableCellHeight
                    radius: Theme.rowRadius
                    color: root.previewKeys && root.tableColumn === columnHead.index ? Theme.surfaceHigh : (columnHeadArea.containsMouse ? Theme.surface : (root.tablePinned && columnHead.index === 0 ? Theme.base : "transparent"))

                    Text {
                      anchors.left: parent.left
                      anchors.right: parent.right
                      anchors.leftMargin: root.tableCellPad
                      anchors.rightMargin: root.tableCellPad
                      anchors.verticalCenter: parent.verticalCenter
                      horizontalAlignment: root.numericColumn(columnHead.modelData) ? Text.AlignRight : Text.AlignLeft
                      text: columnHead.modelData.name + (root.tableSort === columnHead.index ? (root.tableDesc ? " ↑" : " ↓") : "")
                      color: columnHead.modelData.pk > 0 ? Theme.primary : Theme.subtext
                      font.family: Theme.fontFamily
                      font.pixelSize: Theme.fontSizeSmall
                      font.weight: Font.Medium
                      elide: Text.ElideRight
                    }

                    MouseArea {
                      id: columnHeadArea

                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.sortTable(columnHead.index)
                    }
                  }
                }
              }
            }

            Rectangle {
              anchors.top: tableColumns.bottom
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: previewPane.padding
              anchors.rightMargin: previewPane.padding
              height: 1
              color: Theme.surfaceHigher
            }

            Flickable {
              id: tableGrid

              anchors.top: tableColumns.bottom
              anchors.topMargin: 1
              anchors.bottom: tableFooter.top
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: previewPane.padding
              anchors.rightMargin: previewPane.padding
              contentWidth: root.tableWidths.reduce((sum, width) => sum + width, 0)
              contentHeight: root.tableRows.length * root.tableCellHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              interactive: false

              Repeater {
                model: root.tableRows

                delegate: Rectangle {
                  id: gridRow

                  required property var modelData
                  required property int index

                  y: gridRow.index * root.tableCellHeight
                  width: Math.max(tableGrid.width, tableGrid.contentWidth)
                  height: root.tableCellHeight
                  radius: Theme.rowRadius
                  color: gridRowArea.containsMouse ? Theme.surface : "transparent"

                  Rectangle {
                    x: tableGrid.contentX
                    z: 1
                    width: root.tablePinWidth
                    height: parent.height
                    visible: root.tablePinned
                    radius: Theme.rowRadius
                    color: gridRowArea.containsMouse ? Theme.surface : Theme.base

                    Rectangle {
                      anchors.right: parent.right
                      width: parent.radius
                      height: parent.height
                      color: parent.color
                    }
                  }

                  Repeater {
                    model: gridRow.modelData

                    delegate: Text {
                      id: gridCell

                      required property var modelData
                      required property int index

                      x: root.tableColumnX(gridCell.index)
                      z: root.tablePinned && gridCell.index === 0 ? 2 : 0
                      width: root.tableWidths[gridCell.index] || 0
                      height: root.tableCellHeight
                      leftPadding: root.tableCellPad
                      rightPadding: root.tableCellPad
                      verticalAlignment: Text.AlignVCenter
                      horizontalAlignment: gridCell.modelData.type === "integer" || gridCell.modelData.type === "real" || (gridCell.modelData.type === "null" && root.tableOpen !== null && root.numericColumn(root.tableOpen.columns[gridCell.index])) ? Text.AlignRight : Text.AlignLeft
                      text: gridCell.modelData.text
                      color: gridCell.modelData.type === "null" || gridCell.modelData.type === "blob" ? Theme.overlay : Theme.text
                      font.family: Theme.fontFamily
                      font.pixelSize: Theme.fontSizeSmall
                      font.italic: gridCell.modelData.type === "null"
                      elide: Text.ElideRight
                    }
                  }

                  MouseArea {
                    id: gridRowArea

                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    hoverEnabled: true
                  }
                }
              }
            }

            SmoothScroll {
              id: tableGridScroll

              target: tableGrid
              snapStops: root.tableCellStops
              snapRows: 3
              anchors.fill: tableGrid
            }

            MouseArea {
              anchors.fill: tableGrid
              acceptedButtons: Qt.NoButton
              onWheel: event => {
                const sideways = event.angleDelta.x !== 0 ? -event.angleDelta.x : ((event.modifiers & Qt.ShiftModifier) !== 0 ? -event.angleDelta.y : 0)
                if (sideways !== 0) {
                  tableGrid.contentX = Math.max(0, Math.min(tableGrid.contentWidth - tableGrid.width, tableGrid.contentX + sideways / 120 * root.tableCellHeight * 3))
                  event.accepted = true
                } else {
                  root.wheelScroll(tableGridScroll, event)
                }
              }
            }

            Rectangle {
              x: previewPane.padding + root.tablePinWidth
              anchors.top: tableColumns.top
              anchors.bottom: tableGrid.bottom
              width: 1
              visible: root.tablePinned && tableGrid.contentX > 0
              color: Theme.surfaceHigher
            }

            Text {
              anchors.centerIn: tableGrid
              visible: !root.tableLoading && root.tableRows.length === 0
              text: root.tableError.length > 0 ? root.tableError : (root.tableFilter.length > 0 ? "No matches" : "No rows")
              color: root.tableError.length > 0 ? Theme.red : Theme.overlay
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSize
            }

            Item {
              id: tableFooter

              anchors.bottom: parent.bottom
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: previewPane.padding
              anchors.rightMargin: previewPane.padding
              height: Math.round(36 * Theme.scale)

              Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.surfaceHigher
              }

              Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.tableRangeText()
                color: Theme.overlay
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
              }

              Spinner {
                anchors.right: tablePager.left
                anchors.rightMargin: Math.round(8 * Theme.scale)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(14 * Theme.scale)
                height: width
                visible: root.tableLoading
              }

              Row {
                id: tablePager

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(2 * Theme.scale)

                IconButton {
                  name: "chevron-left"
                  size: Math.round(26 * Theme.scale)
                  opacity: root.tablePage > 0 ? 1 : 0.35
                  onClicked: {
                    if (root.tablePage > 0) {
                      root.goTablePage(root.tablePage - 1)
                    }
                  }
                }

                Repeater {
                  model: root.tableCursor ? [] : root.tablePageButtons()

                  delegate: Rectangle {
                    id: pageButton

                    required property int modelData

                    width: Math.max(height, pageLabel.implicitWidth + Math.round(12 * Theme.scale))
                    height: Math.round(26 * Theme.scale)
                    radius: height / 2
                    color: pageButton.modelData === root.tablePage ? Theme.primary : (pageButtonArea.containsMouse && pageButton.modelData >= 0 ? Theme.surfaceHigh : "transparent")

                    Text {
                      id: pageLabel

                      anchors.centerIn: parent
                      text: pageButton.modelData < 0 ? "…" : root.formatCount(pageButton.modelData + 1)
                      color: pageButton.modelData === root.tablePage ? Theme.onAccent : Theme.text
                      font.family: Theme.fontFamily
                      font.pixelSize: Theme.fontSizeSmall
                    }

                    MouseArea {
                      id: pageButtonArea

                      anchors.fill: parent
                      enabled: pageButton.modelData >= 0
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.goTablePage(pageButton.modelData)
                    }
                  }
                }

                Text {
                  visible: root.tableCursor
                  height: Math.round(26 * Theme.scale)
                  verticalAlignment: Text.AlignVCenter
                  text: "Page " + root.formatCount(root.tablePage + 1)
                  color: Theme.text
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSizeSmall
                }

                IconButton {
                  name: "chevron-right"
                  size: Math.round(26 * Theme.scale)
                  opacity: root.tableHasMore ? 1 : 0.35
                  onClicked: {
                    if (root.tableHasMore) {
                      root.goTablePage(root.tablePage + 1)
                    }
                  }
                }
              }
            }
          }

          Flickable {
            id: pageView

            anchors.fill: parent
            visible: root.previewKind === "image"
            contentWidth: width
            contentHeight: height * root.previewPages
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: false
            onContentYChanged: root.requestPdfPages()

            Item {
              width: pageView.width
              height: pageView.height

              Image {
                id: previewImage

                anchors.fill: parent
                anchors.margins: previewPane.padding
                source: root.previewImagePath.length > 0 ? root.imageUrl(root.previewImagePath, root.previewImageSource === "native" ? root.previewImageStamp : "") : ""
                fillMode: implicitWidth <= width && implicitHeight <= height ? Image.Pad : Image.PreserveAspectFit
                asynchronous: true
                cache: root.previewImageSource === "native"
                sourceSize.width: root.previewImageSource === "thumb" ? 0 : Math.max(1, Math.round(width * 2))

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

            Repeater {
              model: root.previewPages - 1

              delegate: Item {
                id: pageItem

                required property int index
                readonly property string file: root.previewPageFiles[pageItem.index + 1] || ""

                y: (pageItem.index + 1) * pageView.height
                width: pageView.width
                height: pageView.height

                Image {
                  anchors.fill: parent
                  anchors.margins: previewPane.padding
                  source: pageItem.file.length > 0 ? root.imageUrl(pageItem.file, "") : ""
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                  cache: false
                }
              }
            }
          }

          SmoothScroll {
            id: pageScroll

            target: pageView
            snapStops: root.pageStops
            snapRows: 1
            anchors.fill: pageView
          }

          MouseArea {
            anchors.fill: pageView
            acceptedButtons: Qt.NoButton
            visible: pageView.visible && root.previewPages > 1
            onWheel: event => root.wheelScroll(pageScroll, event)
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

    ModalListCard {
      anchors.fill: parent
      visible: root.bookmarkOpen
      title: "Bookmarks"
      hint: "j/k move · J/K reorder · d delete · Esc close"
      maxWidth: Math.round(560 * Theme.scale)
      keyWidth: Math.round(28 * Theme.scale)
      rowHeight: root.rowHeight
      selection: root.bookmarkSelection
      textElide: Text.ElideMiddle
      entries: {
        const out = []
        const paths = Bookmarks.paths
        for (let i = 0; i < Bookmarks.slotCount; i++) {
          const slotPath = paths[i] || ""
          out.push({
            key: "F" + (i + 1),
            text: slotPath.length > 0 ? root.shortPath(slotPath) : "Empty",
            muted: slotPath.length === 0
          })
        }
        return out
      }
    }

    ModalListCard {
      anchors.fill: parent
      visible: root.actionOpen
      kicker: root.phoneMenu ? "Send to phone" : "Path actions"
      title: root.baseName(root.actionTarget())
      subtitle: root.shortPath(root.parentOf(root.actionTarget()))
      headerIcon: MaterialIcons.url(root.baseName(root.actionTarget()), root.actionIsDir())
      hint: root.phoneMenu ? "F-key or Enter send · j/k move · Esc close" : "j/k move · Enter run · Esc close"
      maxWidth: Math.round(480 * Theme.scale)
      keyWidth: Math.round(24 * Theme.scale)
      rowHeight: root.rowHeight
      selection: root.actionSelection
      entries: root.phoneMenu ? ConnectedDevices.phones.map((phone, index) => ({
            key: "F" + (index + 1),
            icon: phone.glyph,
            text: phone.name + " · " + (phone.reachable ? phone.route || "online" : "offline"),
            muted: !phone.reachable
          })) : root.pathActions.map(action => ({
            key: action.letter,
            icon: action.icon,
            text: action.label
          }))
    }

    ModalListCard {
      id: zoxideCard

      anchors.fill: parent
      visible: root.zoxideOpen
      title: "Jump to directory"
      hint: "↑/↓ move · Enter or F-key go · Esc close"
      maxWidth: Math.round(560 * Theme.scale)
      keyWidth: Math.round(28 * Theme.scale)
      rowHeight: root.rowHeight
      selection: root.zoxideSelection
      textElide: Text.ElideMiddle
      inputEnabled: true
      inputPlaceholder: "Type part of a path"
      emptyText: root.zoxideStatus
      minRows: root.zoxideLimit
      onInputEdited: text => root.setZoxideDraft(text)
      onInputKeyPressed: event => {
        if (event.isAutoRepeat && root.openerHeld) {
          event.accepted = true
          return
        }
        root.openerHeld = false
        event.accepted = root.handleZoxideKey(event.key)
      }
      entries: root.zoxideResults.map((path, index) => ({
            key: "F" + (index + 1),
            text: root.shortPath(path)
          }))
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
    property int pointerRow: -1
    property alias scrollDriver: columnScroll
    signal rowClicked(int index)
    signal rowActivated(int index)
    signal rowHovered(int index)

    readonly property int rowHeight: root.rowHeight
    readonly property int iconSize: Math.round(16 * Theme.scale)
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

    function styled(entry) {
      return column.highlightQuery.length > 0 || entry.isLink
    }

    function linkSuffix(entry) {
      if (!entry.isLink) {
        return ""
      }
      if (entry.linkTarget.length === 0) {
        return " →"
      }
      return " <font color=\"" + Theme.overlay + "\">→ " + column.escapeHtml(root.shortPath(entry.linkTarget)) + "</font>"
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
          onEntryIndexChanged: {
            if (rowHover.containsMouse) {
              column.pointerRow = rowItem.entryIndex
            }
          }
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

          Image {
            id: rowIcon

            anchors.left: parent.left
            anchors.leftMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            width: column.iconSize
            height: column.iconSize
            source: rowItem.entry ? MaterialIcons.url(rowItem.entry.name, rowItem.entry.isDir && !rowItem.entry.broken) : ""
            sourceSize.width: column.iconSize * 2
            sourceSize.height: column.iconSize * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            opacity: rowItem.entry && (rowItem.entry.broken || !root.isEntryReadable(rowItem.entry)) ? 0.5 : 1
          }

          Text {
            anchors.left: rowIcon.right
            anchors.leftMargin: Math.round(6 * Theme.scale)
            anchors.right: bookmarkBadge.visible ? bookmarkBadge.left : (lineField.visible ? lineField.left : parent.right)
            anchors.rightMargin: lineField.visible || bookmarkBadge.visible ? Math.round(6 * Theme.scale) : Math.round(8 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            text: rowItem.entry ? (column.styled(rowItem.entry) ? column.rowText(rowItem.entry.name) + column.linkSuffix(rowItem.entry) : rowItem.entry.name) : ""
            textFormat: rowItem.entry && column.styled(rowItem.entry) ? Text.StyledText : Text.PlainText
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
            onContainsMouseChanged: {
              if (containsMouse) {
                column.pointerRow = rowItem.entryIndex
                column.rowHovered(rowItem.entryIndex)
              } else if (column.pointerRow === rowItem.entryIndex) {
                column.pointerRow = -1
              }
            }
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
