#!/usr/bin/env quickshell-python
import asyncio
import itertools
import json
import sys

from dbus_next import BusType, Message, Variant
from dbus_next.aio import MessageBus
from dbus_next.constants import MessageType, RequestNameReply
from dbus_next.service import ServiceInterface, method, signal

ids = itertools.count(1)
views = {}


def emit(event):
    print(json.dumps(event), flush=True)


def plain(data):
    return {key: value.value if isinstance(value, Variant) else value for key, value in data.items()}


class JobView(ServiceInterface):
    def __init__(self, bus, job_id, path, app, owner):
        super().__init__("org.kde.JobViewV3")
        self.bus = bus
        self.job_id = job_id
        self.path = path
        self.app = app
        self.owner = owner

    def end(self, error_code, error_message):
        emit({"event": "end", "id": self.job_id, "app": self.app, "errorCode": error_code, "errorMessage": error_message})
        self.bus.unexport(self.path, self)
        views.pop(self.job_id, None)

    @method()
    def update(self, data: "a{sv}"):
        emit({"event": "update", "id": self.job_id, "app": self.app, "data": plain(data)})

    @method()
    def terminate(self, errorCode: "u", errorMessage: "s", hints: "a{sv}"):
        self.end(errorCode, errorMessage)

    @signal()
    def suspendRequested(self):
        pass

    @signal()
    def resumeRequested(self):
        pass

    @signal()
    def cancelRequested(self):
        pass


class JobViewServer(ServiceInterface):
    def __init__(self, bus):
        super().__init__("org.kde.JobViewServerV2")
        self.bus = bus
        self.sender = None

    def on_message(self, message):
        if message.message_type == MessageType.METHOD_CALL:
            self.sender = message.sender
        elif message.sender == "org.freedesktop.DBus" and message.member == "NameOwnerChanged":
            for view in [view for view in views.values() if view.owner == message.body[0]]:
                view.end(1, "The sending process disconnected")

    @method()
    def requestView(self, desktopEntry: "s", capabilities: "i", hints: "a{sv}") -> "o":
        job_id = next(ids)
        path = f"/JobViewServer/JobView_{job_id}"
        views[job_id] = JobView(self.bus, job_id, path, desktopEntry, self.sender)
        self.bus.export(path, views[job_id])
        emit({"event": "update", "id": job_id, "app": desktopEntry, "data": plain(hints)})
        return path


class KuiServer(ServiceInterface):
    def __init__(self):
        super().__init__("org.kde.kuiserver")

    @method()
    def requiresJobTracker(self) -> "b":
        return False

    @signal()
    def requiresJobTrackerChanged(self) -> "b":
        return False


async def main():
    bus = await MessageBus(bus_type=BusType.SESSION).connect()
    server = JobViewServer(bus)
    bus.add_message_handler(server.on_message)
    await bus.call(Message(
        destination="org.freedesktop.DBus",
        path="/org/freedesktop/DBus",
        interface="org.freedesktop.DBus",
        member="AddMatch",
        signature="s",
        body=["type='signal',sender='org.freedesktop.DBus',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg2=''"],
    ))
    bus.export("/JobViewServer", server)
    bus.export("/JobViewServer", KuiServer())
    for name in ("org.kde.JobViewServer", "org.kde.kuiserver"):
        reply = await bus.request_name(name)
        if reply not in (RequestNameReply.PRIMARY_OWNER, RequestNameReply.ALREADY_OWNER):
            print(f"{name} is owned by another process", file=sys.stderr)
            sys.exit(1)
    asyncio.get_running_loop().add_reader(sys.stdin, read_command)
    await bus.wait_for_disconnect()


def read_command():
    line = sys.stdin.readline()
    if not line:
        sys.exit(0)
    command, _, job_id = line.strip().partition(" ")
    view = views.get(int(job_id)) if command == "cancel" and job_id.isdigit() else None
    if view is None:
        print(f"ignored command {line.strip()!r}", file=sys.stderr)
        return
    view.cancelRequested()


asyncio.run(main())
