import QtQuick
import QtQuick.Shapes

Shape {
  id: root

  property color surfaceColor: "#000000"
  property real edgeMargin: 0
  property real cornerRadius: 0
  property real bottomRadius: cornerRadius
  property real bottomLeftRadius: bottomRadius
  property real bottomRightRadius: bottomRadius
  property real leftCornerMax: cornerRadius
  property real rightCornerMax: cornerRadius
  readonly property real leftCorner: Math.min(cornerRadius, leftCornerMax)
  readonly property real rightCorner: Math.min(cornerRadius, rightCornerMax)
  property real barWidth: width
  property real barHeight: height

  preferredRendererType: Shape.CurveRenderer

  ShapePath {
    fillColor: root.surfaceColor
    strokeColor: "transparent"
    startX: root.edgeMargin - root.leftCorner
    startY: 0

    PathLine {
      x: root.edgeMargin + root.barWidth + root.rightCorner
      y: 0
    }
    PathQuad {
      x: root.edgeMargin + root.barWidth
      y: root.rightCorner
      controlX: root.edgeMargin + root.barWidth
      controlY: 0
    }
    PathLine {
      x: root.edgeMargin + root.barWidth
      y: root.barHeight - root.bottomRightRadius
    }
    PathQuad {
      x: root.edgeMargin + root.barWidth - root.bottomRightRadius
      y: root.barHeight
      controlX: root.edgeMargin + root.barWidth
      controlY: root.barHeight
    }
    PathLine {
      x: root.edgeMargin + root.bottomLeftRadius
      y: root.barHeight
    }
    PathQuad {
      x: root.edgeMargin
      y: root.barHeight - root.bottomLeftRadius
      controlX: root.edgeMargin
      controlY: root.barHeight
    }
    PathLine {
      x: root.edgeMargin
      y: root.leftCorner
    }
    PathQuad {
      x: root.edgeMargin - root.leftCorner
      y: 0
      controlX: root.edgeMargin
      controlY: 0
    }
  }
}
