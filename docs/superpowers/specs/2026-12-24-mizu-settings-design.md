# Settings, rebuilt for the v3 look - draft for the owner

**Status:** proposal, not approved. Mockup: view "Settings" of `mizu-design-v4.html` (agent-artifacts, design-v4).

## Why

The bar, phone, widgets, launcher, notifications and lockscreen are glass now. Settings is still the ColorOS card design it had before, and it
no longer matches what it controls. Found on 2026-12-24 by comparing every settings key with who reads it:

- **A one-way street:** the bar style picker lists five old styles and not `glass`, the one in use. Picking any of them leaves the glass bar with no
  way back.
- **Controls that do nothing:** `media.leftClick`, `tray.scroll` and `bar.scrollHints` are read by the old bar only.
- **Things without a control:** reduced motion, idle lock and screen-off minutes, date format, one bar layout per monitor, the lockscreen wallpaper
  framing, and the new bounce level.
- **Mostly English:** about 240 labels on seven of the eight pages, in a shell set to Vietnamese. Only Display is translated.
- **Widgets are hard to find:** they are switches at the bottom of a page of 1051 lines. Today, profile and notes were never switched on.

## What it becomes

A left list and one page, in the phone's wide view as now. Same keys, same services, same IPC (`openSettings(page)` keeps the old ids as aliases).

| Group | Page | Holds |
|---|---|---|
| Machine | Connections | Wi-Fi, Bluetooth, DNS/VPN |
| | Sound | outputs, EQ preset, microphone |
| | Display | brightness, scale, night light, outputs, workspaces |
| Look | Wallpaper and colour | wallpaper, scheme, accent, contrast, dark mode |
| | Widgets | **a gallery: a real small preview of each, a tap puts it on the desktop**; "Arrange on the desktop" |
| | Bar | what it shows, hide, size, one per monitor |
| | Motion | bounce level with something to press, reduced motion |
| | Live2D | character, screens, hints, lock position |
| This shell | OnePlus 13 | model, finish, real phone |
| | Lock and login | lockscreen, idle times, fingerprint, login theme |
| | System | language, time, notifications, weather, about, reset |

Rules: a page shows at most seven groups before scrolling matters; a row is one label and one control, a second line only when the label cannot say
it; every change applies at once; search finds a row by its Vietnamese or English words and opens its page with the row lit.

## Approaches

1. **New page files on shared glass rows, one page at a time (recommended).** Each page is data (`{ key, kind, label, options }`) drawn by one row
   component, so translation, search and "is every key reachable" are checked by a test instead of by eye.
2. Recolour the current pages. Quickest, but keeps the English, the dead controls and the hidden widgets.
3. A separate Settings window outside the phone. More room, but a second place to learn, and the phone's wide view is already big enough.

## Order of work

1. Row components and the page-as-data format; a test that every user-facing key has exactly one row and a reader.
2. Widgets gallery and Bar (this is where the traps are).
3. Motion, Display, Wallpaper and colour, Live2D.
4. Connections and Sound: reuse the phone's side panels.
5. Lock and login, OnePlus 13, System; then delete the old pages and `SettingsLook.qml` (asked first).

Old bar styles: proposed to leave the picker. Their code can go later, on its own.
