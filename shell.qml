//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "theme"
import "services"
import "components"
import "bar"
import "panels"
import "osd"
import "lock"
import "drivers"

ShellRoot {
  id: root

  property string lastReloadError: ""
  property bool suppressReloadPopup: false

  Component.onCompleted: Quickshell.watchFiles = false

  QtObject {
    property bool engineKeepalive: IdleEngine.running
    property bool phoneSharesKeepalive: PhoneShares.listening
    property bool transfersKeepalive: Transfers.listening
    property string headphoneParkKeepalive: HeadphonePark.trigger
  }

  function workToast(urgency, title, body) {
    Quickshell.execDetached(["notify-send", "-a", "opencode", "-u", urgency, title, body])
  }

  function explorerCall(callback) {
    if (!TestDriver.active) {
      return null
    }
    const panel = TestDriver.panel("explorer")
    if (!panel || !panel.open) {
      return null
    }
    return callback(panel)
  }

  Connections {
    target: Quickshell

    function onReloadFailed(errorString) {
      root.lastReloadError = errorString
      if (root.suppressReloadPopup) {
        Quickshell.inhibitReloadPopup()
      }
    }

    function onReloadCompleted() {
      root.lastReloadError = ""
    }
  }

  IpcHandler {
    target: "notify"

    function send(body: string, urgency: string): void {
      root.workToast(urgency.length > 0 ? urgency : "normal", "Agent", body)
    }
  }

  IpcHandler {
    id: shellIpc

    target: "shell"

    function setIdle(state: bool): void {
      Idle.manual = state
    }

    function setLocked(state: bool): void {
      Notifs.locked = state
    }

    function lock(): void {
      LockState.requestLock()
    }

    function setCaffeine(state: bool): void {
      IdleEngine.caffeine = state
    }

    function caffeine(): bool {
      return IdleEngine.caffeine
    }

    function setNoLock(state: bool): void {
      IdleEngine.noLock = state
    }

    function noLock(): bool {
      return IdleEngine.noLock
    }

    function locked(): bool {
      return LockState.sessionLocked
    }

    function wakeScreen(): void {
      LockState.wakeScreen()
    }

    function toggleSlowPanels(): real {
      Panels.animSlowdown = Panels.animSlowdown === 1 ? 5 : 1
      return Panels.animSlowdown
    }

    function launcher(): void {
      Panels.toggle("launcher", Hypr.focusedScreenName)
    }

    function power(): void {
      Panels.toggle("power", Hypr.focusedScreenName)
    }

    function dashboard(): void {
      Panels.toggle("dashboard", Hypr.focusedScreenName)
    }

    function network(): void {
      Panels.toggle("network", Hypr.focusedScreenName)
    }

    function bluetooth(): void {
      Panels.toggle("bluetooth", Hypr.focusedScreenName)
    }

    function devices(): void {
      Panels.toggle("devices", Hypr.focusedScreenName)
    }

    function volumePanel(): void {
      Panels.toggle("volume", Hypr.focusedScreenName)
    }

    function battery(): void {
      Panels.toggle("battery", Hypr.focusedScreenName)
    }

    function music(): void {
      Panels.toggle("music", Hypr.focusedScreenName)
    }

    function notifications(): void {
      Panels.toggle("notifications", Hypr.focusedScreenName)
    }

    function windowSwitcher(): void {
      Panels.cycle("window-switcher", Hypr.focusedScreenName)
    }

    function explorer(): void {
      Panels.toggle("explorer", Hypr.focusedScreenName)
    }

    function explorerReveal(path: string): void {
      Panels.explorerReveal = path
      Panels.open("explorer", Panels.panel === "explorer" ? Panels.screenName : Hypr.focusedScreenName)
    }

    function close(): void {
      Panels.close()
    }

    function reload(): bool {
      if (LockState.sessionLocked) {
        return false
      }
      Quickshell.reload(false)
      return true
    }

    function volumeUp(): void {
      Audio.changeVolume(0.05)
      showVolume()
    }

    function volumeDown(): void {
      Audio.changeVolume(-0.05)
      showVolume()
    }

    function volumeMute(): void {
      Audio.toggleMute()
      showVolume()
    }

    function micMute(): void {
      Audio.toggleMicMute()
      Osd.show(Audio.micMuted ? "microphone-off" : "microphone", Audio.micMuted ? "Muted" : "Unmuted", -1)
    }

    function brightnessUp(): void {
      Brightness.change(0.05)
    }

    function brightnessDown(): void {
      Brightness.change(-0.05)
    }

    function extBrightnessUp(): void {
      Brightness.changeExt(0.02)
    }

    function extBrightnessDown(): void {
      Brightness.changeExt(-0.02)
    }

    function mediaPlayPause(): void {
      if (Media.active) {
        Media.active.togglePlaying()
      }
    }

    function mediaNext(): void {
      if (Media.active) {
        Media.active.next()
      }
    }

    function mediaPrevious(): void {
      if (Media.active) {
        Media.active.previous()
      }
    }

    function screenshotRegion(): void {
      Screenshot.region()
    }

    function screenshotWindow(): void {
      Screenshot.activeWindow()
    }

    function screenshotMonitor(): void {
      Screenshot.focusedMonitor()
    }

    function screenshotAll(): void {
      Screenshot.allMonitors()
    }

    function screenshotAnnotate(): void {
      Screenshot.annotate()
    }

    function notificationsClear(): void {
      Notifs.dismissAll()
    }

    function showVolume(): void {
      const glyph = Audio.muted || Audio.volume <= 0 ? "volume-off" : Audio.volume < 0.34 ? "volume-1" : Audio.volume < 0.67 ? "volume-2" : "volume-3"
      Osd.show(glyph, Math.round(Audio.volume * 100) + "%", Audio.muted ? 0 : Audio.volume, true)
    }

    function showBrightness(): void {
      Osd.show(Brightness.level > 0.5 ? "sun-high" : "sun-low", Math.round(Brightness.level * 100) + "%", Brightness.level)
    }
  }

  Connections {
    target: Brightness

    function onUpdated() {
      shellIpc.showBrightness()
    }
  }

  Variants {
    model: [
      {
        name: "launcher",
        description: "Toggle the launcher"
      },
      {
        name: "explorer",
        description: "Toggle the explorer"
      },
      {
        name: "windowSwitcher",
        description: "Cycle the window switcher"
      },
      {
        name: "battery",
        description: "Toggle the battery panel"
      },
      {
        name: "volumeUp",
        description: "Raise the volume"
      },
      {
        name: "volumeDown",
        description: "Lower the volume"
      },
      {
        name: "volumeMute",
        description: "Mute the output"
      },
      {
        name: "micMute",
        description: "Mute the microphone"
      },
      {
        name: "brightnessUp",
        description: "Raise the laptop brightness"
      },
      {
        name: "brightnessDown",
        description: "Lower the laptop brightness"
      },
      {
        name: "extBrightnessUp",
        description: "Raise the external monitor brightness"
      },
      {
        name: "extBrightnessDown",
        description: "Lower the external monitor brightness"
      },
      {
        name: "mediaPlayPause",
        description: "Play or pause media"
      },
      {
        name: "mediaNext",
        description: "Next track"
      },
      {
        name: "mediaPrevious",
        description: "Previous track"
      }
    ]
    delegate: Component {
      GlobalShortcut {
        required property var modelData

        name: modelData.name
        description: modelData.description
        onPressed: shellIpc[modelData.name]()
      }
    }
  }

  IpcHandler {
    target: "test"

    function enabled(): bool {
      return TestDriver.active
    }

    function setActive(enabled: bool): bool {
      TestDriver.active = enabled
      return TestDriver.active
    }

    function workState(): string {
      return JSON.stringify({
        active: TestDriver.active,
        watchFiles: Quickshell.watchFiles
      })
    }

    function reloadError(): string {
      return JSON.stringify({
        error: root.lastReloadError
      })
    }

    function setWatchFiles(state: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      Quickshell.watchFiles = state
      return Quickshell.watchFiles
    }

    function iconIndex(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        theme: ThemeIcons.themeName(),
        loaded: ThemeIcons.loaded,
        scanDone: ThemeIcons.scanDone,
        count: Object.keys(ThemeIcons.names).length,
        scanning: ThemeIcons.scanning,
        firefox: ThemeIcons.has("firefox"),
        terminal: ThemeIcons.has("utilities-terminal")
      })
    }

    function appIcon(appId: string): string {
      if (!TestDriver.active) {
        return "{}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel) {
        return "{}"
      }
      const app = DesktopEntries.byId(appId)
      return JSON.stringify({
        icon: app && app.icon ? app.icon : "",
        resolved: app ? panel.testAppIcon(app, appId) : ""
      })
    }

    function appimageState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        indexLoaded: AppImages.indexLoaded,
        resolved: Object.keys(AppImages.resolved).length,
        queued: AppImages.queue.length,
        available: AppImages.available.length,
        paths: AppImages.available.map(function (a) {
          return a.path
        })
      })
    }

    function reloadNow(hard: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      if (LockState.sessionLocked) {
        return false
      }
      root.lastReloadError = ""
      Quickshell.reload(hard === true)
      return true
    }

    function beginWork(): string {
      TestDriver.active = true
      root.suppressReloadPopup = true
      root.lastReloadError = ""
      root.workToast("normal", "opencode", "test mode on")
      return JSON.stringify({
        active: TestDriver.active,
        watchFiles: Quickshell.watchFiles
      })
    }

    function endWork(): string {
      root.suppressReloadPopup = false
      TestDriver.active = false
      root.workToast("low", "opencode", "testing done — all yours")
      return JSON.stringify({
        active: TestDriver.active,
        watchFiles: Quickshell.watchFiles
      })
    }

    function openVolume(screen: string): bool {
      if (!TestDriver.active) {
        return false
      }
      Panels.open("volume", screen ? screen : "eDP-1")
      return true
    }

    function queueState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testQueueState()
      state.enabled = true
      return JSON.stringify(state)
    }

    function queueDrag(from: int, to: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const moved = panel.testQueueDrag(from, to)
      moved.enabled = true
      moved.open = true
      return JSON.stringify(moved)
    }

    function queueDragHold(from: int, to: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const moved = panel.testQueueDragHold(from, to)
      moved.enabled = true
      moved.open = true
      return JSON.stringify(moved)
    }

    function queueDrop(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      panel.testQueueDrop()
      return JSON.stringify({
        enabled: true,
        open: true,
        dropped: true
      })
    }

    function queueDragEdge(edge: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      panel.testQueueDragEdge(edge)
      return JSON.stringify({
        enabled: true,
        open: true,
        edge: edge
      })
    }

    function queueDragY(y: real): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      panel.testQueueDragUpdate(y)
      return JSON.stringify({
        enabled: true,
        open: true,
        y: y
      })
    }

    function queueCancel(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      panel.testQueueCancel()
      return JSON.stringify({
        enabled: true,
        open: true,
        cancelled: true
      })
    }

    function queueRects(index: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rects = panel.testControlRects(index)
      if (!rects) {
        return "{\"enabled\":true,\"open\":true,\"empty\":true}"
      }
      rects.enabled = true
      rects.open = true
      return JSON.stringify(rects)
    }

    function queueSwipe(index: int, offset: int, release: bool): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testSwipe(index, offset, release)
      if (!state) {
        return "{\"enabled\":true,\"open\":true,\"empty\":true}"
      }
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function queueRelease(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testSwipeRelease()
      if (!state) {
        return "{\"enabled\":true,\"open\":true,\"empty\":true}"
      }
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function musicRouteState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testRouteState()
      state.enabled = true
      return JSON.stringify(state)
    }

    function musicRouteOpen(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify({
        enabled: true,
        open: true,
        popup: panel.testRouteOpen()
      })
    }

    function musicRoute(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testRouteTo(name)
    }

    function closePanel(): bool {
      if (!TestDriver.active) {
        return false
      }
      Panels.close()
      return true
    }

    function dashState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("dashboard")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return panel.testDashState()
    }

    function dashPick(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("dashboard")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testDashPick(index)
    }

    function dashPlayerOpen(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("dashboard")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testDashPlayerOpen()
    }

    function dashMonth(delta: int): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("dashboard")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testDashMonth(delta)
    }

    function clockAltTime(enabled: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      ClockState.showAltTime = enabled
      return ClockState.showAltTime
    }

    function musicPillState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const pill = TestDriver.panel("musicPill", screen)
      if (!pill) {
        return "{\"enabled\":true,\"found\":false}"
      }
      return JSON.stringify({
        enabled: true,
        screen: screen,
        showTitle: pill.showTitle,
        showingTitle: pill.showingTitle,
        merged: pill.merged,
        x: pill.x,
        width: pill.width,
        playing: Mpd.state === "play"
      })
    }

    function bellPillState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const pill = TestDriver.panel("bellPill", screen)
      if (!pill) {
        return "{\"enabled\":true,\"found\":false}"
      }
      const banner = TestDriver.panel("banner", screen)
      return JSON.stringify({
        enabled: true,
        screen: screen,
        glyph: pill.glyphName,
        count: pill.count,
        unread: pill.unread,
        badgeOpacity: pill.badgeOpacity,
        x: pill.x,
        width: pill.width,
        iconDock: banner ? banner.iconDock : 0,
        bannerScreen: pill.bannerScreen,
        phase: Notifs.bannerPhase
      })
    }

    function clockPillState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const pill = TestDriver.panel("clockPill", screen)
      if (!pill) {
        return "{\"enabled\":true,\"found\":false}"
      }
      return JSON.stringify({
        enabled: true,
        screen: screen,
        opacity: pill.clockOpacity,
        x: pill.x,
        merged: pill.merged
      })
    }

    function volumeState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const nameEditor = panel.activeNameEditor
      const percentEditor = panel.activePercentEditor
      const editor = nameEditor ? nameEditor : percentEditor
      return JSON.stringify({
        enabled: true,
        open: true,
        editing: editor !== null && editor !== undefined,
        editorKind: nameEditor ? "name" : (percentEditor ? "percent" : ""),
        displayText: editor ? (nameEditor ? editor.text : String(Math.round(editor.percent))) : "",
        draft: editor ? editor.testDraft : "",
        caret: editor ? editor.testCursorPosition : -1
      })
    }

    function deviceNames(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const names = panel.testDeviceNames()
      names.enabled = true
      names.open = true
      return JSON.stringify(names)
    }

    function editorRect(text: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rect = panel.testEditorRect(text)
      if (!rect) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.open = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function priorityOrder(kind: string): string {
      if (!TestDriver.active) {
        return "[]"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "[]"
      }
      return JSON.stringify(panel.testPriorityOrder(kind))
    }

    function priorityMove(kind: string, name: string, target: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testPriorityMove(kind, name, target)
    }

    function appOrder(): string {
      if (!TestDriver.active) {
        return "[]"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "[]"
      }
      return JSON.stringify(panel.testAppOrder())
    }

    function appMove(name: string, target: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testMoveApp(name, target)
    }

    function beginName(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      const editor = panel.testFindEditor(text)
      if (!editor) {
        return false
      }
      editor.begin()
      return true
    }

    function setDraft(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open || !panel.activeEditor) {
        return false
      }
      panel.activeEditor.testSetText(text)
      return true
    }

    function dispatch(x: real, y: real): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "no-panel"
      }
      return panel.testDispatch(x, y)
    }

    function commit(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open || !panel.activeEditor) {
        return false
      }
      panel.activeEditor.testCommit()
      return true
    }

    function cancelEdit(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open || !panel.activeEditor) {
        return false
      }
      panel.activeEditor.testCancel()
      return true
    }

    function beginDevicePercent(kind: string, text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      const editor = panel.testFindDevicePercentEditor(kind, text)
      if (!editor) {
        return false
      }
      editor.begin()
      return true
    }

    function beginAppPercent(app: string, index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      const editor = panel.testFindAppPercentEditor(app, index)
      if (!editor) {
        return false
      }
      editor.begin()
      return true
    }

    function devicePercentRect(kind: string, text: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rect = panel.testDevicePercentRect(kind, text)
      if (!rect) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.open = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function appPercentRect(app: string, index: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rect = panel.testAppPercentRect(app, index)
      if (!rect) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.open = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function nodeName(text: string): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testNodeName(text)
    }

    function clearAlias(node: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testClearAlias(node)
    }

    function openPanel(name: string, screen: string): bool {
      if (!TestDriver.active) {
        return false
      }
      Panels.open(name, screen ? screen : "eDP-1")
      return true
    }

    function prewarm(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      Panels.prewarm(name)
      return true
    }

    function prewarmClear(): bool {
      if (!TestDriver.active) {
        return false
      }
      Panels.clearPrewarm()
      return true
    }

    function panelState(name: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel(name)
      if (!panel || !panel.open) {
        return JSON.stringify({
          enabled: true,
          open: false,
          screen: ""
        })
      }
      return JSON.stringify({
        enabled: true,
        open: true,
        screen: panel.screenId,
        stemEnabled: panel.stemEnabled,
        stemX: panel.stemX,
        stemProgress: panel.stemProgress,
        cardX: panel.cardX,
        cardWidth: panel.cardWidth
      })
    }

    function osdState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const target = screen && screen.length > 0 ? screen : "eDP-1"
      const item = TestDriver.osd(target)
      if (!item) {
        return JSON.stringify({
          enabled: true,
          found: false,
          pin: Osd.pinScreen,
          pinHeld: Osd.pinHeld
        })
      }
      return JSON.stringify({
        enabled: true,
        found: true,
        screen: item.screenId,
        shown: item.shown,
        exiting: item.exiting,
        slide: item.slide,
        y: item.cardY,
        width: item.cardWidth,
        height: item.osdHeight,
        maskWidth: item.maskWidth,
        maskHeight: item.maskHeight,
        windowVisible: item.visible,
        pin: Osd.pinScreen,
        pinHeld: Osd.pinHeld,
        osdVisible: Osd.visible
      })
    }

    function osdShow(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      Osd.show("volume-3", "50%", 0.5, true)
      return JSON.stringify({
        enabled: true,
        focused: Hypr.focusedScreenName,
        pin: Osd.pinScreen
      })
    }

    function switcherState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("window-switcher")
      if (!panel) {
        return JSON.stringify({
          enabled: true,
          open: false
        })
      }
      return JSON.stringify({
        enabled: true,
        open: panel.open,
        screen: panel.screenId,
        selected: panel.selected,
        count: panel.items.length,
        items: panel.items.map(function (t) {
          return {
            address: t.address,
            title: panel.displayName(t)
          }
        })
      })
    }

    function switcherStep(): string {
      if (!TestDriver.active) {
        return "false"
      }
      Panels.cycle("window-switcher", "eDP-1")
      return "true"
    }

    function explorerState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const state = root.explorerCall(panel => panel.testState())
      if (!state) {
        return "{\"enabled\":true,\"open\":false}"
      }
      state.enabled = true
      return JSON.stringify(state)
    }

    function explorerCacheState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const state = root.explorerCall(panel => panel.testCacheState())
      return JSON.stringify(state || {
        open: false
      })
    }

    function explorerMove(delta: int): bool {
      return root.explorerCall(panel => panel.testMove(delta)) === true
    }

    function explorerSelect(name: string): bool {
      return root.explorerCall(panel => panel.testSelect(name)) === true
    }

    function explorerTableOpen(name: string): bool {
      return root.explorerCall(panel => panel.testTableOpen(name)) === true
    }

    function explorerTableSort(column: int): bool {
      return root.explorerCall(panel => panel.testTableSort(column)) === true
    }

    function explorerTablePage(page: int): bool {
      return root.explorerCall(panel => panel.testTablePage(page)) === true
    }

    function explorerTableFilter(text: string): bool {
      return root.explorerCall(panel => panel.testTableFilter(text)) === true
    }

    function explorerEnter(): bool {
      return root.explorerCall(panel => panel.testEnter()) === true
    }

    function explorerLeave(): bool {
      return root.explorerCall(panel => panel.testLeave()) === true
    }

    function explorerScrollEnd(): bool {
      return root.explorerCall(panel => panel.testScrollEnd()) === true
    }

    function explorerNavigate(path: string): bool {
      return root.explorerCall(panel => panel.testNavigate(path)) === true
    }

    function explorerMotion(name: string): bool {
      return root.explorerCall(panel => panel.testMotion(name)) === true
    }

    function explorerHome(): bool {
      return root.explorerCall(panel => panel.testHome()) === true
    }

    function explorerBack(): bool {
      return root.explorerCall(panel => panel.testBack()) === true
    }

    function explorerHidden(value: bool): bool {
      return root.explorerCall(panel => panel.testHidden(value)) === true
    }

    function explorerSearch(query: string): bool {
      return root.explorerCall(panel => panel.testSearch(query)) === true
    }

    function explorerSearchCommit(): bool {
      return root.explorerCall(panel => panel.testSearchCommit()) === true
    }

    function explorerSearchCancel(): bool {
      return root.explorerCall(panel => panel.testSearchCancel()) === true
    }

    function explorerSearchStep(direction: string): bool {
      return root.explorerCall(panel => panel.testSearchStep(direction)) === true
    }

    function explorerSort(key: string): bool {
      return root.explorerCall(panel => panel.testSort(key)) === true
    }

    function explorerLinemode(mode: string): bool {
      return root.explorerCall(panel => panel.testLinemode(mode)) === true
    }

    function explorerKey(text: string): bool {
      return root.explorerCall(panel => panel.testKey(text)) === true
    }

    function explorerRow(index: int, column: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const row = root.explorerCall(panel => panel.testRow(index, column ? column : "current"))
      if (!row) {
        return "{\"enabled\":true,\"found\":false}"
      }
      row.enabled = true
      row.found = true
      return JSON.stringify(row)
    }

    function explorerBookmarkState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        enabled: true,
        loaded: Bookmarks.loaded,
        slots: Bookmarks.dump()
      })
    }

    function explorerBookmark(): bool {
      return root.explorerCall(panel => panel.testBookmark()) === true
    }

    function explorerBookmarkOverlay(value: bool): bool {
      return root.explorerCall(panel => panel.testBookmarkOverlay(value)) === true
    }

    function explorerBookmarkMove(delta: int): bool {
      return root.explorerCall(panel => panel.testBookmarkMove(delta)) === true
    }

    function explorerBookmarkReorder(delta: int): bool {
      return root.explorerCall(panel => panel.testBookmarkReorder(delta)) === true
    }

    function explorerBookmarkDelete(): bool {
      return root.explorerCall(panel => panel.testBookmarkDelete()) === true
    }

    function explorerBookmarkJump(number: int): bool {
      return root.explorerCall(panel => panel.testBookmarkJump(number)) === true
    }

    function explorerActionOpen(): bool {
      return root.explorerCall(panel => panel.testActionOpen()) === true
    }

    function explorerActionOpenCurrent(): bool {
      return root.explorerCall(panel => panel.testActionOpenCurrent()) === true
    }

    function explorerActionMove(delta: int): bool {
      return root.explorerCall(panel => panel.testActionMove(delta)) === true
    }

    function explorerActionRun(letter: string): bool {
      return root.explorerCall(panel => panel.testActionRun(letter)) === true
    }

    function explorerActionClose(): bool {
      return root.explorerCall(panel => panel.testActionClose()) === true
    }

    function explorerPhoneSend(index: int): bool {
      return root.explorerCall(panel => panel.testPhoneSend(index)) === true
    }

    function explorerZoxide(query: string): bool {
      return root.explorerCall(panel => panel.testZoxide(query)) === true
    }

    function explorerZoxideMove(delta: int): bool {
      return root.explorerCall(panel => panel.testZoxideMove(delta)) === true
    }

    function explorerZoxideAccept(): bool {
      return root.explorerCall(panel => panel.testZoxideAccept()) === true
    }

    function explorerZoxidePick(index: int): bool {
      return root.explorerCall(panel => panel.testZoxidePick(index)) === true
    }

    function explorerZoxideClose(): bool {
      return root.explorerCall(panel => panel.testZoxideClose()) === true
    }

    function musicState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      return JSON.stringify({
        enabled: true,
        open: panel !== null && panel !== undefined && panel.open,
        connected: Mpd.connected,
        version: Mpd.version,
        state: Mpd.state,
        song: Mpd.song,
        elapsed: Mpd.elapsed,
        volume: Mpd.volume,
        displayVolume: Mpd.displayVolume,
        streamStable: Mpd.streamStable,
        repeat: Mpd.repeat,
        random: Mpd.random,
        single: Mpd.single,
        queueLength: Mpd.queue.length,
        queue: Mpd.queue,
        musicDir: Mpd.musicDir,
        artUrl: Mpd.artUrl,
        socketPath: Mpd.socketPath
      })
    }

    function musicSocket(path: string): bool {
      if (!TestDriver.active) {
        return false
      }
      Mpd.setSocket(path)
      return true
    }

    function musicCmd(cmd: string): string {
      if (!TestDriver.active) {
        return "inactive"
      }
      const at = cmd.indexOf("@")
      const screen = at >= 0 ? cmd.slice(at + 1) : ""
      const base = at >= 0 ? cmd.slice(0, at) : cmd
      if (base === "toggle") {
        Mpd.toggle(screen)
      } else if (base === "play") {
        if (Mpd.state !== "play") {
          Mpd.toggle(screen)
        }
      } else if (base === "pause") {
        if (Mpd.state === "play") {
          Mpd.toggle(screen)
        }
      } else if (base === "next") {
        Mpd.next(screen)
      } else if (base === "prev") {
        Mpd.prev(screen)
      } else if (base === "shuffle") {
        Mpd.setRandomWeighted(!Mpd.weightedRandom)
      } else if (base === "refresh") {
        Mpd.refresh()
      } else if (base.startsWith("play ")) {
        Mpd.playIndex(parseInt(base.slice(5)), screen)
      } else if (base.startsWith("seek ")) {
        Mpd.seek(parseFloat(base.slice(5)))
      } else if (base.startsWith("volume ")) {
        Mpd.setVolume(parseFloat(base.slice(7)))
      } else if (base.startsWith("repeat ")) {
        Mpd.setRepeat(base.slice(7) === "on")
      } else if (base.startsWith("random ")) {
        Mpd.setRandom(base.slice(7) === "on")
      } else if (base.startsWith("single ")) {
        Mpd.setSingle(base.slice(7) === "on")
      } else {
        return "unknown"
      }
      return "ok"
    }

    function musicTab(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return false
      }
      panel.switchTab(index)
      return true
    }

    function folderState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testFolderState()
      state.enabled = true
      return JSON.stringify(state)
    }

    function folderNavigate(path: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testFolderNavigate(path)
    }

    function folderSearch(query: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testFolderSearch(query)
    }

    function folderRowRect(index: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("music")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rect = panel.testFolderRowRect(index)
      if (!rect) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.open = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function toggleSection(section: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleSection(section)
    }

    function setSectionExpanded(section: string, state: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetSection(section, state)
    }

    function setAppExpanded(app: string, state: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetApp(app, state)
    }

    function appRows(app: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rows = panel.testAppRows(app)
      if (!rows) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      return JSON.stringify({
        enabled: true,
        open: true,
        found: true,
        rows: rows
      })
    }

    function routeStream(app: string, index: int, target: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testRouteStream(app, index, target)
    }

    function toggleApp(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      panel.toggleApp(name)
      return true
    }

    function pinDevice(kind: string, text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testPinDevice(kind, text)
    }

    function defaultDevice(kind: string, text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testDefaultDevice(kind, text)
    }

    function currentDevice(kind: string): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testCurrentDevice(kind)
    }

    function appNames(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const names = panel.testAppNames()
      return JSON.stringify({
        enabled: true,
        open: true,
        apps: names
      })
    }

    function toggleStreamPin(app: string, index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleStreamPin(app, index)
    }

    function pinApp(app: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("volume")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testPinApp(app)
    }

    function wifiState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testWifiState()
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function wifiBeginPass(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testBeginPassword(name)
    }

    function wifiSetPass(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetPassword(text)
    }

    function wifiPassEcho(): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testPasswordEcho()
    }

    function wifiShowToggle(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleShowPassword()
    }

    function wifiPassRect(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const rect = panel.testPasswordRect()
      if (!rect) {
        return "{\"enabled\":true,\"open\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.open = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function wifiPassSubmit(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSubmitPassword()
    }

    function wifiForgetAsk(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testAskForget(name)
    }

    function wifiForgetConfirm(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testConfirmForget()
    }

    function wifiForgetCancel(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testCancelForget()
    }

    function wifiExpand(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleExpanded(name)
    }

    function wifiAutoToggle(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleAutoConnect(name)
    }

    function wifiQrToggle(name: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleSharing(name)
    }

    function wifiSpeedtest(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleSpeedtest()
    }

    function wifiSpeedtestMock(phase: string, down: real, up: real): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testMockSpeedtest(phase, down, up)
    }

    function wifiSpeedtestPreload(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testPreloadSpeedtest()
    }

    function wifiSectionToggle(section: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.toggleSection(section)
    }

    function wifiSectionSet(section: string, state: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetSection(section, state)
    }

    function wifiScanOpen(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testScanOpen()
    }

    function wifiScanClose(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testScanClose()
    }

    function wifiScanState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testScanState()
      state.enabled = true
      state.openPanel = panel.open
      return JSON.stringify(state)
    }

    function wifiScanDecode(file: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testScanDecodeFile(file)
    }

    function wifiScanJoin(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testScanJoin()
    }

    function wifiScanPaste(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("network")
      if (!panel || !panel.open) {
        return false
      }
      return panel.pasteScan()
    }

    function devicesState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("devices")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testDevicesState()
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function devicesAction(key: string, action: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("devices")
      if (!panel || !panel.open) {
        return false
      }
      return panel.runAction(key, action)
    }

    function devicesEdit(key: string, action: string, value: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("devices")
      if (!panel || !panel.open) {
        return false
      }
      return panel.editAction(key, action, value)
    }

    function devicesDrop(key: string, url: string, imageName: string, linkTarget: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("devices")
      if (!panel || !panel.open) {
        return false
      }
      return panel.dropOn(key, [url], imageName, null, linkTarget)
    }

    function devicesRefresh(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("devices")
      if (!panel || !panel.open) {
        return false
      }
      Drivers.refreshAll(ConnectedDevices.devices)
      return true
    }

    function headphoneParkState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        enabled: true,
        trigger: HeadphonePark.trigger,
        connected: HeadphonePark.headphonesConnected,
        parkedMode: RedmiHeadphones.parkedMode,
        parkStep: RedmiHeadphones.parkStep,
        mode: RedmiHeadphones.mode,
        error: RedmiHeadphones.error
      })
    }

    function headphonePark(trigger: string): bool {
      if (!TestDriver.active || (trigger !== "lock" && trigger !== "screen")) {
        return false
      }
      HeadphonePark.park(trigger)
      return true
    }

    function headphoneRestore(trigger: string): bool {
      if (!TestDriver.active) {
        return false
      }
      HeadphonePark.restore(trigger)
      return true
    }

    function bluetoothState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testBluetoothState()
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function bluetoothSectionToggle(section: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleSection(section)
    }

    function bluetoothSectionSet(section: string, state: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetSection(section, state)
    }

    function bluetoothExpand(address: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleExpanded(address)
    }

    function bluetoothRemoveAsk(address: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testAskRemove(address)
    }

    function bluetoothRemoveConfirm(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testConfirmRemove()
    }

    function bluetoothRemoveCancel(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testCancelRemove()
    }

    function bluetoothTrusted(address: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleTrusted(address)
    }

    function bluetoothConnected(address: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("bluetooth")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testToggleConnected(address)
    }

    function panelRect(name: string, screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const rect = TestDriver.panelRect(name, screen)
      if (!rect) {
        return "{\"enabled\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function barState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const bar = TestDriver.bar(screen ? screen : "eDP-1")
      if (!bar) {
        return "{\"enabled\":true,\"found\":false}"
      }
      return JSON.stringify(bar.testState())
    }

    function hyprState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        enabled: true,
        fullscreen: Hypr.fullscreenMap,
        tileless: Hypr.tilelessMap,
        workspace: Hypr.workspaceMap,
        special: Hypr.specialMap
      })
    }

    function barRect(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const rect = TestDriver.barRect(screen)
      if (!rect) {
        return "{\"enabled\":true,\"found\":false}"
      }
      rect.enabled = true
      rect.found = true
      return JSON.stringify(rect)
    }

    function shotRect(rect): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      if (!rect) {
        return "{\"enabled\":true,\"found\":false}"
      }
      const shot = TestDriver.runShot(rect)
      shot.enabled = true
      shot.found = true
      return JSON.stringify(shot)
    }

    function shotPanel(name: string, screen: string): string {
      return shotRect(TestDriver.panelRect(name, screen))
    }

    function shotBar(screen: string): string {
      return shotRect(TestDriver.barRect(screen))
    }

    function shotOsd(screen: string): string {
      return shotRect(TestDriver.osdRect(screen))
    }

    function shotPoll(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const result = TestDriver.shotResult
      result.enabled = true
      return JSON.stringify(result)
    }

    function launcherQuery(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetQuery(text)
    }

    function launcherSelect(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSelect(index)
    }

    function launcherState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testState()
      state.enabled = true
      state.open = true
      return JSON.stringify(state)
    }

    function launcherEval(expression: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify(panel.testEval(expression))
    }

    function launcherKitty(command: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify(panel.testKittyArgv(command))
    }

    function launcherActivate(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testActivate()
    }

    function launcherDebug(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const debug = panel.testDebug()
      debug.enabled = true
      debug.open = true
      return JSON.stringify(debug)
    }

    function launcherFavorite(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testFavorite()
    }

    function launcherBackspace(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testBackspace()
    }

    function launcherVisibleTarget(offset: int): int {
      if (!TestDriver.active) {
        return -2
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return -2
      }
      return panel.testVisibleTarget(offset)
    }

    function launcherProviderMock(key: string, payload: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProviderMock(key, payload)
    }

    function launcherParamState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testParams()
      state.enabled = true
      state.open = true
      state.candidates = panel.testParamCandidates()
      return JSON.stringify(state)
    }

    function launcherSetParam(key: string, text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testSetParam(key, text)
    }

    function launcherFocusParam(key: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testFocusParam(key)
    }

    function launcherFocusTerm(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testFocusTerm()
    }

    function launcherParamFocus(direction: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testMoveParamFocus(direction)
    }

    function launcherCandidateStep(direction: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testCandidateStep(direction)
    }

    function launcherCandidateAccept(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testPickParam(0)
    }

    function launcherParamKey(name: string, modifier: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testParamKey(name, modifier)
    }

    function launcherTypeParam(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testTypeParam(text)
    }

    function launcherProviderUrl(key: string): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testProviderUrl(key)
    }

    function launcherValidate(spec: string, raw: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("launcher")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const parsed = JSON.parse(spec)
      return JSON.stringify(panel.testValidate(parsed, raw))
    }

    function procFilter(text: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProcFilter(text)
    }

    function memPage(page: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testMemPage(page)
    }

    function procSlash(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProcSlash()
    }

    function procEscape(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProcEscape()
    }

    function procFilterState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      const state = panel.testProcFilterState()
      state.enabled = true
      return JSON.stringify(state)
    }

    function procRows(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify(panel.testProcRows())
    }

    function procMenu(row: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProcMenu(row)
    }

    function procMenuState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify(panel.testProcMenuState())
    }

    function procMenuInvoke(index: int): string {
      if (!TestDriver.active) {
        return ""
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return ""
      }
      return panel.testProcMenuInvoke(index)
    }

    function procMenuClose(): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testProcMenuClose()
    }

    function procRowRect(row: int): string {
      if (!TestDriver.active) {
        return "{}"
      }
      const panel = TestDriver.panel("battery")
      if (!panel || !panel.open) {
        return "{}"
      }
      const local = panel.testProcRowRect(row)
      if (!local) {
        return "{}"
      }
      const mon = TestDriver.monitorRect(panel.screenId)
      if (!mon) {
        return "{}"
      }
      return JSON.stringify({
        x: mon.x + Math.round(local.x),
        y: mon.y + Math.round(local.y),
        width: Math.round(local.width),
        height: Math.round(local.height),
        monitor: mon.name
      })
    }

    function trayItems(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const all = SystemTray.items
      const values = all ? all.values : []
      const items = []
      for (let i = 0; i < values.length; i++) {
        if (values[i].status !== Status.Passive) {
          items.push({
            index: items.length,
            id: values[i].id,
            title: values[i].title,
            hasMenu: values[i].hasMenu
          })
        }
      }
      return JSON.stringify({
        enabled: true,
        items: items
      })
    }

    function trayOpen(index: int, screen: string, anchorX: int): bool {
      if (!TestDriver.active) {
        return false
      }
      const all = SystemTray.items
      const values = all ? all.values : []
      const items = []
      for (let i = 0; i < values.length; i++) {
        if (values[i].status !== Status.Passive) {
          items.push(values[i])
        }
      }
      const item = items[index]
      if (!item || !item.hasMenu) {
        return false
      }
      Panels.openTray(item, anchorX === undefined ? -1 : anchorX, screen ? screen : "eDP-1")
      return true
    }

    function trayState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("tray", screen ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify(panel.testTrayState())
    }

    function trayExpand(index: int, screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("tray", screen ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return "{\"enabled\":true,\"open\":false}"
      }
      return JSON.stringify({
        enabled: true,
        open: true,
        expanded: panel.testTrayExpand(index)
      })
    }

    function trayInvoke(index: int, screen: string): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      const panel = TestDriver.panel("tray", screen ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return "no-panel"
      }
      return panel.testTrayInvoke(index)
    }

    function trayRowRect(index: int, screen: string): string {
      if (!TestDriver.active) {
        return "{}"
      }
      const panel = TestDriver.panel("tray", screen ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return "{}"
      }
      const local = panel.testTrayRowRect(index)
      if (!local) {
        return "{}"
      }
      const mon = TestDriver.monitorRect(screen ? screen : "eDP-1")
      if (!mon) {
        return "{}"
      }
      return JSON.stringify({
        x: mon.x + Math.round(local.x),
        y: mon.y + Math.round(local.y),
        width: Math.round(local.width),
        height: Math.round(local.height),
        monitor: mon.name
      })
    }

    function notifScrollState(screen: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("notifications", screen && screen.length > 0 ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return JSON.stringify({
          enabled: true,
          open: false
        })
      }
      return JSON.stringify(Object.assign({
        enabled: true,
        open: true
      }, panel.testScrollState()))
    }

    function notifScrollTo(position: real, screen: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("notifications", screen && screen.length > 0 ? screen : "eDP-1")
      if (!panel || !panel.open) {
        return false
      }
      panel.testScrollTo(position)
      return true
    }

    function notifState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const model = Notifs.active
      const vals = model && model.values ? model.values : []
      const act = []
      for (let i = 0; i < vals.length; i++) {
        const n = vals[i]
        act.push({
          id: n.id,
          app: n.appName,
          summary: n.summary,
          body: n.body,
          urgency: n.urgency,
          sticky: Notifs.isSticky(n),
          remaining: Notifs.remainingFor(n),
          hoverPause: Notifs.hoverPaused(n)
        })
      }
      const recs = []
      for (let i = 0; i < Notifs.records.length; i++) {
        recs.push({
          body: Notifs.records[i].snap.body,
          remaining: Math.round(Notifs.records[i].remaining),
          sticky: Notifs.records[i].sticky
        })
      }
      return JSON.stringify({
        enabled: true,
        dnd: Notifs.dnd,
        idle: Notifs.idle,
        locked: Notifs.locked,
        lastError: Notifs.lastError,
        recordCount: Notifs.records.length,
        records: recs,
        activeCount: act.length,
        active: act,
        unread: NotifStore.unreadCount,
        lastSeen: NotifStore.lastSeen,
        ready: NotifStore.ready,
        exhausted: NotifStore.exhausted,
        historyCount: NotifStore.history.length
      })
    }

    function bannerState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const b = Notifs.bannerSelected
      const rows = []
      for (let i = 0; i < Notifs.bannerRows.length; i++) {
        const r = Notifs.bannerRows[i]
        rows.push({
          app: r.snap.appName,
          summary: r.snap.summary,
          urgency: r.snap.urgency
        })
      }
      const base = {
        enabled: true,
        present: Notifs.bannerVisible,
        phase: Notifs.bannerPhase,
        count: Notifs.bannerCount,
        more: Notifs.bannerMore,
        rows: rows,
        selectedIndex: Notifs.selectedIndex(),
        critical: Notifs.bannerCritical,
        criticalRemaining: Math.round(Notifs.bannerCriticalRemaining),
        remaining: Math.round(Notifs.bannerRemaining),
        suppressed: Notifs.bannerSuppressed(),
        deferred: Notifs.bannerDeferred,
        acknowledged: Notifs.bannerAcknowledged,
        hover: Notifs.bannerHover,
        unread: NotifStore.unreadCount
      }
      const panel = TestDriver.panel("banner", "eDP-1")
      if (panel) {
        base.metrics = panel.testMetrics()
      }
      if (!b) {
        return JSON.stringify(base)
      }
      const acts = []
      for (let j = 0; j < b.snap.actions.length; j++) {
        acts.push(b.snap.actions[j])
      }
      base.app = b.snap.appName
      base.summary = b.snap.summary
      base.body = b.snap.body
      base.urgency = b.snap.urgency
      base.actions = acts
      base.hasImage = String(b.snap.image || "").length > 0
      return JSON.stringify(base)
    }

    function bannerShot(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const rect = TestDriver.panelRect("banner", "eDP-1")
      if (!rect) {
        return JSON.stringify({
          enabled: true,
          found: false
        })
      }
      const shot = TestDriver.runShot(rect)
      shot.enabled = true
      shot.found = true
      return JSON.stringify(shot)
    }

    function bannerDismiss(): bool {
      if (!TestDriver.active) {
        return false
      }
      return Notifs.dismissBannerSelected()
    }

    function bannerSelect(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      return Notifs.selectBannerIndex(index)
    }

    function bannerSelectRow(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      return Notifs.selectBannerRow(index)
    }

    function bannerDismissRow(index: int): bool {
      if (!TestDriver.active) {
        return false
      }
      return Notifs.dismissBannerRow(index)
    }

    function bannerInvoke(zone: string): bool {
      if (!TestDriver.active) {
        return false
      }
      const panel = TestDriver.panel("banner", "eDP-1")
      if (!panel || !panel.open) {
        return false
      }
      return panel.testInvoke(zone)
    }

    function bannerHold(enabled: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      Notifs.setBannerHold(enabled)
      return Notifs.bannerHold
    }

    function bannerHover(enabled: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      Notifs.setBannerHover(enabled)
      return Notifs.bannerHover
    }

    function bannerAdvance(ms: int): bool {
      if (!TestDriver.active) {
        return false
      }
      Notifs.advanceBanner(ms)
      return true
    }

    function bannerDismissAll(): bool {
      if (!TestDriver.active) {
        return false
      }
      Notifs.dismissAll()
      return true
    }

    function notifQuery(sql: string): bool {
      if (!TestDriver.active) {
        return false
      }
      NotifStore.runRaw(sql)
      return true
    }

    function notifDnd(enabled: bool): bool {
      if (!TestDriver.active) {
        return false
      }
      Notifs.dnd = enabled
      return Notifs.dnd
    }

    function notifRaw(): string {
      if (!TestDriver.active) {
        return "{}"
      }
      return JSON.stringify({
        seq: NotifStore.rawSeq,
        code: NotifStore.rawCode,
        out: NotifStore.lastRaw
      })
    }

    function notifStacks(payload: string): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      let parsed = null
      if (payload && payload.length > 0) {
        try {
          parsed = JSON.parse(payload)
        } catch (e) {
          return JSON.stringify({
            enabled: true,
            error: String(e)
          })
        }
      }
      if (!parsed || !parsed.entries) {
        const panel = TestDriver.panel("notifications", parsed && parsed.screen ? parsed.screen : "eDP-1")
        if (!panel || !panel.open) {
          return JSON.stringify({
            enabled: true,
            open: false
          })
        }
        const stacks = []
        for (let i = 0; i < panel.displayItems.length; i++) {
          const item = panel.displayItems[i]
          const members = []
          for (let j = 0; j < item.members.length; j++) {
            members.push({
              body: item.members[j].body,
              ts: item.members[j].ts,
              day: item.members[j].day,
              active: item.members[j].active
            })
          }
          stacks.push({
            key: item.key,
            appName: item.appName,
            summary: item.summary,
            count: item.count,
            day: item.day,
            active: item.active,
            members: members
          })
        }
        return JSON.stringify({
          enabled: true,
          open: true,
          closingCount: panel.closingCount,
          frozen: panel.modelFrozen,
          stacks: stacks
        })
      }
      const entries = []
      const list = parsed.entries
      for (let i = 0; i < list.length; i++) {
        const e = list[i]
        const ts = Math.round(e.ts)
        if (!Number.isFinite(ts)) {
          return JSON.stringify({
            enabled: true,
            error: "entry " + i + " needs a numeric ts"
          })
        }
        entries.push({
          appName: e.app || "",
          summary: e.summary || "",
          body: e.body || "",
          ts: ts,
          urgency: e.urgency === undefined ? 1 : e.urgency,
          transient: e.transient === true,
          active: e.active !== false,
          sortId: e.sortId === undefined ? 0 : e.sortId,
          day: NotifStore.dayLabel(ts)
        })
      }
      return JSON.stringify({
        enabled: true,
        inputCount: entries.length,
        stacks: NotifStacks.stacksFor(entries)
      })
    }

    function lockPreview(open: string): bool {
      if (!TestDriver.active) {
        return false
      }
      if (open === "true") {
        LockState.openPreview()
      } else if (open === "false") {
        LockState.closePreview()
      } else {
        LockState.togglePreview()
      }
      return LockState.previewActive
    }

    function lockAttempt(password: string): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      return LockState.testAttempt(password)
    }

    function lockState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return LockState.testState()
    }

    function polkitShow(screen: string): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      return Polkit.testShow(screen)
    }

    function polkitHide(): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      return Polkit.testHide()
    }

    function polkitFail(): string {
      if (!TestDriver.active) {
        return "disabled"
      }
      return Polkit.testFail()
    }

    function polkitState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const panel = TestDriver.panel("polkit")
      return JSON.stringify({
        enabled: true,
        active: Polkit.active,
        fake: Polkit.fakeActive,
        registered: Polkit.agent.isRegistered,
        targetScreen: Polkit.targetScreen,
        pinScreen: Polkit.pinScreen,
        panel: panel && panel.open ? panel.testState() : null
      })
    }

    function brightnessState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify(Brightness.testState())
    }

    function idleState(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      return JSON.stringify({
        enabled: true,
        loaded: IdleConfig.loaded,
        configEnabled: IdleConfig.enabled,
        idleSeconds: IdleConfig.idleSeconds,
        stages: IdleConfig.stages,
        detected: Idle.detected,
        manual: Idle.manual,
        idle: Notifs.idle,
        dimmed: Brightness.dimmed,
        preDim: Brightness.preDim,
        brightness: Brightness.level,
        chainRunning: IdleEngine.running,
        chainApplied: IdleEngine.applied,
        chainElapsed: Math.round(IdleEngine.elapsedSeconds()),
        chainArmed: IdleConfig.testArm !== null,
        locked: LockState.sessionLocked,
        lockedStartSeconds: IdleConfig.lockedStartSeconds,
        audioPlaying: IdleEngine.audioPlaying,
        mediaHold: IdleEngine.mediaHold,
        caffeine: IdleEngine.caffeine,
        noLock: IdleEngine.noLock
      })
    }

    function idleArm(idleSeconds: int, dimSeconds: int, dpmsSeconds: int, lockSeconds: int): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const overrides = {}
      if (dimSeconds > 0) {
        overrides["dim"] = dimSeconds
      }
      if (dpmsSeconds > 0) {
        overrides["dpms"] = dpmsSeconds
      }
      if (lockSeconds > 0) {
        overrides["lock"] = lockSeconds
      }
      const ok = IdleConfig.arm(idleSeconds > 0 ? idleSeconds : 0, overrides)
      return JSON.stringify({
        enabled: true,
        armed: ok,
        idleSeconds: IdleConfig.idleSeconds,
        stages: IdleConfig.stages
      })
    }

    function idleDisarm(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const ok = IdleConfig.disarm()
      return JSON.stringify({
        enabled: true,
        disarmed: ok,
        idleSeconds: IdleConfig.idleSeconds,
        stages: IdleConfig.stages
      })
    }

    function idleDimRoundTrip(): string {
      if (!TestDriver.active) {
        return "{\"enabled\":false}"
      }
      const state = Brightness.testRoundTrip()
      state.enabled = true
      return JSON.stringify(state)
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      LockWindow {}
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      Bar {}
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      BannerWindow {}
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      PanelHost {}
    }
  }

  PanelGate {
    id: dashboardGate

    panelKey: "dashboard"
    panelComponent: Component {
      Dashboard {
        modelData: dashboardGate.modelData
      }
    }
  }

  PanelGate {
    id: networkGate

    panelKey: "network"
    panelComponent: Component {
      NetworkPanel {
        modelData: networkGate.modelData
      }
    }
  }

  PanelGate {
    id: bluetoothGate

    panelKey: "bluetooth"
    panelComponent: Component {
      BluetoothPanel {
        modelData: bluetoothGate.modelData
      }
    }
  }

  PanelGate {
    id: devicesGate

    panelKey: "devices"
    panelComponent: Component {
      DevicesPanel {
        modelData: devicesGate.modelData
      }
    }
  }

  PanelGate {
    id: volumeGate

    panelKey: "volume"
    panelComponent: Component {
      VolumePanel {
        modelData: volumeGate.modelData
      }
    }
  }

  PanelGate {
    id: batteryGate

    panelKey: "battery"
    panelComponent: Component {
      BatteryPanel {
        modelData: batteryGate.modelData
      }
    }
  }

  PanelGate {
    id: musicGate

    panelKey: "music"
    panelComponent: Component {
      MusicPanel {
        modelData: musicGate.modelData
      }
    }
  }

  PanelGate {
    id: notificationsGate

    panelKey: "notifications"
    panelComponent: Component {
      NotificationsPanel {
        modelData: notificationsGate.modelData
      }
    }
  }

  PanelGate {
    id: launcherGate

    panelKey: "launcher"
    panelComponent: Component {
      Launcher {
        modelData: launcherGate.modelData
      }
    }
  }

  PanelGate {
    id: powerGate

    panelKey: "power"
    panelComponent: Component {
      PowerMenu {
        modelData: powerGate.modelData
      }
    }
  }

  PanelGate {
    id: windowSwitcherGate

    panelKey: "window-switcher"
    panelComponent: Component {
      WindowSwitcher {
        modelData: windowSwitcherGate.modelData
      }
    }
  }

  PanelGate {
    id: explorerGate

    panelKey: "explorer"
    panelComponent: Component {
      ExplorerPanel {
        modelData: explorerGate.modelData
      }
    }
  }

  PanelGate {
    id: trayGate

    panelKey: "tray"
    panelComponent: Component {
      TrayMenu {
        modelData: trayGate.modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      PanelHost {
        id: polkitHost

        shared: false

        PolkitPrompt {
          modelData: polkitHost.modelData
          host: polkitHost
        }
      }
    }
  }

  Variants {
    model: Quickshell.screens
    delegate: Component {
      OsdPopup {}
    }
  }

  Variants {
    model: Quickshell.screens.filter(s => s.name === "eDP-1")
    delegate: Component {
      LockPreview {}
    }
  }
}
