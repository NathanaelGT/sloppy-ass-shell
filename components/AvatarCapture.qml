import QtQuick
import "../theme"
import "../services"

Item {
  id: root

  property bool active: false
  readonly property int captureSize: Math.round(56 * Theme.scale)

  visible: root.active
  width: root.captureSize
  height: root.captureSize

  function tryCapture() {
    if (!root.active || captureImage.status !== Image.Ready || String(captureImage.source) !== String(Notifs.avatarCaptureSource)) {
      return
    }
    Notifs.avatarCaptureReady(Notifs.avatarCaptureRequest, captureImage)
  }

  Connections {
    target: Notifs

    function onAvatarCaptureRequestChanged() {
      Qt.callLater(root.tryCapture)
    }

    function onAvatarCaptureSourceChanged() {
      Qt.callLater(root.tryCapture)
    }
  }

  Image {
    id: captureImage

    anchors.fill: parent
    sourceSize: Qt.size(root.captureSize, root.captureSize)
    fillMode: Image.PreserveAspectCrop
    source: root.active ? Notifs.avatarCaptureSource : ""
    onStatusChanged: {
      if (status === Image.Ready) {
        Qt.callLater(root.tryCapture)
      } else if (status === Image.Error && String(source) === String(Notifs.avatarCaptureSource)) {
        Notifs.avatarCaptureFailed(Notifs.avatarCaptureRequest)
      }
    }
  }
}
