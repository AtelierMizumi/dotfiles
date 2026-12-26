#!/usr/bin/env python3
"""Build the icon font of the OnePlus phone from MingCute's filled icons (Apache-2.0).

    npm pack @iconify-json/mingcute@1.2.10      (then unpack it; the script reads package/icons.json)
    uv run --no-project --with picosvg --with skia-pathops --with fonttools \\
        python scripts/phone/make_icon_font.py <icons.json>

The shell keeps using Material Symbols names; ICONS says which MingCute icon stands for each. Every icon becomes one shape
without overlaps, because the phone draws its icons as distance fields, where a contour hidden inside a glyph shows as a
crack. `name/` draws the icon struck through, for the "off" icons MingCute lacks.
Writes assets/phone-icons/mingcute-fill.ttf and modules/common/glass/PhoneIcons.js."""

import json
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from pathops import Path as Shape
from pathops import PathOp, op
from picosvg.svg import SVG

MIZU = Path(__file__).resolve().parents[2] / "quickshell/.config/quickshell/mizu"
EM = 1000
FAMILY = "Mizu MingCute Fill"

ICONS = dict(pair.split("=") for pair in """
add=add air=wind android=android animation=live-photo apps=grid arrow_back=arrow-left arrow_downward=arrow-down
arrow_forward=arrow-right arrow_upward=arrow-up aspect_ratio=fullscreen-2 auto_awesome=sparkles auto_mode=refresh-4
autorenew=refresh-2 battery_alert=battery-warning battery_android_full=battery battery_charging_full=battery-charging
battery_full=battery bedtime=moon block=forbid-circle bluetooth=bluetooth bluetooth_connected=bluetooth-connected
bluetooth_disabled=bluetooth-off bolt=lightning brightness_6=brightness brightness_7=sun brightness_high=sun brush=brush
calendar_month=calendar cast=cast cast_connected=airplay center_focus_strong=focus check=check chevron_left=left
chevron_right=right cleaning_services=broom clear_all=broom clear_night=moon-stars close=close cloud=clouds coffee=teacup
colorize=color-picker comments_disabled=message-circle-off computer=computer content_copy=copy content_paste=clipboard
contrast=contrast crop=scissors dark_mode=moon delete=delete-2 description=document desktop_windows=monitor dns=server
do_not_disturb_on=minus-circle download=download-2 downloading=refresh-4 drag_indicator=dots drag_pan=move error=alert
expand_less=up expand_more=down favorite=heart fingerprint=fingerprint foggy=fog folder=folder folder_open=folder-open
fullscreen=fullscreen graphic_eq=voice grid_view=classify-2 headphones=headphone height=chevrons-up-down home=home-3
hotel=bed hub=dot-grid image=pic info=information key=key-2 keyboard=keyboard keyboard_alt=keyboard-2
language=translate location_on=map-pin laptop=laptop layers=layers light=desk-lamp light_mode=sun link=link link_off=unlink lock=lock
lock_open=unlock login=enter-door logout=exit lyrics=music-2 memory=chip menu=menu mic=mic mic_off=mic-off
mobile_off=cellphone-2/ monitor=tv-2 monitor_heart=heartbeat motion_photos_off=live-photo/ music_note=music
nightlight=moon-stars notes=document notifications=notification notifications_active=notification-newdot
notifications_off=notification-off palette=palette partly_cloudy_day=sun-cloudy partly_cloudy_night=moon-cloudy pause=pause
pause_circle=pause-circle person=user-3 phonelink_off=cellphone-2/ phonelink_setup=cellphone-vibration photo=pic
photo_library=photo-album pin=pin play_arrow=play power=house-plug power_settings_new=power priority_high=alert
public_off=globe-off rainy=rain refresh=refresh-3 restart_alt=refresh-anticlockwise-1 schedule=time screen_share=airplay
screenshot_monitor=screenshot screenshot_region=screenshot search=search settings=settings-3 settings_b_roll=chip
settings_ethernet=cable shield=shield shield_with_heart=safe-lock shuffle=shuffle skip_next=skip-forward
skip_previous=skip-previous smartphone=cellphone-2 speaker=speaker speed=dashboard sports_esports=game-2
stadia_controller=game-2 sticky_note_2=sticker stop=stop sunny=sun swipe_up=finger-swipe sync=refresh-4 tag=hashtag
task_alt=check-circle terminal=terminal-box text_fields=text thermostat=high-temperature thunderstorm=cloud-lightning
timelapse=time-duration timer=stopwatch toast=layout-top today=calendar-day touch_app=finger-tap translate=translate
travel_explore=world-2 tune=settings-6 tv=tv-1 tv_off=tv-1/ undo=back unfold_less=chevrons-down-up
unfold_more=chevrons-up-down usb=usb vertical_align_top=align-top visibility=eye-2 visibility_off=eye-close
volume_down=volume-low volume_off=volume-mute volume_up=volume vpn_key=key-2 wallpaper=pic-2 warning=warning
wb_sunny=sun weather_snowy=snow web=web web_asset=app-window widgets=layout-grid width=chevrons-left-right wifi=wifi
wifi_2_bar=wifi wifi_find=wifi wifi_off=wifi-off wifi_password=safe-lock wifi_tethering=signal zoom_in=zoom-in
zoom_out=zoom-out
""".split())


