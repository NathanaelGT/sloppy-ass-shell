pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  property var jobs: ({})
  readonly property bool listening: serverProc.running

  signal failed(var job)
  signal succeeded(var job, real elapsedMs)

  function matches(job, name) {
    return job.app === "org.kde.kdeconnect.daemon" && [job.title, job.descriptionValue1, job.descriptionValue2].some(text => String(text || "").indexOf(name) >= 0)
  }

  function jobFor(name) {
    return Object.values(root.jobs).find(job => root.matches(job, name)) || null
  }

  function cancel(job) {
    const next = Object.assign({}, root.jobs)
    next[job.id] = Object.assign({}, job, {
      cancelling: true
    })
    root.jobs = next
    serverProc.write("cancel " + job.id + "\n")
  }

  function readLine(line) {
    let event
    try {
      event = JSON.parse(line)
    } catch (e) {
      console.warn("Transfers: unreadable job event", line)
      return
    }
    const next = Object.assign({}, root.jobs)
    const job = Object.assign({
      id: event.id,
      app: event.app,
      startedAt: Date.now()
    }, next[event.id] || {}, event.data || {})
    if (event.event === "end") {
      delete next[event.id]
      if (event.errorCode !== 0 && !job.cancelling) {
        console.warn("Transfers: job failed", event.app, job.title, event.errorCode, event.errorMessage)
        root.failed(job)
      } else if (event.errorCode === 0) {
        root.succeeded(job, Date.now() - job.startedAt)
      }
    } else {
      next[event.id] = job
    }
    root.jobs = next
  }

  Process {
    id: serverProc

    running: true
    stdinEnabled: true
    command: [Quickshell.shellDir + "/services/job-view-server.py"]
    stdout: SplitParser {
      onRead: line => root.readLine(line)
    }
    stderr: SplitParser {
      onRead: line => console.warn("job-view-server:", line)
    }
    onExited: code => {
      console.warn("job-view-server exited with code", code)
      root.jobs = {}
      restartTimer.restart()
    }
  }

  Timer {
    id: restartTimer

    interval: 5000
    onTriggered: serverProc.running = true
  }
}
