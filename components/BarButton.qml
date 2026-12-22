import QtQuick
import "../theme"
import "../services"

Rectangle {
  id: root

  signal clicked
  signal rightClicked
  signal middleClicked
  signal wheeled(int delta)

  property bool capsule: true
  property bool active: false
  property string panelKey: ""
  property color fill: capsule ? Theme.capsuleFill : "transparent"
  property color hoverFill: capsule ? Theme.capsuleHover : Theme.surface
  property string drainScreen: ""
  readonly property var drain: Panels.pillDrain(drainScreen, panelKey)
  property bool activeDrain: drainScreen !== ""
  property color activeFill: activeDrain ? Theme.panelWell : hoverFill
  property real activeShown: active ? 1 : 0
  property real activeMix: activeDrain ? drain.level : activeShown
  property real drainAlpha: activeDrain ? drain.alpha : 1
  property real drainSquare: activeDrain ? drain.square : 0
  property color restColor: hovered ? hoverFill : fill
  property color borderColor: "transparent"
  property int borderWidth: 0
  property real wheelRemainder: 0

  readonly property bool hovered: hoverHandler.hovered || mouse.containsMouse

  implicitHeight: capsule ? Theme.capsuleThickness : Theme.barThickness - Math.round(6 * Theme.scale)
  implicitWidth: implicitHeight
  height: implicitHeight
  width: implicitWidth
  radius: Theme.capsuleRadius
  bottomLeftRadius: activeDrain ? radius * (1 - drainSquare) : radius
  bottomRightRadius: bottomLeftRadius
  color: activeDrain ? restColor : Qt.tint(restColor, Qt.rgba(activeFill.r, activeFill.g, activeFill.b, activeFill.a * activeMix))
  border.color: borderColor
  border.width: borderWidth
  antialiasing: true

  function takeNotches(delta) {
    if (delta * root.wheelRemainder < 0) {
      root.wheelRemainder = 0
    }
    const total = root.wheelRemainder + delta
    const notches = Math.trunc(total / 120)
    root.wheelRemainder = total - notches * 120
    return notches
  }

  Behavior on restColor {
    ColorAnimation {
      duration: 120
    }
  }

  Behavior on activeShown {
    NumberAnimation {
      duration: 120
    }
  }

  Rectangle {
    id: drainFill

    readonly property real feather: Theme.panelDrainFeather
    readonly property real level: root.activeMix
    readonly property real edgePos: Math.max(0.001, Math.min(0.998, level - feather))
    readonly property real levelPos: Math.max(edgePos + 0.001, Math.min(0.999, level))

    function shade(position) {
      const alpha = Math.max(1 - root.drainAlpha, Math.min(1, (level - position) / feather))
      return Qt.rgba(root.activeFill.r, root.activeFill.g, root.activeFill.b, root.activeFill.a * alpha)
    }

    visible: root.activeDrain && root.activeMix > 0
    width: root.width
    height: root.height
    topLeftRadius: root.radius
    topRightRadius: root.radius
    bottomLeftRadius: root.bottomLeftRadius
    bottomRightRadius: root.bottomLeftRadius
    antialiasing: true
    gradient: Gradient {
      GradientStop {
        position: 0
        color: drainFill.shade(0)
      }
      GradientStop {
        position: drainFill.edgePos
        color: drainFill.shade(drainFill.edgePos)
      }
      GradientStop {
        position: drainFill.levelPos
        color: drainFill.shade(drainFill.levelPos)
      }
      GradientStop {
        position: 1
        color: drainFill.shade(1)
      }
    }
  }

  Item {
    visible: root.activeDrain && root.activeMix > 0
    width: root.width
    height: (Theme.barThickness + Theme.capsuleThickness) / 2 + 1
    clip: true

    Rectangle {
      readonly property real capRadius: Math.min(root.radius, root.height / 2)
      readonly property real topRadius: Math.max(0, Math.min(capRadius, capRadius - y))

      y: root.activeMix * root.height
      width: root.width
      height: root.height
      color: Qt.tint(root.activeFill, Qt.rgba(root.restColor.r, root.restColor.g, root.restColor.b, root.drainAlpha))
      topLeftRadius: topRadius
      topRightRadius: topRadius
      bottomLeftRadius: capRadius * (1 - root.drainSquare)
      bottomRightRadius: bottomLeftRadius
      antialiasing: true
    }
  }

  HoverHandler {
    id: hoverHandler

    onHoveredChanged: if (hovered) {
      prewarmDwell.restart()
    } else {
      prewarmDwell.stop()
    }
  }

  Timer {
    id: prewarmDwell

    interval: 120
    onTriggered: if (root.panelKey.length > 0) {
      Panels.prewarm(root.panelKey)
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onPressed: e => {
      if (e.button === Qt.LeftButton && root.panelKey.length > 0) {
        Panels.prewarm(root.panelKey)
      }
    }
    onClicked: e => e.button === Qt.LeftButton ? root.clicked() : e.button === Qt.RightButton ? root.rightClicked() : root.middleClicked()
    onWheel: e => {
      const notches = root.takeNotches(e.angleDelta.y)
      for (let i = 0; i < Math.abs(notches); i++) {
        root.wheeled(notches > 0 ? 120 : -120)
      }
    }
  }
}
