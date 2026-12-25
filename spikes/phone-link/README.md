# Track F Spike Report — Real OnePlus 13 via scrcpy 5.1

Date: 2026-12-23
Device: OnePlus 13 (`PJZ110`), Android 16 (ColorOS 16), 1440x3168 @ 640 dpi, 120 Hz.
Host: Arch Linux, `niri` (nested off-screen on Intel iGPU), `scrcpy 5.1`, Mesa 26.3.3.

## Constraints respected

- Everything kept in `spikes/phone-link/`; nothing added to the shell.
- Always addressed by explicit serial (`d958c8cd` or `192.168.1.4:5555`). Never touched Waydroid (`192.168.240.112:5555`).
- No screen recording; only `com.android.settings` on a virtual display was inspected.
- No screenshots with personal info (Wi-Fi name / account name) are committed.

## Measurements (`measure.sh`, off-screen nested niri, 1920x1080)

| Test | Serial | Codec / size | Decode | GPU node | CPU (1 core) | RSS | Result |
|---|---|---|---|---|---:|---:|---|
| `vd-settings` | `d958c8cd` (USB hub `3-2.2.3`) | h265, `752x1656/320`, 8M | VA-API | `/dev/dri/renderD128` | 0.2% | 117.7 MB | **Flaky** — USB hub re-enumerated (`WARN: Device disconnected`) |
| `vd-settings-h264` | `d958c8cd` (USB hub `3-2.2.3`) | h264, `752x1656/320`, 8M | VA-API | `/dev/dri/renderD128` | 0.0% | 122.1 MB | **Flaky** — USB hub re-enumerated (`WARN: Device disconnected`) |
| `vd-settings-wifi` | `192.168.1.4:5555` | h265, `752x1656/320`, 8M | VA-API | `/dev/dri/renderD128` | 0.2% | 122.8 MB | **Pass** — crisp Settings UI rendered, zero disconnects |
| `vd-settings-usb-direct` | `d958c8cd` (direct `usb:3-1`) | h265, `752x1656/320`, 8M | VA-API | `/dev/dri/renderD128` | 0.0% | 122.8 MB | **Pass** — `transport_id: 115` held steady, zero disconnects |

## Key findings

1. **Way 1 (borderless `scrcpy` window) is overwhelmingly cheap and clean.**
   - Hardware decode works out of the box via Intel VA-API (`Interop: vaapi`, `Video decoding: vaapi`) on `/dev/dri/renderD128`.
   - Idle/static CPU cost is ~`0.2%` of one core (well under the `10%` budget); RSS is ~`123 MB`.
   - `niri` sees the window cleanly as `app_id: "scrcpy"` with custom `--window-title`.
   - **Way 2 (`v4l2loopback` + QtMultimedia) is not needed** unless turning the live video in 3D becomes a hard requirement (`v4l2loopback` is not currently loaded).

2. **`--new-display` + `--start-app` works on ColorOS 16 / Android 16.**
   - Creates an isolated display (`FLAG_OWN_DISPLAY_GROUP`, `FLAG_ALWAYS_UNLOCKED`, `FLAG_PRESENTATION`) without waking or touching the phone's main screen (`Built-in Screen` remained `OFF`/`DOZE`).
   - Closing `scrcpy` tears down the virtual display cleanly (`0` stray `scrcpy` displays left).
   - `--no-window` is incompatible with `--new-display` in `scrcpy 5.1` (`ERROR: --new-display is incompatible with --no-video`).

3. **Hardware finding: USB hub `usb:3-2.2.3` was flapping; direct port `usb:3-1` is solid.**
   - On the hub (`usb:3-2.2.3`), `transport_id` jumped `84 -> 101 -> 105 -> 108` and dropped `scrcpy`.
   - After moving the cable directly to `usb:3-1`, `transport_id: 115` stayed completely stable through an 8 s `scrcpy` session with zero disconnects (`0.0%` CPU, `122.8 MB` RSS, VA-API decode).
   - Wi-Fi (`192.168.1.4:5555`, `transport_id: 14`) also remained rock-solid.
   - For `PhoneLinkService`: always pass an explicit `--serial`, and handle `WARN: Device disconnected` / exit cleanly so the drawn phone falls back without freezing.

## Recommendation

Proceed with **Way 1 (borderless `scrcpy` window under a transparent hole in the phone display, plus `--new-display` floating app windows)** for `PhoneLinkService.qml`.

Still needed before finalizing the `PhoneLinkService` spec:
- Owner's hands-on check of touch/keyboard/scroll latency (< 80 ms) on a stable direct USB port (or Wi-Fi if approved).
- Optional: 2-app simultaneous `--new-display` test and 3D-rotation hide/still-frame check.
