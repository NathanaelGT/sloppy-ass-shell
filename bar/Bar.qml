import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"
import "widgets"

PanelWindow {
  id: root

  required property var modelData

  screen: modelData
  color: "transparent"
  anchors {
    top: true
    left: true
    right: true
  }
  implicitHeight: Theme.barThickness + Theme.shadowPad + (laptop ? Theme.bannerMaxExpand : 0)

  readonly property bool laptop: screen.name === "eDP-1"
  readonly property int edgeMargin: laptop ? 0 : Theme.barMargin
  readonly property int cornerRadius: laptop ? 0 : Theme.barRadius
  readonly property bool reserveSpace: laptop
  readonly property bool autoHide: !laptop
  readonly property bool explorerHere: Panels.panel === "explorer" && Panels.screenName === screen.name
  readonly property bool closingHere: Panels.isClosing(screen.name)
  property bool explorerJoined: false
  property real bottomRadius: cornerRadius
  readonly property real joinGapLeft: Panels.barGap(screen.name, -1)
  readonly property real joinGapRight: Panels.barGap(screen.name, 1)
  property real leftRound: cornerRadius
  property real rightRound: cornerRadius
  readonly property int barWidth: screen.width - edgeMargin * 2
  readonly property int centerGap: Math.round(4 * Theme.scale)
  readonly property real clockRestX: Math.round((screen.width - clockWidget.fullWidth) / 2)
  readonly property real bellRestX: clockRestX - centerGap - notifWidget.width
  readonly property real musicRestX: clockRestX + clockWidget.fullWidth + centerGap
  readonly property bool musicMerged: musicWidget.showingTitle && !(root.laptop && Notifs.bannerVisible)
  readonly property int clusterWidth: (musicWidget.visible ? centerGap + musicWidget.iconOnlyWidth : 0) + clockWidget.fullWidth + centerGap + notifWidget.width
  readonly property int clusterRight: Math.round(bellRestX + clusterWidth)
  readonly property var bannerMetrics: ({
      bellRestX: Math.round(bellRestX),
      clockWidth: clockWidget.fullWidth,
      bellWidth: notifWidget.width,
      hovered: clockWidget.hovered || notifWidget.hovered
    })
  readonly property var pillRects: ({
      music: {
        x: musicRestX,
        y: musicWidget.y,
        width: musicWidget.iconOnlyWidth,
        height: musicWidget.height,
        color: musicWidget.restColor
      },
      notifications: {
        x: bellRestX,
        y: notifWidget.y,
        width: notifWidget.width,
        height: notifWidget.height,
        color: notifWidget.restColor
      },
      devices: statusPill(devicesWidget),
      network: statusPill(networkWidget),
      bluetooth: statusPill(bluetoothWidget),
      volume: statusPill(volumeWidget),
      battery: statusPill(batteryWidget)
    })
  readonly property int statusRight: Math.round(statusRow.x + statusRow.width)
  readonly property var bellDefaults: ({
      hovered: false,
      separation: 1,
      expand: 0,
      lobeOpacity: 0
    })
  readonly property var bellInfo: root.laptop && Notifs.bannerVisible && Panels.bannerBellFor(screen.name) || root.bellDefaults

  onClusterWidthChanged: Panels.setClusterWidth(screen.name, clusterWidth)
  onClusterRightChanged: Panels.setClusterRight(screen.name, clusterRight)
  onBannerMetricsChanged: Panels.setBannerMetrics(screen.name, bannerMetrics)
  onJoinGapLeftChanged: root.syncJoinRound(root.joinGapLeft, leftRoundAnim, "leftRound")
  onJoinGapRightChanged: root.syncJoinRound(root.joinGapRight, rightRoundAnim, "rightRound")
  onPillRectsChanged: Panels.setPillRects(screen.name, pillRects)
  onStatusRightChanged: Panels.setStatusRight(screen.name, statusRight)
  onExplorerHereChanged: {
    if (root.explorerHere) {
      bottomRoundAnim.stop()
      root.explorerJoined = true
      root.bottomRadius = 0
    }
  }
  onClosingHereChanged: {
    if (!root.closingHere && !root.explorerHere && root.explorerJoined) {
      root.explorerJoined = false
      bottomRoundAnim.restart()
    }
  }
  Component.onCompleted: {
    Panels.setClusterWidth(screen.name, clusterWidth)
    Panels.setClusterRight(screen.name, clusterRight)
    Panels.setBannerMetrics(screen.name, bannerMetrics)
    Panels.setPillRects(screen.name, pillRects)
    Panels.setStatusRight(screen.name, statusRight)
    TestDriver.registerBar(screen.name, root)
  }

  function syncJoinRound(gap, anim, property) {
    if (gap === Infinity) {
      anim.restart()
      return
    }
    anim.stop()
    root[property] = Math.min(root.cornerRadius, gap / 2)
  }

  function statusPill(widget) {
    return {
      x: statusRow.x + widget.x,
      y: statusRow.y + widget.y,
      width: widget.width,
      height: widget.height,
      color: widget.restColor
    }
  }

  function testState() {
    return {
      screen: screen.name,
      autoHide: autoHide,
      revealed: revealed,
      menuOpen: menuOpen,
      closingScreen: Panels.isClosing(screen.name),
      shown: shown,
      tilelessShown: tilelessShown,
      fullscreen: Hypr.fullscreen(screen.name),
      maskFull: maskFull,
      visualY: Math.round(visual.y),
      targetY: shown ? 0 : hiddenY,
      maskX: mask.x,
      maskWidth: mask.width,
      maskHeight: mask.height
    }
  }

  exclusiveZone: reserveSpace ? Theme.barThickness : 0
  exclusionMode: reserveSpace ? ExclusionMode.Normal : ExclusionMode.Ignore
  aboveWindows: true

  property bool revealed: false
  readonly property int hiddenY: -(Theme.barThickness + Theme.shadowPad)
  readonly property bool floatingPanel: Panels.panel === "window-switcher"
  readonly property bool menuOpen: Panels.panel !== "" && !floatingPanel && Panels.screenName === screen.name && !Hypr.fullscreen(screen.name) || (Polkit.active && Polkit.pinScreen === screen.name && !Hypr.fullscreen(screen.name))
  readonly property bool tilelessShown: autoHide && Hypr.tileless(screen.name) && !Hypr.fullscreen(screen.name)
  readonly property bool shown: !autoHide || revealed || dragReveal.containsDrag || menuOpen || (Panels.isClosing(screen.name) && !Hypr.fullscreen(screen.name)) || notifWidget.merging || tilelessShown
  readonly property bool maskFull: shown || visual.y > root.hiddenY + 0.5

  mask: Region {
    x: root.maskFull ? root.edgeMargin : 0
    y: 0
    width: root.maskFull ? root.barWidth : screen.width
    height: root.maskFull ? Theme.barThickness : Math.round(4 * Theme.scale)
  }

  function syncHover() {
    if (LockState.sessionLocked) {
      root.revealed = false
      Panels.barHoverScreen = ""
      return
    }
    root.revealed = barHover.hovered
    Panels.barHoverScreen = barHover.hovered && root.shown ? screen.name : (Panels.barHoverScreen === screen.name ? "" : Panels.barHoverScreen)
  }

  onShownChanged: root.syncHover()

  HoverHandler {
    id: barHover

    onHoveredChanged: root.syncHover()
  }

  DropArea {
    id: dragReveal

    width: screen.width
    height: Theme.barThickness
    enabled: root.autoHide && !LockState.sessionLocked
  }

  AvatarCapture {
    id: avatarCapture

    active: root.laptop
    x: -avatarCapture.captureSize
    y: -avatarCapture.captureSize
  }

  Item {
    id: visual
    x: 0
    width: screen.width
    height: Theme.barThickness + Theme.shadowPad + (root.laptop && Notifs.bannerVisible ? Theme.bannerMaxExpand : 0)
    y: root.shown ? 0 : root.hiddenY
    layer.enabled: true
    layer.samples: 4

    Behavior on y {
      NumberAnimation {
        duration: 200
        easing.type: Easing.OutCubic
      }
    }

    NumberAnimation {
      id: leftRoundAnim

      target: root
      property: "leftRound"
      to: root.cornerRadius
      duration: 133
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      id: rightRoundAnim

      target: root
      property: "rightRound"
      to: root.cornerRadius
      duration: 133
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      id: bottomRoundAnim

      target: root
      property: "bottomRadius"
      to: root.cornerRadius
      duration: 133
      easing.type: Easing.OutCubic
    }

    BarSurface {
      id: barSurface

      x: 0
      y: 0
      width: screen.width
      height: Theme.barThickness
      surfaceColor: Theme.base
      edgeMargin: root.edgeMargin
      cornerRadius: root.cornerRadius
      bottomLeftRadius: Math.min(root.bottomRadius, root.leftRound)
      bottomRightRadius: Math.min(root.bottomRadius, root.rightRound)
      barWidth: root.barWidth
      barHeight: Theme.barThickness
      visible: false
    }

    PanelShadow {
      shadowSource: barSurface
    }

    Item {
      id: barArea

      x: 0
      y: 0
      width: screen.width
      height: Theme.barThickness

      Rectangle {
        id: bannerLobe

        x: root.bellRestX
        y: (Theme.barThickness - Theme.capsuleThickness) / 2
        width: notifWidget.width + root.centerGap * (1 - root.bellInfo.separation)
        height: Theme.capsuleThickness + Math.max(0, root.bellInfo.expand)
        radius: Theme.capsuleRadius
        topRightRadius: Theme.capsuleRadius * root.bellInfo.separation
        bottomRightRadius: Theme.capsuleRadius * root.bellInfo.separation
        color: root.bellInfo.hovered ? Theme.capsuleHover : Theme.capsuleFill
        opacity: root.bellInfo.lobeOpacity
        visible: root.laptop && Notifs.bannerVisible && opacity > 0
        antialiasing: true
        z: -1

        Behavior on color {
          ColorAnimation {
            duration: 120
          }
        }
      }

      Workspaces {
        x: root.edgeMargin + Math.round(6 * Theme.scale)
        anchors.verticalCenter: parent.verticalCenter
        screen: root.screen
      }

      Clock {
        id: clockWidget

        x: root.clockRestX
        anchors.verticalCenter: parent.verticalCenter
        screen: root.screen
        merged: root.laptop && (Notifs.bannerPhase === "compact" || Notifs.bannerPhase === "expanded")
      }

      Music {
        id: musicWidget

        x: musicWidget.merged ? root.clockRestX : root.musicRestX
        anchors.verticalCenter: parent.verticalCenter
        screen: root.screen
        merged: root.musicMerged
        mergedSpan: clockWidget.fullWidth + root.centerGap
      }

      Notifications {
        id: notifWidget

        x: root.bellRestX
        anchors.verticalCenter: parent.verticalCenter
        screen: root.screen
        merged: root.laptop && (Notifs.bannerPhase === "compact" || Notifs.bannerPhase === "expanded")
      }

      Row {
        id: statusRow

        anchors.right: parent.right
        anchors.rightMargin: root.edgeMargin + Math.round(6 * Theme.scale)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(4 * Theme.scale)

        Tray {
          screen: root.screen
        }
        Devices {
          id: devicesWidget

          screen: root.screen
        }
        Network {
          id: networkWidget

          screen: root.screen
        }
        Bluetooth {
          id: bluetoothWidget

          screen: root.screen
        }
        Volume {
          id: volumeWidget

          screen: root.screen
        }
        Battery {
          id: batteryWidget

          screen: root.screen
        }
      }
    }
  }

  Connections {
    target: LockState

    function onSessionLockedChanged() {
      if (LockState.sessionLocked) {
        root.revealed = false
        Panels.barHoverScreen = ""
      }
    }
  }
}
