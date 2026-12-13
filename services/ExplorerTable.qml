pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ExplorerTableSql.js" as Sql

Singleton {
  id: root

  signal rowsReady(var token, int code, var rows)

  readonly property int pageSize: 25
  readonly property int timeoutSeconds: 3
  property var pending: null

  function databaseUri(path) {
    return "file:" + path.replace(/%/g, "%25").replace(/\?/g, "%3f").replace(/#/g, "%23") + "?immutable=1"
  }

  function request(token, path, query) {
    query.pageSize = root.pageSize
    root.pending = {
      token: token,
      command: ["timeout", String(root.timeoutSeconds), "sqlite3", "-readonly", "-batch", "-json", root.databaseUri(path), Sql.build(query)]
    }
    root.cancelRunning()
    root.pump()
  }

  function cancel() {
    root.pending = null
    root.cancelRunning()
  }

  function cancelRunning() {
    if (rowsProc.running) {
      rowsProc.job = null
      rowsProc.running = false
    }
  }

  function pump() {
    if (rowsProc.running || !root.pending) {
      return
    }
    rowsProc.job = root.pending
    root.pending = null
    rowsProc.command = rowsProc.job.command
    rowsProc.running = true
  }

  function finish(code, text) {
    const job = rowsProc.job
    rowsProc.job = null
    if (job) {
      let rows = []
      let status = code
      if (code === 0 && text.trim().length > 0) {
        try {
          rows = JSON.parse(text)
        } catch (error) {
          status = 1
        }
      }
      root.rowsReady(job.token, status, rows)
    }
    root.pump()
  }

  Process {
    id: rowsProc

    property var job: null

    running: false
    stdout: StdioCollector {
      id: rowsOut

      waitForEnd: true
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: code => root.finish(code, rowsOut.text)
  }
}
