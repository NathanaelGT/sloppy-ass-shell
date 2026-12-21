import QtQuick
import "../theme"

Item {
  id: root

  property var entries: []
  property string kicker: ""
  property string title: ""
  property url headerIcon: ""
  property string subtitle: ""
  property string hint: ""
  property int selection: -1
  property int maxWidth: Math.round(480 * Theme.scale)
  property int keyWidth: Math.round(24 * Theme.scale)
  property int rowHeight: Math.round(24 * Theme.scale)
  property int textElide: Text.ElideRight
  property bool inputEnabled: false
  property string inputPlaceholder: ""
  property string emptyText: ""
  property int minRows: 0
  property alias inputText: input.text

  signal inputEdited(string text)
  signal inputKeyPressed(var event)

  function focusInput() {
    input.forceActiveFocus()
  }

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
    height: body.height + Math.round(28 * Theme.scale)
    radius: Theme.rowRadius * 2
    color: Theme.surface
    border.width: Math.round(1 * Theme.scale)
    border.color: Theme.surfaceHigher

    Column {
      id: body

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Math.round(14 * Theme.scale)
      spacing: Math.round(8 * Theme.scale)

      Row {
        width: parent.width
        spacing: Math.round(10 * Theme.scale)

        Image {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.round(30 * Theme.scale)
          height: width
          visible: root.headerIcon.toString().length > 0
          source: root.headerIcon
          sourceSize.width: width * 2
          sourceSize.height: height * 2
          fillMode: Image.PreserveAspectFit
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - (root.headerIcon.toString().length > 0 ? Math.round(40 * Theme.scale) : 0)
          spacing: Math.round(1 * Theme.scale)

          Text {
            width: parent.width
            visible: root.kicker.length > 0
            text: root.kicker.toUpperCase()
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            font.letterSpacing: 1
          }

          Text {
            width: parent.width
            text: root.title
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.weight: Font.Medium
            elide: Text.ElideMiddle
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
        }
      }

      Rectangle {
        width: parent.width
        height: Math.round(1 * Theme.scale)
        color: Theme.surfaceHigher
      }

      Rectangle {
        width: parent.width
        height: Math.round(28 * Theme.scale)
        visible: root.inputEnabled
        radius: height / 2
        color: Theme.surfaceHigh
        border.width: input.activeFocus ? Math.round(1 * Theme.scale) : 0
        border.color: Theme.primary

        TextInput {
          id: input

          anchors.fill: parent
          anchors.leftMargin: Math.round(12 * Theme.scale)
          anchors.rightMargin: Math.round(12 * Theme.scale)
          color: Theme.text
          selectionColor: Theme.primary
          selectedTextColor: Theme.onAccent
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
          clip: true
          verticalAlignment: TextInput.AlignVCenter
          onTextChanged: root.inputEdited(text)
          Keys.onPressed: event => root.inputKeyPressed(event)

          cursorDelegate: Rectangle {
            width: Math.max(1, Math.round(Theme.scale))
            color: Theme.primary
            visible: input.activeFocus
          }

          Text {
            anchors.fill: parent
            visible: input.text.length === 0
            text: root.inputPlaceholder
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            verticalAlignment: Text.AlignVCenter
          }
        }

        HoverHandler {
          cursorShape: Qt.IBeamCursor
        }
      }

      Column {
        id: rows

        width: parent.width
        height: Math.max(root.minRows, root.entries.length) * (root.rowHeight + rows.spacing) - rows.spacing
        spacing: Math.round(2 * Theme.scale)

        Text {
          width: parent.width
          height: parent.height
          visible: root.entries.length === 0 && root.emptyText.length > 0
          text: root.emptyText
          color: Theme.overlay
          font.family: Theme.fontFamily
          font.pixelSize: Theme.fontSizeSmall
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }

        Repeater {
          model: root.entries

          delegate: Rectangle {
            id: row

            required property int index
            required property var modelData

            readonly property bool selected: row.index === root.selection

            width: body.width
            height: root.rowHeight
            radius: Theme.rowRadius
            color: row.selected ? Theme.surfaceHigh : "transparent"

            Rectangle {
              id: keycap

              anchors.left: parent.left
              anchors.leftMargin: Math.round(6 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: Math.max(root.keyWidth, keyLabel.implicitWidth + Math.round(10 * Theme.scale))
              height: Math.round(20 * Theme.scale)
              radius: Math.round(5 * Theme.scale)
              color: row.selected ? Theme.surface : Theme.surfaceHigh
              border.width: Math.round(1 * Theme.scale)
              border.color: row.selected ? Theme.yellow : Theme.surfaceHigher

              Text {
                id: keyLabel

                anchors.centerIn: parent
                text: row.modelData.key
                color: Theme.yellow
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
              }
            }

            Icon {
              id: rowIcon

              anchors.left: keycap.right
              anchors.leftMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: visible ? Math.round(18 * Theme.scale) : 0
              visible: row.modelData.icon !== undefined
              name: row.modelData.icon === undefined ? "" : row.modelData.icon
              color: row.selected ? Theme.primary : Theme.subtext
              font.pixelSize: Math.round(16 * Theme.scale)
            }

            Text {
              anchors.left: rowIcon.right
              anchors.leftMargin: rowIcon.visible ? Math.round(8 * Theme.scale) : Math.round(10 * Theme.scale)
              anchors.right: parent.right
              anchors.rightMargin: Math.round(10 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.text
              color: row.modelData.muted === true ? Theme.overlay : Theme.text
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              font.weight: row.selected ? Font.Medium : Font.Normal
              elide: root.textElide
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: Math.round(1 * Theme.scale)
        color: Theme.surfaceHigher
      }

      Text {
        width: parent.width
        text: root.hint
        color: Theme.overlay
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        horizontalAlignment: Text.AlignHCenter
      }
    }
  }
}
