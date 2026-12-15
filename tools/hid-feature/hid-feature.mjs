#!/usr/bin/env bun
import { dlopen, FFIType } from "bun:ffi"
import { closeSync, openSync, readdirSync, readFileSync } from "node:fs"

const HIDIOCSFEATURE = (len) => (3 << 30) | (len << 16) | (0x48 << 8) | 0x06
const HIDIOCGFEATURE = (len) => (3 << 30) | (len << 16) | (0x48 << 8) | 0x07

const [phys, mode, ...frames] = process.argv.slice(2)

const node = readdirSync("/sys/class/hidraw").find((name) =>
  readFileSync(`/sys/class/hidraw/${name}/device/uevent`, "utf8").includes(`HID_PHYS=${phys}\n`),
)
if (!node) {
  process.exit(3)
}

const { symbols: libc } = dlopen("libc.so.6", {
  ioctl: { args: [FFIType.i32, FFIType.u64, FFIType.ptr], returns: FFIType.i32 },
})

const fd = openSync(`/dev/${node}`, "r+")
for (const [index, frame] of frames.entries()) {
  const buffer = Buffer.from(frame, "hex")
  if (libc.ioctl(fd, HIDIOCSFEATURE(buffer.length) >>> 0, buffer) < 0) {
    process.exit(index === frames.length - 1 ? 4 : 1)
  }
  Bun.sleepSync(50)
  if (mode === "read") {
    const reply = Buffer.alloc(buffer.length)
    reply[0] = buffer[0]
    if (libc.ioctl(fd, HIDIOCGFEATURE(reply.length) >>> 0, reply) < 0) {
      process.exit(1)
    }
    console.log(reply.toString("hex"))
  }
}
closeSync(fd)
