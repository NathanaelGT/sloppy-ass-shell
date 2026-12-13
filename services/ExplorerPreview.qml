pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  signal mimeReady(var token, string path, int code, string text)
  signal textReady(var token, string path, int code, string text, int lines, int total)
  signal thumbReady(var token, string path, int code, string file, int page, int pages)
  signal sqliteReady(var token, string path, int code, var tables)
  signal convertReady(var token, string path, string tempPath, bool ok)

  readonly property int lineChars: 400
  readonly property string thumbDir: "/tmp/quickshell/explorer-thumbs-" + Quickshell.processId + "-" + Date.now()
  readonly property string thumbScript: Quickshell.shellDir + "/services/explorer-thumb.sh"
  readonly property string sqliteScript: Quickshell.shellDir + "/services/explorer-sqlite.sh"
  property int thumbSeq: 0

  property var jobQueue: []
  property var pendingConvert: null
  property string tempPath: ""
  property bool tempActive: false

  readonly property var knownMimes: ({
      txt: "text/plain",
      log: "text/plain",
      ini: "text/plain",
      conf: "text/plain",
      md: "text/markdown",
      json: "application/json",
      yml: "application/yaml",
      yaml: "application/yaml",
      toml: "application/toml",
      js: "text/javascript",
      mjs: "text/javascript",
      qml: "text/x-qml",
      nix: "application/x-nix",
      py: "text/x-python",
      rs: "text/rust",
      go: "text/x-go",
      sh: "application/x-shellscript",
      css: "text/css",
      html: "text/html",
      xml: "application/xml",
      csv: "text/csv",
      png: "image/png",
      jpg: "image/jpeg",
      jpeg: "image/jpeg",
      gif: "image/gif",
      webp: "image/webp",
      svg: "image/svg+xml",
      pdf: "application/pdf",
      mp4: "video/mp4",
      m4v: "video/mp4",
      mkv: "video/x-matroska",
      webm: "video/webm",
      mov: "video/quicktime",
      avi: "video/x-msvideo",
      sqlite: "application/vnd.sqlite3",
      sqlite3: "application/vnd.sqlite3",
      ttf: "font/ttf",
      otf: "font/otf",
      ttc: "font/collection",
      woff: "font/woff",
      woff2: "font/woff2"
    })

  function knownMime(path) {
    const cut = path.lastIndexOf(".")
    if (cut <= path.lastIndexOf("/") + 1) {
      return ""
    }
    return root.knownMimes[path.slice(cut + 1).toLowerCase()] || ""
  }

  function mimeCommand(path) {
    const script = "if grep -Iq . \"$1\" 2>/dev/null; then echo text/plain; elif command -v file >/dev/null 2>&1; then exec file -b --mime-type -- \"$1\"; else exec xdg-mime query filetype \"$1\"; fi"
    return ["sh", "-c", script, "sh", path]
  }

  function textCommand(path, lines, count) {
    const script = "set -o pipefail; if [ \"$4\" = 1 ]; then LC_ALL=C gawk 'END { print NR }' < \"$1\" || exit; fi; head -n \"$2\" -- \"$1\" | LC_ALL=C.UTF-8 gawk -v width=\"$3\" '{ print substr($0, 1, width) }' | bat --color=always --style=plain --theme 'Catppuccin Mocha' --file-name \"$1\""
    return ["sh", "-c", script, "sh", path, String(lines), String(root.lineChars), count ? "1" : "0"]
  }

  function requestMime(path, token, preload) {
    root.enqueue("mime", path, token, preload === true)
  }

  function requestText(path, token, preload, lines, count) {
    root.enqueue("text", path, token, preload === true, {
      lines: lines,
      count: count === true
    })
  }

  function requestThumb(source, path, token, preload, width, height, page) {
    root.enqueue("thumb", path, token, preload === true, {
      source: source,
      width: width,
      height: height,
      page: page || 1
    })
  }

  function requestSqlite(path, token, preload) {
    root.enqueue("sqlite", path, token, preload === true)
  }

  function discardThumb(file) {
    Quickshell.execDetached(["rm", "-f", "--", file])
  }

  function enqueue(kind, path, token, preload, options) {
    if (!preload) {
      root.jobQueue = root.jobQueue.filter(job => job.preload)
    }
    root.jobQueue.push({
      kind: kind,
      path: path,
      token: token,
      preload: preload,
      options: options || {}
    })
    root.pumpJob()
  }

  function clearPending() {
    root.jobQueue = root.jobQueue.filter(job => job.preload)
  }

  function clearPreloads() {
    root.jobQueue = root.jobQueue.filter(job => !job.preload)
  }

  function pumpJob() {
    root.startJob("mime", mimeProc)
    root.startJob("text", textProc)
    root.startJob("thumb", thumbProc)
    root.startJob("sqlite", sqliteProc)
  }

  function startJob(kind, proc) {
    if (proc.job) {
      return
    }
    let next = -1
    for (let i = 0; i < root.jobQueue.length; i++) {
      const candidate = root.jobQueue[i]
      if (candidate.kind !== kind) {
        continue
      }
      if (next < 0) {
        next = i
      }
      if (!candidate.preload) {
        next = i
        break
      }
    }
    if (next < 0) {
      return
    }
    const job = root.jobQueue.splice(next, 1)[0]
    const known = kind === "mime" ? root.knownMime(job.path) : ""
    if (known.length > 0) {
      root.mimeReady(job.token, job.path, 0, known)
      root.startJob(kind, proc)
      return
    }
    proc.job = job
    if (kind === "mime") {
      proc.command = root.mimeCommand(ExplorerArchive.sourcePath(job.path))
    } else if (kind === "thumb") {
      root.thumbSeq += 1
      job.file = root.thumbDir + "/" + root.thumbSeq + ".webp"
      proc.command = [root.thumbScript, job.options.source, ExplorerArchive.sourcePath(job.path), job.file, String(job.options.width), String(job.options.height), String(job.options.page)]
    } else if (kind === "sqlite") {
      proc.command = [root.sqliteScript, ExplorerArchive.sourcePath(job.path)]
    } else {
      proc.command = root.textCommand(ExplorerArchive.sourcePath(job.path), job.options.lines, job.options.count)
    }
    proc.running = true
  }

  function finishMime(code, text) {
    const job = mimeProc.job
    mimeProc.job = null
    if (job) {
      root.mimeReady(job.token, job.path, code, text)
    }
    root.pumpJob()
  }

  function finishText(code, text) {
    const job = textProc.job
    textProc.job = null
    if (job) {
      const cut = job.options.count ? text.indexOf("\n") : -1
      const total = cut >= 0 ? parseInt(text.slice(0, cut)) : -1
      root.textReady(job.token, job.path, code, cut >= 0 ? text.slice(cut + 1) : text, job.options.lines, total)
    }
    root.pumpJob()
  }

  function finishThumb(code, text) {
    const job = thumbProc.job
    thumbProc.job = null
    if (job) {
      if (code !== 0) {
        root.discardThumb(job.file)
      }
      root.thumbReady(job.token, job.path, code, code === 0 ? job.file : "", job.options.page, Math.max(1, parseInt(text) || 1))
    }
    root.pumpJob()
  }

  function finishSqlite(code, text) {
    const job = sqliteProc.job
    sqliteProc.job = null
    if (job) {
      const tables = code === 0 ? text.split("\x1e").filter(record => record.length > 0).map(record => {
        const fields = record.split("\x1f")
        return {
          type: fields[0],
          name: fields[1],
          count: parseInt(fields[2]),
          withoutRowid: fields[3] === "1",
          columns: root.parseColumns(fields[4])
        }
      }) : []
      root.sqliteReady(job.token, job.path, code, tables)
    }
    root.pumpJob()
  }

  function parseColumns(text) {
    try {
      const columns = JSON.parse(text)
      return Array.isArray(columns) ? columns : []
    } catch (error) {
      return []
    }
  }

  function tempPathFor(screenId) {
    return "/tmp/quickshell/explorer-preview-" + Quickshell.processId + "-" + (screenId.length > 0 ? screenId.replace(/[^A-Za-z0-9_-]/g, "_") : "panel") + ".png"
  }

  function convert(path, token, screenId) {
    root.pendingConvert = {
      path: path,
      token: token,
      tempPath: root.tempPathFor(screenId)
    }
    root.pumpConvert()
  }

  function clearConvertQueue() {
    root.pendingConvert = null
  }

  function pumpConvert() {
    if (convertProc.running) {
      return
    }
    const job = root.pendingConvert
    root.pendingConvert = null
    if (!job) {
      return
    }
    convertProc.job = job
    convertProc.command = ["sh", "-c", "mkdir -p \"${2%/*}\" && exec magick \"$1[0]\" -thumbnail '1024x1024>' \"png:$2\"", "sh", ExplorerArchive.sourcePath(job.path), job.tempPath]
    root.tempPath = job.tempPath
    root.tempActive = true
    convertProc.running = true
  }

  function finishConvert(code) {
    const job = convertProc.job
    convertProc.job = null
    if (job) {
      root.convertReady(job.token, job.path, job.tempPath, code === 0)
    }
    root.pumpConvert()
  }

  function stopConvert() {
    root.pendingConvert = null
    if (convertProc.running) {
      convertProc.running = false
    }
    root.discardTemp()
    tempCleanTimer.restart()
  }

  function discardTemp() {
    if (!root.tempActive) {
      return
    }
    Quickshell.execDetached(["rm", "-f", "--", root.tempPath])
    root.tempActive = false
  }

  function discardTempNow() {
    Quickshell.execDetached(["rm", "-f", "--", root.tempPath])
    root.tempActive = false
  }

  Component.onCompleted: Quickshell.execDetached(["sh", "-c", "for dir in /tmp/quickshell/explorer-thumbs-*; do base=${dir##*/explorer-thumbs-}; pid=${base%%-*}; if [ \"$dir\" != \"$2\" ] && { [ \"$pid\" = \"$1\" ] || [ ! -d \"/proc/$pid\" ]; }; then rm -rf -- \"$dir\"; fi; done", "sh", String(Quickshell.processId), root.thumbDir])

  Timer {
    id: tempCleanTimer

    interval: 250
    running: false
    onTriggered: root.discardTempNow()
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
    id: textProc

    property var job: null

    running: false
    environment: ({
        "COLORTERM": "truecolor"
      })
    stdout: StdioCollector {
      id: textOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishText(code, textOut.text)
  }

  Process {
    id: thumbProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: thumbOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishThumb(code, thumbOut.text)
  }

  Process {
    id: sqliteProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: sqliteOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishSqlite(code, sqliteOut.text)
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
    onExited: code => root.finishConvert(code)
  }
}
