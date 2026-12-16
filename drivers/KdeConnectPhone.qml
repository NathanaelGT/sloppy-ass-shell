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

  function detail(device) {
    return shareProc.running && root.sharing === device.phoneId ? "Sending…" : (device.route || "")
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
    const sent = imageData ? [imageFile.path] : linkTarget === "whatsapp" ? ["whatsapp://send?text=" + encodeURIComponent(urls.join("\n"))] : urls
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

  Process {
    id: shareProc

    onExited: code => {
      if (code !== 0) {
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
