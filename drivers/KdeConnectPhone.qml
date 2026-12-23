pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

Singleton {
  id: root

  property string ringing: ""
  property string rang: ""
  property string sharing: ""
  property string opening: ""
  property var mountQueue: []
  property var mountFailed: ({})
  property var failure: ({
      phoneId: "",
      text: ""
    })
  property var successes: ({})
  readonly property bool busy: ringProc.running
  readonly property string stash: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-phone-send"
  readonly property var linkTargets: [
    {
      key: "open",
      label: "Open",
      glyph: "external-link"
    },
    {
      key: "whatsapp",
      label: "WhatsApp",
      glyph: "brand-whatsapp"
    }
  ]

  function matches(device) {
    return !!device.phoneId
  }

  function actions(device) {
    return [
      {
        key: "ring",
        label: "Ring",
        glyph: "bell-ringing",
        active: root.rang === device.phoneId,
        busy: root.busy && root.ringing === device.phoneId
      },
      {
        key: "files",
        label: "Files",
        glyph: "folder",
        active: false,
        busy: root.opening === device.phoneId
      },
      {
        key: "send",
        label: "Send file",
        glyph: "upload",
        active: false,
        busy: shareProc.running && root.sharing === device.phoneId
      }
    ]
  }

  function status(device) {
    return root.failure.phoneId === device.phoneId ? root.failure.text : ""
  }

  function notice(device) {
    return root.successes[device.phoneId] || ""
  }

  function formatDuration(ms) {
    if (ms < 1000) {
      return "<1s"
    }
    const total = Math.round(ms / 1000)
    const units = [[Math.floor(total / 3600), "h"], [Math.floor(total % 3600 / 60), "m"], [total % 60, "s"]]
    const first = units.findIndex(unit => unit[0] > 0)
    return units.slice(first, first + 2).filter((unit, index) => index === 0 || unit[0] > 0).map(unit => unit[0] + unit[1]).join(" ")
  }

  function detail(device) {
    return shareProc.running && root.sharing === device.phoneId ? "Sending…" : (device.route || "")
  }

  function transfer(device) {
    const job = Transfers.jobFor(device.rawName)
    if (!job) {
      return null
    }
    const amount = root.formatBytes(job.processedBytes || 0) + "/" + root.formatBytes(job.totalBytes || 0)
    return {
      progress: (job.percent || 0) / 100,
      glyph: String(job.title || "").indexOf("Sending") === 0 ? "upload" : "download",
      text: amount + (job.speed > 0 ? " • " + root.formatBytes(job.speed) + "/s" : "")
    }
  }

  function cancel(device) {
    const job = Transfers.jobFor(device.rawName)
    if (job && !job.cancelling) {
      Transfers.cancel(job)
    }
  }

  function formatBytes(bytes) {
    if (bytes >= 1073741824) {
      return (bytes / 1073741824).toFixed(1) + " GB"
    }
    if (bytes >= 1048576) {
      return (bytes / 1048576).toFixed(1) + " MB"
    }
    if (bytes >= 1024) {
      return Math.round(bytes / 1024) + " KB"
    }
    return bytes + " B"
  }

  function refresh(device) {
  }

  function run(device, key) {
    if (key === "files") {
      if (!device.reachable) {
        return false
      }
      root.opening = device.phoneId
      root.failure = {
        phoneId: "",
        text: ""
      }
      root.mount(device)
      return true
    }
    if (key === "send") {
      Panels.open("explorer", Panels.targetScreen)
      return true
    }
    if (key !== "ring" || root.busy) {
      return false
    }
    root.ringing = device.phoneId
    root.failure = {
      phoneId: "",
      text: ""
    }
    ringProc.command = ["busctl", "--user", "call", "org.kde.kdeconnect", "/modules/kdeconnect/devices/" + device.phoneId + "/findmyphone", "org.kde.kdeconnect.device.findmyphone", "ring"]
    ringProc.running = true
    return true
  }

  function linksDir(device) {
    return device.name.replace(/\//g, "_")
  }

  function mount(device) {
    const queued = root.mountQueue.some(job => job.phoneId === device.phoneId)
    if (queued || (mountProc.running && mountProc.phoneId === device.phoneId)) {
      return
    }
    root.mountQueue = root.mountQueue.concat([
      {
        phoneId: device.phoneId,
        dir: root.linksDir(device)
      }
    ])
    root.mountNext()
  }

  function mountNext() {
    if (mountProc.running || root.mountQueue.length === 0) {
      return
    }
    const job = root.mountQueue[0]
    root.mountQueue = root.mountQueue.slice(1)
    mountProc.phoneId = job.phoneId
    mountProc.dir = job.dir
    mountProc.command = [Quickshell.shellDir + "/services/phone-mount.sh", job.phoneId, job.dir]
    mountProc.running = true
  }

  function share(device, path) {
    return root.drop(device, [path], "")
  }

  function drop(device, urls, imageName, imageData, linkTarget) {
    if (!device.reachable || shareProc.running || urls.length === 0) {
      return false
    }
    root.sharing = device.phoneId
    root.failure = {
      phoneId: "",
      text: ""
    }
    if (imageData) {
      imageFile.path = root.stash + "/drop-" + Date.now() + ".png"
      imageFile.setData(imageData)
    }
    const sent = imageData ? [imageFile.path] : linkTarget === "whatsapp" ? ["whatsapp://send?text=" + encodeURIComponent(urls.join("\n"))] : urls.map(url => /^https?:/i.test(url) ? url.replace(/ /g, "%20") : url)
    shareProc.command = [Quickshell.shellDir + "/services/phone-send.sh", device.phoneId, imageName].concat(sent)
    shareProc.running = true
    return true
  }

  FileView {
    id: imageFile

    blockWrites: true
    preload: false
  }

  Process {
    id: ringProc

    onExited: code => {
      if (code === 0) {
        root.rang = root.ringing
        rangTimer.restart()
      } else {
        root.failure = {
          phoneId: root.ringing,
          text: "Ring failed"
        }
      }
    }
  }

  Connections {
    target: ConnectedDevices

    function onPhonesChanged() {
      const failed = Object.assign({}, root.mountFailed)
      for (const phone of ConnectedDevices.phones) {
        if (!phone.reachable) {
          delete failed[phone.phoneId]
        } else if (!failed[phone.phoneId]) {
          root.mount(phone)
        }
      }
      root.mountFailed = failed
    }
  }

  Process {
    id: mountProc

    property string phoneId: ""
    property string dir: ""

    onExited: code => {
      const failed = Object.assign({}, root.mountFailed)
      if (code === 0) {
        delete failed[mountProc.phoneId]
      } else {
        failed[mountProc.phoneId] = true
      }
      root.mountFailed = failed
      if (root.opening === mountProc.phoneId) {
        root.opening = ""
        if (code === 0) {
          Panels.explorerReveal = Quickshell.env("HOME") + "/Phones/" + mountProc.dir + "/Internal"
          Panels.open("explorer", Panels.targetScreen)
        } else {
          root.failure = {
            phoneId: mountProc.phoneId,
            text: "Mount failed"
          }
        }
      }
      root.mountNext()
    }
  }

  Connections {
    target: Transfers

    function onFailed(job) {
      const phone = ConnectedDevices.phones.find(p => Transfers.matches(job, p.rawName))
      if (phone) {
        root.failure = {
          phoneId: phone.phoneId,
          text: "Transfer failed"
        }
      }
    }

    function onSucceeded(job, elapsedMs) {
      const phone = ConnectedDevices.phones.find(p => Transfers.matches(job, p.rawName))
      if (phone) {
        const verb = String(job.title || "").indexOf("Sending") === 0 ? "Sent" : "Received"
        root.successes = Object.assign({}, root.successes, {
          [phone.phoneId]: verb + " in " + root.formatDuration(elapsedMs)
        })
      }
    }

    function onJobsChanged() {
      const phone = ConnectedDevices.phones.find(p => p.phoneId === root.failure.phoneId)
      if (phone && Transfers.jobFor(phone.rawName)) {
        root.failure = {
          phoneId: "",
          text: ""
        }
      }
      const successes = Object.assign({}, root.successes)
      for (const busy of ConnectedDevices.phones.filter(p => successes[p.phoneId] && Transfers.jobFor(p.rawName))) {
        delete successes[busy.phoneId]
      }
      if (Object.keys(successes).length !== Object.keys(root.successes).length) {
        root.successes = successes
      }
    }
  }

  Process {
    id: shareProc

    stderr: SplitParser {
      onRead: line => console.warn("phone-send:", line)
    }
    onExited: code => {
      if (code !== 0) {
        console.warn("phone-send exited with code", code, JSON.stringify(shareProc.command))
        root.failure = {
          phoneId: root.sharing,
          text: "Send failed"
        }
      }
    }
  }

  Timer {
    id: rangTimer

    interval: 2500
    onTriggered: root.rang = ""
  }
}
