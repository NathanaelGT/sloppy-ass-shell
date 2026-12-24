import QtQuick
import QtQuick.Shapes
import Quickshell
import "../theme"
import "../components"
import "../services"

Item {
  id: root

  property var launcher: null
  property bool attached: false
  property bool syncingInput: false
  property bool copiedFeedback: false

  readonly property int selectorHeight: Math.round(34 * Theme.scale)
  readonly property int paneHeight: Math.round(180 * Theme.scale)
  readonly property int panePad: Math.round(12 * Theme.scale)
  readonly property int toolbarHeight: Math.round(28 * Theme.scale)
  readonly property int edgePad: Math.round(2 * Theme.scale)

  readonly property var provider: root.launcher ? root.launcher.currentProvider : null
  readonly property var session: root.launcher ? root.launcher.providerSession : ({
      searchedTerm: "",
      searchedValues: "",
      loading: false,
      error: "",
      results: [],
      meta: ({})
    })
  readonly property string fromValue: root.launcher ? root.launcher.paramValueOf("from") : "auto"
  readonly property string toValue: root.launcher ? root.launcher.paramValueOf("to") : "en"
  readonly property var fromState: root.launcher ? root.launcher.paramStateWithError("from") : null
  readonly property var toState: root.launcher ? root.launcher.paramStateWithError("to") : null
  readonly property string detectedLang: root.session && root.session.meta && root.session.meta.detectedLang ? String(root.session.meta.detectedLang) : ""
  readonly property string detectedLabel: root.detectedLang.length > 0 && root.provider && root.provider.languageName ? root.provider.languageName(root.detectedLang) : ""
  readonly property string trimmedInput: inputEdit.text.trim()
  readonly property bool hasOutput: root.trimmedInput.length > 0 && root.session.results && root.session.results.length > 0 && root.session.error.length === 0
  readonly property string outputText: root.hasOutput ? String(root.session.results[0]) : ""
  readonly property bool showError: root.trimmedInput.length > 0 && !root.session.loading && root.session.error.length > 0
  readonly property bool canSwap: root.fromValue !== "auto" || (root.detectedLang.length > 0 && root.detectedLang !== root.toValue)
  readonly property int swapSize: Math.round(30 * Theme.scale)

  implicitHeight: layoutCol.implicitHeight + root.edgePad * 2

  function squirclePath(size) {
    const half = size / 2
    const power = 2 / 4
    const steps = 64
    let d = ""
    for (let i = 0; i < steps; i++) {
      const angle = i / steps * Math.PI * 2
      const c = Math.cos(angle)
      const s = Math.sin(angle)
      const x = half + half * Math.sign(c) * Math.pow(Math.abs(c), power)
      const y = half + half * Math.sign(s) * Math.pow(Math.abs(s), power)
      d += (i === 0 ? "M " : " L ") + x.toFixed(2) + " " + y.toFixed(2)
    }
    return d + " Z"
  }

  function goBack() {
    if (root.launcher) {
      root.launcher.clearPill()
    }
  }

  function handleShortcut(key, modifiers) {
    if (key === Qt.Key_S && (modifiers & Qt.ControlModifier) && !(modifiers & (Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier))) {
      root.swapLanguages()
      return true
    }
    return false
  }

  function handleCopyShortcut(key, modifiers, hasSelection) {
    if (key === Qt.Key_C && (modifiers & Qt.ControlModifier) && !(modifiers & (Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier)) && !hasSelection && root.hasOutput) {
      root.copyOutput()
      return true
    }
    return false
  }

  function languageLabel(code) {
    if (!code || code.length === 0) {
      return "Select language"
    }
    if (root.provider && root.provider.languageName) {
      return root.provider.languageName(code)
    }
    return code
  }

  function sourceDisplayLabel() {
    if (root.fromValue === "auto" && root.trimmedInput.length > 0 && root.detectedLabel.length > 0) {
      return "Detect · " + root.detectedLabel
    }
    return root.languageLabel(root.fromValue)
  }

  function setInputText(text) {
    const next = String(text === undefined || text === null ? "" : text)
    if (inputEdit.text === next) {
      return
    }
    root.syncingInput = true
    inputEdit.text = next
    inputEdit.cursorPosition = next.length
    root.syncingInput = false
  }

  function focusInput() {
    inputEdit.forceActiveFocus()
  }

  function triggerTranslate() {
    translateDebounce.stop()
    if (!root.launcher || root.trimmedInput.length === 0) {
      return
    }
    root.launcher.search()
  }

  function maybeRetranslate() {
    if (!root.attached || !root.launcher || root.trimmedInput.length === 0) {
      return
    }
    Qt.callLater(function () {
      if (root.launcher && root.trimmedInput.length > 0 && root.launcher.paramsReady() && root.launcher.providerDirty) {
        root.launcher.search()
      }
    })
  }

  function swapLanguages() {
    if (!root.launcher || !root.canSwap) {
      return
    }
    const nextTo = root.fromValue === "auto" ? root.detectedLang : root.fromValue
    if (!nextTo || nextTo.length === 0 || nextTo === root.toValue) {
      return
    }
    const nextFrom = root.toValue
    const prevOutput = root.outputText
    const hadOutput = root.hasOutput && prevOutput.length > 0
    translateDebounce.stop()
    root.launcher.setParams({
      from: nextFrom,
      to: nextTo
    })
    if (hadOutput) {
      root.setInputText(prevOutput)
      root.launcher.setProviderTerm(prevOutput)
    }
    if (root.launcher.dropdownOpen) {
      root.launcher.focusTerm()
    } else {
      Qt.callLater(root.focusInput)
    }
    if (root.trimmedInput.length > 0) {
      Qt.callLater(root.triggerTranslate)
    }
  }

  function copyOutput() {
    if (!root.hasOutput || root.outputText.length === 0) {
      return
    }
    Quickshell.clipboardText = root.outputText
    root.copiedFeedback = true
    copyFeedbackTimer.restart()
  }

  function clearInput() {
    translateDebounce.stop()
    root.setInputText("")
    if (root.launcher) {
      root.launcher.setProviderTerm("")
    }
    root.focusInput()
  }

  function attachLauncher() {
    if (!root.launcher || root.attached) {
      return
    }
    root.attached = true
    root.launcher.registerChip("from", fromSelector)
    root.launcher.registerChip("to", toSelector)
    Qt.callLater(function () {
      if (!root.launcher) {
        return
      }
      root.setInputText(root.launcher.providerTerm)
      root.focusInput()
      if (root.trimmedInput.length > 0) {
        root.triggerTranslate()
      }
    })
  }

  function ensureCursorVisible(flick, rect) {
    const pad = Math.round(6 * Theme.scale)
    const maxY = Math.max(0, flick.contentHeight - flick.height)
    let nextY = flick.contentY
    if (rect.y - pad < nextY) {
      nextY = rect.y - pad
    } else if (rect.y + rect.height + pad > nextY + flick.height) {
      nextY = rect.y + rect.height + pad - flick.height
    }
    flick.contentY = Math.max(0, Math.min(maxY, nextY))
  }

  function testViewState() {
    return {
      from: root.fromValue,
      to: root.toValue,
      fromLabel: root.sourceDisplayLabel(),
      toLabel: root.languageLabel(root.toValue),
      detectedLang: root.detectedLang,
      canSwap: root.canSwap,
      inputText: inputEdit.text,
      outputText: root.outputText,
      loading: root.session.loading === true,
      error: root.session.error || "",
      inputFocused: inputEdit.activeFocus,
      dropdownOpen: root.launcher ? root.launcher.dropdownOpen : false,
      copied: root.copiedFeedback
    }
  }

  onLauncherChanged: {
    if (root.launcher) {
      root.attachLauncher()
    }
  }

  onFromValueChanged: root.maybeRetranslate()
  onToValueChanged: root.maybeRetranslate()

  Component.onDestruction: {
    if (root.launcher) {
      root.launcher.unregisterChip("from")
      root.launcher.unregisterChip("to")
    }
  }

  Connections {
    target: root.launcher

    function onQueryChanged() {
      if (!root.launcher || root.launcher.syncingTerm || !root.launcher.providerMode) {
        return
      }
      const next = root.launcher.providerTerm
      if (inputEdit.text.trim() !== next) {
        root.setInputText(next)
        if (next.length > 0) {
          translateDebounce.restart()
        } else {
          translateDebounce.stop()
        }
      }
    }
  }

  Timer {
    id: translateDebounce

    interval: 450
    repeat: false
    onTriggered: root.triggerTranslate()
  }

  Timer {
    id: copyFeedbackTimer

    interval: 1500
    repeat: false
    onTriggered: root.copiedFeedback = false
  }

  component LangSelector: Rectangle {
    id: selector

    property string paramKey: ""
    property var param: root.launcher ? root.launcher.findParam(paramKey) : null
    property var valueState: null
    property string displayLabel: ""
    property bool active: root.launcher ? root.launcher.focusTarget === paramKey : false
    property bool syncing: false

    readonly property bool editorFocused: editor.activeFocus
    readonly property bool editorHasFocus: editor.focus
    readonly property string errorText: selector.valueState && selector.valueState.error ? selector.valueState.error : ""
    readonly property bool hasError: selector.errorText.length > 0

    function activateEditor() {
      const next = selector.valueState && selector.valueState.text ? String(selector.valueState.text) : ""
      if (editor.text !== next) {
        selector.syncing = true
        editor.text = next
        selector.syncing = false
      }
      editor.selectAll()
      Qt.callLater(function () {
        editor.forceActiveFocus()
        editor.selectAll()
      })
    }

    function typeText(text) {
      editor.text = String(text)
    }

    function handleKey(key, modifiers) {
      if (!root.launcher) {
        return false
      }
      if (root.handleShortcut(key, modifiers)) {
        return true
      }
      if (root.handleCopyShortcut(key, modifiers, editor.selectedText.length > 0)) {
        return true
      }
      if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
        root.launcher.onParamMoveFocus(modifiers & Qt.ShiftModifier ? -1 : 1)
        return true
      }
      if (key === Qt.Key_Return || key === Qt.Key_Enter) {
        root.launcher.candidateAccept()
        root.launcher.focusTerm()
        return true
      }
      if (key === Qt.Key_Escape) {
        root.launcher.focusTerm()
        return true
      }
      if (key === Qt.Key_Space && (modifiers & Qt.ControlModifier)) {
        root.launcher.focusTerm()
        return true
      }
      if (key >= Qt.Key_F1 && key <= Qt.Key_F8) {
        root.launcher.jumpToParam(key - Qt.Key_F1 + 1)
        return true
      }
      if (key === Qt.Key_Up || key === Qt.Key_Down) {
        root.launcher.candidateStep(key === Qt.Key_Up ? -1 : 1)
        return true
      }
      return false
    }

    onActiveChanged: {
      if (selector.active) {
        selector.activateEditor()
      }
    }

    onValueStateChanged: {
      if (selector.active && selector.valueState && selector.valueState.text !== undefined) {
        const next = String(selector.valueState.text)
        if (editor.text !== next) {
          selector.syncing = true
          editor.text = next
          selector.syncing = false
        }
      }
    }

    height: root.selectorHeight
    radius: Theme.rowRadius
    color: selector.active || selectorMouse.containsMouse ? Theme.surfaceHigh : Theme.surface
    border.width: selector.active || selector.hasError ? 1 : 0
    border.color: selector.hasError ? Theme.red : Theme.primary
    antialiasing: true

    Item {
      anchors.fill: parent
      anchors.leftMargin: root.panePad
      anchors.rightMargin: root.panePad

      Text {
        anchors.left: parent.left
        anchors.right: chevronIcon.left
        anchors.rightMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        visible: !selector.active
        text: selector.displayLabel
        color: selector.hasError ? Theme.red : Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.weight: Font.Medium
        elide: Text.ElideRight
        maximumLineCount: 1
      }

      Text {
        anchors.left: parent.left
        anchors.right: chevronIcon.left
        anchors.rightMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        visible: selector.active && editor.text.length === 0
        text: selector.displayLabel
        color: Theme.subtext
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        elide: Text.ElideRight
        maximumLineCount: 1
      }

      TextInput {
        id: editor

        anchors.left: parent.left
        anchors.right: chevronIcon.left
        anchors.rightMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        visible: selector.active
        focus: selector.active
        color: selector.hasError ? Theme.red : Theme.text
        selectionColor: Theme.primary
        selectedTextColor: Theme.onAccent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        clip: true
        onTextChanged: {
          if (!selector.syncing && root.launcher) {
            root.launcher.onParamEdited(selector.paramKey, text)
          }
        }
        Keys.onPressed: event => {
          if (selector.handleKey(event.key, event.modifiers)) {
            event.accepted = true
          }
        }
      }

      Icon {
        id: chevronIcon

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        name: selector.active ? "chevron-up" : "chevron-down"
        color: selector.active ? Theme.primary : Theme.subtext
        font.pixelSize: Theme.iconSize
      }
    }

    MouseArea {
      id: selectorMouse

      anchors.fill: parent
      hoverEnabled: true
      cursorShape: selector.active ? Qt.IBeamCursor : Qt.PointingHandCursor
      onClicked: {
        if (!root.launcher) {
          return
        }
        if (selector.active) {
          root.launcher.focusTerm()
        } else {
          root.launcher.focusParam(selector.paramKey)
        }
      }
    }
  }

  Column {
    id: layoutCol

    x: root.edgePad
    y: root.edgePad
    width: parent.width - root.edgePad * 2
    spacing: Theme.gap

    Item {
      id: selectorRow

      width: parent.width
      height: root.selectorHeight

      readonly property real selectorWidth: Math.max(1, (width - root.swapSize - Theme.gap * 2) / 2)

      LangSelector {
        id: fromSelector

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: selectorRow.selectorWidth
        paramKey: "from"
        valueState: root.fromState
        displayLabel: root.sourceDisplayLabel()
      }

      Item {
        id: swapButton

        anchors.verticalCenter: parent.verticalCenter
        x: root.launcher ? root.launcher.width / 2 + root.launcher.horizontalOffset - root.launcher.cardX - root.launcher.contentOuterPad - root.launcher.contentInset - root.edgePad - root.swapSize / 2 : (selectorRow.width - root.swapSize) / 2
        width: root.swapSize
        height: root.swapSize
        opacity: root.canSwap ? 1 : 0.45

        Shape {
          anchors.fill: parent
          preferredRendererType: Shape.CurveRenderer

          ShapePath {
            fillColor: root.canSwap && swapMouse.containsMouse ? Theme.surfaceHigh : Theme.surface
            strokeColor: "transparent"

            PathSvg {
              path: root.squirclePath(root.swapSize)
            }
          }
        }

        Icon {
          anchors.centerIn: parent
          name: "arrows-exchange"
          color: root.canSwap ? Theme.text : Theme.overlay
          font.pixelSize: Theme.iconSize
        }

        MouseArea {
          id: swapMouse

          anchors.fill: parent
          hoverEnabled: true
          enabled: root.canSwap
          cursorShape: root.canSwap ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: root.swapLanguages()
        }
      }

      LangSelector {
        id: toSelector

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: selectorRow.selectorWidth
        paramKey: "to"
        valueState: root.toState
        displayLabel: root.languageLabel(root.toValue)
      }
    }

    Row {
      id: panesRow

      width: parent.width
      spacing: Theme.gap

      readonly property real paneWidth: Math.max(1, (width - Theme.gap) / 2)

      Rectangle {
        id: inputPane

        width: panesRow.paneWidth
        height: root.paneHeight
        radius: Theme.rowRadius
        color: Theme.surface
        border.width: inputEdit.activeFocus ? 1 : 0
        border.color: Theme.primary
        antialiasing: true
        clip: true

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.IBeamCursor
          onClicked: root.focusInput()
        }

        Flickable {
          id: inputFlick

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: inputFooter.top
          anchors.leftMargin: root.panePad
          anchors.rightMargin: root.panePad
          anchors.topMargin: root.panePad
          anchors.bottomMargin: Math.round(4 * Theme.scale)
          contentWidth: width
          contentHeight: Math.max(height, inputEdit.contentHeight)
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height
          clip: true

          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            visible: inputEdit.text.length === 0
            text: "Enter text"
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge
            wrapMode: Text.Wrap
          }

          TextEdit {
            id: inputEdit

            width: inputFlick.width
            height: Math.max(inputFlick.height, contentHeight)
            color: Theme.text
            selectionColor: Theme.primary
            selectedTextColor: Theme.onAccent
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            focus: true

            onCursorRectangleChanged: root.ensureCursorVisible(inputFlick, cursorRectangle)
            onActiveFocusChanged: {
              if (activeFocus && root.launcher && !root.launcher.focusLock) {
                root.launcher.commitParam()
                root.launcher.focusTarget = "term"
                root.launcher.dropdownOpen = false
              }
            }
            onTextChanged: {
              if (root.syncingInput || !root.launcher) {
                return
              }
              root.launcher.setProviderTerm(text)
              if (text.trim().length > 0) {
                translateDebounce.restart()
              } else {
                translateDebounce.stop()
              }
            }

            Keys.onPressed: event => {
              if (!root.launcher) {
                return
              }
              if (root.handleShortcut(event.key, event.modifiers) || root.handleCopyShortcut(event.key, event.modifiers, inputEdit.selectedText.length > 0)) {
                event.accepted = true
                return
              }
              if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                if (root.hasOutput) {
                  root.copyOutput()
                  Panels.close()
                } else {
                  root.triggerTranslate()
                }
                event.accepted = true
              } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                root.launcher.onParamMoveFocus(event.modifiers & Qt.ShiftModifier ? -1 : 1)
                event.accepted = true
              } else if (event.key === Qt.Key_Backspace && inputEdit.length === 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier))) {
                root.goBack()
                event.accepted = true
              } else if (event.key === Qt.Key_Escape) {
                if (root.launcher.dropdownOpen) {
                  root.launcher.focusTerm()
                } else {
                  root.goBack()
                }
                event.accepted = true
              } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F8) {
                root.launcher.jumpToParam(event.key - Qt.Key_F1 + 1)
                event.accepted = true
              }
            }
          }
        }

        Item {
          id: inputFooter

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.leftMargin: root.panePad
          anchors.rightMargin: Math.round(6 * Theme.scale)
          anchors.bottomMargin: Math.round(6 * Theme.scale)
          height: root.toolbarHeight

          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            visible: inputEdit.text.length > 0
            text: inputEdit.text.length + " chars"
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
          }

          IconButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: inputEdit.text.length > 0
            size: root.toolbarHeight
            glyphSize: Theme.iconSize
            name: "x"
            iconColor: hovered ? Theme.text : Theme.subtext
            onClicked: root.clearInput()
          }
        }
      }

      Rectangle {
        id: outputPane

        width: panesRow.paneWidth
        height: root.paneHeight
        radius: Theme.rowRadius
        color: Theme.surface
        antialiasing: true
        clip: true

        Flickable {
          id: outputFlick

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: outputFooter.top
          anchors.leftMargin: root.panePad
          anchors.rightMargin: root.panePad
          anchors.topMargin: root.panePad
          anchors.bottomMargin: Math.round(4 * Theme.scale)
          contentWidth: width
          contentHeight: Math.max(height, outputEdit.contentHeight)
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height
          clip: true

          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            visible: root.trimmedInput.length === 0
            text: "Translation"
            color: Theme.overlay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge
            wrapMode: Text.Wrap
          }

          Row {
            anchors.left: parent.left
            anchors.top: parent.top
            spacing: Theme.gap
            visible: root.trimmedInput.length > 0 && root.session.loading && root.outputText.length === 0

            Spinner {
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Translating..."
              color: Theme.subtext
              font.family: Theme.fontFamily
              font.pixelSize: Theme.fontSizeLarge
            }
          }

          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            visible: root.showError
            text: root.session.error
            color: Theme.red
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            wrapMode: Text.Wrap
          }

          TextEdit {
            id: outputEdit

            width: outputFlick.width
            height: Math.max(outputFlick.height, contentHeight)
            visible: root.hasOutput
            text: root.outputText
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: Theme.text
            selectionColor: Theme.primary
            selectedTextColor: Theme.onAccent
            opacity: root.session.loading ? 0.5 : 1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge

            Keys.onPressed: event => {
              if (root.handleCopyShortcut(event.key, event.modifiers, outputEdit.selectedText.length > 0)) {
                event.accepted = true
              }
            }
          }
        }

        Item {
          id: outputFooter

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.leftMargin: root.panePad
          anchors.rightMargin: Math.round(6 * Theme.scale)
          anchors.bottomMargin: Math.round(6 * Theme.scale)
          height: root.toolbarHeight

          Spinner {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            visible: root.trimmedInput.length > 0 && root.session.loading && root.outputText.length > 0
            running: visible
          }

          IconButton {
            id: retryBtn

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showError
            size: root.toolbarHeight
            glyphSize: Theme.iconSize
            name: "refresh"
            iconColor: hovered ? Theme.text : Theme.subtext
            onClicked: root.triggerTranslate()
          }

          IconButton {
            id: copyBtn

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasOutput
            size: root.toolbarHeight
            glyphSize: Theme.iconSize
            name: root.copiedFeedback ? "check" : "copy"
            iconColor: root.copiedFeedback ? Theme.green : (hovered ? Theme.text : Theme.subtext)
            onClicked: root.copyOutput()
          }
        }
      }
    }
  }
}
