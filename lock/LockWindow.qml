import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow {
  id: root

  required property var modelData

  readonly property string screenId: modelData ? modelData.name : ""
  readonly property bool shown: LockState.sessionLocked
  property bool fadeVisible: false

  onShownChanged: {
    if (root.shown) {
      fadeOutAnim.stop()
      content.opacity = LockState.blackout ? 1 : 0
      root.fadeVisible = true
      if (!LockState.blackout) {
        fadeInAnim.restart()
      }
    } else {
      fadeInAnim.stop()
      fadeOutAnim.restart()
    }
  }

  Component.onCompleted: {
    if (root.shown) {
      root.fadeVisible = true
      fadeInAnim.restart()
    }
  }

  screen: modelData
  color: "transparent"
  visible: root.fadeVisible || LockState.blackout || blackCover.visible
  WlrLayershell.namespace: "quickshell-lock"

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
  exclusiveZone: 0
  aboveWindows: true
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  Connections {
    target: LockState

    function onRefocusRequested() {
      if (root.screenId !== Hypr.focusedScreenName) {
        return
      }
      root.WlrLayershell.keyboardFocus = WlrKeyboardFocus.None
      regrabTimer.restart()
    }
  }

  Timer {
    id: regrabTimer

    interval: 100

    onTriggered: root.WlrLayershell.keyboardFocus = WlrKeyboardFocus.Exclusive
  }

  Item {
    id: content

    anchors.fill: parent
    opacity: 0

    LockBackground {
      anchors.fill: parent
      visible: root.fadeVisible
    }

    LockScreen {
      anchors.fill: parent
      screenName: root.screenId
      preview: false
      shown: root.fadeVisible
    }
  }

  Rectangle {
    id: blackCover

    anchors.fill: parent
    color: "black"
    opacity: LockState.blackout ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
      NumberAnimation {
        duration: 500
        easing.type: Easing.OutSine
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.BlankCursor
      onPressed: if (!LockState.stayDark) {
        LockState.blackout = false
      }
    }
  }

  NumberAnimation {
    id: fadeInAnim

    target: content
    property: "opacity"
    to: 1
    duration: 500
    easing.type: Easing.OutSine
  }

  NumberAnimation {
    id: fadeOutAnim

    target: content
    property: "opacity"
    to: 0
    duration: 500
    easing.type: Easing.InSine

    onFinished: {
      if (!root.shown) {
        root.fadeVisible = false
        content.opacity = 0
      }
    }
  }
}
