import os
import sys
import time

sys.path.insert(0, f"{os.environ['SANDBOX_DEPS']}/protocols")

from pywayland.client import Display
from qs_protocols.wlr_virtual_pointer_unstable_v1 import ZwlrVirtualPointerManagerV1

WIDTH = 3840
HEIGHT = 1080
BUTTONS = {"left": 272, "right": 273, "middle": 274}

display = Display()
display.connect()
registry = display.get_registry()
found = {}


def on_global(registry, name, interface, version):
    if interface == ZwlrVirtualPointerManagerV1.name:
        found["manager"] = registry.bind(name, ZwlrVirtualPointerManagerV1, 1)


registry.dispatcher["global"] = on_global
display.roundtrip()
pointer = found["manager"].create_virtual_pointer(None)
display.roundtrip()
time.sleep(0.05)


def now():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


def button(name, pressed):
    pointer.button(now(), BUTTONS[name or "left"], int(pressed))
    pointer.frame()
    display.roundtrip()


for offset in (1, -1):
    pointer.motion(now(), offset, 0)
    pointer.frame()
    display.roundtrip()

for step in sys.argv[1:]:
    action, _, value = step.partition(":")
    if action == "move":
        x, y = map(int, value.split(","))
        pointer.motion_absolute(now(), x, y, WIDTH, HEIGHT)
        pointer.frame()
    elif action == "click":
        button(value, True)
        time.sleep(0.04)
        button(value, False)
    elif action in ("down", "up"):
        button(value, action == "down")
    elif action == "scroll":
        direction = 1 if int(value) > 0 else -1
        for _ in range(abs(int(value))):
            pointer.axis_source(0)
            pointer.axis_discrete(now(), 0, 15.0 * direction, direction)
            pointer.frame()
            display.roundtrip()
            time.sleep(0.03)
    elif action == "wait":
        time.sleep(int(value) / 1000)
    else:
        print(f"unknown step {step}", file=sys.stderr)
        os._exit(2)
    display.roundtrip()
    time.sleep(0.03)

time.sleep(0.05)
display.roundtrip()
os._exit(0)
