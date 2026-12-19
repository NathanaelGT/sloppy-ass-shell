import QtQuick
import "../../theme"
import "../../components"
import "../../services"

BarButton {
  id: root

  property var screen
  panelKey: "notifications"
  property real merge: 1
  property bool merged: false

  readonly property bool merging: root.merge > 0 && root.merge < 1

  fill: root.merged ? Qt.rgba(Theme.capsuleFill.r, Theme.capsuleFill.g, Theme.capsuleFill.b, 0) : Theme.capsuleFill
  hoverFill: root.merged ? "transparent" : Theme.capsuleHover
  activeFill: root.merged ? "transparent" : Theme.panelWell
  activeMix: Panels.pillDrain(root.screen.name, "notifications").level
  drainAlpha: Panels.pillDrain(root.screen.name, "notifications").alpha
  drainSquare: Panels.pillDrain(root.screen.name, "notifications").square
  activeDrain: true
  active: Panels.openOn("notifications", root.screen.name)

  onClicked: {
    if (Notifs.bannerVisible) {
      Notifs.acknowledgeBanner()
    }
    Panels.toggle("notifications", root.screen.name)
  }
  onRightClicked: Notifs.dnd = !Notifs.dnd
  onMiddleClicked: Notifs.dismissAll()

  readonly property int count: {
    const list = Notifs.active
    return list && typeof list.length === "number" ? list.length : 0
  }

  readonly property int unread: NotifStore.unreadCount

  readonly property int arrivals: Notifs.arrivals

  readonly property bool bannerScreen: root.screen && root.screen.name === "eDP-1"

  readonly property string glyphName: bell.name

  readonly property real badgeOpacity: badgeRect.opacity

  onArrivalsChanged: shakeAnim.restart()

  Component.onCompleted: {
    root.merge = root.active ? 0 : 1
    TestDriver.register("bellPill", root.screen.name, root)
  }

  onActiveChanged: {
    if (!root.active) {
      return
    }
    mergeAnim.stop()
    mergeAnim.to = 0
    mergeAnim.start()
  }

  Connections {
    target: Panels

    function onCloseCleared(name, screen) {
      if (name === "notifications" && screen === root.screen.name) {
        mergeAnim.stop()
        mergeAnim.to = 1
        mergeAnim.start()
      }
    }
  }

  Connections {
    target: Notifs

    function onBannerPhaseChanged() {
      if (!root.bannerScreen) {
        return
      }
      const phase = Notifs.bannerPhase
      if (phase === "compact" || phase === "expanded") {
        glyphShowAnim.stop()
        badgeShowAnim.stop()
        glyphHideAnim.restart()
        badgeHideAnim.restart()
        return
      }
      glyphHideAnim.stop()
      badgeHideAnim.stop()
      glyphShowAnim.restart()
      badgeShowAnim.restart()
    }
  }

  NumberAnimation {
    id: glyphHideAnim

    target: bell
    property: "opacity"
    to: 0
    duration: 140
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: glyphShowAnim

    target: bell
    property: "opacity"
    to: 1
    duration: 280
    easing.type: Easing.InOutSine
  }

  NumberAnimation {
    id: badgeHideAnim

    target: badgeRect
    property: "opacity"
    to: 0
    duration: 140
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: badgeShowAnim

    target: badgeRect
    property: "opacity"
    to: 1
    duration: 280
    easing.type: Easing.InOutSine
  }

  Item {
    id: face

    anchors.centerIn: parent
    width: Theme.bannerIconSize
    height: width

    Icon {
      id: bell

      anchors.centerIn: parent
      visible: opacity > 0
      name: Notifs.dnd ? "bell-off" : root.bannerScreen && root.count > 0 ? "bell-ringing" : "bell"
      color: root.bannerScreen && root.count > 0 ? Theme.primary : Theme.text
      font.pixelSize: Theme.iconSizeLarge
    }
  }

  NumberAnimation {
    id: mergeAnim

    target: root
    property: "merge"
    duration: 150
    easing.type: Easing.OutCubic
  }

  SequentialAnimation {
    id: shakeAnim

    NumberAnimation {
      target: face
      property: "rotation"
      to: -13
      duration: 60
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      target: face
      property: "rotation"
      to: 11
      duration: 90
      easing.type: Easing.InOutSine
    }

    NumberAnimation {
      target: face
      property: "rotation"
      to: -8
      duration: 90
      easing.type: Easing.InOutSine
    }

    NumberAnimation {
      target: face
      property: "rotation"
      to: 5
      duration: 85
      easing.type: Easing.InOutSine
    }

    NumberAnimation {
      target: face
      property: "rotation"
      to: -2
      duration: 75
      easing.type: Easing.InOutSine
    }

    NumberAnimation {
      target: face
      property: "rotation"
      to: 0
      duration: 60
      easing.type: Easing.OutCubic
    }
  }

  Rectangle {
    id: badgeRect

    visible: root.unread > 0
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.topMargin: Math.round(4 * Theme.scale)
    width: Math.max(Math.round(16 * Theme.scale), badge.implicitWidth + Math.round(8 * Theme.scale))
    height: Math.round(16 * Theme.scale)
    radius: height / 2
    color: Theme.red

    Text {
      id: badge
      anchors.centerIn: parent
      text: root.unread
      color: Theme.crust
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSizeSmall
      font.bold: true
    }
  }
}
