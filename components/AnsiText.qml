import QtQuick

Item {
  id: root

  readonly property var palette: ["#45475a", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#cba6f7", "#94e2d5", "#bac2de", "#585b70", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#cba6f7", "#94e2d5", "#a6adc8"]

  function hexChannel(value) {
    const text = value.toString(16)
    return text.length < 2 ? "0" + text : text
  }

  function rgbHex(r, g, b) {
    return "#" + root.hexChannel(r) + root.hexChannel(g) + root.hexChannel(b)
  }

  function parseHex(color) {
    return [parseInt(color.slice(1, 3), 16), parseInt(color.slice(3, 5), 16), parseInt(color.slice(5, 7), 16)]
  }

  function mixHex(from, to, amount) {
    const a = root.parseHex(from)
    const b = root.parseHex(to)
    return root.rgbHex(Math.round(a[0] + (b[0] - a[0]) * amount), Math.round(a[1] + (b[1] - a[1]) * amount), Math.round(a[2] + (b[2] - a[2]) * amount))
  }

  function paletteColor(index) {
    return root.palette[index]
  }

  function colorFor(index) {
    if (index < 16) {
      return root.paletteColor(index)
    }
    if (index < 232) {
      const value = index - 16
      const levels = [0, 95, 135, 175, 215, 255]
      return root.rgbHex(levels[Math.floor(value / 36)], levels[Math.floor(value / 6) % 6], levels[value % 6])
    }
    const gray = 8 + (index - 232) * 10
    return root.rgbHex(gray, gray, gray)
  }

  function reset(state) {
    state.fg = ""
    state.bold = false
    state.dim = false
    state.italic = false
    state.underline = false
  }

  function extended(params, start) {
    const mode = parseInt(params[start])
    if (mode === 5 && start + 1 < params.length) {
      return {
        color: root.colorFor(parseInt(params[start + 1])),
        next: start + 2
      }
    }
    if (mode === 2 && start + 3 < params.length) {
      return {
        color: root.rgbHex(parseInt(params[start + 1]), parseInt(params[start + 2]), parseInt(params[start + 3])),
        next: start + 4
      }
    }
    return {
      color: "",
      next: params.length
    }
  }

  function apply(state, params) {
    if (params.length === 0) {
      root.reset(state)
      return
    }
    let i = 0
    while (i < params.length) {
      const code = parseInt(params[i])
      if (isNaN(code) || code === 0) {
        root.reset(state)
      } else if (code === 1) {
        state.bold = true
      } else if (code === 2) {
        state.dim = true
      } else if (code === 3) {
        state.italic = true
      } else if (code === 4) {
        state.underline = true
      } else if (code === 22) {
        state.bold = false
        state.dim = false
      } else if (code === 23) {
        state.italic = false
      } else if (code === 24) {
        state.underline = false
      } else if (code >= 30 && code <= 37) {
        state.fg = root.paletteColor(code - 30)
      } else if (code >= 90 && code <= 97) {
        state.fg = root.paletteColor(code - 90 + 8)
      } else if (code === 39) {
        state.fg = ""
      } else if (code === 38) {
        const extension = root.extended(params, i + 1)
        if (extension.color.length > 0) {
          state.fg = extension.color
        }
        i = extension.next - 1
      } else if (code === 48) {
        const extension = root.extended(params, i + 1)
        i = extension.next - 1
      }
      i += 1
    }
  }

  function wrap(text, state) {
    if (text.length === 0) {
      return ""
    }
    let body = text
    if (state.bold) {
      body = "<b>" + body + "</b>"
    }
    if (state.italic) {
      body = "<i>" + body + "</i>"
    }
    if (state.underline) {
      body = "<u>" + body + "</u>"
    }
    let color = state.fg
    if (state.dim) {
      color = root.mixHex(color.length > 0 ? color : "#cdd6f4", "#1e1e2e", 0.45)
    }
    if (color.length > 0) {
      body = "<font color=\"" + color + "\">" + body + "</font>"
    }
    return body
  }

  function escapeMarkup(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  }

  function toRich(text) {
    const state = {
      fg: "",
      bold: false,
      dim: false,
      italic: false,
      underline: false
    }
    const length = text.length
    let out = ""
    let run = ""
    let i = 0
    function flush() {
      if (run.length === 0) {
        return
      }
      out += root.wrap(root.escapeMarkup(run), state)
      run = ""
    }
    while (i < length) {
      const c = text.charAt(i)
      if (c === "\u001b") {
        flush()
        const kind = text.charAt(i + 1)
        if (kind === "[") {
          let end = i + 2
          while (end < length) {
            const code = text.charCodeAt(end)
            if (code >= 0x40 && code <= 0x7e) {
              break
            }
            end += 1
          }
          if (text.charAt(end) === "m") {
            const body = text.slice(i + 2, end)
            root.apply(state, body.length === 0 ? [] : body.split(";"))
          }
          i = end + 1
        } else if (kind === "]") {
          let end = i + 2
          while (end < length) {
            const code = text.charCodeAt(end)
            if (code === 7) {
              end += 1
              break
            }
            if (code === 27 && text.charAt(end + 1) === "\\") {
              end += 2
              break
            }
            end += 1
          }
          i = end
        } else {
          i += 2
        }
        continue
      }
      if (c === "\n") {
        flush()
        out += "\n"
        i += 1
        continue
      }
      if (c === "\r") {
        i += 1
        continue
      }
      if (c === "\t") {
        run += "    "
        i += 1
        continue
      }
      run += c
      i += 1
    }
    flush()
    return "<pre style=\"white-space: pre-wrap; font-family: 'Noto Sans Mono';\">" + out + "</pre>"
  }
}
