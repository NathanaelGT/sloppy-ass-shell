pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  signal mimeReady(var token, string path, int code, string text)
  signal textReady(var token, string path, int code, string text, int lines)
  signal pdfReady(var token, string path, int code, string text)
  signal convertReady(var token, string path, string tempPath, bool ok)

  readonly property int lineChars: 400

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
      pdf: "application/pdf"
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

  function textCommand(path, lines) {
    const script = "set -o pipefail; head -n \"$2\" -- \"$1\" | LC_ALL=C.UTF-8 gawk -v width=\"$3\" '{ print substr($0, 1, width) }' | bat --color=always --style=plain --theme 'Catppuccin Mocha' --file-name \"$1\""
    return ["sh", "-c", script, "sh", path, String(lines), String(root.lineChars)]
  }

  function requestMime(path, token, preload) {
    root.enqueue("mime", path, token, preload === true)
  }

  function requestText(path, token, preload, lines) {
    root.enqueue("text", path, token, preload === true, lines)
  }

  function requestPdf(path, token, preload) {
    root.enqueue("pdf", path, token, preload === true)
  }

  function enqueue(kind, path, token, preload, lines) {
    if (!preload) {
      root.jobQueue = root.jobQueue.filter(job => job.preload)
    }
    root.jobQueue.push({
      kind: kind,
      path: path,
      token: token,
      preload: preload,
      lines: lines || 0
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
    root.startJob("pdf", pdfProc)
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
      proc.command = root.mimeCommand(job.path)
    } else if (kind === "pdf") {
      proc.command = ["sh", "-c", "pdftoppm -png -f 1 -l 1 -singlefile -scale-to 1024 \"$1\" | base64 -w0", "sh", job.path]
    } else {
      proc.command = root.textCommand(job.path, job.lines)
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
      root.textReady(job.token, job.path, code, text, job.lines)
    }
    root.pumpJob()
  }

  function finishPdf(code, text) {
    const job = pdfProc.job
    pdfProc.job = null
    if (job) {
      root.pdfReady(job.token, job.path, code, text)
    }
    root.pumpJob()
  }

  function tempPathFor(screenId) {
    return "/tmp/opencode/explorer-preview-" + Quickshell.processId + "-" + (screenId.length > 0 ? screenId.replace(/[^A-Za-z0-9_-]/g, "_") : "panel") + ".png"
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
    convertProc.command = ["magick", job.path + "[0]", "-thumbnail", "1024x1024>", "png:" + job.tempPath]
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
    id: pdfProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: pdfOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finishPdf(code, pdfOut.text)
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
