#!/usr/bin/env python3
"""Touch and type on the real phone while its picture is on the drawn one.

phone-control.py SERIAL

`scrcpy --v4l2-sink` without a window takes no input, and `adb shell input` can only send a gesture that is over. So
this starts scrcpy's own server a second time with no picture and no sound, and speaks its control protocol.

Lines on stdin, places as parts of the panel as it stands (0..1):
  d X Y | m X Y | u X Y   finger down, moved, up        s X Y DX DY   wheel
  k CODE 0|1              a key, by its evdev code      r             let go of everything
  b CODE                  an Android key, pressed once  p BASE64      paste a text
Lines on stdout: `ready`, then `turn 0..3` whenever the phone's own rotation changes.
"""
import base64
import binascii
import math
import os
import re
import secrets
import selectors
import signal
import socket
import struct
import subprocess
import sys
import time

WAYDROID = "192.168.240.112:5555"
SERVER = os.environ.get("SCRCPY_SERVER_PATH", "/usr/share/scrcpy/scrcpy-server")
DOWN, UP, MOVE = 0, 1, 2
FINGER = -2             # scrcpy's "generic finger"
KEYBOARD_ID = 1
SETTLE = 0.5            # seconds until Android listens to a new keyboard; the first key was lost below 0.1

# evdev code -> HID usage, for the keys a keyboard sends in its report
USAGE = {code: 0x1E + i for i, code in enumerate(range(2, 12))}                       # 1..9 0
USAGE.update(zip((30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50, 49, 24, 25, 16, 19, 31, 20, 22, 47, 17, 45, 21, 44),
                 range(0x04, 0x1E)))                                                  # a..z
USAGE.update({28: 0x28, 1: 0x29, 14: 0x2A, 15: 0x2B, 57: 0x2C, 12: 0x2D, 13: 0x2E, 26: 0x2F, 27: 0x30, 43: 0x31,
              39: 0x33, 40: 0x34, 41: 0x35, 51: 0x36, 52: 0x37, 53: 0x38, 58: 0x39, 87: 0x44, 88: 0x45,
              99: 0x46, 70: 0x47, 119: 0x48, 110: 0x49, 102: 0x4A, 104: 0x4B, 111: 0x4C, 107: 0x4D, 109: 0x4E,
              106: 0x4F, 105: 0x50, 108: 0x51, 103: 0x52, 69: 0x53, 98: 0x54, 55: 0x55, 74: 0x56, 78: 0x57, 96: 0x58,
              79: 0x59, 80: 0x5A, 81: 0x5B, 75: 0x5C, 76: 0x5D, 77: 0x5E, 71: 0x5F, 72: 0x60, 73: 0x61, 82: 0x62,
              83: 0x63, 86: 0x64, 127: 0x65})
USAGE.update({code: 0x3A + i for i, code in enumerate(range(59, 69))})                # F1..F10
MODIFIERS = {29: 1, 42: 2, 56: 4, 125: 8, 97: 16, 54: 32, 100: 64, 126: 128}

# A boot keyboard: a byte of modifiers, one reserved, six keys; five lamps the other way.
REPORT_DESC = bytes.fromhex(
    "05010906a101050719e029e71500250175019508810275089501810105081901290575019505910275039501910105071900296515002565"
    "750895068100c0")


def allowed(serial):
    return bool(serial) and not serial.startswith("-") and serial != WAYDROID


def touch_message(action, x, y, size, pressed=None):
    pressure = 0 if action == UP else 0xFFFF
    return struct.pack(">BBqiiHHHII", 2, action, FINGER, x, y, size[0], size[1], pressure, 0, 0)


def scroll_message(x, y, size, dx, dy):
    part = lambda v: max(-0x8000, min(0x7FFF, round(v / 16 * 0x8000)))
    return struct.pack(">BiiHHhhI", 3, x, y, size[0], size[1], part(dx), part(dy), 0)


def keycode_message(action, code):
    return struct.pack(">BBiii", 0, action, code, 0, 0)


def paste_message(text):
    data = text.encode()
    return struct.pack(">BqBI", 9, 0, 1, len(data)) + data


def keyboard_create():
    name = b"Mizu keyboard"
    return (struct.pack(">BHHHB", 12, KEYBOARD_ID, 0, 0, len(name)) + name
            + struct.pack(">H", len(REPORT_DESC)) + REPORT_DESC)


