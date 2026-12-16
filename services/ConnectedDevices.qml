pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
  id: root

  readonly property string aliasFile: "$HOME/.local/state/quickshell/device-aliases.json"
  readonly property var typeOrder: ["phone", "headphones", "mouse", "keyboard", "other"]
  readonly property var typeGlyphs: ({
      phone: "device-mobile",
      tablet: "device-mobile",
      headphones: "headphones",
      keyboard: "keyboard",
      mouse: "mouse",
      other: "devices"
    })

  property var aliases: ({})
  property var scanned: []

  readonly property bool panelOpen: Panels.panel === "devices"

  readonly property var bluetoothDevices: {
    const adapter = Bluetooth.defaultAdapter
    if (!adapter || !adapter.devices) {
      return []
    }
    return adapter.devices.values ? adapter.devices.values : adapter.devices
  }

  readonly property var devices: {
    const out = []
    for (let i = 0; i < root.bluetoothDevices.length; i++) {
      const device = root.bluetoothDevices[i]
      const type = root.bluetoothType(device.icon || "")
      if (!device.connected || type === "phone") {
        continue
      }
      out.push(root.makeDevice("bt:" + device.address, device.name || device.deviceName || device.address, type, device.batteryAvailable ? {
        pct: Math.round(device.battery * 100),
        level: "",
        charging: false
      } : null, {
        address: device.address
      }))
    }
    for (let i = 0; i < root.scanned.length; i++) {
      const record = root.scanned[i]
      if (record.extra.reachable !== false) {
        out.push(root.makeDevice(record.key, record.rawName, record.type, record.battery, record.extra))
      }
    }
    const shown = out.filter(d => !Drivers.hides(d, out))
    shown.sort((a, b) => {
      const byType = root.typeRank(a.type) - root.typeRank(b.type)
      return byType !== 0 ? byType : a.name.localeCompare(b.name)
    })
    return shown
  }

  readonly property var phones: root.scanned.filter(record => record.extra.phoneId).map(record => root.makeDevice(record.key, record.rawName, record.type, record.battery, record.extra)).sort((a, b) => a.phoneId.localeCompare(b.phoneId))

  readonly property bool lowBattery: root.devices.some(d => root.isLow(d.battery))

  function makeDevice(key, rawName, type, battery, extra) {
    const alias = root.aliases[key]
    const device = Object.assign({
      key: key,
      rawName: rawName,
      name: alias ? alias : root.tidyName(rawName),
      type: type,
      glyph: root.typeGlyphs[type] || root.typeGlyphs.other,
      battery: battery
    }, extra)
    const driver = battery ? null : Drivers.driverFor(device)
    if (driver && driver.battery) {
      device.battery = driver.battery(device)
    }
    return device
  }

  function tidyName(name) {
    return name.replace(/^Telink\s+/, "").replace(/\s+PID:[0-9A-Fa-f]+$/, "")
  }

  function bluetoothType(icon) {
    if (icon.indexOf("audio") === 0) {
      return "headphones"
    }
    if (icon.indexOf("keyboard") >= 0) {
      return "keyboard"
    }
    if (icon.indexOf("mouse") >= 0) {
      return "mouse"
    }
    if (icon.indexOf("phone") === 0) {
      return "phone"
    }
    return "other"
  }

  function typeRank(type) {
    const rank = root.typeOrder.indexOf(type === "tablet" ? "phone" : type)
    return rank < 0 ? root.typeOrder.length : rank
  }

  function isLow(battery) {
    if (!battery || battery.charging) {
      return false
    }
    if (battery.level !== "") {
      return battery.level === "Low" || battery.level === "Critical"
    }
    return battery.pct <= 20
  }

  function find(key) {
    for (let i = 0; i < root.devices.length; i++) {
      if (root.devices[i].key === key) {
        return root.devices[i]
      }
    }
    return null
  }

  function parseScan(text) {
    const out = []
    const lines = text.split("\n")
    for (let i = 0; i < lines.length; i++) {
      const f = lines[i].split("\t")
      if (f[0] === "input" && f.length >= 7) {
        const pct = parseInt(f[5])
        out.push({
          key: "input:" + f[2],
          rawName: f[2],
          type: f[3],
          battery: f[4] !== "" || pct >= 0 ? {
            pct: pct,
            level: f[4],
            charging: f[6] === "true"
          } : null,
          extra: {
            usbPath: f[1]
          }
        })
      } else if (f[0] === "phone" && f.length >= 8) {
        const charge = parseInt(f[4])
        out.push({
          key: "phone:" + f[1],
          rawName: f[2],
          type: f[3] === "tablet" ? "tablet" : "phone",
          battery: charge >= 0 ? {
            pct: charge,
            level: "",
            charging: f[5] === "true"
          } : null,
          extra: {
            phoneId: f[1],
            reachable: f[6] === "true",
            route: f[7]
          }
        })
      }
    }
    return out
  }

  function refresh() {
    if (!scanProc.running) {
      scanProc.running = true
    }
  }

  function setAlias(key, value) {
    const next = Object.assign({}, root.aliases)
    if (value && value.length > 0) {
      next[key] = value
    } else {
      delete next[key]
    }
    root.aliases = next
    const escaped = JSON.stringify(next).replace(/'/g, "'\\''")
    const file = root.aliasFile
    Quickshell.execDetached(["bash", "-lc", "mkdir -p \"$(dirname " + file + ")\"; printf '%s' '" + escaped + "' > \"" + file + ".$$\" && mv \"" + file + ".$$\" \"" + file + "\""])
  }

  onPanelOpenChanged: if (root.panelOpen) {
    root.refresh()
  }

  Timer {
    interval: root.panelOpen ? 3000 : 60000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.refresh()
      Drivers.refreshBatteries(root.devices)
    }
  }

  Process {
    id: scanProc

    command: [Quickshell.shellDir + "/services/devices-scan.sh"]
    stdout: StdioCollector {
      onStreamFinished: root.scanned = root.parseScan(text)
    }
  }

  Process {
    running: true
    command: ["bash", "-lc", "cat " + root.aliasFile + " 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          root.aliases = data ? data : {}
        } catch (e) {}
      }
    }
  }
}
