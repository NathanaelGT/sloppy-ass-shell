import QtQuick

QtObject {
  id: root

  signal dropped(var record)

  readonly property int capacity: 64

  property string pinnedPath: ""
  property var records: new Map()
  property int hits: 0
  property int misses: 0

  function parentOf(path) {
    const cut = path.lastIndexOf("/")
    return cut <= 0 ? "/" : path.slice(0, cut)
  }

  function contentMtime(entry) {
    return entry.contentMtime === undefined ? entry.mtime : entry.contentMtime
  }

  function contentSize(entry) {
    return entry.contentSize === undefined ? entry.size : entry.contentSize
  }

  function drop(path) {
    const record = root.records.get(path)
    if (record) {
      root.records.delete(path)
      root.dropped(record)
    }
  }

  function get(path, entry) {
    const record = root.records.get(path)
    if (!record || record.mtime !== root.contentMtime(entry) || record.size !== root.contentSize(entry)) {
      root.drop(path)
      root.misses += 1
      return null
    }
    root.records.delete(path)
    root.records.set(path, record)
    root.hits += 1
    return record
  }

  function peek(path, entry) {
    const record = root.records.get(path)
    return record && record.mtime === root.contentMtime(entry) && record.size === root.contentSize(entry) ? record : null
  }

  function put(path, entry, record) {
    record.mtime = root.contentMtime(entry)
    record.size = root.contentSize(entry)
    root.drop(path)
    root.records.set(path, record)
    while (root.records.size > root.capacity) {
      root.drop(root.paths().find(path => path !== root.pinnedPath))
    }
  }

  function purgeExcept(dir) {
    const stale = []
    root.records.forEach((record, path) => {
      if (root.parentOf(path) !== dir) {
        stale.push(path)
      }
    })
    for (let i = 0; i < stale.length; i++) {
      root.drop(stale[i])
    }
  }

  function clear() {
    root.records.forEach(record => root.dropped(record))
    root.records.clear()
  }

  function paths() {
    return Array.from(root.records.keys())
  }
}