def keyboard_report(report):
    return struct.pack(">BHH", 13, KEYBOARD_ID, len(report)) + report


def place(nx, ny, panel, turn):
    """From a part of the panel as it stands to the pixel the phone counts, turned as it is."""
    w, h = panel
    x = max(0, min(w - 1, int(nx * w)))
    y = max(0, min(h - 1, int(ny * h)))
    if turn == 1:
        return y, w - 1 - x, (h, w)
    if turn == 2:
        return w - 1 - x, h - 1 - y, (w, h)
    if turn == 3:
        return h - 1 - y, x, (h, w)
    return x, y, (w, h)


def parse_size(text):
    found = dict(re.findall(r"(Physical|Override) size: (\d+x\d+)", text))
    size = found.get("Override") or found.get("Physical")
    return tuple(int(v) for v in size.split("x")) if size else None


class Keyboard:
    def __init__(self):
        self.mods = 0
        self.keys = []

    def report(self):
        keys = [1] * 6 if len(self.keys) > 6 else self.keys + [0] * (6 - len(self.keys))
        return bytes([self.mods, 0] + keys)

    def key(self, code, down):
        """The report to send, or None when nothing changed."""
        if code in MODIFIERS:
            mods = self.mods | MODIFIERS[code] if down else self.mods & ~MODIFIERS[code]
            if mods == self.mods:
                return None
            self.mods = mods
            return self.report()
        usage = USAGE.get(code)
        if usage is None or (usage in self.keys) == down:
            return None
        if down:
            self.keys.append(usage)
        else:
            self.keys.remove(usage)
        return self.report()

    def release(self):
        if not self.mods and not self.keys:
            return None
        self.mods, self.keys = 0, []
        return self.report()


class Session:
    def __init__(self, send, panel, clock=time.monotonic):
        self.send = send
        self.clock = clock
        self.panel = panel
        self.turn = 0
        self.finger = None          # where it is, as parts of the panel
        self.keyboard = Keyboard()
        self.listens = None         # when the phone has the keyboard; None before it is used
        self.held = []

    def touch(self, action, nx, ny):
        x, y, size = place(nx, ny, self.panel, self.turn)
        self.send(touch_message(action, x, y, size))
        self.finger = None if action == UP else (nx, ny)

    def lift(self):
        if self.finger:
            self.touch(UP, *self.finger)

    def turned(self, turn):
        self.lift()
        self.turn = turn

    def key(self, code, down):
        report = self.keyboard.key(code, down)
        if report is None:
            return
        if self.listens is None:    # not before it is used: a keyboard may put the phone's own away
            self.listens = self.clock() + SETTLE
            self.send(keyboard_create())
        self.held.append(keyboard_report(report))
        self.flush()

    def wait(self):
        """Seconds until flush() has something to do, or None."""
        return max(0, self.listens - self.clock()) if self.held else None

    def flush(self):
        if self.held and self.clock() >= self.listens:
            for message in self.held:
                self.send(message)
            self.held.clear()

    def release(self):
        self.lift()
        report = self.keyboard.release()
        if report is not None:
            self.held.append(keyboard_report(report))
            self.flush()

    def line(self, text):
        what, *rest = text.split() or [""]
        try:
            if what in ("d", "m", "u", "s"):
                at = [float(v) for v in rest]
                if len(at) != (4 if what == "s" else 2) or not all(map(math.isfinite, at)):
                    return
                if what == "d":
                    self.lift()
                    self.touch(DOWN, *at)
                elif what == "s":
                    x, y, size = place(at[0], at[1], self.panel, self.turn)
                    self.send(scroll_message(x, y, size, at[2], at[3]))
                elif self.finger:
                    self.touch(MOVE if what == "m" else UP, *at)
            elif what == "k":
                self.key(int(rest[0]), rest[1] == "1")
            elif what == "b":
                for action in (DOWN, UP):
                    self.send(keycode_message(action, int(rest[0])))
            elif what == "p":
                self.send(paste_message(base64.b64decode(rest[0], validate=True).decode()))
            elif what == "r":
                self.release()
        except (ValueError, IndexError, struct.error, binascii.Error):
            pass


# ===== the phone's end =====

