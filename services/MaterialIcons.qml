pragma Singleton
import QtQuick
import Quickshell
import "../assets/material-icons/mapping.js" as Mapping

Singleton {
  id: root

  readonly property string iconDir: Qt.resolvedUrl("../assets/material-icons/icons/")

  function own(map, key) {
    return Object.prototype.hasOwnProperty.call(map, key) ? map[key] : ""
  }

  function fileIcon(name) {
    const lower = name.toLowerCase()
    const byName = root.own(Mapping.files, lower)
    if (byName.length > 0) {
      return byName
    }
    let dot = lower.indexOf(".")
    while (dot >= 0) {
      const byExtension = root.own(Mapping.extensions, lower.slice(dot + 1))
      if (byExtension.length > 0) {
        return byExtension
      }
      dot = lower.indexOf(".", dot + 1)
    }
    return Mapping.fileIcon
  }

  function folderIcon(name) {
    const byName = root.own(Mapping.folders, name.toLowerCase())
    return byName.length > 0 ? byName : Mapping.folderIcon
  }

  function url(name, isDir) {
    return root.iconDir + (isDir ? root.folderIcon(name) : root.fileIcon(name)) + ".svg"
  }
}
