pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property string dbPath: Quickshell.env("HOME") + "/.local/state/quickshell/notifications.db"
  readonly property string sqlite: "sqlite3"
  readonly property int retentionDays: 90
  readonly property int pageSize: 100
  readonly property int initialCount: 200
  readonly property int maxImageBytes: 2 * 1024 * 1024

  property var history: []
  property int unreadCount: 0
  property int lastSeen: 0
  property bool ready: false
  property bool exhausted: false
  property bool loadingMore: false
  property var imageUrls: ({})
  readonly property var dayLabelCache: ({
      todayStart: 0,
      tomorrowStart: 0,
      labels: {}
    })
  property var avatarKeys: ({})
  property string lastRaw: ""
  property int rawCode: 0
  property int rawSeq: 0

  property var queue: []
  property bool busy: false
  property var current: null
  property int insertSeq: 0
  property int clearCutoffSeq: 0
  property real clearStamp: 0
  property string lastError: ""

  readonly property string imageTmpDir: "/tmp/quickshell/notif-img"
  readonly property int busyTimeoutMs: 3000

  function sqlText(s) {
    return "'" + String(s === undefined || s === null ? "" : s).replace(/'/g, "''") + "'"
  }

  function blobExpr(path) {
    const f = "readfile(" + sqlText(path) + ")"
    return "CASE WHEN length(" + f + ") <= " + root.maxImageBytes + " THEN " + f + " ELSE NULL END"
  }

  function run(argv, onDone) {
    const full = argv[0] === root.sqlite ? [argv[0], "-cmd", ".timeout " + root.busyTimeoutMs].concat(argv.slice(1)) : argv
    queue.push({
      argv: full,
      onDone: onDone
    })
    pump()
  }

  function pump() {
    if (busy || queue.length === 0) {
      return
    }
    busy = true
    current = queue.shift()
    dbProc.command = current.argv
    dbProc.running = true
    dbWatchdog.restart()
  }

  function settle(code) {
    dbWatchdog.stop()
    busy = false
    const job = current
    current = null
    if (job && job.onDone) {
      job.onDone(code, dbOut.text, dbErr.text)
    }
    pump()
  }

  function parseActions(s) {
    if (!s || s.length === 0) {
      return []
    }
    try {
      const a = JSON.parse(s)
      return Array.isArray(a) ? a : []
    } catch (e) {
      return []
    }
  }

  function dayLabel(ts) {
    const cache = root.dayLabelCache
    if (Date.now() >= cache.tomorrowStart) {
      const now = new Date()
      cache.todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
      cache.tomorrowStart = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime()
      cache.labels = {}
    }
    const ms = ts * 1000
    if (ms >= cache.todayStart) {
      return "Today"
    }
    const quarterHour = Math.floor(ms / 900000)
    const known = cache.labels[quarterHour]
    if (known !== undefined) {
      return known
    }
    const d = new Date(ms)
    const diff = Math.round((cache.todayStart - new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()) / 86400000)
    const label = diff === 1 ? "Yesterday" : Qt.formatDate(d, "dddd, d MMMM")
    cache.labels[quarterHour] = label
    return label
  }

  function open() {
    run(["bash", "-lc", "mkdir -p " + root.imageTmpDir + "; rm -f " + root.imageTmpDir + "/hist-*.png " + root.imageTmpDir + "/avatar-*.png " + root.imageTmpDir + "/*.img"])
    const cutoff = "strftime('%s','now') - " + retentionDays * 86400
    const init = "PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS notifications (id INTEGER PRIMARY KEY AUTOINCREMENT, ts INTEGER NOT NULL, app_name TEXT, app_icon TEXT, desktop_entry TEXT, summary TEXT, body TEXT, urgency INTEGER DEFAULT 1, actions TEXT, transient INTEGER DEFAULT 0, deleted_at INTEGER, image BLOB); CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT); CREATE TABLE IF NOT EXISTS avatars (key TEXT PRIMARY KEY, image BLOB NOT NULL, updated_at INTEGER NOT NULL); DELETE FROM notifications WHERE ts < " + cutoff + "; DELETE FROM avatars WHERE key NOT IN (SELECT app_name || char(31) || summary FROM notifications WHERE deleted_at IS NULL AND app_name IS NOT NULL AND summary IS NOT NULL);"
    run([sqlite, dbPath, init], code => {
      run([sqlite, "-json", dbPath, "SELECT key,updated_at FROM avatars"], (c0, out0) => {
        const keys = {}
        if (c0 === 0 && out0.trim().length > 0) {
          try {
            const rows = JSON.parse(out0)
            for (let i = 0; i < rows.length; i++) {
              if (rows[i].key) {
                keys[rows[i].key] = rows[i].updated_at
              }
            }
          } catch (e) {}
        }
        root.avatarKeys = keys
        run([sqlite, "-json", dbPath, "SELECT value FROM meta WHERE key='lastSeen'"], (c, out) => {
          let seen = 0
          if (c === 0 && out.trim().length > 0) {
            try {
              const rows = JSON.parse(out)
              if (rows.length > 0) {
                seen = parseInt(rows[0].value) || 0
              }
            } catch (e) {}
          }
          if (seen > root.lastSeen) {
            root.lastSeen = seen
          }
          run([sqlite, "-json", dbPath, "SELECT COUNT(*) AS n FROM notifications WHERE deleted_at IS NULL AND ts > " + seen], (c2, out2) => {
            if (root.lastSeen <= seen && c2 === 0 && out2.trim().length > 0) {
              try {
                root.unreadCount = JSON.parse(out2)[0].n || 0
              } catch (e) {}
            }
            fetchPage(initialCount, true)
          })
        })
      })
    })
  }

  function fetchPage(limit, initial, onDone) {
    const offset = root.history.length
    const cols = "n.id,n.ts,n.app_name,n.app_icon,n.desktop_entry,n.summary,n.body,n.urgency,n.actions,n.transient,CASE WHEN a.image IS NOT NULL THEN 'avatar' WHEN n.image IS NOT NULL THEN 'image' ELSE '' END AS image_kind"
    run([sqlite, "-json", dbPath, "SELECT " + cols + " FROM notifications n LEFT JOIN avatars a ON a.key = n.app_name || char(31) || n.summary WHERE n.deleted_at IS NULL ORDER BY n.ts DESC, n.id DESC LIMIT " + limit + " OFFSET " + offset], (code, out) => {
      let rows = []
      if (code === 0 && out.trim().length > 0) {
        try {
          rows = JSON.parse(out)
        } catch (e) {
          rows = []
        }
      }
      const have = {}
      for (let i = 0; i < root.history.length; i++) {
        have[root.history[i].id] = true
      }
      const page = []
      for (let i = 0; i < rows.length; i++) {
        const r = rows[i]
        if (have[r.id]) {
          continue
        }
        page.push({
          id: r.id,
          ts: r.ts,
          appName: r.app_name || "",
          appIcon: r.app_icon || "",
          desktopEntry: r.desktop_entry || "",
          summary: r.summary || "",
          body: r.body || "",
          urgency: r.urgency,
          actions: parseActions(r.actions),
          transient: r.transient === 1,
          imageKind: r.image_kind || "",
          hasImage: (r.image_kind || "") !== ""
        })
      }
      if (!initial && root.history.length !== offset) {
        root.fetchPage(limit, initial, onDone)
        return
      }
      if (rows.length < limit) {
        exhausted = true
      }
      root.history = initial ? page : root.history.concat(page)
      if (initial) {
        ready = true
      }
      loadingMore = false
      if (onDone) {
        onDone()
      }
    })
  }

  function loadMore() {
    if (loadingMore || exhausted || !ready) {
      return
    }
    loadingMore = true
    fetchPage(pageSize, false)
  }

  function stageImage(src, dst) {
    if (root.queue.some(job => job.argv[0] === "cp" && job.argv[3] === dst)) {
      return
    }
    run(["cp", "-f", src, dst])
  }

  function saveAvatar(key, imagePath, stamp) {
    if (key === "" || imagePath === "") {
      return
    }
    const at = Math.round(stamp || Date.now())
    const avatarSql = "INSERT INTO avatars (key,image,updated_at) VALUES (" + sqlText(key) + "," + blobExpr(imagePath) + "," + at + ") ON CONFLICT(key) DO UPDATE SET image=excluded.image,updated_at=excluded.updated_at WHERE excluded.updated_at >= avatars.updated_at RETURNING updated_at"
    run([sqlite, dbPath, avatarSql], (code, out) => {
      Quickshell.execDetached(["rm", "-f", imagePath])
      if (code !== 0 || out.trim().length === 0) {
        return
      }
      const upd = Object.assign({}, root.avatarKeys)
      upd[key] = at
      root.avatarKeys = upd
      root.markAvatarHistory(key)
    })
  }

  function markAvatarHistory(key) {
    let changed = false
    const next = []
    for (let i = 0; i < root.history.length; i++) {
      const entry = root.history[i]
      if (root.chatKeyOf(entry) !== key || (entry.imageKind === "avatar" && entry.hasImage)) {
        next.push(entry)
        continue
      }
      changed = true
      next.push(Object.assign({}, entry, {
        imageKind: "avatar",
        hasImage: true
      }))
    }
    if (changed) {
      root.history = next
    }
  }

  function record(entry) {
    root.insertSeq += 1
    const seq = root.insertSeq
    const key = entry.avatarKey || ""

    const insertNotification = () => {
      const avatarReady = key !== "" && root.avatarKeys[key] !== undefined
      const img = avatarReady || !entry.imageTmp ? "NULL" : blobExpr(entry.imageTmp)
      const delCol = seq <= root.clearCutoffSeq ? ",deleted_at" : ""
      const delVal = seq <= root.clearCutoffSeq ? "," + root.clearStamp : ""
      const sql = "INSERT INTO notifications (ts,app_name,app_icon,desktop_entry,summary,body,urgency,actions,transient,image" + delCol + ") VALUES (" + Math.round(entry.ts) + "," + sqlText(entry.appName) + "," + sqlText(entry.appIcon) + "," + sqlText(entry.desktopEntry) + "," + sqlText(entry.summary) + "," + sqlText(entry.body) + "," + Math.round(entry.urgency === undefined ? 1 : entry.urgency) + "," + sqlText(JSON.stringify(entry.actions || [])) + "," + (entry.transient ? 1 : 0) + "," + img + delVal + ") RETURNING id"
      run([sqlite, "-json", dbPath, sql], (code, out) => {
        let id = 0
        if (code === 0 && out.trim().length > 0) {
          try {
            id = JSON.parse(out)[0].id
          } catch (e) {}
        }
        if (entry.imageTmp) {
          Quickshell.execDetached(["rm", "-f", entry.imageTmp])
        }
        if (seq <= root.clearCutoffSeq) {
          return
        }
        if (code !== 0 || id <= 0) {
          root.lastError = "notification insert failed (" + code + ") " + out.trim()
          return
        }
        root.history = [
          {
            id: id,
            ts: entry.ts,
            appName: entry.appName || "",
            appIcon: entry.appIcon || "",
            desktopEntry: entry.desktopEntry || "",
            summary: entry.summary || "",
            body: entry.body || "",
            urgency: entry.urgency === undefined ? 1 : entry.urgency,
            actions: entry.actions || [],
            transient: entry.transient === true,
            imageKind: avatarReady ? "avatar" : (entry.imageTmp ? "image" : ""),
            hasImage: avatarReady || (entry.imageTmp !== "" && entry.imageTmp !== undefined)
          }
        ].concat(root.history)
      })
    }

    insertNotification()
  }

  function removeEntry(id) {
    run([sqlite, dbPath, "UPDATE notifications SET deleted_at=strftime('%s','now') WHERE id=" + id])
    const gone = root.history.find(x => x.id === id)
    root.history = root.history.filter(x => x.id !== id)
    root.forgetImage(id)
    if (gone && gone.ts > root.lastSeen && root.unreadCount > 0) {
      root.unreadCount -= 1
    }
  }

  function clearHistory() {
    root.clearCutoffSeq = root.insertSeq
    root.clearStamp = Date.now()
    run([sqlite, dbPath, "UPDATE notifications SET deleted_at=" + root.clearStamp + " WHERE deleted_at IS NULL"])
    root.history = []
    root.imageUrls = ({})
    Quickshell.execDetached(["bash", "-c", "rm -f " + root.imageTmpDir + "/hist-*.png"])
    exhausted = true
    root.unreadCount = 0
    markSeen()
  }

  function undoClear(onDone) {
    run([sqlite, dbPath, "UPDATE notifications SET deleted_at=NULL WHERE deleted_at=" + root.clearStamp], () => {
      root.clearStamp = 0
      root.history = []
      exhausted = false
      fetchPage(initialCount, true, onDone)
      run([sqlite, "-json", dbPath, "SELECT COUNT(*) AS n FROM notifications WHERE deleted_at IS NULL AND ts > " + root.lastSeen], (c2, out2) => {
        if (c2 === 0 && out2.trim().length > 0) {
          try {
            root.unreadCount = JSON.parse(out2)[0].n || 0
          } catch (e) {}
        }
      })
    })
  }

  function setLastSeenNow() {
    root.lastSeen = Math.floor(Date.now() / 1000)
    run([sqlite, dbPath, "INSERT OR REPLACE INTO meta (key,value) VALUES ('lastSeen'," + root.lastSeen + ")"])
  }

  function markSeen() {
    root.unreadCount = 0
    setLastSeenNow()
  }

  function noteArrival() {
    root.unreadCount += 1
  }

  function chatKeyOf(entry) {
    if (!entry.appName || !entry.summary) {
      return ""
    }
    return entry.appName + "\u001f" + entry.summary
  }

  function avatarPathFor(entry) {
    const key = chatKeyOf(entry)
    return root.imageTmpDir + "/avatar-" + keyHash(key) + "-" + root.avatarKeys[key] + ".png"
  }

  function keyHash(s) {
    let h = 2166136261
    for (let i = 0; i < s.length; i++) {
      h ^= s.charCodeAt(i)
      h = Math.imul(h, 16777619)
    }
    return (h >>> 0).toString(16)
  }

  function historyEntry(id) {
    for (let i = 0; i < root.history.length; i++) {
      if (root.history[i].id === id) {
        return root.history[i]
      }
    }
    return null
  }

  function requestImage(id) {
    if (imageUrls[id] !== undefined) {
      return
    }
    const entry = historyEntry(id)
    if (!entry || entry.imageKind === "") {
      return
    }
    const reserved = Object.assign({}, imageUrls)
    reserved[id] = ""
    imageUrls = reserved
    const avatar = entry.imageKind === "avatar"
    const dst = avatar ? avatarPathFor(entry) : root.imageTmpDir + "/hist-" + id + ".png"
    const sql = avatar ? "SELECT writefile(" + sqlText(dst) + ", image) AS n FROM avatars WHERE key=" + sqlText(chatKeyOf(entry)) + " AND length(image) <= " + root.maxImageBytes : "SELECT writefile(" + sqlText(dst) + ", image) AS n FROM notifications WHERE id=" + id + " AND image IS NOT NULL AND length(image) <= " + root.maxImageBytes
    run([sqlite, "-json", dbPath, sql], (code, out) => {
      let ok = false
      if (code === 0 && out.trim().length > 0) {
        try {
          ok = (JSON.parse(out)[0].n || 0) > 0
        } catch (e) {}
      }
      const upd = Object.assign({}, root.imageUrls)
      upd[id] = ok ? "file://" + dst : null
      root.imageUrls = upd
    })
  }

  function forgetImage(id) {
    if (imageUrls[id] === undefined) {
      return
    }
    const upd = Object.assign({}, imageUrls)
    delete upd[id]
    imageUrls = upd
    Quickshell.execDetached(["rm", "-f", root.imageTmpDir + "/hist-" + id + ".png"])
  }

  function imageUrlFor(id) {
    return imageUrls[id] === undefined ? "" : imageUrls[id]
  }

  function runRaw(sql) {
    run([sqlite, "-json", dbPath, sql], (code, out) => {
      rawCode = code
      root.lastRaw = out
      rawSeq += 1
    })
  }

  Component.onCompleted: open()

  Process {
    id: dbProc

    stdout: StdioCollector {
      id: dbOut
    }
    stderr: StdioCollector {
      id: dbErr
    }
    onExited: code => root.settle(code)
  }

  Timer {
    id: dbWatchdog

    interval: 10000
    running: false
    onTriggered: {
      if (dbProc.running) {
        dbProc.running = false
      } else if (root.busy) {
        root.settle(125)
      }
    }
  }
}
