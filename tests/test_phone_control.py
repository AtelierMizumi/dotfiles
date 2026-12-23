"""The control channel to the real phone: scrcpy 5.1 messages, and where a press on the glass lands."""
import importlib.util
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "quickshell/.config/quickshell/mizu/scripts/system/phone-control.py"


def load():
    spec = importlib.util.spec_from_file_location("phone_control", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Messages(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m = load()

    def test_touch_is_byte_exact(self):
        got = self.m.touch_message(self.m.DOWN, 100, 200, (1440, 3168))
        self.assertEqual(got, bytes([2, 0]) + struct.pack(">qiiHHHII", -2, 100, 200, 1440, 3168, 0xFFFF, 0, 0))
        self.assertEqual(len(got), 32)

    def test_a_lifted_finger_has_no_pressure(self):
        self.assertEqual(self.m.touch_message(self.m.UP, 1, 1, (10, 10))[22:24], b"\0\0")

    def test_scroll_is_byte_exact(self):
        got = self.m.scroll_message(5, 6, (1440, 3168), 0, 1)
        self.assertEqual(got, bytes([3]) + struct.pack(">iiHHhhI", 5, 6, 1440, 3168, 0, 0x0800, 0))

    def test_key_code_is_byte_exact(self):
        self.assertEqual(self.m.keycode_message(1, 4), bytes([0, 1]) + struct.pack(">iii", 4, 0, 0))

    def test_keyboard_messages(self):
        made = self.m.keyboard_create()
        self.assertEqual(made[:7], bytes([12]) + struct.pack(">HHH", 1, 0, 0))
        name = made[7]
        size = struct.unpack(">H", made[8 + name:10 + name])[0]
        self.assertEqual(len(made), 10 + name + size)
        self.assertEqual(self.m.keyboard_report(bytes(8)), bytes([13]) + struct.pack(">HH", 1, 8) + bytes(8))

    def test_paste_is_utf8(self):
        got = self.m.paste_message("tiếng Việt")
        text = "tiếng Việt".encode()
        self.assertEqual(got, bytes([9]) + struct.pack(">qBI", 0, 1, len(text)) + text)


class Places(unittest.TestCase):
    """The picture always stands as the panel does; the phone counts from the corner of what it shows."""
    @classmethod
    def setUpClass(cls):
        cls.m = load()

    def test_standing(self):
        self.assertEqual(self.m.place(0.25, 0.75, (1440, 3168), 0), (360, 2376, (1440, 3168)))

    def test_on_its_sides(self):
        self.assertEqual(self.m.place(0.25, 0.75, (1440, 3168), 1), (2376, 1079, (3168, 1440)))
        self.assertEqual(self.m.place(0.25, 0.75, (1440, 3168), 3), (791, 360, (3168, 1440)))
        self.assertEqual(self.m.place(0.25, 0.75, (1440, 3168), 2), (1079, 791, (1440, 3168)))

    def test_a_press_never_leaves_the_glass(self):
        for turn in range(4):
            for nx, ny in ((-1, -1), (0, 0), (1, 1), (2, 2)):
                x, y, (w, h) = self.m.place(nx, ny, (1440, 3168), turn)
                self.assertTrue(0 <= x < w and 0 <= y < h, (turn, nx, ny, x, y))

    def test_the_size_in_use_wins_over_the_panels(self):
        self.assertEqual(self.m.parse_size("Physical size: 1440x3168\nOverride size: 1080x2376\n"), (1080, 2376))
        self.assertEqual(self.m.parse_size("Physical size: 1440x3168\n"), (1440, 3168))
        self.assertIsNone(self.m.parse_size("error"))


class Keyboard(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.k = self.m.Keyboard()

    def test_shift_a(self):
        self.k.key(42, True)
        self.assertEqual(self.k.key(30, True), bytes([2, 0, 4, 0, 0, 0, 0, 0]))
        self.assertEqual(self.k.key(30, False), bytes([2, 0, 0, 0, 0, 0, 0, 0]))

    def test_a_repeat_or_unknown_key_says_nothing(self):
        self.k.key(30, True)
        self.assertIsNone(self.k.key(30, True))
        self.assertIsNone(self.k.key(9999, True))

    def test_release_lets_everything_go(self):
        self.k.key(42, True)
        self.k.key(30, True)
        self.assertEqual(self.k.release(), bytes(8))
        self.assertIsNone(self.k.release())

    def test_too_many_keys_is_a_roll_over(self):
        for code in (30, 31, 32, 33, 34, 35):
            self.k.key(code, True)
        self.assertEqual(self.k.key(36, True), bytes([0, 0, 1, 1, 1, 1, 1, 1]))

    def test_the_usual_keys_are_known(self):
        usage = self.m.USAGE
        for code, want in {16: 0x14, 44: 0x1D, 2: 0x1E, 11: 0x27, 28: 0x28, 14: 0x2A, 57: 0x2C, 103: 0x52, 108: 0x51,
                           105: 0x50, 106: 0x4F, 111: 0x4C, 59: 0x3A, 88: 0x45, 53: 0x38}.items():
            self.assertEqual(usage[code], want, code)


class Session(unittest.TestCase):
    """What comes in as lines goes out as messages."""
    def setUp(self):
        self.m = load()
        self.sent = []
        self.now = 100.0
        self.s = self.m.Session(self.sent.append, (1440, 3168), lambda: self.now)

    def kinds(self):
        return [(b[0], b[1]) for b in self.sent if b[0] == 2]

    def test_a_drag(self):
        for line in ("d 0.5 0.5", "m 0.5 0.4", "u 0.5 0.3"):
            self.s.line(line)
        self.assertEqual(self.kinds(), [(2, 0), (2, 2), (2, 1)])

    def test_a_move_without_a_finger_is_nothing(self):
        self.s.line("m 0.5 0.4")
        self.s.line("u 0.5 0.4")
        self.assertEqual(self.sent, [])

    def test_turning_the_phone_lifts_the_finger_where_it_was(self):
        self.s.line("d 0.5 0.5")
        self.s.turned(1)
        self.assertEqual(self.kinds(), [(2, 0), (2, 1)])
        self.assertEqual(self.sent[1][18:22], struct.pack(">HH", 1440, 3168))
        self.s.line("m 0.5 0.4")
        self.assertEqual(len(self.sent), 2)

    def test_the_first_keys_wait_until_the_phone_has_the_keyboard(self):
        # Android drops what a keyboard says in its first moments.
        self.s.line("k 30 1")
        self.s.line("k 30 0")
        self.assertEqual([b[0] for b in self.sent], [12])
        self.assertAlmostEqual(self.s.wait(), self.m.SETTLE)
        self.now += self.m.SETTLE
        self.s.flush()
        self.assertEqual([b[0] for b in self.sent], [12, 13, 13])
        self.assertEqual(self.sent[1][5 + 2], 4)
        self.assertIsNone(self.s.wait())
        self.s.line("k 31 1")
        self.assertEqual(len(self.sent), 4)

    def test_leaving_lets_go_of_all(self):
        self.s.line("k 30 1")
        self.now += 5
        self.s.flush()
        self.s.line("d 0.5 0.5")
        self.sent.clear()
        self.s.release()
        self.assertEqual([b[0] for b in self.sent], [2, 13])
        self.s.release()
        self.assertEqual(len(self.sent), 2)

    def test_nonsense_is_ignored(self):
        for line in ("", "x", "d", "d a b", "d nan 0.5", "k", "k z 1", "w 0.5"):
            self.s.line(line)
        self.assertEqual(self.sent, [])


class Safety(unittest.TestCase):
    def test_never_waydroid(self):
        m = load()
        self.assertFalse(m.allowed("192.168.240.112:5555"))
        self.assertFalse(m.allowed("-s"))
        self.assertTrue(m.allowed("adb-d958c8cd-lhKyZX._adb-tls-connect._tcp"))


if __name__ == "__main__":
    unittest.main()
