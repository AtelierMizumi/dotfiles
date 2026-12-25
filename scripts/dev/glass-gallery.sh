#!/usr/bin/env bash
# Draw the glass parts (scripts/dev/gallery/shell.qml) to a picture, on the CPU and off-screen: safe while a game runs.
#   glass-gallery.sh <out.png> [scale] [page]
# Nothing reaches the real session: private HOME, D-Bus and runtime directory, and an off-screen KWin.
set -euo pipefail

[[ $# -ge 1 && $# -le 3 ]] || { echo "usage: glass-gallery.sh <out.png> [scale] [page]" >&2; exit 64; }
OUT=$(realpath -m -- "$1")
SCALE=${2:-1}
PAGE=${3:-parts}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
MESA=/usr/share/glvnd/egl_vendor.d/50_mesa.json
if ! command -v kwin_wayland >/dev/null || ! command -v quickshell >/dev/null; then echo "glass-gallery.sh: needs kwin_wayland and quickshell" >&2; exit 2; fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/home/.config" "$work/home/.cache/mizu" "$work/run" "$work/root"
chmod 700 "$work/run"
# `import qs.…` starts at the folder of shell.qml: the gallery stands where the shell's own file would.
for part in modules services scripts assets palette data; do
  [[ -e "$SHELL_DIR/$part" ]] && ln -s "$SHELL_DIR/$part" "$work/root/$part"
done
cp "$HERE/gallery/shell.qml" "$work/root/shell.qml"
[[ -f "$HOME/.cache/mizu/tokens.json" ]] && cp "$HOME/.cache/mizu/tokens.json" "$work/home/.cache/mizu/"
rm -f -- "$OUT"

cat >"$work/client.sh" <<CLIENT
#!/usr/bin/env bash
exec timeout 20 quickshell -p "$work/root/shell.qml" >"$work/qs.log" 2>&1
CLIENT
chmod +x "$work/client.sh"

env -i PATH="$PATH" LANG=C.UTF-8 HOME="$work/home" XDG_RUNTIME_DIR="$work/run" \
  LIBGL_ALWAYS_SOFTWARE=1 __EGL_VENDOR_LIBRARY_FILENAMES="$MESA" QSG_RHI_BACKEND=opengl \
  GALLERY_OUT="$OUT" GALLERY_PAGE="$PAGE" GALLERY_WALL="${GALLERY_WALL:-}" GALLERY_LANG=vi QT_SCALE_FACTOR="$SCALE" \
  timeout 30 dbus-run-session -- kwin_wayland --virtual --width 2560 --height 1600 --socket glass-gallery \
  --no-lockscreen --no-global-shortcuts --exit-with-session "$work/client.sh" >"$work/kwin.log" 2>&1 || true

[[ -z "${GALLERY_LOG:-}" ]] || cp "$work/qs.log" "$GALLERY_LOG"
grep -E ' (WARN|ERROR)|Error|error:' "$work/qs.log" | grep -vE 'dbus|DBus|pipewire|UPower|NetworkManager|portal' | head -20 >&2 || true
[[ -s "$OUT" ]] || { echo "glass-gallery.sh: no picture; last lines:" >&2; tail -15 "$work/qs.log" >&2; exit 1; }
echo "$OUT"