def adb(serial, *args, **more):
    return subprocess.run(["adb", "-s", serial, *args], capture_output=True, text=True, timeout=15, **more)


def scrcpy_version():
    return subprocess.run(["scrcpy", "--version"], capture_output=True, text=True, timeout=5).stdout.split()[1]


def connect(port, alive, seconds=8):
    """adb accepts at once; the server is there only when its first byte is."""
    until = time.monotonic() + seconds
    while time.monotonic() < until and alive():
        link = socket.create_connection(("127.0.0.1", port), timeout=2)
        link.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        try:
            if link.recv(1):
                return link
        except OSError:
            pass
        link.close()
        time.sleep(0.08)
    return None


# Prints the rotation when it changes. 20 ms of work a second, and it ends with the pipe.
WATCH = ("last=; while :; do now=$(dumpsys window displays | grep -m1 -o 'mCurrentRotation=[A-Z_0-9]*') 2>/dev/null; "
         "[ \"$now\" != \"$last\" ] && { echo \"$now\" || exit; last=$now; }; sleep 0.8; done")
TURNS = {"0": 0, "90": 1, "180": 2, "270": 3}


def parse_turn(line):
    found = re.search(r"mCurrentRotation=(?:ROTATION_)?(\d+)", line)
    return TURNS.get(found.group(1)) if found else None


def main():
    if len(sys.argv) != 2 or not allowed(sys.argv[1]):
        sys.exit("usage: phone-control.py SERIAL")
    serial = sys.argv[1]
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    panel = parse_size(adb(serial, "shell", "wm size").stdout)
    if panel is None:
        sys.exit("no screen size")
    scid = f"{secrets.randbits(31):08x}"
    jar = f"/data/local/tmp/mizu-control-{scid}.jar"        # its own copy: a scrcpy server deletes the file it came from
    port, server, watch, link, session = None, None, None, None, None
    try:
        if adb(serial, "push", SERVER, jar).returncode != 0:
            sys.exit("could not push the server")
        port = int(adb(serial, "forward", "tcp:0", f"localabstract:scrcpy_{scid}").stdout)
        server = subprocess.Popen(
            ["adb", "-s", serial, "shell", f"CLASSPATH={jar}", "app_process", "/", "com.genymobile.scrcpy.Server",
             scrcpy_version(), f"scid={scid}", "log_level=warn", "tunnel_forward=true", "video=false", "audio=false",
             "control=true", "clipboard_autosync=false", "power_on=false", "cleanup=false", "send_device_meta=false"],
            stdin=subprocess.DEVNULL, stdout=sys.stderr)
        link = connect(port, lambda: server.poll() is None)
        if link is None:
            sys.exit("the control server did not answer")
        link.settimeout(3)
        session = Session(link.sendall, panel)
        watch = subprocess.Popen(["adb", "-s", serial, "shell", WATCH], stdin=subprocess.DEVNULL,
                                 stdout=subprocess.PIPE)
        print("ready", flush=True)

        picker = selectors.DefaultSelector()
        for source in (0, link.fileno(), watch.stdout.fileno()):
            picker.register(source, selectors.EVENT_READ)
        rest = {0: b"", watch.stdout.fileno(): b""}
        while True:
            for key, _ in picker.select(session.wait()):
                data = os.read(key.fd, 65536)
                if not data:
                    return
                if key.fd not in rest:
                    continue                                # what the phone says is read, or it would stop to send
                *lines, rest[key.fd] = (rest[key.fd] + data).split(b"\n")
                for text in (line.decode(errors="replace") for line in lines):
                    if key.fd == 0:
                        session.line(text)
                        continue
                    turn = parse_turn(text)
                    if turn is not None:
                        session.turned(turn)
                        print("turn", turn, flush=True)
            session.flush()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f"phone control: {error}")
    finally:
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        try:
            if session:
                session.release()
        except OSError:
            pass
        if link:
            link.close()
        for process in (watch, server):
            if process:
                try:
                    process.wait(0.5 if process is server else 0)
                except subprocess.TimeoutExpired:
                    process.terminate()
        try:
            if port:
                adb(serial, "forward", "--remove", f"tcp:{port}")
            adb(serial, "shell", "rm", "-f", jar)
        except subprocess.SubprocessError:
            pass


if __name__ == "__main__":
    main()
