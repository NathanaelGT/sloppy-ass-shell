import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

NAME = "org.kde.kdeconnect"
ROOT = "/modules/kdeconnect"
PHONE = f"{ROOT}/devices/mockphone"
PROPERTIES = "org.freedesktop.DBus.Properties"

dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
bus_name = dbus.service.BusName(NAME, bus)


class Daemon(dbus.service.Object):
    @dbus.service.method(f"{NAME}.daemon", in_signature="bb", out_signature="as")
    def devices(self, only_reachable, only_paired):
        return ["mockphone"]


class Part(dbus.service.Object):
    def __init__(self, path, interface, values):
        self.values = {interface: values}
        super().__init__(bus, path)

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, key):
        return self.values[interface][key]

    @dbus.service.method(PROPERTIES, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.values[interface]

    @dbus.service.method(PROPERTIES, in_signature="ssv")
    def Set(self, interface, key, value):
        self.values[interface][key] = value


class Ring(dbus.service.Object):
    @dbus.service.method(f"{NAME}.device.findmyphone")
    def ring(self):
        print("ring", flush=True)


parts = [
    Daemon(bus, ROOT),
    Part(
        PHONE,
        f"{NAME}.device",
        {
            "name": "Mock Phone",
            "type": "phone",
            "isReachable": True,
            "reachableAddresses": dbus.Array(["192.168.1.9"], signature="s"),
        },
    ),
    Part(f"{PHONE}/battery", f"{NAME}.device.battery", {"charge": dbus.Int32(78), "isCharging": False}),
    Ring(bus, f"{PHONE}/findmyphone"),
]
GLib.MainLoop().run()
