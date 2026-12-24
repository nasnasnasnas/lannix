"""Record what a DualSense sends the running game, and play it back through a virtual one.

  astrohybrid-pad record <file>                 until the game ends or a signal arrives
  astrohybrid-pad replay <file> [--from S] [--to S]
  astrohybrid-pad info <file>

A recording holds the raw input reports (buttons, sticks, touch and motion) with the time each
arrived (CLOCK_MONOTONIC, as KYTY_FRAME_TIMES_LOG), and what a virtual copy of the pad needs.
"""

import argparse
import fcntl
import json
import os
import select
import signal
import struct
import sys
import time
import zlib

RECORD = struct.Struct("<QH")  # time in us, report size
FEATURE_REPORTS = {0x05: 41, 0x09: 20, 0x20: 64}  # calibration, pairing, firmware: read by drivers
SONY = 0x054C


def ioc(direction, number, size):
    return direction << 30 | size << 16 | ord("H") << 8 | number


def game_pid():
    for name in os.listdir("/proc"):
        if name.isdigit():
            try:
                with open(f"/proc/{name}/cmdline", "rb") as file:
                    if b"RunHybrid/AstroBot" in file.read().split(b"\0")[0]:
                        return int(name)
            except OSError:
                pass
    return None


def game_pad(pid):
    """The hidraw device of the Sony pad the game has open."""
    try:
        links = [os.readlink(f"/proc/{pid}/fd/{fd}") for fd in os.listdir(f"/proc/{pid}/fd")]
    except OSError:
        return None
    for path in links:
        if path.startswith("/dev/hidraw"):
            return path
    return None


def describe(fd):
    size = struct.unpack("i", fcntl.ioctl(fd, ioc(2, 0x01, 4), bytes(4)))[0]
    buffer = bytearray(struct.pack("I", size) + bytes(4096))
    fcntl.ioctl(fd, ioc(2, 0x02, len(buffer)), buffer)
    descriptor = bytes(buffer[4:4 + size])
    bus, vendor, product = struct.unpack("<IHH", fcntl.ioctl(fd, ioc(2, 0x03, 8), bytes(8)))
    features = {}
    for report, length in FEATURE_REPORTS.items():
        buffer = bytearray(length)
        buffer[0] = report
        try:
            got = fcntl.ioctl(fd, ioc(3, 0x07, length), buffer)
            features[str(report)] = bytes(buffer[:got]).hex()
        except OSError:
            pass
    return {"bus": bus, "vendor": vendor, "product": product, "descriptor": descriptor.hex(), "features": features}


def record(path):
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    pid = None
    while pid is None:
        pid = game_pid()
        time.sleep(0.2)
    out = None
    count = 0
    try:
        while os.path.exists(f"/proc/{pid}"):
            device = game_pad(pid)
            if device is None:
                time.sleep(0.5)
                continue
            try:
                fd = os.open(device, os.O_RDWR | os.O_NONBLOCK)
            except OSError:
                time.sleep(0.5)
                continue
            try:
                pad = describe(fd)
                if pad["vendor"] != SONY:
                    time.sleep(1)
                    continue
                if out is None:
                    out = open(path, "wb")
                    out.write(json.dumps(pad).encode() + b"\n")
                poll = select.poll()
                poll.register(fd, select.POLLIN)
                while os.path.exists(f"/proc/{pid}"):
                    if not poll.poll(1000):
                        out.flush()
                        continue
                    data = os.read(fd, 4096)
                    out.write(RECORD.pack(time.monotonic_ns() // 1000, len(data)) + data)
                    count += 1
            except OSError:
                pass  # unplugged: the game opens it again
            finally:
                os.close(fd)
    finally:
        if out is not None:
            out.close()
        print(f"{count} reports", flush=True)


def load(path):
    with open(path, "rb") as file:
        pad = json.loads(file.readline())
        data = file.read()
    reports = []
    at = 0
    while at + RECORD.size <= len(data):
        when, size = RECORD.unpack_from(data, at)
        at += RECORD.size
        if at + size > len(data):
            break  # cut off while writing
        reports.append((when, data[at:at + size]))
        at += size
    return pad, reports


class VirtualPad:
    def __init__(self, pad):
        descriptor = bytes.fromhex(pad["descriptor"])
        self.features = {int(key): bytes.fromhex(value) for key, value in pad["features"].items()}
        if 0x09 in self.features:
            # An address of its own: the driver refuses a second pad with the recorded one's.
            pairing = bytearray(self.features[0x09])
            pairing[1] ^= 0xFF
            if pad["bus"] == 5:  # Bluetooth reports end in a checksum
                pairing[-4:] = struct.pack("<I", zlib.crc32(b"\xa3" + pairing[:-4]))
            self.features[0x09] = bytes(pairing)
        self.fd = os.open("/dev/uhid", os.O_RDWR | os.O_NONBLOCK)
        self.send(11, struct.pack("<128s64s64sHHIIII4096s", b"DualSense Wireless Controller", b"", b"",
                                  len(descriptor), pad["bus"], pad["vendor"], pad["product"], 0x8100, 0, descriptor))

    def send(self, kind, payload):
        os.write(self.fd, struct.pack("<I", kind) + payload)

    def serve(self, seconds):
        """Answer the drivers' requests for up to `seconds`."""
        end = time.monotonic() + seconds
        while True:
            left = end - time.monotonic()
            if not select.select([self.fd], [], [], max(left, 0))[0]:
                return
            event = os.read(self.fd, 4380)
            kind = struct.unpack_from("<I", event)[0]
            if kind == 9:  # get report
                request, number = struct.unpack_from("<IB", event, 4)
                data = self.features.get(number, b"")
                self.send(10, struct.pack("<IHH4096s", request, 0 if data else 5, len(data), data))
            elif kind == 13:  # set report
                self.send(14, struct.pack("<IH", *struct.unpack_from("<I", event, 4), 0))

    def input(self, data):
        self.send(12, struct.pack("<H", len(data)) + data)

    def close(self):
        os.close(self.fd)


def replay(path, start, end):
    pad, reports = load(path)
    first = reports[0][0]
    reports = [(when - first, data) for when, data in reports]
    reports = [r for r in reports if start * 1e6 <= r[0] <= end * 1e6]
    device = VirtualPad(pad)
    try:
        device.serve(2)  # the drivers set the pad up
        begin = time.monotonic() - reports[0][0] / 1e6
        print(f"playing {len(reports)} reports, {(reports[-1][0] - reports[0][0]) / 1e6:.1f} s", flush=True)
        for when, data in reports:
            device.serve(begin + when / 1e6 - time.monotonic())
            device.input(data)
        device.serve(0.2)
    finally:
        device.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("record", "replay", "info"))
    parser.add_argument("file")
    parser.add_argument("--from", dest="start", type=float, default=0)
    parser.add_argument("--to", dest="end", type=float, default=float("inf"))
    args = parser.parse_args()
    if args.command == "record":
        record(args.file)
    elif args.command == "replay":
        replay(args.file, args.start, args.end)
    else:
        pad, reports = load(args.file)
        seconds = (reports[-1][0] - reports[0][0]) / 1e6 if len(reports) > 1 else 0
        print(f"{len(reports)} reports in {seconds:.1f} s, product {pad['product']:#06x}, bus {pad['bus']}, "
              f"feature reports {sorted(map(int, pad['features']))}, first at {reports[0][0] if reports else 0} us")


if __name__ == "__main__":
    main()
