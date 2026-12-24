import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "launcher"
  align: "center"
  topMargin: Math.round((modelData ? modelData.height : 0) * 0.16)
  property real cardWidthTarget: root.customViewWidth > 0 ? root.customViewWidth : Theme.panelWidth
  property real smoothCardWidth: root.cardWidthTarget
  cardWidth: {
    const parity = root.width % 2
    return Math.max(1, Math.round((root.smoothCardWidth - parity) / 2) * 2 + parity)
  }
  maxCardHeight: Math.min(Math.round((modelData ? modelData.height : 0) * 0.7), root.contentPad * 2 + root.headerHeight + Theme.gap + root.listCap)
  exclusiveFocus: true
  autoFocusKeyCatcher: false
  animateCardHeight: true
  scrollDriver: root.customViewActive ? null : listScroll

  property string query: ""
  property int selectedIndex: 0
  property var pointerOrigin: null
  property var shownEntries: []
  property int prevCount: 0
  property bool xfadeActive: false
  property string xfadeDir: ""
  property bool xfadeHold: false
  property int iconRefreshTick: 0

  readonly property int rowHeight: Math.round(48 * Theme.scale)
  readonly property int subtitleSize: Math.round(9 * Theme.scale)
  readonly property int maxVisibleRows: 8
  readonly property int iconInset: Math.round(12 * Theme.scale)
  readonly property int iconSlotSize: Math.round(24 * Theme.scale)
  readonly property int textGap: Math.round(12 * Theme.scale)
  readonly property int starSize: Math.round(24 * Theme.scale)
  readonly property int headerHeight: root.viewOwnsInput ? searchRow.height + Math.round(20 * Theme.scale) : searchRow.height + Theme.gap + 1
  readonly property int listCap: root.maxVisibleRows * root.rowHeight + (root.maxVisibleRows - 1) * Theme.gap
  readonly property int rowTextRight: root.iconInset + root.starSize

  readonly property var fieldWeights: ({
      name: 40,
      keywords: 25,
      genericName: 20,
      comment: 15
    })

  readonly property var installedApps: {
    const model = DesktopEntries.applications
    const all = model ? model.values : []
    const out = []
    for (let i = 0; i < all.length; i++) {
      if (!all[i].noDisplay) {
        out.push(all[i])
      }
    }
    return out
  }

  readonly property bool atMode: root.atModeQuery()
  readonly property string atToken: root.atMode ? root.query.trim().slice(1).split(/\s+/)[0].toLowerCase() : ""
  readonly property var atMatches: {
    if (!root.atMode || root.providerMode) {
      return []
    }
    const out = []
    for (let i = 0; i < Providers.providers.length; i++) {
      if (Providers.providers[i].key.indexOf(root.atToken) === 0) {
        out.push(Providers.providers[i])
      }
    }
    return out
  }
  readonly property int atRowCount: root.atMode && !root.providerMode ? root.atMatches.length : 0
  readonly property string activeProviderKey: {
    const t = root.query.trim().toLowerCase()
    if (t.charAt(0) !== "@") {
      return ""
    }
    const token = t.slice(1).split(/\s+/)[0]
    for (let i = 0; i < Providers.providers.length; i++) {
      if (Providers.providers[i].key === token) {
        return token
      }
    }
    return ""
  }
  property var currentProvider: null
  readonly property bool providerMode: root.currentProvider !== null
  readonly property bool pillActive: root.providerMode
  readonly property string customViewUrl: root.currentProvider && root.currentProvider.view ? String(root.currentProvider.view) : ""
  readonly property bool customViewActive: root.providerMode && root.customViewUrl.length > 0
  readonly property bool viewOwnsInput: root.customViewActive && root.currentProvider.viewOwnsInput === true
  readonly property int customViewWidth: root.customViewActive && root.currentProvider.viewWidth ? Number(root.currentProvider.viewWidth) : 0
  property bool syncingInput: false
  property bool syncingTerm: false
  property var paramValues: ({})
  property var paramCandidates: []
  property int paramCandidateIndex: -1
  property var activeChip: null
  property var chipRegistry: ({})
  property bool dropdownOpen: false
  property bool focusLock: false
  property string focusTarget: "term"
  property var paramEditBase: ({})
  property string paramDirty: ""

  property var providerSessions: ({})
  property var providerProcs: ({})
  property var providerStaleRuns: ({})
  property string providerWatchdogKey: ""

  readonly property bool providerLocal: root.currentProvider !== null && root.currentProvider.local === true
  readonly property var providerSession: root.providerLocal ? root.localSession() : root.sessionFor(root.activeProviderKey)
  readonly property string providerTerm: root.providerMode ? root.query.trim().slice(1 + root.activeProviderKey.length).trim() : ""
  readonly property var providerValues: root.providerValuesFor(root.currentProvider)
  readonly property string providerValuesKey: root.valuesKeyOf(root.providerValues)
  readonly property bool providerDirty: root.providerTerm !== root.providerSession.searchedTerm || root.providerValuesKey !== root.providerSession.searchedValues
  readonly property string providerCard: {
    if (!root.providerMode) {
      return ""
    }
    if (!root.paramsReady()) {
      return "params"
    }
    if (root.providerTerm.length === 0 && !(root.currentProvider && root.currentProvider.listOnEmpty === true)) {
      return "hint"
    }
    if (root.providerSession.loading) {
      return "loading"
    }
    if (root.providerDirty) {
      return "search"
    }
    return ""
  }
  readonly property var providerRows: {
    if (!root.providerMode || root.providerCard.length > 0) {
      return []
    }
    return root.currentProvider.rows(root.providerCtx())
  }

  readonly property string paramError: {
    const params = root.providerParams()
    for (let i = 0; i < params.length; i++) {
      const clash = root.paramClashes[params[i].key]
      if (clash) {
        return root.labelOfParam(params[i].key) + " and " + root.labelOfParam(clash) + " must differ"
      }
    }
    for (let i = 0; i < params.length; i++) {
      const text = root.errorTextOf(params[i].key)
      if (text.length > 0) {
        return (params[i].label || params[i].key) + ": " + text
      }
    }
    return ""
  }

  readonly property var paramClashes: {
    const out = {}
    const params = root.providerParams()
    for (let i = 0; i < params.length; i++) {
      const value = root.paramValueOf(params[i].key)
      if (value.length === 0) {
        continue
      }
      const keys = Providers.distinctOf(params[i])
      for (let j = 0; j < keys.length; j++) {
        if (root.paramValueOf(keys[j]) === value) {
          out[params[i].key] = keys[j]
        }
      }
    }
    return out
  }

  readonly property var queryTokens: {
    const q = root.query.trim().toLowerCase()
    return q.length === 0 ? [] : q.split(/\s+/).filter(function (token) {
      return token.length > 0
    })
  }

  readonly property var availableImages: {
    const out = []
    const images = AppImages.available
    for (let i = 0; i < images.length; i++) {
      let clash = false
      for (let j = 0; j < root.installedApps.length; j++) {
        const name = root.installedApps[j].name ? root.installedApps[j].name.toLowerCase() : ""
        if (name === images[i].name.toLowerCase()) {
          clash = true
          break
        }
      }
      if (!clash) {
        out.push(images[i])
      }
    }
    return out
  }

  readonly property var results: {
    const tokens = root.queryTokens
    const out = []
    const apps = root.installedApps
    for (let i = 0; i < apps.length; i++) {
      const scored = root.scoreFields(tokens, root.appFields(apps[i]))
      if (scored) {
        out.push({
          kind: "app",
          itemKey: "app:" + String(apps[i].id),
          label: apps[i].name ? apps[i].name : "",
          score: scored.score,
          field: scored.field
        })
      }
    }
    const images = root.availableImages
    for (let i = 0; i < images.length; i++) {
      const scored = root.scoreFields(tokens, root.imageFields(images[i]))
      if (scored) {
        out.push({
          kind: "appimage",
          itemKey: "image:" + images[i].path,
          label: images[i].name,
          score: scored.score,
          field: scored.field
        })
      }
    }
    out.sort(function (a, b) {
      const favorite = Favorites.has(a.itemKey) ? 1 : 0
      const other = Favorites.has(b.itemKey) ? 1 : 0
      if (favorite !== other) {
        return other - favorite
      }
      if (b.score !== a.score) {
        return b.score - a.score
      }
      return a.label.localeCompare(b.label)
    })
    return out.slice(0, 150)
  }

  readonly property var calc: evaluate(query)
  readonly property bool commandMode: query.trim().indexOf("$") === 0
  readonly property string commandText: commandMode ? query.trim().slice(1).trim() : ""
  readonly property int rowCount: root.atMode ? (root.providerMode ? root.providerRows.length : root.atRowCount) : (commandMode ? (commandText.length > 0 ? 1 : 0) : results.length + (calc ? 1 : 0))
  readonly property int selected: rowCount === 0 ? -1 : Math.max(0, Math.min(selectedIndex, rowCount - 1))

  readonly property var entries: {
    const out = []
    if (root.atMode && !root.providerMode) {
      for (let i = 0; i < root.atMatches.length; i++) {
        out.push({
          kind: "provider",
          section: "",
          label: "",
          itemKey: "provider:" + root.atMatches[i].key,
          active: selected === out.length
        })
      }
      return out
    }
    if (root.providerMode) {
      for (let i = 0; i < root.providerRows.length; i++) {
        out.push({
          kind: "providerRow",
          section: "",
          label: "",
          itemKey: root.providerRows[i].key,
          active: selected === out.length
        })
      }
      return out
    }
    if (commandMode) {
      if (commandText.length > 0) {
        out.push({
          kind: "command",
          section: "",
          label: "",
          itemKey: "command",
          active: selected === 0
        })
      }
      return out
    }
    if (calc) {
      out.push({
        kind: "calc",
        section: "",
        label: "",
        itemKey: "calc",
        active: selected === 0
      })
    }
    for (let i = 0; i < results.length; i++) {
      out.push({
        kind: results[i].kind,
        section: "",
        label: "",
        itemKey: results[i].itemKey,
        active: selected === out.length
      })
    }
    return out
  }

  function formatNumber(v) {
    return String(Number(v.toPrecision(12)))
  }

  function formatDisplay(v) {
    const raw = formatNumber(v)
    const negative = raw.charAt(0) === "-";
    const digits = negative ? raw.slice(1) : raw
    const dot = digits.indexOf(".")
    const head = dot < 0 ? digits : digits.slice(0, dot)
    const tail = dot < 0 ? "" : digits.slice(dot + 1)
    if (!/^\d+$/.test(head) || (tail.length > 0 && !/^\d+$/.test(tail))) {
      return raw
    }
    let grouped = ""
    for (let i = 0; i < head.length; i++) {
      if (i > 0 && (head.length - i) % 3 === 0) {
        grouped += "."
      }
      grouped += head.charAt(i)
    }
    return (negative ? "-" : "") + grouped + (tail.length > 0 ? "," + tail : "")
  }

  function errorHex() {
    return Colors.hex(Theme.red)
  }

  function calcExpression() {
    const c = root.calc
    if (!c) {
      return ""
    }
    if (!c.error || c.error.end <= c.error.start) {
      return c.expression
    }
    const bad = c.expression.slice(c.error.start, c.error.end)
    return c.expression.slice(0, c.error.start) + "<font color=\"" + root.errorHex() + "\">" + bad + "</font>" + c.expression.slice(c.error.end)
  }

  function balanceParens(text) {
    let opens = 0
    let closes = 0
    for (let i = 0; i < text.length; i++) {
      const c = text.charAt(i)
      if (c === "(") {
        opens += 1
      } else if (c === ")") {
        closes += 1
      }
    }
    if (closes > opens) {
      return "(".repeat(closes - opens) + text
    }
    if (opens > closes) {
      return text + ")".repeat(opens - closes)
    }
    return text
  }

  function insertProducts(text) {
    const out = []
    let prev = ""
    for (let i = 0; i < text.length; i++) {
      const c = text.charAt(i)
      let insert = false
      if (prev === ")") {
        insert = c === "(" || /[0-9.]/.test(c)
      } else if (/[0-9.]/.test(prev) && c === "(") {
        insert = true
      }
      if (insert) {
        out.push("*")
      }
      out.push(c)
      if (/\S/.test(c)) {
        prev = c
      }
    }
    return out.join("")
  }

  function evaluate(input) {
    const raw = (input === undefined || input === null ? "" : String(input)).trim()
    if (/^[+-]?(\d+(\.\d*)?|\.\d+)$/.test(raw) || raw.length === 0 || !/^[0-9.+\-*/^%()\s]*$/.test(raw)) {
      return null
    }
    const expression = insertProducts(balanceParens(raw))
    let pos = 0

    function skip() {
      while (pos < expression.length && /\s/.test(expression.charAt(pos))) {
        pos += 1
      }
    }

    function peek() {
      skip()
      return pos < expression.length ? expression.charAt(pos) : ""
    }

    function isPrimaryStart(c) {
      return /[0-9.]/.test(c) || c === "("
    }

    function parseNumber() {
      skip()
      const start = pos
      while (pos < expression.length && /[0-9.]/.test(expression.charAt(pos))) {
        pos += 1
      }
      if (pos === start) {
        throw new Error("number")
      }
      const value = Number(expression.slice(start, pos))
      if (!isFinite(value)) {
        throw new Error("number")
      }
      return value
    }

    function parsePrimary() {
      skip()
      if (expression.charAt(pos) === "(") {
        pos += 1
        const value = parseExpression()
        skip()
        if (expression.charAt(pos) !== ")") {
          throw new Error("paren")
        }
        pos += 1
        return value
      }
      return parseNumber()
    }

    function parsePostfix() {
      let value = parsePrimary()
      while (peek() === "%") {
        let j = pos + 1
        while (j < expression.length && /\s/.test(expression.charAt(j))) {
          j += 1
        }
        const next = j < expression.length ? expression.charAt(j) : ""
        if (isPrimaryStart(next)) {
          break
        }
        pos += 1
        value = value / 100
      }
      return value
    }

    function parsePower() {
      const base = parsePostfix()
      if (peek() === "^") {
        pos += 1
        return Math.pow(base, parseUnary())
      }
      return base
    }

    function parseUnary() {
      const c = peek()
      if (c === "+") {
        pos += 1
        return parseUnary()
      }
      if (c === "-") {
        pos += 1
        return -parseUnary()
      }
      return parsePower()
    }

    function parseTerm() {
      let value = parseUnary()
      for (; ; ) {
        const c = peek()
        if (c !== "*" && c !== "/" && c !== "%") {
          break
        }
        pos += 1
        const rhs = parseUnary()
        if (c === "*") {
          value = value * rhs
        } else if (c === "/") {
          value = value / rhs
        } else {
          value = value % rhs
        }
      }
      return value
    }

    function parseExpression() {
      let value = parseTerm()
      for (; ; ) {
        const c = peek()
        if (c !== "+" && c !== "-") {
          break
        }
        pos += 1
        const rhs = parseTerm()
        value = c === "+" ? value + rhs : value - rhs
      }
      return value
    }

    try {
      const value = parseExpression()
      skip()
      if (pos !== expression.length) {
        throw new Error("trailing")
      }
      if (!isFinite(value)) {
        return null
      }
      return {
        value: value,
        expression: expression,
        error: null
      }
    } catch (error) {
      const at = Math.max(0, Math.min(pos, expression.length - 1))
      return {
        value: null,
        expression: expression,
        error: {
          start: at,
          end: at + 1
        }
      }
    }
  }

  function keywordsOf(app) {
    const raw = app.keywords
    if (typeof raw === "string") {
      return raw
    }
    if (raw && typeof raw.length === "number") {
      const parts = []
      for (let k = 0; k < raw.length; k++) {
        parts.push(String(raw[k]))
      }
      return parts.join(" ")
    }
    return raw ? String(raw) : ""
  }

  function appFields(app) {
    return {
      name: app.name ? app.name : "",
      keywords: keywordsOf(app),
      genericName: app.genericName ? app.genericName : "",
      comment: app.comment ? app.comment : ""
    }
  }

  function imageFields(image) {
    return {
      name: image.name,
      keywords: image.raw.replace(/[-_.]+/g, " "),
      genericName: "",
      comment: image.dir.replace(/[^a-zA-Z0-9]+/g, " ")
    }
  }

  function appForKey(itemKey) {
    const text = String(itemKey)
    const id = text.indexOf("app:") === 0 ? text.slice(4) : ""
    for (let i = 0; i < installedApps.length; i++) {
      if (String(installedApps[i].id) === id) {
        return installedApps[i]
      }
    }
    return null
  }

  function appImagePathFor(app) {
    if (!app) {
      return ""
    }
    const raw = app.execString ? String(app.execString) : ""
    const match = raw.match(/[^\s"']+\.appimage/i)
    if (match) {
      return match[0]
    }
    const parts = app.command
    if (parts && typeof parts.length === "number") {
      for (let i = 0; i < parts.length; i++) {
        const part = String(parts[i])
        if (/\.appimage$/i.test(part)) {
          return part
        }
      }
    }
    return ""
  }

  function versionForItem(itemKey) {
    const path = root.appImagePathFor(root.appForKey(itemKey))
    return path.length > 0 ? AppImages.versionFor(path) : ""
  }

  function imageForKey(itemKey) {
    const text = String(itemKey)
    const path = text.indexOf("image:") === 0 ? text.slice(6) : ""
    for (let i = 0; i < availableImages.length; i++) {
      if (availableImages[i].path === path) {
        return availableImages[i]
      }
    }
    return null
  }

  function testAppIcon(app, itemKey) {
    const target = app ? app : root.appForKey(itemKey)
    const iconName = target && target.icon ? target.icon : ""
    if (iconName.length > 0 && iconName.charAt(0) === "/") {
      return "file://" + iconName
    }
    if (ThemeIcons.has(iconName)) {
      return Quickshell.iconPath(iconName, "")
    }
    const imagePath = root.appImagePathFor(target)
    return imagePath.length > 0 ? AppImages.iconFor(imagePath) : ""
  }

  function editDistance(a, b, limit) {
    if (Math.abs(a.length - b.length) > limit) {
      return limit + 1
    }
    let previous = []
    for (let j = 0; j <= b.length; j++) {
      previous.push(j)
    }
    for (let i = 1; i <= a.length; i++) {
      const current = [i]
      let rowMin = i
      for (let j = 1; j <= b.length; j++) {
        const cost = a.charAt(i - 1) === b.charAt(j - 1) ? 0 : 1
        const value = Math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
        current.push(value)
        if (value < rowMin) {
          rowMin = value
        }
      }
      if (rowMin > limit) {
        return limit + 1
      }
      previous = current
    }
    return previous[b.length]
  }

  function isSubsequence(token, word) {
    let at = 0
    for (let i = 0; i < word.length && at < token.length; i++) {
      if (word.charAt(i) === token.charAt(at)) {
        at += 1
      }
    }
    return at === token.length
  }

  function fieldMatchScore(token, field) {
    const text = String(field).toLowerCase()
    if (text.length === 0) {
      return 0
    }
    const words = text.split(/[^a-z0-9]+/).filter(function (word) {
      return word.length > 0
    })
    for (let i = 0; i < words.length; i++) {
      if (words[i] === token) {
        return 1
      }
    }
    if (text.indexOf(token) >= 0) {
      return 0.85
    }
    let best = 0
    for (let i = 0; i < words.length; i++) {
      const word = words[i]
      const limit = word.length <= 4 ? 1 : 2
      const distance = editDistance(token, word, limit)
      if (distance <= limit) {
        const score = 0.7 - 0.1 * distance
        if (score > best) {
          best = score
        }
      }
    }
    if (best > 0) {
      return best
    }
    for (let i = 0; i < words.length; i++) {
      if (words[i].length > 0 && isSubsequence(token, words[i])) {
        const score = 0.4 * (token.length / words[i].length)
        if (score > best) {
          best = score
        }
      }
    }
    return best
  }

  function scoreFields(tokens, fields) {
    const keys = ["name", "keywords", "genericName", "comment"]
    if (tokens.length === 0) {
      return {
        score: 0,
        field: "none"
      }
    }
    const sums = {
      name: 0,
      keywords: 0,
      genericName: 0,
      comment: 0
    }
    for (let t = 0; t < tokens.length; t++) {
      let tokenBest = 0
      for (let k = 0; k < keys.length; k++) {
        const value = fieldMatchScore(tokens[t], fields[keys[k]])
        if (value > tokenBest) {
          tokenBest = value
        }
        sums[keys[k]] += value
      }
      if (tokenBest <= 0) {
        return null
      }
    }
    let total = 0
    let bestField = "name"
    let bestWeighted = -1
    for (let k = 0; k < keys.length; k++) {
      const weighted = fieldWeights[keys[k]] * (sums[keys[k]] / tokens.length)
      total += weighted
      if (weighted > bestWeighted) {
        bestWeighted = weighted
        bestField = keys[k]
      }
    }
    return {
      score: total,
      field: bestField
    }
  }

  function rowTop(index) {
    return index * (root.rowHeight + Theme.gap)
  }

  function isFavoritableKey(itemKey) {
    const text = String(itemKey)
    return text.indexOf("app:") === 0 || text.indexOf("image:") === 0
  }

  function indexOfKey(key) {
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].itemKey === key) {
        return i
      }
    }
    return -1
  }

  function toggleFavoriteItem(itemKey) {
    const key = String(itemKey)
    Favorites.toggle(key)
    Qt.callLater(function () {
      const index = root.indexOfKey(key)
      if (index >= 0) {
        root.selectedIndex = index
      }
    })
  }

  function favoriteSelected() {
    const entry = entries[root.selected]
    if (!entry || !root.isFavoritableKey(entry.itemKey)) {
      return false
    }
    root.toggleFavoriteItem(entry.itemKey)
    return true
  }

  function moveSelection(delta) {
    root.selectedIndex = Math.max(0, Math.min(rowCount - 1, root.selected + delta))
  }

  function selectOnPointerMove(position) {
    if (listScroll.animating) {
      return
    }
    const origin = root.pointerOrigin
    if (origin && Math.abs(position.x - origin.x) < 1 && Math.abs(position.y - origin.y) < 1) {
      return
    }
    root.pointerOrigin = position
    if (!origin) {
      return
    }
    const point = list.contentItem.mapFromItem(null, position.x, position.y)
    const index = list.indexAt(point.x, point.y)
    if (index >= 0) {
      root.selectedIndex = index
    }
  }

  function firstVisibleIndex() {
    const stride = root.rowHeight + Theme.gap
    if (stride <= 0 || rowCount <= 0) {
      return 0
    }
    const top = Math.max(0, list.contentY)
    return Math.max(0, Math.min(rowCount - 1, Math.floor(top / stride)))
  }

  function visibleIndexFor(offset) {
    const index = root.firstVisibleIndex() + offset
    if (index < 0 || index >= rowCount) {
      return -1
    }
    return index
  }

  function activateVisible(offset) {
    const index = root.visibleIndexFor(offset)
    if (index < 0) {
      return false
    }
    return root.activateIndex(index)
  }

  function ensureRowVisible(index) {
    if (index < 0 || index >= rowCount) {
      return
    }
    listScroll.snap()
    const top = rowTop(index)
    const maxY = Math.max(0, list.contentHeight - list.height)
    let target = list.contentY
    if (top < target) {
      target = top
    } else if (top + root.rowHeight > target + list.height) {
      target = top + root.rowHeight - list.height
    }
    list.contentY = Math.max(0, Math.min(maxY, target))
  }

  function scrollToTop() {
    listScroll.snap()
    list.contentY = 0
  }

  function searchPlaceholder() {
    if (root.pillActive) {
      return root.providerParams().length > 0 ? "Search..." : "Search " + root.currentProvider.name + "..."
    }
    if (root.atMode) {
      return "Type a provider"
    }
    return "Search applications"
  }

  function atModeQuery() {
    return root.query.trim().toLowerCase().indexOf("@") === 0
  }

  function providerForKey(key) {
    return Providers.providerForKey(key)
  }

  function sessionFor(key) {
    const k = String(key)
    const session = k.length > 0 ? root.providerSessions[k] : null
    return session ? session : {
      searchedTerm: "",
      searchedValues: "",
      loading: false,
      error: "",
      results: [],
      meta: ({})
    }
  }

  function localSession() {
    const stored = root.sessionFor(root.activeProviderKey)
    if (stored.results.length > 0 && stored.searchedTerm === root.providerTerm) {
      return stored
    }
    const parsed = root.currentProvider.parse(root.providerTerm)
    return {
      searchedTerm: root.providerTerm,
      searchedValues: root.providerValuesKey,
      loading: false,
      error: parsed.error,
      results: parsed.results,
      meta: parsed.meta ? parsed.meta : ({})
    }
  }

  function updateSession(key, patch) {
    const k = String(key)
    if (k.length === 0) {
      return
    }
    const current = root.sessionFor(k)
    const next = {
      searchedTerm: current.searchedTerm,
      searchedValues: current.searchedValues,
      loading: current.loading,
      error: current.error,
      results: current.results,
      meta: current.meta ? current.meta : ({})
    }
    for (let name in patch) {
      next[name] = patch[name]
    }
    const all = {}
    const keys = Object.keys(root.providerSessions)
    for (let i = 0; i < keys.length; i++) {
      all[keys[i]] = root.providerSessions[keys[i]]
    }
    all[k] = next
    root.providerSessions = all
  }

  function providerValuesFor(provider) {
    const out = {}
    const params = Providers.paramsOf(provider)
    for (let i = 0; i < params.length; i++) {
      out[params[i].key] = root.paramValueOf(params[i].key)
    }
    return out
  }

  function valuesKeyOf(values) {
    const keys = Object.keys(values)
    let out = ""
    for (let i = 0; i < keys.length; i++) {
      out += String(values[keys[i]]) + "\u0000"
    }
    return out
  }

  function providerCtx() {
    return {
      term: root.providerTerm,
      values: root.providerValues,
      results: root.providerSession.results,
      error: root.providerSession.error,
      state: root.providerCard
    }
  }

  function providerRowFor(itemKey) {
    const key = String(itemKey)
    for (let i = 0; i < root.providerRows.length; i++) {
      if (root.providerRows[i].key === key) {
        return root.providerRows[i]
      }
    }
    return null
  }

  function providerKeyOfQuery(query) {
    const t = String(query).trim().toLowerCase()
    for (let i = 0; i < Providers.providers.length; i++) {
      const key = Providers.providers[i].key
      if (t === "@" + key || t.indexOf("@" + key + " ") === 0) {
        return key
      }
    }
    return ""
  }

  function pillRemainderOf(query) {
    const m = String(query).match(/^\s*@[A-Za-z]+\s*/)
    if (!m) {
      return ""
    }
    return String(query).slice(m[0].length)
  }

  function providerParams() {
    return Providers.paramsOf(root.currentProvider)
  }

  function findParam(key) {
    return Providers.paramOf(root.currentProvider, key)
  }

  function labelOfParam(key) {
    const param = root.findParam(key)
    return param ? (param.label || param.key) : key
  }

  function paramState(key) {
    return root.paramValues[key] ? root.paramValues[key] : null
  }

  function paramValueOf(key) {
    const state = root.paramState(key)
    if (!state || state.value === undefined || state.value === null) {
      return ""
    }
    return String(state.value)
  }

  function errorTextOf(key) {
    const state = root.paramState(key)
    if (state && state.error && state.error.length > 0) {
      return state.error
    }
    const clash = root.paramClashes[key]
    if (clash) {
      return "same as " + clash
    }
    return ""
  }

  function paramStateWithError(key) {
    const state = root.paramState(key)
    if (!state) {
      return null
    }
    const error = root.errorTextOf(key)
    if (error === state.error) {
      return state
    }
    return {
      value: state.value,
      text: state.text,
      error: error,
      set: state.set
    }
  }

  function conflictingValues(param) {
    const out = []
    const keys = Providers.distinctOf(param)
    for (let i = 0; i < keys.length; i++) {
      const value = root.paramValueOf(keys[i])
      if (value.length > 0) {
        out.push(value)
      }
    }
    return out
  }

  function initParams(provider) {
    const target = provider === undefined ? root.currentProvider : provider
    const values = {}
    const params = Providers.paramsOf(target)
    for (let i = 0; i < params.length; i++) {
      const def = Providers.defaultOf(params[i])
      values[params[i].key] = {
        value: def === undefined ? "" : def,
        text: "",
        error: "",
        set: false
      }
    }
    root.paramValues = values
    root.paramEditBase = {}
    root.paramDirty = ""
    root.paramCandidates = []
    root.paramCandidateIndex = -1
    root.dropdownOpen = false
  }

  function writeParam(key, value, text, error, set) {
    const values = {}
    const keys = Object.keys(root.paramValues)
    for (let i = 0; i < keys.length; i++) {
      values[keys[i]] = root.paramValues[keys[i]]
    }
    values[key] = {
      value: value,
      text: text,
      error: error,
      set: set
    }
    root.paramValues = values
  }

  function missingParams() {
    const params = root.providerParams()
    const out = []
    for (let i = 0; i < params.length; i++) {
      const state = root.paramState(params[i].key)
      const empty = !state || state.value === undefined || state.value === "" || state.value === null
      if (params[i].required === true && (empty || root.errorTextOf(params[i].key).length > 0)) {
        out.push(params[i])
      }
    }
    return out
  }

  function invalidParams() {
    const params = root.providerParams()
    const out = []
    for (let i = 0; i < params.length; i++) {
      const state = root.paramState(params[i].key)
      const empty = !state || state.value === undefined || state.value === "" || state.value === null
      const failed = root.errorTextOf(params[i].key).length > 0
      if (failed || (params[i].required === true && empty)) {
        out.push(params[i])
      }
    }
    return out
  }

  function focusInvalidParam() {
    const invalid = root.invalidParams()
    if (invalid.length === 0) {
      return false
    }
    const key = invalid[0].key
    if (root.paramClashes[key]) {
      root.focusParam(key)
      return true
    }
    const before = root.paramState(key)
    const message = before && before.error && before.error.length > 0 ? before.error : "required"
    root.focusParam(key)
    const after = root.paramState(key)
    if (after) {
      root.writeParam(key, after.value, after.text, message, after.set)
    }
    return true
  }

  function clashingParams() {
    const params = root.providerParams()
    const out = []
    for (let i = 0; i < params.length; i++) {
      if (root.paramClashes[params[i].key]) {
        out.push(params[i])
      }
    }
    return out
  }

  function paramsReady() {
    return root.invalidParams().length === 0 && root.clashingParams().length === 0
  }

  function missingLabel() {
    const missing = root.missingParams()
    if (missing.length === 0) {
      return root.currentProvider ? root.currentProvider.name : ""
    }
    const names = []
    for (let i = 0; i < missing.length; i++) {
      names.push(missing[i].label || missing[i].key)
    }
    return "Set " + names.join(" / ")
  }

  function missingHint() {
    const missing = root.missingParams()
    if (missing.length === 0) {
      return ""
    }
    const names = []
    for (let i = 0; i < missing.length; i++) {
      names.push(missing[i].desc || missing[i].key)
    }
    return "Tab to choose the " + names.join(" and ")
  }

  function providerCardTitle() {
    if (!root.providerMode) {
      return ""
    }
    if (root.providerCard === "params") {
      return root.missingLabel()
    }
    return root.currentProvider.cardTitle(root.providerCtx())
  }

  function providerCardHint() {
    if (root.paramError.length > 0) {
      return root.paramError
    }
    if (!root.providerMode) {
      return ""
    }
    if (root.providerCard === "params") {
      return root.missingHint()
    }
    return root.currentProvider.cardHint(root.providerCtx())
  }

  function setProviderTerm(text) {
    if (!root.providerMode) {
      return false
    }
    const raw = String(text === undefined || text === null ? "" : text)
    root.syncingTerm = true
    root.query = "@" + root.activeProviderKey + " " + raw
    root.syncingTerm = false
    return true
  }

  function setParams(map) {
    if (!map) {
      return false
    }
    const values = {}
    const existing = Object.keys(root.paramValues)
    for (let i = 0; i < existing.length; i++) {
      values[existing[i]] = root.paramValues[existing[i]]
    }
    const keys = Object.keys(map)
    for (let i = 0; i < keys.length; i++) {
      const key = keys[i]
      if (!root.findParam(key)) {
        continue
      }
      const val = String(map[key])
      values[key] = {
        value: val,
        text: val,
        error: "",
        set: true
      }
    }
    root.paramValues = values
    return true
  }

  function search() {
    return root.runProviderSearch()
  }

  function focusTerm() {
    root.commitParam()
    root.focusLock = true
    root.focusTarget = "term"
    root.dropdownOpen = false
    root.paramCandidates = []
    root.paramCandidateIndex = -1
    Qt.callLater(function () {
      if (root.viewOwnsInput && customViewLoader.item && customViewLoader.item.focusInput) {
        customViewLoader.item.focusInput()
      } else {
        searchInput.forceActiveFocus()
      }
      root.focusLock = false
    })
  }

  function paramKeyAt(index) {
    const params = root.providerParams()
    if (index < 0 || index >= params.length) {
      return ""
    }
    return params[index].key
  }

  function jumpToParam(index) {
    const key = root.paramKeyAt(index - 1)
    if (key.length === 0) {
      return false
    }
    root.focusParam(key)
    return true
  }

  function registerChip(key, chip) {
    const chips = {}
    const keys = Object.keys(root.chipRegistry)
    for (let i = 0; i < keys.length; i++) {
      chips[keys[i]] = root.chipRegistry[keys[i]]
    }
    chips[key] = chip
    root.chipRegistry = chips
    if (root.focusTarget === key) {
      root.activeChip = chip
      chip.activateEditor()
      Qt.callLater(root.positionDropdown)
    }
  }

  function unregisterChip(key) {
    const removed = root.chipRegistry[key]
    const chips = {}
    const keys = Object.keys(root.chipRegistry)
    for (let i = 0; i < keys.length; i++) {
      if (keys[i] !== key) {
        chips[keys[i]] = root.chipRegistry[keys[i]]
      }
    }
    root.chipRegistry = chips
    if (removed && root.activeChip === removed) {
      root.activeChip = null
    }
  }

  function focusParam(key) {
    root.commitParam()
    const param = root.findParam(key)
    if (!param) {
      return false
    }
    const state = root.paramState(key)
    if (state && Providers.hasDropdown(param) && state.text.length > 0) {
      root.writeParam(key, state.value, "", "", state.set)
      root.setParamBase(key, "")
    } else {
      root.setParamBase(key, state ? state.text : "")
    }
    root.paramDirty = ""
    root.focusLock = true
    root.focusTarget = key
    root.paramCandidateIndex = -1
    root.refreshCandidates()
    const chip = root.chipRegistry[key]
    if (chip) {
      root.activeChip = chip
      chip.activateEditor()
    }
    if (Providers.hasDropdown(param)) {
      const value = root.paramValueOf(key)
      for (let i = 0; i < root.paramCandidates.length; i++) {
        if (Providers.valueOf(root.paramCandidates[i]) === value) {
          root.paramCandidateIndex = i
          break
        }
      }
      if (root.paramCandidateIndex < 0 && root.paramCandidates.length > 0) {
        root.paramCandidateIndex = 0
      }
    }
    root.dropdownOpen = Providers.hasDropdown(param)
    root.positionDropdown()
    Qt.callLater(function () {
      root.focusLock = false
    })
    return true
  }

  function onParamMoveFocus(direction) {
    const params = root.providerParams()
    if (params.length === 0) {
      return false
    }
    let index = -1
    for (let i = 0; i < params.length; i++) {
      if (params[i].key === root.focusTarget) {
        index = i
      }
    }
    if (index < 0) {
      root.focusParam(direction > 0 ? params[0].key : params[params.length - 1].key)
      return true
    }
    const next = index + direction
    if (next < 0 || next >= params.length) {
      root.focusTerm()
      return true
    }
    root.focusParam(params[next].key)
    return true
  }

  function setParamBase(key, text) {
    const next = {}
    const keys = Object.keys(root.paramEditBase)
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = root.paramEditBase[keys[i]]
    }
    next[key] = text
    root.paramEditBase = next
  }

  function commitParam() {
    const key = root.focusTarget
    if (key === "term") {
      return
    }
    const state = root.paramState(key)
    if (!state || !root.findParam(key)) {
      return
    }
    const base = root.paramEditBase[key]
    if (root.paramDirty !== key && base !== undefined && base === state.text) {
      return
    }
    root.onParamEdited(key, state.text, true)
    root.setParamBase(key, state.text)
    root.paramDirty = ""
  }

  function onParamEdited(key, text, final) {
    const param = root.findParam(key)
    if (!param) {
      return false
    }
    const committed = final === true
    if (!committed && key === root.focusTarget) {
      root.paramDirty = key
    }
    const state = root.paramState(key)
    const current = state ? state.value : ""
    const wasSet = state ? state.set : false
    if (Providers.hasDropdown(param)) {
      const matched = Providers.matchOf(param, text)
      if (matched) {
        root.writeParam(key, Providers.valueOf(matched), text, "", true)
      } else if (text.length === 0 || !committed) {
        root.writeParam(key, current, text, "", wasSet)
      } else {
        const result = Providers.validate(param, text)
        root.writeParam(key, current, text, result.error, wasSet)
      }
      root.refreshCandidates()
      root.paramCandidateIndex = matched ? 0 : -1
      if (key === root.focusTarget) {
        root.dropdownOpen = true
        root.positionDropdown()
      }
      return matched !== null
    }
    if (text.length === 0) {
      const def = Providers.defaultOf(param)
      if (param.required === true && def === undefined) {
        root.writeParam(key, "", "", committed ? "required" : "", false)
        return false
      }
      root.writeParam(key, def === undefined ? "" : def, "", "", false)
      return true
    }
    const result = Providers.validate(param, text)
    root.writeParam(key, result.value, text, result.ok || !committed ? "" : result.error, true)
    return result.ok
  }

  function onParamPicked(key, value) {
    root.writeParam(key, value, value, "", true)
    root.setParamBase(key, value)
    if (root.paramDirty === key) {
      root.paramDirty = ""
    }
    root.dropdownOpen = false
    root.paramCandidates = []
    root.paramCandidateIndex = -1
  }

  function onParamAccept() {
    root.onParamMoveFocus(1)
  }

  function refreshCandidates() {
    const param = root.findParam(root.focusTarget)
    if (!param || !Providers.hasDropdown(param)) {
      root.paramCandidates = []
      root.paramCandidateIndex = -1
      return
    }
    const state = root.paramState(root.focusTarget)
    root.paramCandidates = Providers.candidates(param, state ? state.text : "", root.conflictingValues(param))
    if (root.paramCandidateIndex >= root.paramCandidates.length) {
      root.paramCandidateIndex = -1
    }
  }

  function candidateStep(direction) {
    const count = root.paramCandidates.length
    if (count === 0) {
      return false
    }
    let index = root.paramCandidateIndex + direction
    if (index < 0) {
      index = count - 1
    }
    if (index >= count) {
      index = 0
    }
    root.paramCandidateIndex = index
    paramDropdown.reveal(index)
    return true
  }

  function candidateAccept() {
    const param = root.findParam(root.focusTarget)
    if (!param) {
      return false
    }
    if (root.paramCandidateIndex >= 0 && root.paramCandidateIndex < root.paramCandidates.length) {
      root.onParamPicked(root.focusTarget, Providers.valueOf(root.paramCandidates[root.paramCandidateIndex]))
      return true
    }
    if (root.paramCandidates.length > 0) {
      root.onParamPicked(root.focusTarget, Providers.valueOf(root.paramCandidates[0]))
      return true
    }
    const state = root.paramState(root.focusTarget)
    const matched = Providers.matchOf(param, state ? state.text : "")
    if (!matched) {
      return false
    }
    root.onParamPicked(root.focusTarget, Providers.valueOf(matched))
    return true
  }

  function positionDropdown() {
    if (!root.activeChip || !paramDropdown || !paramDropdown.parent) {
      return
    }
    const reference = paramDropdown.parent
    const below = root.activeChip.mapToItem(reference, 0, root.activeChip.height + Math.round(4 * Theme.scale))
    const above = root.activeChip.mapToItem(reference, 0, 0)
    if (!below || !above) {
      return
    }
    const margin = Math.round(6 * Theme.scale)
    const roomBelow = reference.height - below.y - margin
    const roomAbove = above.y - margin
    const preferred = Theme.dropdownRowHeight * 8
    let height = preferred
    let y = below.y
    if (roomBelow < preferred) {
      if (roomAbove > roomBelow) {
        height = Math.min(preferred, roomAbove)
        y = above.y - height - Math.round(4 * Theme.scale)
      } else {
        height = Math.max(roomBelow, Theme.dropdownRowHeight * 2)
      }
    }
    paramDropdown.maxHeight = Math.max(height, Theme.dropdownRowHeight)
    paramDropdown.x = Math.max(0, Math.min(below.x, reference.width - paramDropdown.width - margin))
    paramDropdown.y = y
  }

  function syncInputToQuery() {
    if (root.syncingInput || root.viewOwnsInput) {
      return
    }
    root.syncingInput = true
    const key = root.providerKeyOfQuery(root.query)
    let next = root.query
    if (key.length > 0) {
      next = root.pillRemainderOf(root.query)
    } else if (root.atModeQuery()) {
      next = root.atTokenText()
    }
    if (searchInput.text !== next) {
      searchInput.text = next
    }
    root.syncingInput = false
  }

  function exactProviderKey(text) {
    const t = String(text).trim().toLowerCase()
    if (t.charAt(0) !== "@" || t.indexOf(" ") >= 0) {
      return ""
    }
    const token = t.slice(1)
    for (let i = 0; i < Providers.providers.length; i++) {
      if (Providers.providers[i].key === token) {
        return token
      }
    }
    return ""
  }

  function handleSearchText(text) {
    if (root.syncingInput) {
      return
    }
    const key = root.providerKeyOfQuery(root.query)
    if (key.length > 0) {
      if (text.charAt(0) === "@") {
        if (root.query !== text) {
          root.query = text
        }
      } else {
        const next = "@" + key + (text.length > 0 ? " " + text : "")
        if (root.query !== next) {
          root.query = next
        } else {
          root.syncInputToQuery()
        }
      }
      return
    }
    if (root.atModeQuery()) {
      const next = text.charAt(0) === "@" ? text : "@" + text
      if (root.query !== next) {
        root.query = next
      } else {
        root.syncInputToQuery()
      }
      return
    }
    const exact = root.exactProviderKey(text)
    const next = exact.length > 0 ? "@" + exact + " " : text
    if (root.query !== next) {
      root.query = next
    }
  }

  function atTokenText() {
    const trimmed = root.query.trim()
    if (trimmed.charAt(0) !== "@") {
      return ""
    }
    return trimmed.slice(1).split(/\s+/)[0]
  }

  function providerListIndex(key) {
    for (let i = 0; i < Providers.providers.length; i++) {
      if (Providers.providers[i].key === key) {
        return i
      }
    }
    return -1
  }

  function selectProviderInList(key) {
    const index = root.providerListIndex(key)
    if (index < 0) {
      return false
    }
    root.selectedIndex = index
    Qt.callLater(function () {
      if (root.atMode && !root.providerMode && root.atToken.length === 0) {
        root.selectedIndex = index
        root.ensureRowVisible(index)
      }
    })
    return true
  }

  function handleAtBackspace() {
    if (searchInput.text.length > 0 || searchInput.selectionStart !== searchInput.selectionEnd) {
      return false
    }
    if (root.pillActive) {
      const providerKey = root.activeProviderKey
      root.query = "@"
      root.selectProviderInList(providerKey)
      return true
    }
    if (root.atModeQuery()) {
      root.query = ""
      return true
    }
    return false
  }

  function clearPill() {
    if (!root.pillActive) {
      return false
    }
    const providerKey = root.activeProviderKey
    const term = root.viewOwnsInput ? root.providerTerm : searchInput.text
    root.query = term.length > 0 ? term : "@"
    if (term.length === 0) {
      root.selectProviderInList(providerKey)
    }
    Qt.callLater(function () {
      if (!root.viewOwnsInput) {
        searchInput.forceActiveFocus()
      }
    })
    return true
  }

  function completeAtProvider(itemKey) {
    const text = String(itemKey)
    const key = text.indexOf("provider:") === 0 ? text.slice(9) : ""
    const provider = root.providerForKey(key)
    if (!provider) {
      return false
    }
    root.query = "@" + provider.key + " "
    root.syncInputToQuery()
    if (!root.viewOwnsInput) {
      searchInput.forceActiveFocus()
    }
    return true
  }

  function runProviderSearch() {
    root.commitParam()
    const provider = root.currentProvider
    if (!provider || root.providerTerm.length === 0 || root.providerSession.loading) {
      return false
    }
    if (!root.paramsReady()) {
      return false
    }
    if (!root.providerDirty && root.providerSession.results.length > 0) {
      return false
    }
    const key = root.activeProviderKey
    const ctx = root.providerCtx()
    root.updateSession(key, {
      searchedTerm: root.providerTerm,
      searchedValues: root.providerValuesKey,
      loading: true,
      error: "",
      results: [],
      meta: ({})
    })
    const proc = root.providerProc(key)
    root.armProviderWatchdog(key)
    if (!proc) {
      return false
    }
    if (proc.running) {
      root.markProcStale(key, true)
      proc.running = false
    }
    proc.command = provider.requestArgs(provider.buildUrl(ctx))
    proc.running = true
    return true
  }

  function handleProviderOutput(key, text) {
    if (root.procStale(key)) {
      return
    }
    root.disarmProviderWatchdog(key)
    const session = root.sessionFor(key)
    if (!session.loading) {
      return
    }
    const provider = root.providerForKey(key)
    if (!provider) {
      return
    }
    const parsed = provider.parse(text)
    root.updateSession(key, {
      loading: false,
      error: parsed.error,
      results: parsed.results,
      meta: parsed.meta ? parsed.meta : ({})
    })
  }

  function handleProviderExit(key, code) {
    if (root.procStale(key)) {
      root.markProcStale(key, false)
      return
    }
    root.disarmProviderWatchdog(key)
    if (code === 0) {
      return
    }
    const provider = root.providerForKey(key)
    root.updateSession(key, {
      loading: false,
      error: provider ? provider.errorText : "",
      results: [],
      meta: ({})
    })
  }

  function testProviderMock(key, payload) {
    if (key !== root.activeProviderKey) {
      return false
    }
    const provider = root.providerForKey(key)
    if (!provider) {
      return false
    }
    const parsed = provider.mock(payload)
    if (!parsed || parsed.error.length > 0) {
      return false
    }
    const proc = root.providerProc(key)
    if (proc && proc.running) {
      root.markProcStale(key, true)
      proc.running = false
    }
    root.disarmProviderWatchdog(key)
    root.updateSession(key, {
      searchedTerm: root.providerTerm,
      searchedValues: root.providerValuesKey,
      loading: false,
      error: "",
      results: parsed.results,
      meta: parsed.meta ? parsed.meta : ({})
    })
    return true
  }

  function providerUrl(key) {
    if (key !== root.activeProviderKey) {
      return ""
    }
    const provider = root.currentProvider
    if (!provider || !provider.buildUrl) {
      return ""
    }
    return provider.buildUrl(root.providerCtx())
  }

  function providerProc(key) {
    const proc = root.providerProcs[String(key)]
    return proc ? proc : null
  }

  function registerProviderProc(key, proc) {
    const procs = {}
    const keys = Object.keys(root.providerProcs)
    for (let i = 0; i < keys.length; i++) {
      procs[keys[i]] = root.providerProcs[keys[i]]
    }
    procs[String(key)] = proc
    root.providerProcs = procs
  }

  function procStale(key) {
    return root.providerStaleRuns[String(key)] === true
  }

  function markProcStale(key, stale) {
    const k = String(key)
    const next = {}
    const keys = Object.keys(root.providerStaleRuns)
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = root.providerStaleRuns[keys[i]]
    }
    if (stale) {
      next[k] = true
    } else {
      delete next[k]
    }
    root.providerStaleRuns = next
  }

  function armProviderWatchdog(key) {
    root.providerWatchdogKey = String(key)
    providerWatchdog.restart()
  }

  function disarmProviderWatchdog(key) {
    if (root.providerWatchdogKey === String(key)) {
      root.providerWatchdogKey = ""
      providerWatchdog.stop()
    }
  }

  function providerWatchdogFired() {
    const key = root.providerWatchdogKey
    root.providerWatchdogKey = ""
    if (key.length === 0) {
      return
    }
    const session = root.sessionFor(key)
    if (!session.loading) {
      return
    }
    const provider = root.providerForKey(key)
    root.updateSession(key, {
      loading: false,
      error: provider ? provider.errorText : "",
      results: []
    })
  }

  function kittyArgv(command) {
    return ["kitty", "--hold", "-d", Quickshell.env("HOME"), "--class", "command-runner", "-o", "confirm_os_window_close=0", "-e", "bash", "-lc", command]
  }

  function acceptCurrent() {
    if (root.focusInvalidParam()) {
      return true
    }
    if (root.selected >= 0) {
      return root.activateIndex(root.selected)
    }
    if (root.providerCard === "search") {
      return root.runProviderSearch()
    }
    return false
  }

  function activateIndex(index) {
    const entry = entries[index]
    if (!entry) {
      return false
    }
    if (entry.kind === "provider") {
      return root.completeAtProvider(entry.itemKey)
    }
    if (entry.kind === "providerRow") {
      const row = root.providerRowFor(entry.itemKey)
      if (!row) {
        return false
      }
      if (row.action === "copy") {
        if (!row.copyText || row.copyText.length === 0) {
          return false
        }
        Quickshell.clipboardText = row.copyText
        Panels.close()
        return true
      }
      if (row.action === "search") {
        return root.runProviderSearch()
      }
      return false
    }
    if (entry.kind === "calc") {
      if (!calc || calc.value === null) {
        return false
      }
      Quickshell.clipboardText = formatNumber(calc.value)
    } else if (entry.kind === "command") {
      if (commandText.length === 0) {
        return false
      }
      Hypr.launch(kittyArgv(commandText), "")
    } else if (entry.kind === "app") {
      const app = appForKey(entry.itemKey)
      if (!app) {
        return false
      }
      Hypr.launch(app.command, app.workingDirectory)
    } else if (entry.kind === "appimage") {
      const image = imageForKey(entry.itemKey)
      if (!image) {
        return false
      }
      Hypr.launch(["appimage-run", image.path], "")
    } else {
      return false
    }
    Panels.close()
    return true
  }

  function testSetQuery(text) {
    const next = String(text)
    if (root.viewOwnsInput) {
      root.query = next
      return true
    }
    searchInput.text = next
    return true
  }

  function testSelect(index) {
    root.selectedIndex = index
    return true
  }

  function testState() {
    const rows = []
    const scored = {}
    for (let s = 0; s < root.results.length; s++) {
      scored[root.results[s].itemKey] = root.results[s]
    }
    for (let i = 0; i < root.entries.length; i++) {
      const entry = root.entries[i]
      let name = ""
      let detail = ""
      let icon = ""
      if (entry.kind === "calc") {
        name = root.calc && root.calc.value !== null ? root.formatDisplay(root.calc.value) : ""
        detail = root.calc ? root.calc.expression : ""
      } else if (entry.kind === "command") {
        name = root.commandText
      } else if (entry.kind === "providerRow") {
        const row = root.providerRowFor(entry.itemKey)
        name = row ? root.plainText(row.title) : ""
        detail = row ? root.plainText(row.subtitle) : ""
        icon = row ? row.glyph : ""
      } else if (entry.kind === "provider") {
        const provider = root.providerForKey(String(entry.itemKey).slice(9))
        name = provider ? provider.name : entry.itemKey
        detail = provider ? provider.desc : ""
        icon = provider ? provider.logo : ""
      } else if (entry.kind === "appimage") {
        const image = root.imageForKey(entry.itemKey)
        const metaName = image ? AppImages.nameFor(image.path) : ""
        const metaVersion = image ? AppImages.versionFor(image.path) : ""
        name = metaName.length > 0 ? metaName : (image ? image.name : entry.itemKey)
        detail = metaVersion.length > 0 ? metaVersion : (image ? image.detail : "")
        icon = image ? AppImages.iconFor(image.path) : ""
      } else {
        const app = root.appForKey(entry.itemKey)
        name = app && app.name ? app.name : entry.itemKey
        detail = root.versionForItem(entry.itemKey)
        icon = root.testAppIcon(app, entry.itemKey)
      }
      const match = scored[entry.itemKey]
      rows.push({
        kind: entry.kind,
        name: name,
        detail: detail,
        icon: icon,
        error: entry.kind === "calc" && root.calc ? root.calc.error : null,
        score: match ? Math.round(match.score * 100) / 100 : 0,
        field: match ? match.field : "",
        favorite: root.isFavoritableKey(entry.itemKey) ? Favorites.has(entry.itemKey) : false,
        selected: i === root.selected
      })
    }
    return {
      query: root.query,
      text: searchInput.text,
      inputFocus: searchInput.activeFocus,
      pillActive: root.pillActive,
      pillKey: root.activeProviderKey,
      pillName: root.currentProvider ? root.currentProvider.name : "",
      term: root.pillActive ? searchInput.text : "",
      selected: root.selected,
      atMode: root.atMode,
      atToken: root.atToken,
      providerMode: root.providerMode,
      providerKey: root.activeProviderKey,
      providerTerm: root.providerTerm,
      providerCard: root.providerCard,
      providerLoading: root.providerSession.loading,
      providerError: root.providerSession.error,
      providerValues: root.providerValues,
      focusTarget: root.focusTarget,
      chipFocus: root.activeChip ? root.activeChip.editorFocused : false,
      chipItemFocus: root.activeChip ? root.activeChip.editorHasFocus : false,
      termItemFocus: searchInput.focus,
      paramError: root.paramError,
      dropdownOpen: root.dropdownOpen,
      paramCandidateIndex: root.paramCandidateIndex,
      paramCandidates: root.paramCandidateLabels(),
      params: root.testParams(),
      customView: root.customViewActive,
      viewOwnsInput: root.viewOwnsInput,
      cardWidth: root.cardWidth,
      viewState: customViewLoader.item && customViewLoader.item.testViewState ? customViewLoader.item.testViewState() : null,
      clipboard: Quickshell.clipboardText,
      rows: rows,
      layout: root.testLayout()
    }
  }

  function testParams() {
    const params = root.providerParams()
    const out = []
    for (let i = 0; i < params.length; i++) {
      const state = root.paramState(params[i].key)
      out.push({
        key: params[i].key,
        label: params[i].label || params[i].key,
        type: params[i].type || "string",
        required: params[i].required === true,
        value: state ? String(state.value) : "",
        text: state ? state.text : "",
        error: root.errorTextOf(params[i].key),
        set: state ? state.set === true : false,
        active: root.focusTarget === params[i].key
      })
    }
    return out
  }

  function testParamCandidates() {
    return root.paramCandidateLabels()
  }

  function paramCandidateLabels() {
    const out = []
    for (let i = 0; i < root.paramCandidates.length; i++) {
      out.push(Providers.labelOf(root.paramCandidates[i]))
    }
    return out
  }

  function testSetParam(key, text) {
    return root.onParamEdited(key, String(text))
  }

  function testFocusParam(key) {
    return root.focusParam(String(key))
  }

  function testTypeParam(text) {
    if (!root.activeChip) {
      return false
    }
    root.activeChip.typeText(String(text))
    return true
  }

  function testFocusTerm() {
    root.focusTerm()
    return true
  }

  function testMoveParamFocus(direction) {
    return root.onParamMoveFocus(Number(direction))
  }

  function testPickParam(index) {
    const target = Number(index)
    if (target < 0 || target >= root.paramCandidates.length) {
      return root.candidateAccept()
    }
    const item = root.paramCandidates[target]
    if (!item) {
      return false
    }
    root.onParamPicked(root.focusTarget, Providers.valueOf(item))
    return true
  }

  function testCandidateStep(direction) {
    return root.candidateStep(Number(direction))
  }

  function testParamKey(name, modifier) {
    const keys = {
      "tab": Qt.Key_Tab,
      "backtab": Qt.Key_Backtab,
      "up": Qt.Key_Up,
      "down": Qt.Key_Down,
      "return": Qt.Key_Return,
      "enter": Qt.Key_Enter,
      "escape": Qt.Key_Escape,
      "space": Qt.Key_Space,
      "f1": Qt.Key_F1,
      "f2": Qt.Key_F2,
      "f3": Qt.Key_F3,
      "f4": Qt.Key_F4,
      "f5": Qt.Key_F5,
      "f6": Qt.Key_F6,
      "f7": Qt.Key_F7,
      "f8": Qt.Key_F8
    }
    const key = keys[String(name)]
    if (key === undefined || !root.activeChip) {
      return false
    }
    let modifiers = 0
    const mode = Number(modifier)
    if (mode === 1 || mode === 3) {
      modifiers |= Qt.ShiftModifier
    }
    if (mode === 2 || mode === 3) {
      modifiers |= Qt.ControlModifier
    }
    return root.activeChip.handleKey(key, modifiers)
  }

  function testFavorite() {
    return root.favoriteSelected()
  }

  function testBackspace() {
    return root.handleAtBackspace()
  }

  function testVisibleTarget(offset) {
    return root.visibleIndexFor(offset)
  }

  function testLayout() {
    const listOrigin = list.mapToItem(null, 0, 0)
    const iconOrigin = searchIconSlot.mapToItem(null, 0, 0)
    const textOrigin = searchInput.mapToItem(null, 0, 0)
    return {
      rowHeight: root.rowHeight,
      headerHeight: root.headerHeight,
      cardHeight: root.cardHeight,
      viewportHeight: root.viewportHeight,
      scrollY: list.contentY,
      listY: list.y,
      searchIconX: iconOrigin ? iconOrigin.x + searchIconSlot.width / 2 : -1,
      rowIconX: listOrigin ? listOrigin.x + root.iconInset + root.iconSlotSize / 2 : -1,
      searchTextX: textOrigin ? textOrigin.x : -1,
      rowTextX: listOrigin ? listOrigin.x + root.iconInset + root.iconSlotSize + root.textGap : -1,
      morphMode: morphCard.mode,
      morphVisible: morphCard.visible,
      morphHeight: morphCard.height,
      morphOpacity: morphCard.opacity,
      emptyOpacity: emptyContent.opacity,
      commandOpacity: commandContent.opacity,
      providerOpacity: providerContent.opacity,
      listVisible: list.visible,
      xfadeActive: root.xfadeActive,
      xfadeDir: root.xfadeDir,
      shownCount: root.shownEntries.length,
      firstVisible: root.firstVisibleIndex()
    }
  }

  function testEval(expression) {
    const result = evaluate(expression)
    if (!result) {
      return {
        ok: false,
        value: "",
        expression: "",
        error: null
      }
    }
    return {
      ok: result.value !== null,
      value: result.value !== null ? formatDisplay(result.value) : "",
      expression: result.expression,
      error: result.error
    }
  }

  function testKittyArgv(command) {
    return kittyArgv(command)
  }

  function plainText(markup) {
    return String(markup === undefined || markup === null ? "" : markup).replace(/<[^>]*>/g, "")
  }

  function testProviderUrl(key) {
    return root.providerUrl(String(key))
  }

  function testValidate(spec, raw) {
    const param = {
      key: "t",
      label: "t",
      type: spec.type || "string",
      required: spec.required === true,
      list: spec.list || [],
      min: spec.min,
      max: spec.max,
      size: spec.size || 0
    }
    const result = Providers.validate(param, String(raw))
    return {
      ok: result.ok,
      value: String(result.value),
      error: result.error
    }
  }

  function testDebug() {
    return list.testDebug()
  }

  function testActivate() {
    return root.acceptCurrent()
  }

  function snapMorphHeight() {
    if (!morphCard.visible) {
      return
    }
    morphHeightBehavior.enabled = false
    morphHeightAnim.stop()
    morphCard.height = Qt.binding(function () {
      return morphCard.mode === "command" ? root.rowHeight : morphCard.emptyHeight
    })
    morphHeightBehavior.enabled = true
  }

  function startXfade(dir) {
    root.xfadeActive = true
    root.xfadeDir = dir
    if (dir === "out") {
      root.shownEntries = root.entries.slice()
      root.xfadeHold = true
    } else {
      morphCard.opacity = 0
    }
    xfadeAnim.to = dir === "in" ? 1 : 0
    xfadeAnim.restart()
    xfadeTimer.restart()
  }

  function finishXfade() {
    xfadeTimer.stop()
    if (root.xfadeDir === "in") {
      root.shownEntries = root.entries.slice()
    } else {
      root.xfadeHold = false
    }
    root.xfadeActive = false
    root.xfadeDir = ""
    morphCard.opacity = 1
  }

  function abortXfade() {
    xfadeTimer.stop()
    xfadeAnim.stop()
    root.xfadeActive = false
    root.xfadeDir = ""
    root.xfadeHold = false
    morphCard.opacity = 1
  }

  function handleEntriesChanged() {
    const n = root.entries.length
    const p = root.prevCount
    if (root.xfadeActive) {
      root.abortXfade()
    }
    if (n === 0 && p === 2) {
      root.startXfade("in")
    } else if (p === 0 && n === 2) {
      root.startXfade("out")
    } else {
      root.shownEntries = root.entries.slice()
    }
    root.prevCount = n
  }

  Behavior on smoothCardWidth {
    enabled: root.geometrySettled
    NumberAnimation {
      duration: 110
      easing.type: Easing.OutCubic
    }
  }

  Timer {
    id: xfadeTimer

    interval: 160
    onTriggered: root.finishXfade()
  }

  Timer {
    id: providerWatchdog

    interval: 15000
    repeat: false
    onTriggered: root.providerWatchdogFired()
  }

  NumberAnimation {
    id: xfadeAnim

    target: morphCard
    property: "opacity"
    duration: 160
    easing.type: Easing.OutCubic
  }

  Repeater {
    id: providerProcRepeater

    model: Providers.providers

    delegate: Item {
      id: providerProcItem

      required property var modelData

      width: 0
      height: 0

      Component.onCompleted: root.registerProviderProc(providerProcItem.modelData.key, providerProc)

      Process {
        id: providerProc

        running: false
        stdout: StdioCollector {
          onStreamFinished: root.handleProviderOutput(providerProcItem.modelData.key, text)
        }
        onExited: code => root.handleProviderExit(providerProcItem.modelData.key, code)
      }
    }
  }

  onEntriesChanged: root.handleEntriesChanged()

  Component.onCompleted: {
    root.shownEntries = root.entries.slice()
    root.prevCount = root.entries.length
  }

  onQueryChanged: {
    selectedIndex = 0
    root.syncInputToQuery()
    root.scrollToTop()
  }

  onActiveProviderKeyChanged: {
    const provider = root.providerForKey(root.activeProviderKey)
    root.currentProvider = provider
    root.initParams(provider)
    root.focusTarget = "term"
    root.dropdownOpen = false
    if (root.customViewActive) {
      root.abortXfade()
    }
    if (!root.viewOwnsInput) {
      const params = Providers.paramsOf(provider)
      for (let i = 0; i < params.length; i++) {
        if (params[i].required === true) {
          root.focusParam(params[i].key)
          break
        }
      }
    }
  }

  onViewOwnsInputChanged: {
    if (root.viewOwnsInput) {
      root.syncingInput = true
      searchInput.text = ""
      root.syncingInput = false
      return
    }
    if (root.open) {
      root.syncInputToQuery()
      Qt.callLater(function () {
        if (!root.viewOwnsInput && root.open) {
          searchInput.forceActiveFocus()
        }
      })
    }
  }

  onCardWidthChanged: if (root.dropdownOpen) {
    Qt.callLater(root.positionDropdown)
  }

  onSelectedChanged: if (selected >= 0) {
    ensureRowVisible(selected)
  }

  onOpened: {
    AppImages.refreshMtimes()
    root.abortXfade()
    root.shownEntries = root.entries.slice()
    root.prevCount = root.entries.length
    root.query = ""
    root.syncInputToQuery()
    root.initParams()
    root.focusTarget = "term"
    selectedIndex = 0
    root.pointerOrigin = null
    scrollToTop()
    list.resetLayout()
    searchInput.forceActiveFocus()
    root.iconRefreshTick += 1
    ThemeIcons.rescan()
  }

  headerData: Column {
    id: searchHeader

    width: parent.width
    spacing: Theme.gap

    Item {
      id: searchRow

      width: parent.width
      height: Math.max(root.iconSlotSize, searchInput.implicitHeight, providerBadge.height, paramChips.height)

      Item {
        id: searchIconSlot

        anchors.left: parent.left
        anchors.leftMargin: root.iconInset
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.pillActive
        width: root.pillActive ? 0 : root.iconSlotSize
        height: width

        Icon {
          anchors.centerIn: parent
          name: root.atMode ? "at" : "search"
          font.pixelSize: Theme.iconSizeLarge
        }
      }

      Item {
        id: providerBadge

        anchors.left: searchIconSlot.right
        anchors.leftMargin: root.pillActive ? 0 : root.textGap
        anchors.verticalCenter: parent.verticalCenter
        visible: root.pillActive && !root.viewOwnsInput
        width: visible ? root.iconSlotSize : 0
        height: visible ? root.iconSlotSize : 0

        Image {
          id: badgeLogo

          anchors.fill: parent
          source: root.currentProvider ? root.currentProvider.logo : ""
          sourceSize: Qt.size(width, height)
          fillMode: Image.PreserveAspectFit
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.clearPill()
        }
      }

      Row {
        id: customProviderBar

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(8 * Theme.scale)
        visible: root.viewOwnsInput

        Icon {
          anchors.verticalCenter: parent.verticalCenter
          name: "chevron-left"
          color: customBackMouse.containsMouse ? Theme.text : Theme.subtext
          font.pixelSize: Theme.iconSize
        }

        Image {
          anchors.verticalCenter: parent.verticalCenter
          width: root.iconSlotSize
          height: root.iconSlotSize
          source: root.currentProvider ? root.currentProvider.logo : ""
          sourceSize: Qt.size(width, height)
          fillMode: Image.PreserveAspectFit
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.currentProvider ? root.currentProvider.name : ""
          color: Theme.text
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeLarge
          font.weight: Font.Medium
        }
      }

      MouseArea {
        id: customBackMouse

        anchors.fill: customProviderBar
        anchors.margins: -Math.round(4 * Theme.scale)
        visible: root.viewOwnsInput
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clearPill()
      }

      Row {
        id: paramChips

        anchors.left: providerBadge.right
        anchors.leftMargin: Math.round(8 * Theme.scale)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.chipRowGap
        visible: !root.viewOwnsInput && root.providerParams().length > 0

        Repeater {
          model: root.viewOwnsInput ? [] : root.providerParams()

          delegate: ParamChip {
            id: chipItem

            required property var modelData

            param: modelData
            valueState: root.paramStateWithError(modelData.key)
            active: root.focusTarget === modelData.key
            dropdown: Providers.hasDropdown(modelData)

            onActiveChanged: if (active) {
              root.activeChip = chipItem
            }
            onEdited: text => root.onParamEdited(modelData.key, text)
            onMoveFocus: direction => root.onParamMoveFocus(direction)
            onDismiss: root.focusTerm()
            onAccept: root.onParamAccept()
            onCandidateStep: direction => root.candidateStep(direction)
            onCandidateAccept: root.candidateAccept()
            onFocusRequested: root.focusParam(modelData.key)
            onQueryRequested: root.focusTerm()
            onParamJump: index => root.jumpToParam(index)
            onReady: root.registerChip(modelData.key, chipItem)

            Component.onDestruction: root.unregisterChip(modelData.key)
          }
        }
      }

      TextInput {
        id: searchInput

        anchors.left: searchIconSlot.right
        anchors.leftMargin: root.pillActive ? providerBadge.width + Math.round(8 * Theme.scale) + (paramChips.width > 0 ? paramChips.width + Math.round(8 * Theme.scale) : 0) : root.textGap
        anchors.right: parent.right
        anchors.rightMargin: root.iconInset
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.viewOwnsInput
        color: Theme.text
        selectionColor: Theme.primary
        selectedTextColor: Theme.onAccent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLarge
        focus: !root.viewOwnsInput && root.focusTarget === "term"
        clip: true
        onTextChanged: root.handleSearchText(text)
        onAccepted: root.acceptCurrent()
        onActiveFocusChanged: if (activeFocus && !root.focusLock) {
          root.commitParam()
          root.focusTarget = "term"
          root.dropdownOpen = false
        }

        Text {
          width: parent.width
          anchors.verticalCenter: parent.verticalCenter
          visible: searchInput.text.length === 0
          text: root.searchPlaceholder()
          color: Theme.overlay
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeLarge
          elide: Text.ElideRight
          maximumLineCount: 1
        }

        Keys.onUpPressed: root.moveSelection(-1)
        Keys.onDownPressed: root.moveSelection(1)
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.onParamMoveFocus(event.modifiers & Qt.ShiftModifier ? -1 : 1)
            event.accepted = true
          } else if (event.key === Qt.Key_Space && event.modifiers & Qt.ControlModifier) {
            root.focusTerm()
            event.accepted = true
          } else if (event.key === Qt.Key_Backspace && root.handleAtBackspace()) {
            event.accepted = true
          } else if (event.key === Qt.Key_PageUp) {
            root.moveSelection(-root.maxVisibleRows)
            event.accepted = true
          } else if (event.key === Qt.Key_PageDown) {
            root.moveSelection(root.maxVisibleRows)
            event.accepted = true
          } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            root.favoriteSelected()
            event.accepted = true
          } else if (event.key >= Qt.Key_F1 && event.key < Qt.Key_F1 + root.maxVisibleRows) {
            if (root.providerParams().length > 0) {
              root.jumpToParam(event.key - Qt.Key_F1 + 1)
              event.accepted = true
            } else if (root.activateVisible(event.key - Qt.Key_F1)) {
              event.accepted = true
            }
          }
        }
        Keys.onEscapePressed: Panels.close()
      }
    }

    Rectangle {
      width: parent.width
      height: 1
      color: Theme.surfaceHigh
      visible: !root.viewOwnsInput
    }
  }

  overlayData: ParamDropdown {
    id: paramDropdown

    width: root.customViewActive && root.activeChip ? Math.max(Theme.dropdownWidth, root.activeChip.width) : Theme.dropdownWidth
    candidates: root.paramCandidates
    currentIndex: root.paramCandidateIndex
    currentValue: root.paramValueOf(root.focusTarget)
    codeWidth: Providers.codeWidthOf(root.findParam(root.focusTarget))
    visible: root.dropdownOpen && root.activeChip !== null
    onActivated: index => {
      const item = root.paramCandidates[index]
      if (item) {
        root.onParamPicked(root.focusTarget, Providers.valueOf(item))
        if (root.viewOwnsInput) {
          root.focusTerm()
        }
      }
    }
  }

  Item {
    id: swapArea

    width: parent.width
    height: root.customViewActive ? customViewLoader.height : (morphCard.visible && list.visible ? morphCard.emptyHeight : (morphCard.visible ? morphCard.height : list.height))
    clip: true

    Loader {
      id: customViewLoader

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      height: item ? item.implicitHeight : 0
      active: root.customViewActive
      visible: root.customViewActive
      focus: root.customViewActive && root.viewOwnsInput && root.focusTarget === "term"
      source: root.customViewUrl
      onLoaded: {
        if (item) {
          item.launcher = root
        }
      }
    }

    Rectangle {
      id: morphCard

      property string mode: root.rowCount === 0 ? (root.providerCard.length > 0 ? "provider" : "empty") : "command"
      readonly property int emptyHeight: 2 * root.rowHeight + Theme.gap

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      height: morphCard.mode === "command" ? root.rowHeight : morphCard.emptyHeight
      visible: !root.customViewActive && (root.xfadeHold || root.rowCount === 0 || (root.commandMode && root.commandText.length > 0))
      z: 1
      radius: Theme.rowRadius
      color: Theme.surface
      antialiasing: true
      clip: true
      state: morphCard.mode

      onVisibleChanged: {
        if (visible) {
          Qt.callLater(root.snapMorphHeight)
          if (morphCard.mode === "empty") {
            emptyContent.opacity = 1
            commandContent.opacity = 0
            providerContent.opacity = 0
          } else if (morphCard.mode === "provider") {
            emptyContent.opacity = 0
            commandContent.opacity = 0
            providerContent.opacity = 1
          } else {
            emptyContent.opacity = 0
            commandContent.opacity = 1
            providerContent.opacity = 0
          }
        }
      }

      states: [
        State {
          name: "empty"
          PropertyChanges {
            target: emptyContent
            opacity: 1
          }
          PropertyChanges {
            target: commandContent
            opacity: 0
          }
          PropertyChanges {
            target: providerContent
            opacity: 0
          }
        },
        State {
          name: "command"
          PropertyChanges {
            target: emptyContent
            opacity: 0
          }
          PropertyChanges {
            target: commandContent
            opacity: 1
          }
          PropertyChanges {
            target: providerContent
            opacity: 0
          }
        },
        State {
          name: "provider"
          PropertyChanges {
            target: emptyContent
            opacity: 0
          }
          PropertyChanges {
            target: commandContent
            opacity: 0
          }
          PropertyChanges {
            target: providerContent
            opacity: 1
          }
        }
      ]

      transitions: [
        Transition {
          from: "empty"
          to: "command"
          SequentialAnimation {
            NumberAnimation {
              target: emptyContent
              property: "opacity"
              to: 0
              duration: 110
              easing.type: Easing.OutCubic
            }
            NumberAnimation {
              target: commandContent
              property: "opacity"
              to: 1
              duration: 110
              easing.type: Easing.OutCubic
            }
          }
        },
        Transition {
          from: "command"
          to: "empty"
          SequentialAnimation {
            NumberAnimation {
              target: commandContent
              property: "opacity"
              to: 0
              duration: 110
              easing.type: Easing.OutCubic
            }
            NumberAnimation {
              target: emptyContent
              property: "opacity"
              to: 1
              duration: 110
              easing.type: Easing.OutCubic
            }
          }
        },
        Transition {
          from: "empty"
          to: "provider"
          SequentialAnimation {
            NumberAnimation {
              target: emptyContent
              property: "opacity"
              to: 0
              duration: 110
              easing.type: Easing.OutCubic
            }
            NumberAnimation {
              target: providerContent
              property: "opacity"
              to: 1
              duration: 110
              easing.type: Easing.OutCubic
            }
          }
        },
        Transition {
          from: "provider"
          to: "empty"
          SequentialAnimation {
            NumberAnimation {
              target: providerContent
              property: "opacity"
              to: 0
              duration: 110
              easing.type: Easing.OutCubic
            }
            NumberAnimation {
              target: emptyContent
              property: "opacity"
              to: 1
              duration: 110
              easing.type: Easing.OutCubic
            }
          }
        }
      ]

      Behavior on height {
        id: morphHeightBehavior

        NumberAnimation {
          id: morphHeightAnim

          duration: 220
          easing.type: Easing.OutCubic
        }
      }

      Column {
        id: emptyContent

        anchors.centerIn: parent
        spacing: Math.round(8 * Theme.scale)

        Icon {
          anchors.horizontalCenter: parent.horizontalCenter
          name: "search"
          color: Theme.overlay
          font.pixelSize: Math.round(22 * Theme.scale)
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "No results"
          color: Theme.subtext
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
        }
      }

      Column {
        id: providerContent

        anchors.centerIn: parent
        spacing: Math.round(4 * Theme.scale)
        opacity: 0

        Image {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.round(28 * Theme.scale)
          height: width
          source: root.currentProvider ? root.currentProvider.logo : ""
          fillMode: Image.PreserveAspectFit
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.providerCardTitle()
          color: Theme.text
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSize
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.providerCardHint()
          color: root.paramError.length > 0 ? Theme.red : Theme.subtext
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
        }
      }

      Item {
        id: commandContent

        anchors.fill: parent
        opacity: 0

        Item {
          anchors.left: parent.left
          anchors.leftMargin: root.iconInset
          anchors.verticalCenter: parent.verticalCenter
          width: root.iconSlotSize
          height: width

          Icon {
            anchors.centerIn: parent
            name: "terminal"
            font.pixelSize: Math.round(20 * Theme.scale)
          }
        }

        Text {
          anchors.left: parent.left
          anchors.leftMargin: root.iconInset + root.iconSlotSize + root.textGap
          anchors.right: parent.right
          anchors.rightMargin: root.iconInset
          anchors.verticalCenter: parent.verticalCenter
          text: root.commandText
          color: Theme.text
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSize
          elide: Text.ElideRight
          maximumLineCount: 1
        }

        MouseArea {
          anchors.fill: parent
          visible: morphCard.mode === "command"
          cursorShape: Qt.PointingHandCursor
          onClicked: root.activateIndex(0)
        }

        MouseArea {
          anchors.fill: parent
          visible: root.xfadeActive
          hoverEnabled: true
        }
      }

      MouseArea {
        anchors.fill: parent
        visible: morphCard.mode === "provider" && root.providerCard === "search"
        cursorShape: Qt.PointingHandCursor
        onClicked: root.runProviderSearch()
      }
    }

    SectionList {
      id: list

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      visible: !root.customViewActive && (!morphCard.visible || root.xfadeActive)
      entries: root.shownEntries
      reorderAnimation: false
      fadeAnimation: false
      height: Math.min(contentHeight, root.listCap)

      HoverHandler {
        onHoveredChanged: if (!hovered) {
          root.pointerOrigin = null
        }
        onPointChanged: if (hovered) {
          root.selectOnPointerMove(point.scenePosition)
        }
      }

      delegate: Item {
        id: entry

        required property int index
        required property string key
        required property string kind
        required property string section
        required property string label
        required property string itemKey
        required property bool active

        property int iconTries: 0
        readonly property bool isCalc: kind === "calc"
        readonly property bool isImage: kind === "appimage"
        readonly property bool isProvider: kind === "provider"
        readonly property bool isProviderRow: kind === "providerRow"
        readonly property var providerRow: entry.isProviderRow ? root.providerRowFor(itemKey) : null
        readonly property bool hasBadge: entry.providerRow !== null && entry.providerRow.badge.length > 0
        readonly property bool providerTitleRich: entry.providerRow !== null && entry.providerRow.titleRich
        readonly property bool providerSubtitleRich: entry.providerRow !== null && entry.providerRow.subtitleRich
        readonly property color providerTitleColor: entry.providerRow ? entry.providerRow.titleColor : Theme.text
        readonly property color providerSubtitleColor: entry.providerRow ? entry.providerRow.subtitleColor : Theme.overlay
        readonly property color providerBadgeColor: entry.providerRow ? entry.providerRow.badgeColor : Theme.surfaceHigh
        readonly property bool calcError: kind === "calc" && !!root.calc && !!root.calc.error
        readonly property var app: kind === "app" ? root.appForKey(itemKey) : null
        readonly property var image: kind === "appimage" ? root.imageForKey(itemKey) : null
        readonly property string appVersion: entry.kind === "app" ? root.versionForItem(itemKey) : ""
        readonly property string resolvedIcon: entry.image ? AppImages.iconFor(entry.image.path) : ""
        readonly property string imageName: entry.image ? AppImages.nameFor(entry.image.path) : ""
        readonly property string imageVersion: entry.image ? AppImages.versionFor(entry.image.path) : ""
        readonly property string placeholderIcon: entry.isImage ? Quickshell.iconPath("application-vnd.appimage", "application-x-executable") : ""
        readonly property bool twoLine: entry.isCalc || entry.isImage || entry.isProviderRow || entry.isProvider || entry.appVersion.length > 0
        readonly property bool favoritable: entry.kind === "app" || entry.isImage
        readonly property bool favorite: entry.favoritable && Favorites.has(entry.itemKey)
        readonly property int textRightMargin: entry.favoritable ? root.rowTextRight : root.iconInset
        readonly property string subtitle: {
          if (entry.isCalc) {
            return root.calcExpression()
          }
          if (entry.isProviderRow) {
            return entry.providerRow ? entry.providerRow.subtitle : ""
          }
          if (entry.isProvider) {
            const provider = root.providerForKey(String(itemKey).slice(9))
            return provider ? provider.desc : ""
          }
          if (entry.isImage) {
            return entry.imageVersion.length > 0 ? entry.imageVersion : (entry.image ? entry.image.detail : "")
          }
          return entry.appVersion
        }
        readonly property string imageSource: {
          root.iconRefreshTick
          if (entry.kind === "app") {
            return root.testAppIcon(entry.app, itemKey)
          }
          if (entry.isProviderRow) {
            return entry.providerRow ? entry.providerRow.image : ""
          }
          if (entry.isProvider) {
            const provider = root.providerForKey(String(itemKey).slice(9))
            return provider ? provider.logo : ""
          }
          if (entry.isImage) {
            return entry.resolvedIcon.length > 0 ? entry.resolvedIcon : entry.placeholderIcon
          }
          return ""
        }
        readonly property bool showsImage: entry.imageSource.length > 0 && rowIcon.status !== Image.Error
        readonly property string glyphName: {
          if (entry.isProviderRow) {
            return entry.providerRow ? entry.providerRow.glyph : ""
          }
          if (entry.isCalc) {
            return "calculator"
          }
          if (entry.kind === "command") {
            return "terminal"
          }
          return entry.isProvider ? "search" : "app-window"
        }
        readonly property string title: {
          if (kind === "calc") {
            return root.calc && root.calc.value !== null ? root.formatDisplay(root.calc.value) : ""
          }
          if (kind === "command") {
            return root.commandText
          }
          if (kind === "providerRow") {
            return entry.providerRow ? entry.providerRow.title : ""
          }
          if (kind === "provider") {
            const provider = root.providerForKey(String(itemKey).slice(9))
            return provider ? provider.name : ""
          }
          if (kind === "appimage") {
            return entry.imageName.length > 0 ? entry.imageName : (image ? image.name : "")
          }
          return app && app.name ? app.name : ""
        }

        onImageSourceChanged: entry.iconTries = 0

        Timer {
          id: iconRetry

          interval: 600
          onTriggered: {
            rowIcon.source = Qt.binding(function () {
              return entry.imageSource
            })
          }
        }

        width: list.width
        height: root.rowHeight

        Rectangle {
          anchors.fill: parent
          radius: Theme.rowRadius
          color: entry.active || rowMouse.containsMouse || star.hovered ? Theme.surface : "transparent"

          Item {
            id: iconSlot

            anchors.left: parent.left
            anchors.leftMargin: root.iconInset
            anchors.verticalCenter: parent.verticalCenter
            width: root.iconSlotSize
            height: width

            Image {
              id: rowIcon

              anchors.fill: parent
              visible: entry.showsImage
              sourceSize: Qt.size(width, height)
              source: entry.imageSource
              onStatusChanged: if (status === Image.Error && entry.imageSource.length > 0 && entry.iconTries < 3) {
                entry.iconTries += 1
                source = ""
                iconRetry.restart()
              }
            }

            Icon {
              anchors.centerIn: parent
              visible: !entry.showsImage && !entry.hasBadge
              name: entry.glyphName
              font.pixelSize: Math.round(20 * Theme.scale)
            }

            Rectangle {
              anchors.centerIn: parent
              visible: entry.hasBadge
              width: root.iconSlotSize
              height: width
              radius: Math.round(8 * Theme.scale)
              color: entry.providerRow ? Qt.alpha(entry.providerBadgeColor, 0.5) : "transparent"

              Text {
                anchors.centerIn: parent
                text: entry.providerRow ? entry.providerRow.badge : ""
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(13 * Theme.scale)
                font.bold: true
              }
            }
          }

          Column {
            anchors.left: iconSlot.right
            anchors.leftMargin: root.textGap
            anchors.right: parent.right
            anchors.rightMargin: entry.textRightMargin
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(2 * Theme.scale)
            visible: entry.twoLine

            Text {
              width: parent.width
              visible: !entry.calcError
              text: entry.title
              textFormat: entry.isProviderRow ? (entry.providerTitleRich ? Text.StyledText : Text.PlainText) : Text.PlainText
              color: entry.isProviderRow ? entry.providerTitleColor : Theme.text
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSize
              elide: Text.ElideRight
              maximumLineCount: 1
            }

            Text {
              width: parent.width
              text: entry.subtitle
              textFormat: entry.isProviderRow ? (entry.providerSubtitleRich ? Text.StyledText : Text.PlainText) : (entry.isCalc ? Text.StyledText : Text.PlainText)
              color: entry.isProviderRow ? entry.providerSubtitleColor : Theme.overlay
              font.family: Theme.fontFamily
              font.pixelSize: entry.isCalc ? Theme.fontSizeSmall : root.subtitleSize
              elide: Text.ElideRight
              maximumLineCount: 1
            }

            Item {
              width: parent.width
              height: caretGlyph.implicitHeight
              visible: entry.calcError

              Text {
                id: caretGlyph

                x: exprMetrics.width
                text: "^"
                color: Theme.red
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
              }
            }
          }

          TextMetrics {
            id: exprMetrics

            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            text: entry.calcError ? root.calc.expression.substring(0, root.calc.error.start) : ""
          }

          Text {
            anchors.left: iconSlot.right
            anchors.leftMargin: root.textGap
            anchors.right: parent.right
            anchors.rightMargin: entry.textRightMargin
            anchors.verticalCenter: parent.verticalCenter
            visible: !entry.twoLine
            text: entry.title
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            elide: Text.ElideRight
            maximumLineCount: 1
          }
        }

        MouseArea {
          id: rowMouse

          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.activateIndex(entry.index)
        }

        IconButton {
          id: star

          anchors.right: parent.right
          anchors.rightMargin: root.iconInset
          anchors.verticalCenter: parent.verticalCenter
          visible: entry.favoritable
          size: root.starSize
          glyphSize: Math.round(16 * Theme.scale)
          name: entry.favorite ? "star-filled" : "star"
          iconColor: entry.favorite ? Theme.yellow : (hovered ? Theme.text : Theme.overlay)
          hoverColor: "transparent"
          onClicked: root.toggleFavoriteItem(entry.itemKey)
        }
      }
    }

    SmoothScroll {
      id: listScroll

      target: list
      anchors.fill: list
    }
  }
}
