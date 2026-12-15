pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property string stateFile: "$HOME/.local/state/quickshell/sades-mouse.json"
  readonly property var rates: [
    {
      hz: 125,
      interval: 8
    },
    {
      hz: 500,
      interval: 2
    },
    {
      hz: 1000,
      interval: 1
    }
  ]
  readonly property string helper: Quickshell.shellDir + "/tools/hid-feature/hid-feature.mjs"
  readonly property int replyLagMs: 6000

  property var stages: [3, 7, 15, 31, 49, 79]
  property int stage: -1
  property int interval: 0
  property var pending: null
  property string pendingKey: ""
  property string error: ""
  property int batteryPct: -1
  property bool wired: false
  property string statusPath: ""
  property double writtenAt: 0
  readonly property bool busy: writeProc.running || statusProc.running

  function matches(device) {
    return !!device.usbPath && /SADES/i.test(device.rawName)
  }

  function isDongle(device) {
    return /2\.4G/i.test(device.rawName)
  }

  function hides(device, devices) {
    return root.isDongle(device) && devices.some(d => root.matches(d) && !root.isDongle(d))
  }

  function dpiOf(code) {
    return code < 100 ? (code + 1) * 100 : (code - 49) * 200
  }

  function codeOf(dpi) {
    if (dpi <= 10000) {
      return Math.max(0, Math.round(dpi / 100) - 1)
    }
    return Math.min(179, Math.round(dpi / 200) + 49)
  }

  function actions(device) {
    const rateActions = root.rates.map(r => ({
          key: "rate:" + r.interval,
          group: "Polling",
          label: r.hz + " Hz",
          glyph: "",
          active: root.interval === r.interval,
          busy: root.pendingKey === "rate:" + r.interval
        }))
    const stageActions = root.stages.map((code, i) => ({
          key: "stage:" + i,
          group: "DPI",
          label: String(root.dpiOf(code)),
          editValue: String(root.dpiOf(code)),
          glyph: "",
          active: root.stage === i,
          busy: root.pendingKey === "stage:" + i
        }))
    return rateActions.concat(stageActions)
  }

  function status(device) {
    return root.error
  }

  function battery(device) {
    if (device.usbPath !== root.statusPath) {
      return null
    }
    if (root.wired) {
      return {
        pct: -1,
        level: "Charging",
        charging: true
      }
    }
    return root.batteryPct >= 0 ? {
      pct: root.batteryPct,
      level: "",
      charging: false
    } : null
  }

  function refresh(device) {
    if (root.busy) {
      return
    }
    root.statusPath = device.usbPath
    statusProc.command = ["bun", root.helper, device.usbPath + "/input1", "read", root.frame(["89"])]
    statusProc.running = true
  }

  function run(device, key) {
    const parts = key.split(":")
    const value = parseInt(parts[1])
    if (parts[0] === "rate" && root.rates.some(r => r.interval === value)) {
      return root.write(device, key, root.stages, root.stage, value)
    }
    if (parts[0] === "stage" && value >= 0 && value < root.stages.length) {
      return root.write(device, key, root.stages, value, root.interval)
    }
    return false
  }

  function edit(device, key, text) {
    const parts = key.split(":")
    const index = parseInt(parts[1])
    const dpi = parseInt(text)
    if (parts[0] !== "stage" || !(index >= 0 && index < root.stages.length) || isNaN(dpi)) {
      return false
    }
    const next = root.stages.slice()
    next[index] = root.codeOf(dpi)
    return root.write(device, key, next, root.stage, root.interval)
  }

  function hex(value) {
    return (value < 16 ? "0" : "") + value.toString(16)
  }

  function frame(bytes) {
    const padded = ["07"].concat(bytes)
    while (padded.length < 8) {
      padded.push("00")
    }
    return padded.join("")
  }

  function write(device, key, stages, stage, interval) {
    if (root.busy) {
      return false
    }
    if (stage < 0 || interval <= 0) {
      root.error = "Mouse not linked"
      root.refresh(device)
      return false
    }
    root.pending = {
      stages: stages,
      stage: stage,
      interval: interval
    }
    root.pendingKey = key
    root.error = ""
    const frames = [["f5"], ["02", root.hex(stage), root.hex(stage)], ["04"].concat(stages.map(root.hex)), ["01", root.hex(interval)], ["fa"]]
    writeProc.command = ["bun", root.helper, device.usbPath + "/input1", "write"].concat(frames.map(root.frame))
    writeProc.running = true
    return true
  }

  function accept(reply) {
    const bytes = reply.match(/../g).map(b => parseInt(b, 16))
    root.wired = bytes[3] === 2
    root.batteryPct = root.wired || bytes[2] === 0 ? -1 : bytes[2]
    if (!root.wired && root.batteryPct < 0) {
      return
    }
    if (Date.now() - root.writtenAt > root.replyLagMs) {
      root.interval = bytes[4]
      root.stage = bytes[5]
    }
  }

  function save() {
    const escaped = JSON.stringify({
      stages: root.stages
    })
    const file = root.stateFile
    Quickshell.execDetached(["bash", "-lc", "mkdir -p \"$(dirname " + file + ")\"; printf '%s' '" + escaped + "' > \"" + file + ".$$\" && mv \"" + file + ".$$\" \"" + file + "\""])
  }

  Process {
    id: writeProc

    onExited: code => {
      if (code === 0 || code === 4 && root.wired) {
        root.stages = root.pending.stages
        root.stage = root.pending.stage
        root.interval = root.pending.interval
        root.writtenAt = Date.now()
        root.save()
      } else {
        root.error = code === 3 ? "Mouse not found" : "Write failed"
      }
      root.pending = null
      root.pendingKey = ""
    }
  }

  Process {
    id: statusProc

    stdout: SplitParser {
      onRead: line => {
        const reply = line.trim()
        if (/^0789[0-9a-f]{12}$/.test(reply)) {
          root.accept(reply)
        }
      }
    }
  }

  Process {
    running: true
    command: ["bash", "-lc", "cat " + root.stateFile + " 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          if (Array.isArray(data.stages) && data.stages.length === root.stages.length) {
            root.stages = data.stages
          }
        } catch (e) {}
      }
    }
  }
}
