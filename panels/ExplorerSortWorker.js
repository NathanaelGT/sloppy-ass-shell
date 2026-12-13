function mergeSort(order, count, less) {
  let source = order
  let target = new Array(count)
  for (let width = 1; width < count; width *= 2) {
    for (let start = 0; start < count; start += width * 2) {
      const middle = Math.min(start + width, count)
      const end = Math.min(start + width * 2, count)
      let left = start
      let right = middle
      let out = start
      while (left < middle && right < end) {
        if (less(source[right], source[left])) {
          target[out] = source[right]
          right += 1
        } else {
          target[out] = source[left]
          left += 1
        }
        out += 1
      }
      while (left < middle) {
        target[out] = source[left]
        left += 1
        out += 1
      }
      while (right < end) {
        target[out] = source[right]
        right += 1
        out += 1
      }
    }
    const swap = source
    source = target
    target = swap
  }
  return source
}

function joinChunks(chunks) {
  const out = []
  for (let c = 0; c < chunks.length; c++) {
    const lines = chunks[c].split("\n")
    for (let i = 0; i < lines.length; i++) {
      out.push(lines[i])
    }
  }
  return out
}

function sortOrder(field, reverse, count, keysChunks, namesChunks, valuesChunks) {
  const keys = joinChunks(keysChunks)
  const names = joinChunks(namesChunks)
  const order = new Array(count)
  for (let i = 0; i < count; i++) {
    order[i] = i
  }
  const desc = (field === "size" || field === "mtime") !== reverse
  let numeric = null
  let ranks = null
  if (field === "mtime" || field === "size") {
    const raw = joinChunks(valuesChunks)
    numeric = new Array(count)
    for (let i = 0; i < count; i++) {
      numeric[i] = Number(raw[i])
    }
  } else if (field === "ext") {
    const raw = joinChunks(valuesChunks)
    const rankOf = new Map()
    const unique = []
    for (let i = 0; i < count; i++) {
      if (!rankOf.has(raw[i])) {
        rankOf.set(raw[i], 0)
        unique.push(raw[i])
      }
    }
    unique.sort()
    for (let i = 0; i < unique.length; i++) {
      rankOf.set(unique[i], i)
    }
    ranks = new Array(count)
    for (let i = 0; i < count; i++) {
      ranks[i] = rankOf.get(raw[i])
    }
  }
  const less = function (ia, ib) {
    const keyA = keys[ia]
    const keyB = keys[ib]
    const dirA = keyA.charCodeAt(0) === 48
    const dirB = keyB.charCodeAt(0) === 48
    if (dirA !== dirB) {
      return dirA
    }
    let result = 0
    if (field === "mtime" || field === "size") {
      result = numeric[ia] - numeric[ib]
    } else if (field === "ext") {
      result = ranks[ia] - ranks[ib]
    } else {
      result = keyA < keyB ? -1 : keyA > keyB ? 1 : 0
    }
    if (desc) {
      result = -result
    }
    if (result !== 0) {
      return result < 0
    }
    if (keyA !== keyB) {
      return keyA < keyB
    }
    return names[ia] < names[ib]
  }
  return mergeSort(order, count, less)
}

function encodeOrder(order, count) {
  const width = ("" + (count - 1)).length
  const zeros = "0000000000"
  const parts = new Array(count)
  for (let i = 0; i < count; i++) {
    const text = "" + order[i]
    parts[i] = zeros.slice(0, width - text.length) + text
  }
  return {
    order: parts.join(""),
    width: width
  }
}

WorkerScript.onMessage = function (message) {
  const entries = message.entries
  const count = entries.count
  if (count <= 0) {
    WorkerScript.sendMessage({
      id: message.id,
      order: "",
      width: 1
    })
    return
  }
  const order = sortOrder(message.field, message.reverse, count, entries.keys, entries.names, entries.values)
  const encoded = encodeOrder(order, count)
  WorkerScript.sendMessage({
    id: message.id,
    order: encoded.order,
    width: encoded.width
  })
}