def bar(half, reach):
    """A stroke from the top left to the bottom right of a 24 box, `half` thick on each side."""
    shape, pen = Shape(), None
    pen = shape.getPen()
    a, b = 12 - reach, 12 + reach
    pen.moveTo((a - half, a + half))
    pen.lineTo((a + half, a - half))
    pen.lineTo((b + half, b - half))
    pen.lineTo((b - half, b + half))
    pen.closePath()
    return shape


def outline(body, box, struck):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {box} {box}">{body.replace("currentColor", "#000")}</svg>'
    whole = Shape()
    for part in SVG.fromstring(svg).topicosvg().shapes():
        parse_path(part.as_path().d, whole.getPen())
    if struck:
        whole = op(op(whole, bar(2.0, 11), PathOp.DIFFERENCE), bar(0.75, 9), PathOp.UNION)
    whole.simplify(fix_winding=True, keep_starting_points=False)
    return whole


def main():
    data = json.loads(Path(sys.argv[1]).read_text())
    icons, aliases, box = data["icons"], data.get("aliases", {}), data.get("height", 24)
    glyphs, metrics, drawn = {".notdef": TTGlyphPen(None).glyph()}, {".notdef": (EM, 0)}, {}
    missing = []
    for source in sorted(set(ICONS.values())):
        name = source.rstrip("/") + "-fill"
        name = aliases[name]["parent"] if name in aliases else name
        if name not in icons:
            missing.append(source)
            continue
        pen, scale = TTGlyphPen(None), EM / box
        shape = outline(icons[name]["body"], box, source.endswith("/"))
        shape.draw(TransformPen(Cu2QuPen(pen, 0.5, reverse_direction=True), (scale, 0, 0, -scale, 0, EM)))
        glyph = source.replace("-", "_").replace("/", ".struck")
        glyphs[glyph] = pen.glyph()
        drawn[source] = (glyph, 0xE000 + len(drawn))
    if missing:
        sys.exit(f"not in MingCute: {missing}")

    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder(list(glyphs))
    font.setupCharacterMap({code: glyph for glyph, code in drawn.values()})
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics({n: (EM, getattr(g, "xMin", 0)) for n, g in glyphs.items()})
    font.setupHorizontalHeader(ascent=EM, descent=0)
    font.setupNameTable({"familyName": FAMILY, "styleName": "Regular", "copyright": "MingCute Design, Apache License 2.0; converted and subset"})
    font.setupOS2(sTypoAscender=EM, usWinAscent=EM, usWinDescent=0)
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 0
    font.font.recalcTimestamp = False
    (MIZU / "assets/phone-icons").mkdir(parents=True, exist_ok=True)
    font.save(MIZU / "assets/phone-icons/mingcute-fill.ttf")

    table = ",\n".join(f'    "{n}": "\\u{drawn[s][1]:04x}"' for n, s in sorted(ICONS.items()))
    (MIZU / "modules/common/glass/PhoneIcons.js").write_text(
        ".pragma library\n\n// Material Symbols name -> glyph of assets/phone-icons/mingcute-fill.ttf. Written by scripts/phone/make_icon_font.py.\n"
        f"var glyphs = {{\n{table}\n}}\n")
    print(f"{len(drawn)} glyphs for {len(ICONS)} names")


if __name__ == "__main__":
    main()
