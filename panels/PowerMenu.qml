import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "power"
  align: "center"
  cardWidth: Math.round(Theme.panelWidth * 0.5)
  exclusiveFocus: true

  readonly property int rowHeight: Math.round(48 * Theme.scale)
  readonly property int holdMs: 750
  readonly property int drainMs: 150
  readonly property int iconInset: Math.round(12 * Theme.scale)
  readonly property int iconSlotSize: Math.round(24 * Theme.scale)
  readonly property int textGap: Math.round(12 * Theme.scale)
  property int focusRow: 0
  property int keyboardHoldRow: -1
  readonly property string lockPrefix: IdleEngine.noLock ? "<s><font color=\"" + Theme.subtext + "\">Lock &amp;</font></s> " : "Lock &amp; "

  readonly property var actions: [
    {
      icon: "lock",
      label: "Lock",
      tint: Theme.primary,
      lock: true
    },
    {
      icon: "screen-off",
      label: "Blackout",
      lockable: true,
      tint: Theme.teal,
      dark: true
    },
    {
      icon: "suspend",
      label: "Suspend",
      lockable: true,
      tint: Theme.mauve,
      suspend: true
    },
    {
      icon: "restart",
      label: "Reboot",
      tint: Theme.yellow,
      command: ["bash", "-lc", "hyprshutdown -p 'setterm --blank force && systemctl reboot' || notify-send -a opencode -u critical opencode 'Reboot failed'"]
    },
    {
      icon: "shutdown",
      label: "Shutdown",
      tint: Theme.red,
      command: ["bash", "-lc", "hyprshutdown -p 'setterm --blank force && systemctl poweroff' || notify-send -a opencode -u critical opencode 'Shutdown failed'"]
    }
  ]

  function run(index) {
    if (!root.open) {
      return
    }
    const action = root.actions[index]
    if (!action) {
      return
    }
    Panels.close()
    if (action.lock) {
      LockState.requestLock()
      return
    }
    if (action.dark) {
      LockState.lockDark(!IdleEngine.noLock)
      return
    }
    if (action.suspend) {
      if (IdleEngine.noLock) {
        LockState.suspendOnly()
      } else {
        LockState.lockAndSuspend()
      }
      return
    }
    if (!Quickshell.execDetached(action.command)) {
      Quickshell.execDetached(["notify-send", "-a", "opencode", "-u", "critical", "opencode", "Failed to spawn " + action.label])
    }
  }

  function moveFocus(delta) {
    root.focusRow = (root.focusRow + delta + root.actions.length) % root.actions.length
  }

  function cancelHolds() {
    root.keyboardHoldRow = -1
    for (let i = 0; i < root.actions.length; i++) {
      const row = rowRepeater.itemAt(i)
      if (row) {
        row.cancelHold()
      }
    }
  }

  onOpened: {
    root.focusRow = 0
    root.cancelHolds()
  }

  Connections {
    target: Polkit

    function onActiveChanged() {
      if (Polkit.active) {
        root.cancelHolds()
      }
    }
  }

  onKeyPressed: event => {
    if (event.key === Qt.Key_Up) {
      root.moveFocus(-1)
      event.accepted = true
    } else if (event.key === Qt.Key_Down) {
      root.moveFocus(1)
      event.accepted = true
    } else if (event.key === Qt.Key_F1) {
      if (!event.isAutoRepeat) {
        root.run(0)
      }
      event.accepted = true
    } else if (event.key >= Qt.Key_F2 && event.key <= Qt.Key_F5) {
      if (!event.isAutoRepeat) {
        const row = rowRepeater.itemAt(event.key - Qt.Key_F2 + 1)
        if (row) {
          row.beginHold(true)
        }
      }
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (!event.isAutoRepeat) {
        if (root.focusRow === 0) {
          root.run(0)
        } else {
          root.keyboardHoldRow = root.focusRow
          const row = rowRepeater.itemAt(root.focusRow)
          if (row) {
            row.beginHold(true)
          }
        }
      }
      event.accepted = true
    }
  }

  onKeyReleased: event => {
    if (event.isAutoRepeat) {
      return
    }
    if (event.key >= Qt.Key_F2 && event.key <= Qt.Key_F5) {
      const row = rowRepeater.itemAt(event.key - Qt.Key_F2 + 1)
      if (row) {
        row.endHold(true)
      }
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.keyboardHoldRow >= 0) {
        const row = rowRepeater.itemAt(root.keyboardHoldRow)
        if (row) {
          row.endHold(true)
        }
        root.keyboardHoldRow = -1
      }
      event.accepted = true
    }
  }

  Repeater {
    id: rowRepeater

    model: root.actions

    delegate: Item {
      id: row

      required property var modelData
      required property int index

      readonly property bool instant: index === 0
      readonly property bool hot: rowMouse.containsMouse || root.focusRow === index
      property real progress: 0
      property real lastTick: 0
      property int pointerHolds: 0
      property int keyHolds: 0
      readonly property bool holding: pointerHolds > 0 || keyHolds > 0

      function beginHold(key) {
        if (!root.open) {
          return
        }
        if (key) {
          keyHolds++
        } else {
          pointerHolds++
        }
      }

      function endHold(key) {
        if (key) {
          keyHolds = Math.max(0, keyHolds - 1)
        } else {
          pointerHolds = Math.max(0, pointerHolds - 1)
        }
      }

      function cancelHold() {
        pointerHolds = 0
        keyHolds = 0
        progress = 0
      }

      width: parent.width
      height: root.rowHeight

      Timer {
        interval: 16
        repeat: true
        running: row.holding || row.progress > 0
        onRunningChanged: {
          if (running) {
            row.lastTick = Date.now()
          }
        }
        onTriggered: {
          const now = Date.now()
          const delta = Math.max(0, now - row.lastTick)
          row.lastTick = now
          if (!root.open) {
            row.cancelHold()
            return
          }
          if (row.holding) {
            row.progress = Math.min(1, row.progress + delta / root.holdMs)
            if (row.progress >= 1) {
              row.cancelHold()
              root.run(row.index)
            }
          } else {
            row.progress = Math.max(0, row.progress - delta / root.drainMs)
          }
        }
      }

      Rectangle {
        anchors.fill: parent
        radius: Theme.rowRadius
        color: row.hot ? Theme.surface : "transparent"

        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          radius: Theme.rowRadius
          color: Theme.primary
          opacity: 0.25
          visible: row.progress > 0
          width: Math.max(0, Math.min(parent.width, row.progress * parent.width))
        }
      }

      Item {
        id: iconSlot

        anchors.left: parent.left
        anchors.leftMargin: root.iconInset
        anchors.verticalCenter: parent.verticalCenter
        width: root.iconSlotSize
        height: width

        Icon {
          anchors.centerIn: parent
          name: row.modelData.icon
          color: row.modelData.tint
          font.pixelSize: Math.round(20 * Theme.scale)
        }
      }

      Text {
        anchors.left: iconSlot.right
        anchors.leftMargin: root.textGap
        anchors.right: parent.right
        anchors.rightMargin: root.iconInset
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.lockable ? root.lockPrefix + row.modelData.label : row.modelData.label
        textFormat: Text.StyledText
        color: Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        elide: Text.ElideRight
      }

      MouseArea {
        id: rowMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
          if (mouse.button === Qt.LeftButton && !row.instant) {
            row.beginHold(false)
          }
        }
        onReleased: mouse => {
          if (mouse.button === Qt.LeftButton && !row.instant) {
            row.endHold(false)
          }
        }
        onCanceled: if (!row.instant) {
          row.endHold(false)
        }
        onClicked: mouse => {
          if (row.instant) {
            root.run(row.index)
          }
        }
      }
    }
  }
}
