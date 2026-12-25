#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/sys/class/drm/renderD128/device" "$tmp/sys/class/drm/renderD129/device" "$tmp/home/.config/niri"
printf 0x10de > "$tmp/sys/class/drm/renderD128/device/vendor"
printf 0x8086 > "$tmp/sys/class/drm/renderD129/device/vendor"
cat > "$tmp/bin/niri" <<'EOF'
#!/usr/bin/env bash
[[ "${NIRI_FAIL:-0}" != 1 ]]
EOF
chmod +x "$tmp/bin/niri"
run(){ PATH="$tmp/bin:$PATH" HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" NIRI_SYSFS="$tmp/sys/class/drm" "$ROOT/scripts/niri-render-gpu" "$@"; }
# Successful write honors XDG_CONFIG_HOME and validates.
run nvidia >/dev/null
test -f "$tmp/home/.config/niri/gpu.kdl"
grep -q 'renderD128' "$tmp/home/.config/niri/gpu.kdl"
# Validation failure returns nonzero and restores prior bytes.
printf 'original\n' > "$tmp/home/.config/niri/gpu.kdl"
if NIRI_FAIL=1 run intel >/dev/null 2>&1; then echo 'expected validation failure' >&2; exit 1; fi
grep -qx original "$tmp/home/.config/niri/gpu.kdl"
echo 'RESULT passed=2 failed=0 skipped=0'
