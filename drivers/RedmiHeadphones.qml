pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property var modes: [
    {
      key: "off",
      label: "Off"
    },
    {
      key: "anc",
      label: "ANC"
    },
    {
      key: "transparency",
      label: "Transparency"
    }
  ]
  readonly property int channel: 6
  readonly property int freshMs: 5000

  property string address: ""
  property int mode: -1
  property double readAt: 0
  property int pendingMode: -1
  property string requestOpcode: ""
  property var received: []
  property string error: ""
  property int parkedMode: -1
  property string parkStep: ""
  readonly property bool busy: linkProc.running

  function matches(device) {
    return !!device.address && device.rawName.toUpperCase().indexOf("REDMI") >= 0
  }

  function adopt(device) {
    if (root.address !== device.address) {
      root.address = device.address
      root.mode = -1
      root.readAt = 0
      root.error = ""
    }
  }

  function actions(device) {
    return root.modes.map((m, i) => ({
          key: m.key,
          label: m.label,
          glyph: "",
          active: root.address === device.address && root.mode === i,
          busy: root.busy && root.pendingMode === i
        }))
  }

  function status(device) {
    return root.address === device.address ? root.error : ""
  }

  function refresh(device) {
    root.adopt(device)
    if (root.mode >= 0 && Date.now() - root.readAt < root.freshMs) {
      return
    }
    root.request(device, "09", ["ff", "ff", "ff", "ff"], -1)
  }

  function run(device, key) {
    const index = root.modes.findIndex(m => m.key === key)
    if (index < 0) {
      return false
    }
    root.adopt(device)
    return root.request(device, "08", ["02", "04", root.hex(index)], index)
  }

  function park(device) {
    root.adopt(device)
    root.parkStep = "read"
    root.parkNext()
  }

  function unpark(device) {
    root.adopt(device)
    root.parkStep = "restore"
    root.parkNext()
  }

  function parkNext() {
    if (root.busy) {
      return
    }
    const device = {
      address: root.address
    }
    if (root.parkStep === "read") {
      root.request(device, "09", ["ff", "ff", "ff", "ff"], -1)
    } else if (root.parkStep === "off") {
      root.request(device, "08", ["02", "04", "00"], 0)
    } else if (root.parkStep === "restore" && root.parkedMode >= 0) {
      root.request(device, "08", ["02", "04", root.hex(root.parkedMode)], root.parkedMode)
    } else {
      root.parkStep = ""
      return
    }
    linkProc.parkStep = root.parkStep
  }

  function parkDone(ok) {
    const step = linkProc.parkStep
    const parking = step === "read" && ok && root.mode > 0
    linkProc.parkStep = ""
    if (parking) {
      root.parkedMode = root.mode
    } else if (step === "restore" && ok) {
      root.parkedMode = -1
    }
    if (step !== "" && root.parkStep === step) {
      root.parkStep = parking ? "off" : ""
    }
    Qt.callLater(root.parkNext)
  }

  function hex(value) {
    return (value < 16 ? "0" : "") + value.toString(16)
  }

  function sockaddr(address) {
    const mac = address.toLowerCase().split(":").reverse().join("")
    return "x" + mac + root.hex(root.channel) + "00"
  }

  function request(device, opcode, args, pending) {
    if (root.busy) {
      return false
    }
    const frame = ["fe", "dc", "ba", "c4", opcode, "00", root.hex(args.length + 1), "00"].concat(args, ["ef"])
    root.requestOpcode = opcode
    root.pendingMode = pending
    root.received = []
    root.error = ""
    linkProc.command = ["bash", "-c", "exec > >(stdbuf -o0 od -An -v -tx1 -w1); exec socat -t2 -T5 - \"SOCKET-CONNECT:31:3:$2,shut-none,connect-timeout=5,retry=20,interval=0.25\" < <(printf '%b' \"$1\")", "_", frame.map(b => "\\x" + b).join(""), root.sockaddr(device.address)]
    linkProc.running = true
    return true
  }

  function replyFrom(bytes) {
    for (let i = 0; i + 7 <= bytes.length; i++) {
      if (bytes[i] !== "fe" || bytes[i + 1] !== "dc" || bytes[i + 2] !== "ba" || bytes[i + 3] !== "04" || bytes[i + 4] !== root.requestOpcode) {
        continue
      }
      const length = parseInt(bytes[i + 5] + bytes[i + 6], 16)
      const rest = bytes.slice(i + 7)
      return rest.length > length ? rest.slice(2, length) : null
    }
    return null
  }

  function modeFrom(reply) {
    let i = 0
    while (i + 2 < reply.length) {
      if (reply[i + 1] === "09") {
        return parseInt(reply[i + 2], 16)
      }
      i += parseInt(reply[i], 16) + 1
    }
    return -1
  }

  function accept(reply) {
    if (root.requestOpcode === "08") {
      root.mode = root.pendingMode
      root.readAt = Date.now()
    } else {
      const mode = root.modeFrom(reply)
      if (mode < 0 || mode >= root.modes.length) {
        root.error = "Unknown mode"
      } else {
        root.mode = mode
        root.readAt = Date.now()
      }
    }
    root.requestOpcode = ""
    linkProc.running = false
  }

  Process {
    id: linkProc

    property string parkStep: ""

    stdout: SplitParser {
      onRead: line => {
        const byte = line.trim()
        if (byte.length !== 2 || root.requestOpcode === "") {
          return
        }
        root.received.push(byte)
        const reply = root.replyFrom(root.received)
        if (reply) {
          root.accept(reply)
        }
      }
    }

    onExited: {
      const ok = root.requestOpcode === "" && root.error === ""
      if (root.requestOpcode !== "") {
        root.requestOpcode = ""
        root.error = "No reply"
      }
      root.pendingMode = -1
      root.parkDone(ok)
    }
  }
}
