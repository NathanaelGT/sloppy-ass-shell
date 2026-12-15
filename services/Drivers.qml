pragma Singleton
import Quickshell
import "../drivers"

Singleton {
  id: root

  readonly property var drivers: [RedmiHeadphones, KdeConnectPhone]

  function driverFor(device) {
    if (!device) {
      return null
    }
    for (let i = 0; i < root.drivers.length; i++) {
      if (root.drivers[i].matches(device)) {
        return root.drivers[i]
      }
    }
    return null
  }
}
