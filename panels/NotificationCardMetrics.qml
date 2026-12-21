import QtQuick
import "../theme"
import "../components"

Item {
  id: root

  readonly property int blockGap: Math.round(8 * Theme.scale)
  readonly property int titleHeight: Math.round(22 * Theme.scale)
  readonly property int cardPad: Math.round(10 * Theme.scale)
  readonly property int memberGap: Math.round(6 * Theme.scale)
  readonly property int separatorHeight: 1
  readonly property int thumbSize: Math.round(44 * Theme.scale)
  readonly property int thumbGap: Math.round(10 * Theme.scale)
  readonly property int timeGap: Math.round(6 * Theme.scale)

  property var bodyHeights: ({})
  property var timeSizes: ({})
  property real measuredWidth: -1

  visible: false

  function hasThumb(member) {
    return member.active ? String(member.imageSource || "").length > 0 : member.hasImage
  }

  function bodyLines(member) {
    return member.active ? 3 : 2
  }

  function isDayBreak(members, index) {
    return index > 0 && members[index].day !== members[index - 1].day
  }

  function timeText(members, index) {
    const time = Qt.formatTime(new Date(members[index].ts * 1000), "HH:mm")
    return root.isDayBreak(members, index) ? members[index].day + " · " + time : time
  }

  function timeSize(text) {
    if (root.timeSizes[text] === undefined) {
      timeProbe.text = text
      root.timeSizes[text] = Qt.size(timeProbe.implicitWidth, timeProbe.implicitHeight)
    }
    return root.timeSizes[text]
  }

  function bodyHeight(body, width, lines) {
    if (body.length === 0) {
      return 0
    }
    const key = lines + "\u001f" + width + "\u001f" + body
    if (root.bodyHeights[key] === undefined) {
      bodyProbe.width = width
      bodyProbe.maximumLineCount = lines
      bodyProbe.text = body
      root.bodyHeights[key] = bodyProbe.implicitHeight
    }
    return root.bodyHeights[key]
  }

  function memberHeight(members, index, width) {
    const member = members[index]
    const thumb = index === 0 && root.hasThumb(member)
    const time = root.timeSize(root.timeText(members, index))
    const bodyWidth = width - (thumb ? root.thumbSize + root.thumbGap : 0) - time.width - root.timeGap
    const separator = index < members.length - 1 ? root.memberGap + root.separatorHeight : 0
    return Math.max(thumb ? root.thumbSize : 0, root.bodyHeight(member.body, bodyWidth, root.bodyLines(member)), time.height) + separator
  }

  function cardHeight(stack, width) {
    const members = stack.members
    let height = root.titleHeight + root.blockGap + root.cardPad * 2 + root.memberGap * (members.length - 1)
    for (let i = 0; i < members.length; i++) {
      height += root.memberHeight(members, i, width - root.cardPad * 2)
    }
    if (stack.active && members[0].actionTexts.length > 0) {
      height += root.memberGap + actionProbe.implicitHeight
    }
    if (stack.firstInDay) {
      height += dayProbe.implicitHeight + root.blockGap
    }
    return height
  }

  function cardHeights(stacks, width) {
    if (width !== root.measuredWidth) {
      root.bodyHeights = {}
      root.measuredWidth = width
    }
    const out = []
    for (let i = 0; i < stacks.length; i++) {
      out.push(root.cardHeight(stacks[i], width))
    }
    return out
  }

  Text {
    id: bodyProbe

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSizeSmall
    wrapMode: Text.WordWrap
    elide: Text.ElideRight
  }

  Text {
    id: timeProbe

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSizeSmall
  }

  SectionHeader {
    id: dayProbe
  }

  BarButton {
    id: actionProbe
  }
}
