import QtQuick
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "devices"

  property var rowKeys: []
  property var activeEditor: null
  property string dropKey: ""
  property string dropZone: ""
  property bool dropLink: false
  property var seen: ({})
  property real clock: Date.now()
  readonly property int seenShowMs: 60000
  readonly property bool seenCounting: Object.values(root.seen).some(entry => root.clock - entry.at < root.seenShowMs)
  readonly property bool dropActive: Panels.deviceDrag || dropArea.containsDrag

  cancelItem: root.activeEditor
  dragActive: root.dropActive

  function syncRowKeys() {
    const keys = ConnectedDevices.devices.map(d => d.key)
    if (keys.join("\n") !== root.rowKeys.join("\n")) {
      root.rowKeys = keys
    }
  }

  function markSeen(key, text) {
    const seen = root.seen[key]
    if (seen && seen.text === text) {
      return
    }
    const next = Object.assign({}, root.seen)
    delete next[key]
    if (text !== "" && root.open) {
      next[key] = {
        text: text,
        at: Date.now()
      }
      root.clock = Date.now()
    }
    root.seen = next
  }

  function shownText(key, text) {
    const seen = root.seen[key]
    return seen && seen.text === text && root.clock - seen.at >= root.seenShowMs ? "" : text
  }

  function batteryGlyph(battery) {
    if (battery.charging) {
      return "battery-charging"
    }
    if (battery.level !== "") {
      return ({
          Full: "battery-4",
          High: "battery-3",
          Normal: "battery-2",
          Low: "battery-1"
        })[battery.level] || "battery"
    }
    if (battery.pct >= 80) {
      return "battery-4"
    }
    if (battery.pct >= 55) {
      return "battery-3"
    }
    if (battery.pct >= 30) {
      return "battery-2"
    }
    if (battery.pct >= 10) {
      return "battery-1"
    }
    return "battery"
  }

  function batteryText(battery) {
    return battery.level !== "" ? battery.level : battery.pct + "%"
  }

  function runAction(key, actionKey) {
    const device = ConnectedDevices.find(key)
    const driver = Drivers.driverFor(device)
    return driver ? driver.run(device, actionKey) : false
  }

  function editAction(key, actionKey, value) {
    const device = ConnectedDevices.find(key)
    const driver = Drivers.driverFor(device)
    return driver ? driver.edit(device, actionKey, value) : false
  }

  function actionGroups(actions) {
    const groups = []
    for (let i = 0; i < actions.length; i++) {
      const label = actions[i].group || ""
      const last = groups[groups.length - 1]
      if (last && last.label === label) {
        last.actions.push(actions[i])
      } else {
        groups.push({
          label: label,
          actions: [actions[i]]
        })
      }
    }
    return groups
  }

  function droppable(key) {
    const device = ConnectedDevices.find(key)
    const driver = Drivers.driverFor(device)
    return !!driver && !!driver.drop
  }

  function dropCardAt(x, y) {
    for (let i = 0; i < cardRepeater.count; i++) {
      const card = cardRepeater.itemAt(i)
      if (card && card.contains(dropArea.mapToItem(card, x, y)) && root.droppable(card.modelData)) {
        return card
      }
    }
    return null
  }

  function isLinkDrag(drag) {
    return !root.isImage(drag) && drag.urls.length > 0 && drag.urls.every(url => /^https?:/i.test(String(url)))
  }

  function linkTargets(key) {
    const driver = Drivers.driverFor(ConnectedDevices.find(key))
    return root.dropLink && driver && driver.linkTargets ? driver.linkTargets : []
  }

  function dropZoneAt(card, x, y) {
    const targets = card ? root.linkTargets(card.modelData) : []
    if (targets.length === 0) {
      return ""
    }
    const slot = Math.floor(dropArea.mapToItem(card, x, y).x / card.width * targets.length)
    return targets[Math.max(0, Math.min(targets.length - 1, slot))].key
  }

  function trackDrag(x, y) {
    const card = root.dropCardAt(x, y)
    root.dropKey = card ? card.modelData : ""
    root.dropZone = root.dropZoneAt(card, x, y)
  }

  function endDrag() {
    root.dropKey = ""
    root.dropZone = ""
    root.dropLink = false
  }

  function isImage(drop) {
    return drop.formats.some(f => f.indexOf("image/") === 0)
  }

  function mozString(drop, format) {
    return drop.formats.indexOf(format) >= 0 ? String(drop.getDataAsString(format)).replace(/\u0000/g, "") : ""
  }

  function isInline(url) {
    return !/^(https?|file):/i.test(url)
  }

  function imageName(drop, url) {
    if (!root.isImage(drop)) {
      return ""
    }
    const base = url.replace(/[?#].*$/, "").replace(/\/+$/, "")
    const name = root.mozString(drop, "application/x-moz-file-promise-dest-filename") || decodeURIComponent(base.slice(base.lastIndexOf("/") + 1)) || "image"
    return root.isInline(url) ? name.replace(/\.[^.]*$/, "") + ".png" : name
  }

  function inlineImage(drop, url) {
    const pixels = root.isImage(drop) && root.isInline(url) ? drop.getDataAsArrayBuffer("image/png") : null
    return pixels && pixels.byteLength > 0 ? pixels : null
  }

  function dropUrls(drop) {
    const imageUrl = root.isImage(drop) ? root.mozString(drop, "application/x-moz-file-promise-url") : ""
    return imageUrl ? [imageUrl] : drop.urls.map(String)
  }

  function dropOn(key, urls, imageName, imageData, linkTarget) {
    const device = ConnectedDevices.find(key)
    const driver = Drivers.driverFor(device)
    return !!driver && !!driver.drop && driver.drop(device, urls, imageName, imageData, linkTarget)
  }

  function testDevicesState() {
    return {
      rows: ConnectedDevices.devices.map(d => {
        const driver = Drivers.driverFor(d)
        return {
          key: d.key,
          name: d.name,
          type: d.type,
          battery: d.battery,
          actions: driver ? driver.actions(d) : [],
          status: driver ? driver.status(d) : "",
          shownStatus: root.shownText(d.key, driver ? driver.status(d) : ""),
          notice: driver && driver.notice ? root.shownText(d.key + "\nnotice", driver.notice(d)) : "",
          detail: driver && driver.detail ? driver.detail(d) : "",
          transfer: driver && driver.transfer ? driver.transfer(d) : null
        }
      }),
      lowBattery: ConnectedDevices.lowBattery,
      editing: root.activeEditor !== null,
      dropActive: root.dropActive,
      dropKey: root.dropKey,
      dropZone: root.dropZone
    }
  }

  Component.onCompleted: root.syncRowKeys()
  onOpenChanged: if (root.open) {
    Drivers.refreshAll(ConnectedDevices.devices)
  }
  onCancelRequested: if (root.activeEditor) {
    root.activeEditor.cancel()
  }
  onActiveEditorChanged: if (!root.activeEditor) {
    root.focusKeyCatcher()
  }

  Connections {
    target: ConnectedDevices

    function onDevicesChanged() {
      root.syncRowKeys()
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.seenCounting
    onTriggered: root.clock = Date.now()
  }

  overlayData: DropArea {
    id: dropArea

    anchors.fill: parent
    onEntered: drag => {
      drag.accepted = drag.hasUrls
      root.dropLink = drag.hasUrls && root.isLinkDrag(drag)
      root.trackDrag(drag.x, drag.y)
    }
    onPositionChanged: drag => root.trackDrag(drag.x, drag.y)
    onExited: root.endDrag()
    onDropped: drop => {
      const card = root.dropCardAt(drop.x, drop.y)
      const key = card ? card.modelData : ""
      const zone = root.dropZoneAt(card, drop.x, drop.y)
      const urls = root.dropUrls(drop)
      root.endDrag()
      Panels.deviceDrag = false
      if (key.length > 0 && urls.length > 0 && root.dropOn(key, urls, root.imageName(drop, urls[0]), root.inlineImage(drop, urls[0]), zone)) {
        drop.accept(Qt.CopyAction)
      }
    }
  }

  PanelHeader {
    title: "Devices"
  }

  PlaceholderCard {
    shown: root.rowKeys.length === 0
    icon: "devices"
    text: "No devices connected"
  }

  Column {
    width: parent.width
    spacing: Math.round(6 * Theme.scale)

    Repeater {
      id: cardRepeater

      model: root.rowKeys

      delegate: Rectangle {
        id: entry

        required property string modelData

        readonly property var device: ConnectedDevices.find(entry.modelData)
        readonly property var driver: Drivers.driverFor(entry.device)
        readonly property var actions: entry.driver && entry.device ? entry.driver.actions(entry.device) : []
        readonly property var groups: root.actionGroups(entry.actions)
        readonly property string status: entry.driver && entry.device ? entry.driver.status(entry.device) : ""
        readonly property string detail: entry.driver && entry.device && entry.driver.detail ? entry.driver.detail(entry.device) : ""
        readonly property var transfer: entry.driver && entry.device && entry.driver.transfer ? entry.driver.transfer(entry.device) : null
        readonly property string error: root.shownText(entry.modelData, entry.status)
        readonly property bool errorOnScreen: root.open && entry.status !== ""
        readonly property string notice: entry.driver && entry.device && entry.driver.notice ? entry.driver.notice(entry.device) : ""
        readonly property string noticeKey: entry.modelData + "\nnotice"
        readonly property string shownNotice: entry.transfer === null ? root.shownText(entry.noticeKey, entry.notice) : ""
        readonly property bool noticeOnScreen: root.open && entry.notice !== ""
        readonly property var battery: entry.device ? entry.device.battery : null
        readonly property bool low: ConnectedDevices.isLow(entry.battery)
        readonly property int headerHeight: Math.round(50 * Theme.scale)
        readonly property int chipHeight: Math.round(26 * Theme.scale)
        readonly property int chipGap: Math.round(6 * Theme.scale)
        readonly property int actionHeight: entry.groups.length > 0 ? entry.groups.length * (entry.chipHeight + entry.chipGap) + Math.round(4 * Theme.scale) : 0
        readonly property bool dropTarget: root.dropActive && root.droppable(entry.modelData)
        readonly property bool dropHover: root.dropKey === entry.modelData
        readonly property var dropZones: root.linkTargets(entry.modelData)

        Component.onCompleted: {
          if (root.open && entry.driver && entry.device) {
            entry.driver.refresh(entry.device)
          }
          root.markSeen(entry.modelData, entry.status)
          root.markSeen(entry.noticeKey, entry.notice)
        }
        onStatusChanged: root.markSeen(entry.modelData, entry.status)
        onErrorOnScreenChanged: if (entry.errorOnScreen) {
          root.markSeen(entry.modelData, entry.status)
        }
        onNoticeChanged: root.markSeen(entry.noticeKey, entry.notice)
        onNoticeOnScreenChanged: if (entry.noticeOnScreen) {
          root.markSeen(entry.noticeKey, entry.notice)
        }

        width: parent.width
        height: entry.headerHeight + entry.actionHeight
        radius: Theme.rowRadius
        color: entry.dropHover ? Qt.tint(Theme.surface, Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)) : Theme.surface
        border.width: entry.dropTarget ? Math.round(2 * Theme.scale) : 0
        border.color: Theme.primary
        antialiasing: true

        Icon {
          id: typeIcon

          anchors.left: parent.left
          anchors.leftMargin: Math.round(14 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)
          name: entry.device ? entry.device.glyph : "devices"
          color: Theme.primary
          font.pixelSize: Theme.iconSizeLarge
        }

        Column {
          id: headerText

          anchors.left: typeIcon.right
          anchors.leftMargin: Math.round(12 * Theme.scale)
          anchors.right: batteryRow.left
          anchors.rightMargin: Math.round(10 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)

          EditableLabel {
            id: nameEditor

            width: parent.width
            text: entry.device ? entry.device.name : ""
            bold: true
            onEdited: value => ConnectedDevices.setAlias(entry.modelData, value)
            onEditingChanged: {
              if (editing) {
                root.activeEditor = nameEditor
              } else if (root.activeEditor === nameEditor) {
                root.activeEditor = null
              }
            }
            Component.onDestruction: if (root.activeEditor === nameEditor) {
              root.activeEditor = null
            }
          }

          Item {
            width: parent.width
            height: detailText.implicitHeight
            visible: entry.error !== "" || entry.detail !== "" || entry.transfer !== null || entry.shownNotice !== ""

            Text {
              id: detailText

              width: entry.transfer || entry.shownNotice !== "" ? Math.min(implicitWidth, parent.width) : parent.width
              text: entry.error !== "" ? entry.error : entry.detail
              color: entry.error !== "" ? Theme.red : Theme.subtext
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              elide: Text.ElideRight
            }

            Icon {
              id: transferIcon

              anchors.left: detailText.right
              anchors.leftMargin: Math.round(8 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              visible: entry.transfer !== null || entry.shownNotice !== ""
              name: entry.transfer ? entry.transfer.glyph : "check"
              color: entry.transfer ? Theme.subtext : Theme.green
              font.pixelSize: Math.round(10 * Theme.scale)
            }

            Text {
              anchors.left: transferIcon.right
              anchors.leftMargin: Math.round(3 * Theme.scale)
              anchors.right: cancelButton.left
              anchors.rightMargin: Math.round(4 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              visible: entry.transfer !== null || entry.shownNotice !== ""
              text: entry.transfer ? entry.transfer.text : entry.shownNotice
              color: entry.transfer ? Theme.subtext : Theme.green
              font.family: Theme.fontFamily
              font.pixelSize: Math.round(8 * Theme.scale)
              elide: Text.ElideRight
            }

            IconButton {
              id: cancelButton

              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              visible: entry.transfer !== null && !!entry.driver.cancel
              size: parent.height
              glyphSize: Math.round(10 * Theme.scale)
              name: "x"
              onClicked: entry.driver.cancel(entry.device)
            }
          }
        }

        Rectangle {
          anchors.left: parent.left
          anchors.leftMargin: Math.round(14 * Theme.scale)
          anchors.right: parent.right
          anchors.rightMargin: Math.round(14 * Theme.scale)
          y: Math.round((headerText.y + headerText.height + entry.headerHeight - height) / 2)
          height: Math.round(2 * Theme.scale)
          radius: height / 2
          visible: entry.transfer !== null
          color: Theme.surfaceHigher

          Rectangle {
            width: Math.round(parent.width * Math.min(1, entry.transfer ? entry.transfer.progress : 0))
            height: parent.height
            radius: parent.radius
            color: Theme.primary
          }
        }

        Row {
          id: batteryRow

          anchors.right: parent.right
          anchors.rightMargin: Math.round(14 * Theme.scale)
          y: Math.round((entry.headerHeight - height) / 2)
          spacing: Math.round(4 * Theme.scale)
          visible: entry.battery !== null

          Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: entry.battery ? root.batteryGlyph(entry.battery) : ""
            color: entry.low ? Theme.red : Theme.subtext
            font.pixelSize: Theme.iconSize
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: entry.battery ? root.batteryText(entry.battery) : ""
            color: entry.low ? Theme.red : Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
          }
        }

        Column {
          anchors.left: parent.left
          anchors.leftMargin: Math.round(10 * Theme.scale)
          anchors.right: parent.right
          anchors.rightMargin: Math.round(10 * Theme.scale)
          y: entry.headerHeight
          spacing: entry.chipGap

          Repeater {
            model: entry.groups

            delegate: Item {
              id: group

              required property var modelData

              width: parent.width
              height: entry.chipHeight

              Text {
                id: groupLabel

                visible: group.modelData.label !== ""
                width: visible ? Math.round(52 * Theme.scale) : 0
                anchors.verticalCenter: parent.verticalCenter
                text: group.modelData.label
                color: Theme.subtext
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
              }

              Row {
                anchors.left: groupLabel.right
                anchors.right: parent.right
                height: parent.height
                spacing: entry.chipGap

                Repeater {
                  model: group.modelData.actions

                  delegate: Rectangle {
                    id: chip

                    required property var modelData

                    readonly property bool anyBusy: entry.driver ? entry.driver.busy : false
                    readonly property bool editable: chip.modelData.editValue !== undefined

                    width: (parent.width - parent.spacing * (group.modelData.actions.length - 1)) / group.modelData.actions.length
                    height: parent.height
                    radius: height / 2
                    color: chip.modelData.active ? Theme.primary : chipMouse.containsMouse && !chip.anyBusy ? Theme.surfaceHigher : Theme.surfaceHigh
                    antialiasing: true

                    Behavior on color {
                      ColorAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                      }
                    }

                    Row {
                      anchors.centerIn: parent
                      visible: !chipEditor.editing
                      spacing: Math.round(6 * Theme.scale)

                      Spinner {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: chip.modelData.busy
                        running: visible
                        color: chip.modelData.active ? Theme.onAccent : Theme.text
                      }

                      Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !chip.modelData.busy && chip.modelData.glyph !== ""
                        name: chip.modelData.glyph
                        color: chip.modelData.active ? Theme.onAccent : Theme.text
                        font.pixelSize: Theme.iconSize
                      }

                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData.label
                        color: chip.modelData.active ? Theme.onAccent : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: chip.modelData.active
                      }
                    }

                    MouseArea {
                      id: chipMouse

                      anchors.fill: parent
                      enabled: !chipEditor.editing
                      hoverEnabled: true
                      acceptedButtons: chip.editable ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                      cursorShape: chip.anyBusy ? Qt.ArrowCursor : Qt.PointingHandCursor
                      onClicked: mouse => {
                        if (chip.anyBusy) {
                          return
                        }
                        if (mouse.button === Qt.RightButton) {
                          chipEditor.text = chip.modelData.editValue
                          chipEditor.begin()
                        } else {
                          root.runAction(entry.modelData, chip.modelData.key)
                        }
                      }
                    }

                    EditableLabel {
                      id: chipEditor

                      anchors.fill: parent
                      anchors.leftMargin: Math.round(10 * Theme.scale)
                      anchors.rightMargin: Math.round(10 * Theme.scale)
                      visible: chipEditor.editing
                      color: chip.modelData.active ? Theme.onAccent : Theme.text
                      onEdited: value => root.editAction(entry.modelData, chip.modelData.key, value)
                      onEditingChanged: {
                        if (editing) {
                          root.activeEditor = chipEditor
                        } else if (root.activeEditor === chipEditor) {
                          root.activeEditor = null
                        }
                      }
                      Component.onDestruction: if (root.activeEditor === chipEditor) {
                        root.activeEditor = null
                      }
                    }
                  }
                }
              }
            }
          }
        }

        Row {
          anchors.fill: parent
          anchors.margins: entry.border.width
          visible: entry.dropTarget && entry.dropZones.length > 0

          Repeater {
            model: entry.dropZones

            delegate: Rectangle {
              id: zone

              required property var modelData
              required property int index
              readonly property real outerRadius: Math.max(0, Theme.rowRadius - entry.border.width)
              readonly property bool first: zone.index === 0
              readonly property bool last: zone.index === entry.dropZones.length - 1

              width: parent.width / entry.dropZones.length
              height: parent.height
              topLeftRadius: zone.first ? zone.outerRadius : 0
              bottomLeftRadius: zone.first ? zone.outerRadius : 0
              topRightRadius: zone.last ? zone.outerRadius : 0
              bottomRightRadius: zone.last ? zone.outerRadius : 0
              color: entry.dropHover && root.dropZone === zone.modelData.key ? Qt.tint(Theme.surface, Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)) : Theme.surface

              Row {
                anchors.centerIn: parent
                spacing: Math.round(6 * Theme.scale)

                Icon {
                  anchors.verticalCenter: parent.verticalCenter
                  name: zone.modelData.glyph
                  color: Theme.primary
                  font.pixelSize: Theme.iconSizeLarge
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: zone.modelData.label
                  color: Theme.text
                  font.family: Theme.fontFamily
                  font.pixelSize: Theme.fontSize
                  font.bold: true
                }
              }
            }
          }
        }
      }
    }
  }
}
