#!/usr/bin/env bash
# Stand-ins for every program the shell uses to read or change this computer, for tests that press its buttons.
#   fake-tools.sh <dir>      fills <dir>/bin (put it first on PATH), <dir>/home (~/.config parts to copy into the shell's
#                            home) and <dir>/state (one file per value: change them to play another computer)
# A nested shell has a home and a session bus of its own, but NetworkManager, BlueZ, PipeWire, systemd, Tailscale, the
# backlight and other people's processes are the real ones: without these a click there would reach them.
# Every call that changes something is written to <dir>/state/log.
set -euo pipefail

if [[ "$(basename "$0")" == fake-tools.sh ]]; then
  [[ $# -eq 1 ]] || { echo "usage: fake-tools.sh <dir>" >&2; exit 64; }
  mkdir -p "$1/bin" "$1/state" "$1/home/.config/niri/scripts" "$1/home/.config/fcitx5"
  dir=$(cd "$1" && pwd)
  sed "s|^STATE=.*|STATE='$dir/state'|" "$0" >"$dir/bin/.tool"
  chmod +x "$dir/bin/.tool"
  for name in dns warp-cli tailscale waydroid fcitx5-remote pactl wpctl nmcli bluetoothctl wlsunset pkill pgrep systemctl loginctl \
    brightnessctl ddcutil wl-mirror systemd-inhibit setpriv notify-send adb niri; do
    ln -sf .tool "$dir/bin/$name"
  done
  ln -sf "$dir/bin/.tool" "$dir/home/.config/niri/scripts/niri-display-mode"
  printf '[Groups/0]\nName=Default\n\n[Groups/0/Items/0]\nName=keyboard-us\n\n[Groups/0/Items/1]\nName=lotus\n\n[Groups/0/Items/2]\nName=anthy\n' \
    >"$dir/home/.config/fcitx5/profile"
  cd "$dir/state"
  : >log
  echo default >dns; echo off >warp; echo off >tailscale; echo off >waydroid; echo lotus >fcitx; echo ath_m40x_neutral_eq >sink
  echo mic_array >source; echo 40 >sinkvol; echo 100 >sourcevol; echo 0 >sinkmute; echo 0 >sourcemute; echo enabled >wifi; echo yes >bluetooth
  echo "Home" >ssid; echo off >nightlight; echo 0 >delay; echo extend >displays; echo 62 >brightness
  exit 0
fi

STATE=/nonexistent
name=$(basename "$0")
get() { cat "$STATE/$1" 2>/dev/null || true; }
put() { printf '%s\n' "$2" >"$STATE/$1"; }
did() { printf '%s\n' "$name $*" >>"$STATE/log"; }
# <state>/delay: how long a change takes; <state>/fail: the name of a program whose changes fail
slow() { did "$@"; sleep "$(get delay)"; [[ "$(get fail)" != "$name" ]] || { echo "$name: not this time" >&2; exit 1; }; }
[[ "$(get missing)" != *" $name "* ]] || exit 127

case "$name $*" in
  "dns status") printf '  Active Profile: Something (%s)\n' "$(get dns)" ;;
  "dns switch "*) slow "$@"; put dns "$2" ;;
  "warp-cli status")
    case "$(get warp)" in
      on) printf 'Status update: Connected\nNetwork: healthy\n' ;;
      off) printf 'Status update: Disconnected\nReason: Manual Disconnection\n' ;;
      *) echo "Please accept the WARP Terms of Service by running this command in a TTY or by passing the --accept-tos flag." >&2; exit 1 ;;
    esac ;;
  "warp-cli connect") slow "$@"; put warp on ;;
  "warp-cli disconnect") slow "$@"; put warp off ;;
  "tailscale status"*) if [[ "$(get tailscale)" == on ]]; then s=Running; else s=Stopped; fi; printf '{"BackendState":"%s","Self":{"HostName":"laptop"}}\n' "$s" ;;
  "tailscale up"*) slow "$@"; put tailscale on ;;
  "tailscale down") slow "$@"; put tailscale off ;;
  "waydroid status")
    if [[ "$(get waydroid)" == on ]]; then printf 'Session:\tRUNNING\nContainer:\tRUNNING\nVendor type:\tMAINLINE\n'; else printf 'Session:\tSTOPPED\nVendor type:\tMAINLINE\n'; fi ;;
  "waydroid session stop") slow "$@"; put waydroid off ;;
  "waydroid "*) did "$@"; put waydroid on ;;
  "fcitx5-remote -n") get fcitx ;;
  "fcitx5-remote -s "*) slow "$@"; put fcitx "$2" ;;
  "niri-display-mode "*) slow "$@"; put displays "$1" ;;
  "niri msg --json outputs")      # a laptop with a second monitor; everything else goes to the nested niri
    case "$(get displays)" in pc) a='{}' b=null ;; second) a=null b='{}' ;; *) a='{}' b='{}' ;; esac
    printf '{"eDP-1":{"make":"Panel","logical":%s},"HDMI-A-1":{"make":"ASUSTek COMPUTER INC","logical":%s}}\n' "$a" "$b" ;;
  niri*) exec /usr/bin/niri "$@" ;;
  "pgrep -x wl-mirror") [[ "$(get displays)" == mirror ]] ;;
  "pgrep -x wlsunset") [[ "$(get nightlight)" == on ]] ;;
  pgrep*) exit 1 ;;
  "pkill -x wlsunset") did "$@"; put nightlight off ;;
  wlsunset*) did "$@"; put nightlight on ;;
  "pactl get-default-sink") get sink ;;
  "pactl get-default-source") get source ;;
  "pactl set-default-sink "*) slow "$@"; put sink "$2" ;;
  "pactl set-default-source "*) slow "$@"; put source "$2" ;;
  "pactl -f json list sinks")
    cat <<'JSON'
