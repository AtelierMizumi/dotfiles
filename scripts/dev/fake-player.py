#!/usr/bin/env python3
"""A music player that plays nothing, for the nested shell (`nested-shell.sh player`): title, position and words, no sound.

usage: fake-player.py <directory>

Puts an MPRIS player on the session bus it is started on and leaves when that bus goes away. A made-up .lrc file in the
directory gives the lyrics widget something to sing without asking the network.
"""

import sys
import time
from pathlib import Path

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

LENGTH = 180
XML = """<node>
<interface name="org.mpris.MediaPlayer2">
  <method name="Raise"/><method name="Quit"/>
  <property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
  <property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
  <property name="DesktopEntry" type="s" access="read"/>
  <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
</interface>
<interface name="org.mpris.MediaPlayer2.Player">
  <method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
  <method name="Seek"><arg type="x" direction="in"/></method>
  <method name="SetPosition"><arg type="o" direction="in"/><arg type="x" direction="in"/></method>
  <signal name="Seeked"><arg type="x"/></signal>
  <property name="PlaybackStatus" type="s" access="read"/><property name="Rate" type="d" access="read"/>
  <property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
  <property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="readwrite"/>
  <property name="Position" type="x" access="read"/>
  <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
  <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
  <property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
</interface></node>"""


def sung(words, start):
    """Every other line says when each word is sung: one every 0.4 s."""
    at = [start + 0.4 * n for n in range(len(words.split()))]
    return " ".join(f"<{int(t) // 60:02d}:{t % 60:05.2f}>{w}" for t, w in zip(at, words.split()))


def main(argv):
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 64
    song = Path(argv[1]) / "test-song.flac"
    song.touch()
    words = "một hai ba bốn năm sáu bảy tám"
    song.with_suffix(".lrc").write_text(
        "".join(f"[{t // 60:02d}:{t % 60:02d}.00]{sung(words, t) if t % 8 == 0 else words}\n" for t in range(0, LENGTH, 4)),
        encoding="utf-8")

    began = time.monotonic()

    def position():
        return int((time.monotonic() - began) % LENGTH * 1_000_000)

    v = GLib.Variant
    metadata = v("a{sv}", {
        "mpris:trackid": v("o", "/mizu/test/1"), "mpris:length": v("x", LENGTH * 1_000_000),
        "xesam:title": v("s", "Test song"), "xesam:artist": v("as", ["Nobody"]), "xesam:album": v("s", "Silence"),
        "xesam:url": v("s", song.as_uri())})
    fixed = {
        "CanQuit": v("b", False), "CanRaise": v("b", False), "HasTrackList": v("b", False), "Identity": v("s", "Fake player"),
        "DesktopEntry": v("s", ""), "SupportedUriSchemes": v("as", []), "SupportedMimeTypes": v("as", []),
        "PlaybackStatus": v("s", "Playing"), "Rate": v("d", 1.0), "MinimumRate": v("d", 1.0), "MaximumRate": v("d", 1.0),
        "Metadata": metadata, "Volume": v("d", 1.0), **{f"Can{k}": v("b", True) for k in
                                                        ("GoNext", "GoPrevious", "Play", "Pause", "Seek", "Control")}}

    loop = GLib.MainLoop()
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    bus.set_exit_on_close(False)
    bus.connect("closed", lambda *_: loop.quit())
    for interface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        bus.register_object("/org/mpris/MediaPlayer2", interface,
                            lambda *args: args[-1].return_value(None),
                            lambda _c, _s, _p, _i, name: v("x", position()) if name == "Position" else fixed[name],
                            lambda *_: True)
    Gio.bus_own_name_on_connection(bus, "org.mpris.MediaPlayer2.mizufake", Gio.BusNameOwnerFlags.NONE, None, None)
    print("playing", flush=True)
    loop.run()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
