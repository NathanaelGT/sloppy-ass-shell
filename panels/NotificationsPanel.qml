import QtQuick
import QtQuick.Effects
import Quickshell
import "../theme"
import "../components"
import "../services"

PanelBase {
  id: root

  panelName: "notifications"
  align: "center"
  animateCardHeight: true
  animateCardWidth: true
  cardWidth: Panels.clusterWidth(root.screenId) + root.contentOuterPad * 2
  horizontalOffset: Panels.clusterRight(root.screenId) - Math.round((root.width - root.cardWidth) / 2) - root.cardWidth + root.contentOuterPad
  pillWell: true
  scrollDriver: notifScroll
  gutterData: ScrollGutter {
    id: notifGutter

    track: notifScroll

    y: root.viewportY + listWrap.y - root.scrollY
    height: notificationList.height
  }
  readonly property int budgetCount: 5
  readonly property real minCardHeight: Math.round(16 * Theme.scale) + Math.round(8 * Theme.scale) + Math.max(cardMetric.implicitHeight, Math.round(16 * Theme.scale)) + Math.round(20 * Theme.scale) + Math.round(8 * Theme.scale)

  property int layoutEpoch: 0

  function resetLayout() {
    root.layoutEpoch += 1
  }

  readonly property var items: {
    const epoch = root.layoutEpoch
    const active = Notifs.active && Notifs.active.values ? Notifs.active.values : []
    const history = NotifStore.history
    const entries = []
    for (let i = 0; i < active.length; i++) {
      const n = active[i]
      const ts = Notifs.timeOf(n)
      entries.push({
        active: true,
        notification: n,
        id: n.id,
        sortId: Number(n.id) || 0,
        ts: ts,
        day: NotifStore.dayLabel(ts),
        appName: n.appName || "",
        appIcon: n.appIcon || "",
        desktopEntry: n.desktopEntry || "",
        summary: n.summary || "",
        body: n.body || "",
        urgency: n.urgency,
        transient: n.transient === true,
        actionTexts: n.actions ? n.actions.map(a => a.text) : [],
        imageSource: n.image || ""
      })
    }
    for (let i = 0; i < history.length; i++) {
      const e = history[i]
      entries.push({
        active: false,
        id: e.id,
        sortId: Number(e.id) || 0,
        ts: e.ts,
        day: NotifStore.dayLabel(e.ts),
        appName: e.appName || "",
        appIcon: e.appIcon || "",
        desktopEntry: e.desktopEntry || "",
        summary: e.summary || "",
        body: e.body || "",
        urgency: e.urgency,
        transient: e.transient === true,
        actionTexts: [],
        imageSource: "",
        hasImage: e.hasImage
      })
    }
    const stacks = NotifStacks.stacksFor(entries)
    for (let i = 0; i < stacks.length; i++) {
      stacks[i].firstInDay = i === 0 || stacks[i - 1].day !== stacks[i].day
      stacks[i].lastInDay = i === stacks.length - 1 || stacks[i + 1].day !== stacks[i].day
    }
    return stacks
  }

  property bool modelFrozen: false
  property bool thawPending: false
  property var frozenItems: []
  readonly property var sourceItems: root.modelFrozen ? root.frozenItems : root.items
  property var displayItems: []
  property var cardHeights: []
  property bool metricsReady: false
  property bool applyingItems: false

  function applyItems() {
    if (!root.metricsReady) {
      return
    }
    root.cardHeights = cardMetrics.cardHeights(root.sourceItems, root.contentInnerWidth)
    root.applyingItems = true
    root.displayItems = root.sourceItems
    root.restoreScrollAnchor()
    root.applyingItems = false
  }

  function freezeModel() {
    if (root.modelFrozen) {
      return
    }
    root.frozenItems = root.items
    root.modelFrozen = true
  }

  function thawModel() {
    if (!root.modelFrozen) {
      return
    }
    root.closingIndex = -1
    root.thawPending = false
    root.modelFrozen = false
  }

  function thawWhenSettled() {
    root.thawPending = true
    root.settleModel()
  }

  property int closingIndex: -1
  property real closingHeight: 0
  readonly property var scrollRowHeights: {
    if (root.closingIndex < 0) {
      return root.cardHeights
    }
    const out = root.cardHeights.slice()
    out[root.closingIndex] = root.closingHeight
    return out
  }
  readonly property bool scrollBusy: notifScroll.animating || notifScroll.dragActive

  property string scrollAnchorKey: ""
  property int scrollAnchorIndex: -1
  property string scrollAnchorLead: ""
  property real scrollAnchorInset: 0
  property real scrollAnchorHeight: 0

  function leadKey(stack) {
    const lead = stack.members[0]
    return [lead.ts, lead.appName, lead.summary, lead.body].join("\u001f")
  }

  function captureScrollAnchor() {
    if (root.applyingItems || !notificationList.visible || notificationList.count === 0) {
      return
    }
    const position = notifScroll.position()
    const index = notifScroll.rowAt(position)
    if (index >= root.displayItems.length) {
      return
    }
    root.scrollAnchorKey = root.displayItems[index].key
    root.scrollAnchorLead = root.leadKey(root.displayItems[index])
    root.scrollAnchorIndex = index
    root.scrollAnchorInset = position - notifScroll.rowOffsets[index]
    root.scrollAnchorHeight = root.cardHeights[index]
  }

  function restoreScrollAnchor() {
    if (root.displayItems.length === 0 || root.scrollAnchorIndex < 0) {
      return
    }
    let target = root.displayItems.findIndex(item => item.key === root.scrollAnchorKey)
    if (target < 0) {
      target = root.displayItems.findIndex(item => root.leadKey(item) === root.scrollAnchorLead)
    }
    let inset = root.scrollAnchorInset
    if (target < 0) {
      target = Math.min(root.scrollAnchorIndex, root.displayItems.length - 1)
      inset = 0
    } else if (inset > 0 && root.leadKey(root.displayItems[target]) !== root.scrollAnchorLead) {
      inset = Math.max(0, inset + root.cardHeights[target] - root.scrollAnchorHeight)
    }
    notifScroll.beginDrag()
    notifScroll.moveTo(Math.min(notifScroll.maxScroll, notifScroll.rowOffsets[target] + inset))
  }

  function checkEnd() {
    if (!NotifStore.ready || NotifStore.exhausted || NotifStore.loadingMore || root.closingCount > 0 || root.clearing || notifScroll.dragActive) {
      return
    }
    if (notifScroll.maxScroll > 0 && notifScroll.position() >= notifScroll.maxScroll - 0.5) {
      NotifStore.loadMore()
    }
  }

  function settleModel() {
    if (root.scrollBusy || root.clearing || (root.closingCount > 0 && !root.thawPending)) {
      return
    }
    root.thawModel()
    root.checkEnd()
  }

  onScrollBusyChanged: {
    if (root.scrollBusy) {
      root.freezeModel()
    } else {
      Qt.callLater(root.settleModel)
    }
  }

  readonly property real listBudget: {
    if (root.displayItems.length === 0) {
      return 0
    }
    if (root.displayItems.length < root.budgetCount) {
      return root.minCardHeight * root.budgetCount + Theme.gap * (root.budgetCount - 1)
    }
    let sum = 0
    for (let i = 0; i < root.budgetCount; i++) {
      sum += root.cardHeights[i]
    }
    return sum + Theme.gap * (root.budgetCount - 1)
  }
  readonly property real listChrome: root.contentPad + root.contentOuterPad + root.contentInset + headerCard.implicitHeight + Theme.gap
  readonly property real listHeight: Math.max(0, Math.min(root.listBudget, root.maxCardHeight - root.listChrome))

  function gutterDebug() {
    const g = notifGutter.mapToItem(null, 0, 0)
    return {
      x: g.x,
      y: g.y,
      w: notifGutter.width,
      h: notifGutter.height,
      visible: notifGutter.visible,
      enabled: notifGutter.hitEnabled(),
      engaged: notifGutter.engaged,
      maxScroll: notifScroll.maxScroll
    }
  }

  function testScrollTo(position) {
    notifScroll.snap()
    notifScroll.moveTo(Math.max(0, Math.min(notifScroll.maxScroll, position)))
  }

  function testScrollState() {
    let topIndex = -1
    for (let y = 1; y < 48 && topIndex < 0; y += 4) {
      topIndex = notificationList.indexAt(0, notificationList.contentY + y)
    }
    const first = notificationList.itemAtIndex(0)
    const last = notificationList.itemAtIndex(notificationList.count - 1)
    let heightMismatches = 0
    for (let i = 0; i < notificationList.count; i++) {
      const item = notificationList.itemAtIndex(i)
      if (item && !item.closing && item.implicitHeight !== root.cardHeights[i]) {
        heightMismatches += 1
      }
    }
    return {
      position: notifScroll.position(),
      contentLength: notifScroll.contentLength,
      heightMismatches: heightMismatches,
      contentY: notificationList.contentY,
      contentHeight: notificationList.contentHeight,
      viewportHeight: notificationList.height,
      count: notificationList.count,
      maxScroll: notifScroll.maxScroll,
      thumbY: notifScroll.thumbY,
      thumbHeight: notifScroll.thumbHeight,
      dragIndex: notifScroll.dragIndex,
      gutter: root.gutterDebug(),
      topIndex: topIndex,
      firstCardY: first ? first.y : null,
      lastEnd: last ? last.y + last.height : null
    }
  }

  property bool undoArmed: false
  property bool restoring: false
  property bool clearing: false
  property int closingCount: 0
  readonly property int clearSlideMs: 180
  readonly property int clearStagger: Math.round(clearSlideMs * 0.2)

  function clearAll() {
    if (root.clearing) {
      return
    }
    try {
      root.clearAllInner()
    } catch (e) {
      Notifs.lastError = "clearAll: " + String(e) + " | " + (e && e.stack ? e.stack : "")
      root.clearing = false
    }
  }

  function clearAllInner() {
    root.clearing = true
    root.freezeModel()
    const visible = []
    for (let i = 0; i < notificationList.count; i++) {
      const d = notificationList.itemAtIndex(i)
      if (!d || d.closing) {
        continue
      }
      const y = d.y - notificationList.contentY
      if (y + d.height > 0 && y < notificationList.height) {
        visible.push({
          d: d,
          y: y
        })
      }
    }
    visible.sort((a, b) => b.y - a.y)
    let lastDelay = 0
    for (let i = 0; i < visible.length; i++) {
      lastDelay = i * root.clearStagger
      visible[i].d.beginClear(lastDelay)
    }
    clearTimer.interval = lastDelay + root.clearSlideMs + 60
    clearTimer.restart()
  }

  function finalizeClear() {
    Notifs.dismissAll()
    NotifStore.clearHistory()
    root.restoring = false
    root.undoArmed = true
    undoTimer.restart()
    root.clearing = false
    root.thawModel()
  }

  function undoClear() {
    root.restoring = true
    undoTimer.stop()
    NotifStore.undoClear(() => {
      root.restoring = false
      root.undoArmed = false
    })
  }

  onOpenChanged: {
    if (root.open) {
      NotifStore.markSeen()
      notifScroll.snap()
      notifScroll.moveTo(0)
      root.scrollAnchorKey = ""
      root.scrollAnchorIndex = -1
    }
  }

  Component.onCompleted: {
    root.metricsReady = true
    root.applyItems()
  }

  onSourceItemsChanged: root.applyItems()
  onContentInnerWidthChanged: root.applyItems()

  Connections {
    target: notificationList

    function onMovementStarted() {
      notifScroll.snap()
    }

    function onContentYChanged() {
      root.checkEnd()
      if (notificationList.contentY !== 0) {
        root.captureScrollAnchor()
      } else {
        scrollAnchorTimer.restart()
      }
    }
  }

  Timer {
    id: scrollAnchorTimer

    interval: 200
    onTriggered: root.captureScrollAnchor()
  }

  PanelHeader {
    id: headerCard

    title: "Notifications"

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "DND"
      color: Notifs.dnd ? Theme.yellow : Theme.subtext
      font.family: Theme.fontFamily
      font.pixelSize: Theme.fontSizeSmall
      font.bold: Notifs.dnd
    }

    Switch {
      anchors.verticalCenter: parent.verticalCenter
      checked: Notifs.dnd
      track: Theme.surface
      onToggled: Notifs.dnd = !Notifs.dnd
    }

    Timer {
      id: undoTimer

      interval: 10000
      onTriggered: root.undoArmed = false
    }

    Timer {
      id: clearTimer

      interval: 0
      onTriggered: root.finalizeClear()
    }

    IconButton {
      size: Math.round(28 * Theme.scale)
      glyphSize: Theme.fontSize
      name: root.undoArmed ? "arrow-back-up" : "trash"
      iconColor: Theme.overlay
      bgColor: Theme.surface
      visible: root.displayItems.length > 0 || root.undoArmed
      onClicked: {
        if (root.undoArmed && !root.restoring) {
          root.undoClear()
        } else if (!root.undoArmed) {
          root.clearAll()
        }
      }
    }
  }

  PlaceholderCard {
    shown: root.sourceItems.length === 0
    instant: Notifs.dnd
    icon: Notifs.dnd ? "bell-off" : "bell"
    text: !NotifStore.ready ? "Loading" : Notifs.dnd ? "Do not disturb" : "No notifications"
    rolling: !NotifStore.ready
  }

  Text {
    id: cardMetric

    visible: false
    text: "X"
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    font.bold: true
  }

  NotificationCardMetrics {
    id: cardMetrics
  }

  Item {
    id: listWrap

    width: root.contentInnerWidth
    height: root.listHeight

    ListView {
      id: notificationList
      visible: root.displayItems.length > 0
      anchors.fill: parent
      model: root.displayItems
      spacing: Theme.gap
      reuseItems: true
      clip: true
      cacheBuffer: 0
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds

      delegate: Column {
        id: notificationRow

        required property var modelData
        required property int index

        property bool closing: false
        property bool keepHeader: false
        property real collapse: 1
        property int clearDelay: 0
        property var closeTarget: null
        property bool closeDone: false
        property string itemKey: ""

        readonly property var lead: modelData.members[0]
        readonly property bool active: modelData.active
        readonly property bool thumbVisible: cardMetrics.hasThumb(lead)
        readonly property real fullHeight: root.cardHeights[index] ?? implicitHeight
        readonly property real headerSpace: dayHeader.visible ? dayHeader.height + spacing : 0

        function runCloseTarget() {
          if (closeDone || !closeTarget) {
            return
          }
          closeDone = true
          const members = closeTarget.members
          for (let i = 0; i < members.length; i++) {
            if (members[i].active) {
              members[i].notification.dismiss?.()
            } else {
              NotifStore.removeEntry(members[i].id)
            }
          }
        }

        function resetRow() {
          closeAnim.stop()
          rowClearAnim.stop()
          notificationRow.runCloseTarget()
          if (closing) {
            root.closingCount -= 1
          }
          closing = false
          closeDone = false
          keepHeader = false
          collapse = 1
          closeTarget = null
          opacity = 1
          rowContent.opacity = 1
          notificationSlide.x = 0
          dayHeader.opacity = 1
          itemKey = modelData.key
          notificationRow.syncImage()
        }

        function beginClose(actionIndex) {
          const invoking = actionIndex >= 0 && !closing && !root.clearing && notificationRow.lead.active
          const willClose = !closing && root.closingCount === 0 && !root.clearing && !(invoking && modelData.count > 1)
          if (willClose) {
            root.freezeModel()
          }
          if (invoking) {
            notificationRow.lead.notification.actions[actionIndex].invoke()
          }
          if (!willClose) {
            return
          }
          closing = true
          closeDone = false
          closeTarget = modelData
          keepHeader = modelData.firstInDay && !modelData.lastInDay
          root.closingCount += 1
          root.closingHeight = height
          root.closingIndex = index
          closeAnim.start()
        }

        function beginClear(delay) {
          if (closing) {
            return
          }
          clearDelay = delay
          rowClearAnim.start()
        }

        function syncImage() {
          if (!notificationRow.lead.active && notificationRow.lead.hasImage) {
            NotifStore.requestImage(notificationRow.lead.id)
          }
        }

        Component.onDestruction: {
          if (closing) {
            root.closingCount -= 1
          }
        }

        ListView.onPooled: {
          if (closing) {
            notificationRow.runCloseTarget()
            if (!root.clearing) {
              Qt.callLater(root.thawModel)
            }
            closing = false
            root.closingCount -= 1
          }
        }

        ListView.onReused: {
          notificationRow.resetRow()
        }

        Component.onCompleted: {
          notificationRow.itemKey = modelData.key
          notificationRow.syncImage()
        }

        onModelDataChanged: {
          if (notificationRow.itemKey === "" || notificationRow.itemKey === notificationRow.modelData.key) {
            notificationRow.syncImage()
            return
          }
          notificationRow.resetRow()
        }
        onHeightChanged: if (closing && root.closingIndex === index) {
          root.closingHeight = height
        }

        SequentialAnimation {
          id: rowClearAnim

          PauseAnimation {
            duration: notificationRow.clearDelay
          }

          ParallelAnimation {
            NumberAnimation {
              target: notificationSlide
              property: "x"
              to: notificationRow.width
              duration: root.clearSlideMs
              easing.type: Easing.InCubic
            }

            NumberAnimation {
              target: notificationRow
              property: "opacity"
              to: 0
              duration: root.clearSlideMs
              easing.type: Easing.InCubic
            }
          }
        }

        SequentialAnimation {
          id: closeAnim

          ParallelAnimation {
            NumberAnimation {
              target: notificationSlide
              property: "x"
              to: notificationRow.width
              duration: 180
              easing.type: Easing.InCubic
            }

            NumberAnimation {
              target: rowContent
              property: "opacity"
              to: 0
              duration: 180
              easing.type: Easing.InCubic
            }

            NumberAnimation {
              target: dayHeader
              property: "opacity"
              to: notificationRow.keepHeader ? 1 : 0
              duration: 180
              easing.type: Easing.InCubic
            }
          }

          NumberAnimation {
            target: notificationRow
            property: "collapse"
            to: 0
            duration: 200
            easing.type: Easing.OutCubic
          }

          ScriptAction {
            script: {
              notificationRow.runCloseTarget()
              if (!root.clearing) {
                Qt.callLater(root.thawWhenSettled)
              }
            }
          }
        }

        width: notificationList.width
        height: closing ? (keepHeader ? Math.max(0, headerSpace + collapse * (fullHeight - headerSpace + notificationList.spacing) - notificationList.spacing) : Math.max(0, collapse * (fullHeight + notificationList.spacing) - notificationList.spacing)) : fullHeight
        spacing: cardMetrics.blockGap

        SectionHeader {
          id: dayHeader

          visible: notificationRow.modelData ? notificationRow.modelData.firstInDay : false
          label: notificationRow.modelData ? notificationRow.modelData.day : ""
        }

        Column {
          id: rowContent

          transform: Translate {
            id: notificationSlide
          }

          HoverHandler {
            id: cardHover
          }

          width: parent.width
          spacing: cardMetrics.blockGap

          Item {
            width: parent.width
            height: cardMetrics.titleHeight

            Image {
              id: appIcon

              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: Math.round(16 * Theme.scale)
              height: width
              sourceSize: Qt.size(width, height)
              asynchronous: true
              source: Quickshell.iconPath(AppIcons.forNotification(notificationRow.lead.appIcon, notificationRow.lead.desktopEntry, notificationRow.lead.appName), "dialog-information")
            }

            IconButton {
              id: closeButton

              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              size: Math.round(16 * Theme.scale)
              glyphSize: Theme.fontSizeSmall
              name: "x"
              iconColor: Theme.overlay
              opacity: notificationRow.active || cardHover.hovered ? 1 : 0
              onClicked: notificationRow.beginClose(-1)
            }

            Rectangle {
              id: countChip

              visible: notificationRow.modelData.count > 1
              anchors.right: closeButton.left
              anchors.rightMargin: Math.round(8 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: countLabel.implicitWidth + Math.round(10 * Theme.scale)
              height: countLabel.implicitHeight + Math.round(2 * Theme.scale)
              radius: height / 2
              color: Theme.surfaceHigher

              Text {
                id: countLabel

                anchors.centerIn: parent
                text: notificationRow.modelData.count
                color: Theme.subtext
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
              }
            }

            Text {
              id: appName

              anchors.left: appIcon.right
              anchors.leftMargin: Math.round(6 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(implicitWidth, parent.width * 0.4)
              text: notificationRow.lead.appName
              color: Theme.subtext
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              elide: Text.ElideRight
            }

            Text {
              id: threadName

              anchors.left: appName.right
              anchors.leftMargin: Math.round(6 * Theme.scale)
              anchors.right: countChip.visible ? countChip.left : closeButton.left
              anchors.rightMargin: Math.round(6 * Theme.scale)
              anchors.verticalCenter: parent.verticalCenter
              text: notificationRow.lead.summary
              color: Theme.text
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeSmall
              font.bold: true
              elide: Text.ElideRight
            }
          }

          Rectangle {
            width: parent.width
            height: innerCol.implicitHeight + cardMetrics.cardPad * 2
            radius: Math.round(12 * Theme.scale)
            color: Theme.surface
            antialiasing: true

            Column {
              id: innerCol

              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: cardMetrics.cardPad
              spacing: cardMetrics.memberGap

              Repeater {
                model: notificationRow.modelData.members

                delegate: Column {
                  required property var modelData
                  required property int index

                  width: innerCol.width
                  spacing: cardMetrics.memberGap

                  Item {
                    width: parent.width
                    height: Math.max(leadThumb.visible ? leadThumb.height : 0, blockBody.implicitHeight, blockTime.implicitHeight)

                    Rectangle {
                      id: leadThumb

                      visible: index === 0 && notificationRow.thumbVisible
                      anchors.left: parent.left
                      anchors.top: parent.top
                      width: cardMetrics.thumbSize
                      height: width
                      radius: Math.round(10 * Theme.scale)
                      color: Theme.surfaceHigh
                      clip: true

                      Loader {
                        anchors.fill: parent
                        active: leadThumb.visible

                        sourceComponent: Item {
                          Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                              maskEnabled: true
                              maskSource: leadThumbMask
                              maskSpreadAtMin: 1.0
                              maskThresholdMin: 0.5
                            }

                            Image {
                              anchors.fill: parent
                              fillMode: Image.PreserveAspectCrop
                              sourceSize: Qt.size(leadThumb.width, leadThumb.height)
                              source: notificationRow.lead.active ? notificationRow.lead.imageSource : NotifStore.imageUrlFor(notificationRow.lead.id) || ""
                              visible: notificationRow.lead.active || source !== ""
                            }
                          }

                          Rectangle {
                            id: leadThumbMask

                            anchors.fill: parent
                            visible: false
                            radius: leadThumb.radius
                            color: "white"
                            antialiasing: true
                            layer.enabled: true
                          }

                          Spinner {
                            anchors.centerIn: parent
                            visible: !notificationRow.lead.active && NotifStore.imageUrlFor(notificationRow.lead.id) === ""
                            running: visible
                          }
                        }
                      }
                    }

                    Text {
                      id: blockTime

                      anchors.right: parent.right
                      anchors.top: parent.top
                      text: cardMetrics.timeText(notificationRow.modelData.members, index)
                      color: Theme.subtext
                      font.family: Theme.fontFamily
                      font.pixelSize: Theme.fontSizeSmall
                    }

                    Column {
                      id: blockBody

                      anchors.left: leadThumb.visible ? leadThumb.right : parent.left
                      anchors.leftMargin: leadThumb.visible ? cardMetrics.thumbGap : 0
                      anchors.right: blockTime.left
                      anchors.rightMargin: cardMetrics.timeGap
                      anchors.top: parent.top
                      spacing: Math.round(2 * Theme.scale)

                      Text {
                        width: parent.width
                        visible: text.length > 0
                        text: modelData.body
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                        maximumLineCount: cardMetrics.bodyLines(modelData)
                        elide: Text.ElideRight
                      }
                    }
                  }

                  Rectangle {
                    visible: index < notificationRow.modelData.members.length - 1
                    width: parent.width
                    height: cardMetrics.separatorHeight
                    color: Theme.surfaceHigher
                  }
                }
              }

              Row {
                visible: notificationRow.active && notificationRow.lead.actionTexts.length > 0
                spacing: Math.round(6 * Theme.scale)

                Repeater {
                  model: Math.min(3, notificationRow.lead.actionTexts.length)

                  delegate: BarButton {
                    required property int modelData

                    implicitWidth: actionLabel.implicitWidth + Math.round(16 * Theme.scale)
                    onClicked: notificationRow.beginClose(modelData)
                    Text {
                      id: actionLabel

                      anchors.centerIn: parent
                      text: notificationRow.lead.actionTexts[modelData]
                      color: Theme.text
                      font.family: Theme.fontFamily
                      font.pixelSize: Theme.fontSizeSmall
                    }
                  }
                }
              }
            }
          }
        }
      }

      TopCutCorners {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        visible: notifScroll.rowPosition > 0
        color: root.contentColor
        z: 100
      }
    }

    SmoothScroll {
      id: notifScroll

      target: notificationList
      rowHeights: root.scrollRowHeights
      anchors.fill: notificationList
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      onWheel: event => {
        notifScroll.wheel(event)
        event.accepted = true
      }
    }
  }
}