[{"name":"ath_m40x_neutral_eq","description":"ATH-M40x Neutral EQ (JM80E)"},{"name":"ath_m40x_harman_modern","description":"ATH-M40x Harman Modern (JM80E)"},
{"name":"ath_m40x_raw","description":"ATH-M40x Raw [No EQ] (JM80E)"},{"name":"tanchjim_bunny_raw","description":"Tanchjim Bunny [No EQ] (JM80E)"},
{"name":"alsa_output.pci-0000_00_1f.3.HiFi__Speaker__sink","description":"Chipset HD Audio Speaker"},
{"name":"alsa_output.usb-DAC","description":"JM80E DAC [Hardware - Keep 100%]"}]
JSON
    ;;
  "pactl -f json list sources")
    echo '[{"name":"mic_array","description":"HD Audio Digital Microphone"},{"name":"mic_usb","description":"ES9280 HiFi Audio Mono"},{"name":"x.monitor","description":"Monitor of x"}]' ;;
  "pactl -f json list sink-inputs")
    echo '[{"index":7,"mute":false,"corked":false,"properties":{"application.name":"Zen"},"volume":{"front-left":{"value_percent":"80%"}}},{"index":9,"mute":true,"corked":false,"properties":{"application.name":"Discord"},"volume":{"front-left":{"value_percent":"35%"}}}]' ;;
  "pactl -f json list source-outputs")
    echo '[{"index":11,"mute":false,"corked":false,"properties":{"application.name":"Discord"},"volume":{"mono":{"value_percent":"100%"}}}]' ;;
  "pactl subscribe") exec sleep 300 ;;
  "pactl "*) did "$@" ;;
  "wpctl get-volume "*)
    if [[ "$2" == *SINK* ]]; then k=sink; else k=source; fi
    v=$(get ${k}vol); [[ "$(get ${k}mute)" == 1 ]] && m=" [MUTED]" || m=""
    printf 'Volume: %d.%02d%s\n' $((v / 100)) $((v % 100)) "$m" ;;
  "wpctl set-volume "*) did "$@"; if [[ "$2" == *SINK* ]]; then k=sink; else k=source; fi; put ${k}vol "${3%\%}" ;;
  "wpctl set-mute "*) did "$@"; if [[ "$2" == *SINK* ]]; then k=sink; else k=source; fi; put ${k}mute "$3" ;;
  "nmcli -t radio wifi") get wifi ;;
  "nmcli -t -e no -f ACTIVE,SSID "*) [[ -z "$(get ssid)" || "$(get wifi)" != enabled ]] || echo "yes:$(get ssid)" ;;
  "nmcli -t -e no -f SSID,SIGNAL"*)
    [[ "$(get wifi)" == enabled ]] || exit 0
    for n in Home:88:WPA2 Office:71:WPA2 Cafe:64: "Phone hotspot:52:WPA3" Neighbour:40:WPA2 Library:33: Printer:21:WPA2; do
      if [[ "${n%%:*}" == "$(get ssid)" ]]; then u='*'; else u=' '; fi
      echo "$n:$u"
    done ;;
  "nmcli device wifi connect "*)
    did "device wifi connect $4 ${5:+password ***}"
    sleep "$(get delay)"
    [[ "${6:-}" != wrong ]] || { echo "Error: Connection activation failed: secrets were required, but not provided." >&2; exit 4; }
    put ssid "$4" ;;
  "nmcli connection down id "*) did "$@"; put ssid "" ;;
  "nmcli radio wifi "*) did "$@"; if [[ "$3" == on ]]; then put wifi enabled; else put wifi disabled; fi ;;
  nmcli*) ;;
  "bluetoothctl show") [[ "$(get bluetooth)" == none ]] || printf 'Controller 00\n\tPowered: %s\n' "$(get bluetooth)" ;;
  "bluetoothctl devices Connected") [[ "$(get bluetooth)" != yes ]] || echo "Device 02:00:00:00:00:01 Sofle" ;;
  "bluetoothctl devices Paired") [[ "$(get bluetooth)" == none ]] || printf 'Device 02:00:00:00:00:01 Sofle\nDevice 02:00:00:00:00:02 Headset\nDevice 02:00:00:00:00:03 Mouse\n' ;;
  "bluetoothctl info "*) printf '\tBattery Percentage: 0x50 (80)\n' ;;
  "bluetoothctl power "*) did "$@"; if [[ "$2" == on ]]; then put bluetooth yes; else put bluetooth no; fi ;;
  "bluetoothctl "*) did "$@" ;;
  "brightnessctl "*" g") get brightness ;;
  "brightnessctl "*" m") echo 100 ;;
  systemd-inhibit* | setpriv*) did "$name"; exec sleep 300 ;;
  "ddcutil detect "*) printf 'Display 1\n   I2C bus:  /dev/i2c-9\n   DRM connector:  card9-winit\n' ;;
  "ddcutil "*getvcp*) echo "VCP 10 C $(get brightness) 100" ;;
  "ddcutil "*setvcp*) did "$@" ;;
  *) did "$@" ;;
esac
