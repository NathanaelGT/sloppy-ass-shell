import os
import re
import socket
import subprocess
import sys

sandbox = os.environ["SANDBOX"]
home = os.environ["HOME"]
problems = []

with open("/run/host-sockets") as paths:
    sockets = paths.read().splitlines()
    if f"{os.environ['XDG_RUNTIME_DIR']}/bus" not in sockets:
        problems.append("the list of real services is incomplete")
    for path in sockets:
        for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM, socket.SOCK_SEQPACKET):
            with socket.socket(socket.AF_UNIX, kind) as probe:
                probe.settimeout(0.5)
                try:
                    probe.connect(path)
                except OSError:
                    continue
                problems.append(f"real service reachable: {path}")

with open("/proc/net/dev") as devices:
    interfaces = {line.split(":")[0].strip() for line in devices.read().splitlines()[2:]}
if interfaces - {"lo"}:
    problems.append(f"network interfaces visible: {interfaces}")

allowed = {
    "console", "core", "dri", "fd", "full", "mqueue", "null", "ptmx", "pts", "random",
    "shm", "stderr", "stdin", "stdout", "tty", "urandom", "zero",
}
if set(os.listdir("/dev")) - allowed:
    problems.append(f"devices visible: {set(os.listdir('/dev')) - allowed}")
if len(os.listdir("/dev/dri")) != 1:
    problems.append(f"more than one graphics node: {os.listdir('/dev/dri')}")

if len([pid for pid in os.listdir("/proc") if pid.isdigit()]) > 10:
    problems.append("host processes visible")

with open("/proc/mounts") as mounts:
    table = [line.split()[1:4] for line in mounts]
types = {path: (kind, options.split(",")) for path, kind, options in table}
if types.get(home, [""])[0] != "tmpfs":
    problems.append("home is not empty")
for path, (kind, options) in types.items():
    if path.startswith(home) and kind not in ("overlay", "tmpfs") and "ro" not in options:
        problems.append(f"{path} is writable")
for path in ("/", "/sys"):
    if path in types and "ro" not in types[path][1]:
        problems.append(f"{path} is writable")
if types["/"][0] != "tmpfs":
    problems.append("the real root folder is visible")
for path in (".ssh", ".claude", ".gnupg", ".config/gh", ".local/share/keyrings"):
    if os.path.exists(f"{home}/{path}"):
        problems.append(f"private path visible: {path}")

with open("/proc/1/environ") as variables:
    names = {entry.split("=")[0] for entry in variables.read().split("\0")} | set(os.environ)
secrets = {name for name in names if re.search("TOKEN|SECRET|PASSWORD|API_KEY|CLAUDE", name)}
if secrets:
    problems.append(f"secrets in the environment: {secrets}")

for descriptor in os.listdir("/proc/self/fd"):
    if int(descriptor) > 2 and os.path.exists(f"/proc/self/fd/{descriptor}"):
        problems.append(f"inherited descriptor: {os.readlink(f'/proc/self/fd/{descriptor}')}")

for tool in ("hyprshutdown", "systemctl"):
    subprocess.run([tool, "isolation-check"], check=False)
    with open(f"{sandbox}/actions.log", "a+") as log:
        log.seek(0)
        if f"{tool} isolation-check" not in log.read():
            problems.append(f"{tool} is the real one")
os.remove(f"{sandbox}/actions.log")

for problem in problems:
    print(problem)
sys.exit(bool(problems))
