import sys
from urllib.parse import quote

import dbus
import dbus.lowlevel

MOCK = "org.freedesktop.DBus.Mock"
NM = "org.freedesktop.NetworkManager"
NM_PATH = "/org/freedesktop/NetworkManager"
WIFI = f"{NM_PATH}/Devices/mock_wifi"
WIRELESS = f"{NM}.Device.Wireless"
ADAPTER = "/org/bluez/hci0"
UPOWER = "org.freedesktop.UPower"
UPOWER_PATH = "/org/freedesktop/UPower"
KDE = "org.kde.kdeconnect"
PHONE = "/modules/kdeconnect/devices/mockphone"
SECURE = 0x188
PSK = 0x100

USAGE = """device wifi drop | join NAME | add NAME SIGNAL [open] | remove NAME | signal NAME PERCENT
device bluetooth connect NAME | disconnect NAME | add NAME
device battery PERCENT [charging]
device phone battery PERCENT | away | back | send PATH
device sleep | wake"""

system = dbus.SystemBus()
u = dbus.UInt32


def mock(service, path, interface=MOCK, bus=system):
    return dbus.Interface(bus.get_object(service, path), interface)


def key(name):
    return "".join(c for c in name.lower() if c.isalnum())


def ap_path(name):
    return f"{NM_PATH}/AccessPoint/{key(name)}"


def add_network(name, signal, secure):
    nm = mock(NM, NM_PATH)
    path = nm.AddAccessPoint(
        WIFI, key(name), name, f"00:11:22:33:44:{len(name):02x}", u(2), u(5180), u(540000),
        dbus.Byte(signal), u(PSK if secure else 0),
    )
    if secure:
        mock(NM, path).UpdateProperties(f"{NM}.AccessPoint", {"Flags": u(1), "RsnFlags": u(SECURE)})


def active_connections():
    return dbus.Interface(system.get_object(NM, NM_PATH), dbus.PROPERTIES_IFACE).Get(NM, "ActiveConnections")


def drop():
    for path in active_connections():
        mock(NM, NM_PATH).RemoveActiveConnection(WIFI, path)


def seed_wifi():
    nm = mock(NM, NM_PATH)
    nm.AddMethod(NM, "GetAllDevices", "", "ao", f'ret = self.Get("{NM}", "Devices")')
    nm.AddProperties(NM, {"ConnectivityCheckAvailable": False, "ConnectivityCheckEnabled": False})
    nm.AddWiFiDevice("mock_wifi", "wlan0", u(30))
    device = mock(NM, WIFI)
    device.AddMethod(WIRELESS, "GetAllAccessPoints", "", "ao", f'ret = self.Get("{WIRELESS}", "AccessPoints")')
    device.AddMethod(WIRELESS, "RequestScan", "a{sv}", "", "")
    device.UpdateProperties(WIRELESS, {"WirelessCapabilities": u(0x3F)})
    add_network("HomeNet", 90, True)
    add_network("Cafe Guest", 55, False)
    add_network("Neighbour", 30, True)
    connection = nm.AddWiFiConnection(WIFI, "homenet", "HomeNet", "wpa-psk")
    nm.AddActiveConnection([WIFI], connection, ap_path("HomeNet"), "0", u(2))


def bluez():
    return mock("org.bluez", "/org/bluez", "org.bluez.Mock")


def address(name):
    return "AA:BB:CC:" + ":".join(f"{byte:02X}" for byte in (sum(name.encode()) % 65521).to_bytes(3, "big"))


def seed_bluetooth():
    bluez().AddAdapter("hci0", "sandbox")
    for name in ("Test Headphones", "Test Keyboard"):
        bluez().AddDevice("hci0", address(name), name)
    bluez().PairDevice("hci0", address("Test Headphones"))
    bluez().ConnectDevice("hci0", address("Test Headphones"))


def battery(percent, charging):
    state = u(1 if charging else 2)
    seconds = dbus.Int64(7200)
    none = dbus.Int64(0)
    values = {
        "Percentage": dbus.Double(percent),
        "State": state,
        "TimeToEmpty": none if charging else seconds,
        "TimeToFull": seconds if charging else none,
    }
    for device in ("DisplayDevice", "mock_BAT"):
        path = f"{UPOWER_PATH}/devices/{device}"
        known = mock(UPOWER, path, dbus.PROPERTIES_IFACE).GetAll(f"{UPOWER}.Device")
        changes = {name: value for name, value in values.items() if name in known}
        mock(UPOWER, path).UpdateProperties(f"{UPOWER}.Device", changes)
        mock(UPOWER, path).EmitSignal(f"{UPOWER}.Device", "Changed", "", [])
    mock(UPOWER, UPOWER_PATH).UpdateProperties(UPOWER, {"OnBattery": not charging})


def seed_battery():
    power = mock(UPOWER, UPOWER_PATH)
    power.AddDischargingBattery("mock_BAT", "Mock Battery", 62.0, dbus.Int64(7200))
    power.SetupDisplayDevice(
        u(2), u(2), 62.0, 40.0, 65.0, 12.0, dbus.Int64(7200), dbus.Int64(0), True, "battery-good-symbolic", u(1)
    )


def phone(args):
    session = dbus.SessionBus()

    def put(path, interface, name, value):
        mock(KDE, path, dbus.PROPERTIES_IFACE, session).Set(interface, name, value)

    match args:
        case ["battery", percent]:
            put(f"{PHONE}/battery", f"{KDE}.device.battery", "charge", dbus.Int32(int(percent)))
        case ["away"]:
            put(PHONE, f"{KDE}.device", "isReachable", False)
        case ["back"]:
            put(PHONE, f"{KDE}.device", "isReachable", True)
        case ["send", path]:
            signal = dbus.lowlevel.SignalMessage(f"{PHONE}/share", f"{KDE}.device.share", "shareReceived")
            signal.append(f"file://{quote(path)}", signature="s")
            session.send_message(signal)
            session.flush()
        case _:
            sys.exit(USAGE)


match sys.argv[1:]:
    case ["seed"]:
        seed_wifi()
        seed_bluetooth()
        seed_battery()
    case ["wifi", "drop"]:
        drop()
    case ["wifi", "join", name]:
        drop()
        mock(NM, NM_PATH, NM).AddAndActivateConnection(
            dbus.Dictionary({}, signature="sa{sv}"), dbus.ObjectPath(WIFI), dbus.ObjectPath(ap_path(name))
        )
    case ["wifi", "add", name, signal, *rest]:
        add_network(name, int(signal), rest != ["open"])
    case ["wifi", "remove", name]:
        mock(NM, NM_PATH).RemoveAccessPoint(WIFI, ap_path(name))
    case ["wifi", "signal", name, percent]:
        mock(NM, ap_path(name)).UpdateProperties(f"{NM}.AccessPoint", {"Strength": dbus.Byte(int(percent))})
    case ["bluetooth", "connect", name]:
        bluez().ConnectDevice("hci0", address(name))
    case ["bluetooth", "disconnect", name]:
        bluez().DisconnectDevice("hci0", address(name))
    case ["bluetooth", "add", name]:
        bluez().AddDevice("hci0", address(name), name)
    case ["battery", percent, *rest]:
        battery(float(percent), rest == ["charging"])
    case ["phone", *rest]:
        phone(rest)
    case ["sleep" | "wake" as change]:
        mock("org.freedesktop.login1", "/org/freedesktop/login1").EmitSignal(
            "org.freedesktop.login1.Manager", "PrepareForSleep", "b", [change == "sleep"]
        )
    case _:
        sys.exit(USAGE)
