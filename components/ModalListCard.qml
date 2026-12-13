import QtQuick
import "../theme"

Item {
  id: root

  property var entries: []
  property string title: ""
  property string subtitle: ""
  property string hint: ""
  property int selection: -1
  property int maxWidth: Math.round(480 * Theme.scale)
  property int keyWidth: Math.round(24 * Theme.scale)
  property int rowHeight: Math.round(24 * Theme.scale)
  property int textElide: Text.ElideRight

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.55)

    MouseArea {
      anchors.fill: parent
    }
  }

  Rectangle {
    id: card

    anchors.centerIn: parent
    width: Math.min(parent.width - Math.round(80 * Theme.scale), root.maxWidth)
    height: body.height + Math.round(24 * Theme.scale)
    radius: Theme.rowRadius
    color: Theme.surface
    border.width: Math.round(1 * Theme.scale)
    border.color: Theme.surfaceHigher

    Column {
      id: body

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Math.round(12 * Theme.scale)
      spacing: Math.round(2 * Theme.scale)

      Text {
        width: parent.width
        text: root.title
        color: Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.weight: Font.Medium
      }

      Text {
        width: parent.width
        visible: root.subtitle.length > 0
        text: root.subtitle
        color: Theme.subtext
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        elide: Text.ElideMiddle
      }

      Text {
        width: parent.width
        text: root.hint
        color: Theme.overlay
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
      }

      Repeater {
        model: root.entries

        delegate: Rectangle {
          id: row

          required property int index
          required property var modelData

          width: body.width
          height: root.rowHeight
          radius: Theme.rowRadius
          color: row.index === root.selection ? Theme.surfaceHigh : "transparent"

          Text {
            id: rowKey

            anchors.left: parent.left
            anchors.leftMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            width: root.keyWidth
            text: row.modelData.key
            color: Theme.yellow
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
          }

          Text {
            anchors.left: rowKey.right
            anchors.right: parent.right
            anchors.rightMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            text: row.modelData.text
            color: row.modelData.muted === true ? Theme.overlay : Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            elide: root.textElide
          }
        }
      }
    }
  }
}
