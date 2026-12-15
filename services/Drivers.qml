pragma Singleton
import Quickshell
import "../drivers"

Singleton {
  id: root

  readonly property var drivers: [RedmiHeadphones, KdeConnectPhone, SadesMouse]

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

  function hides(device, devices) {
    const driver = root.driverFor(device)
    return !!driver && !!driver.hides && driver.hides(device, devices)
  }

  function refreshBatteries(devices) {
    for (let i = 0; i < devices.length; i++) {
      const driver = root.driverFor(devices[i])
      if (driver && driver.battery) {
        driver.refresh(devices[i])
      }
    }
  }

  function refreshAll(devices) {
    for (let i = 0; i < devices.length; i++) {
      const driver = root.driverFor(devices[i])
      if (driver) {
        driver.refresh(devices[i])
      }
    }
  }
}
