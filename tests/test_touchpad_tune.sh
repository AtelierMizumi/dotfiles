#!/usr/bin/env bash
# scripts/touchpad-tune edits only accel-speed / scroll-factor inside niri's touchpad block,
# validates with `niri validate`, and restores the file when validation fails.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat > "$tmp/bin/niri" <<'EOF'
#!/usr/bin/env bash
[[ "${NIRI_FAIL:-0}" != 1 ]]
EOF
chmod +x "$tmp/bin/niri"

cat > "$tmp/config.kdl" <<'EOF'
input {
    touchpad {
        tap
        natural-scroll
        // accel-speed 0.2
    }

    mouse {
        accel-speed 0.0
        accel-profile "flat"
    }
}
EOF
cp "$tmp/config.kdl" "$tmp/original.kdl"

run() { PATH="$tmp/bin:$PATH" TOUCHPAD_TUNE_CONFIG="$tmp/config.kdl" "$ROOT/scripts/touchpad-tune" "$@"; }
touchpad() { awk '/^    touchpad \{/{on=1} on{print} on&&/^    \}/{exit}' "$tmp/config.kdl"; }
mouse_line() { grep -c '^        accel-speed 0.0$' "$tmp/config.kdl"; }
passed=0
ok() { passed=$((passed + 1)); }

# show reports libinput/niri defaults when nothing is set.
out=$(run show)
grep -q 'accel-speed 0 (default)' <<<"$out"; grep -q 'scroll-factor 1 (default)' <<<"$out"; ok

# Stepping from defaults inserts active lines inside the touchpad block only.
run scroll + >/dev/null
grep -qx '        scroll-factor 1.1' < <(touchpad); ok
run accel - >/dev/null
grep -qx '        accel-speed -0.1' < <(touchpad); ok
[[ $(mouse_line) == 1 ]]; ok
grep -q '// accel-speed 0.2' < <(touchpad); ok

# Explicit values replace the existing line instead of adding a second one.
run scroll 0.8 >/dev/null
grep -qx '        scroll-factor 0.8' < <(touchpad)
[[ $(touchpad | grep -c 'scroll-factor') == 1 ]]; ok

# Values are clamped to niri's accepted ranges.
run accel 5 >/dev/null
grep -qx '        accel-speed 1' < <(touchpad); ok
run scroll 0 >/dev/null
grep -qx '        scroll-factor 0.1' < <(touchpad); ok

# A failed validation restores the previous bytes and exits nonzero.
cp "$tmp/config.kdl" "$tmp/before-fail.kdl"
if NIRI_FAIL=1 run scroll 2 >/dev/null 2>&1; then echo 'expected validation failure' >&2; exit 1; fi
cmp -s "$tmp/config.kdl" "$tmp/before-fail.kdl"; ok

# Garbage input is rejected without touching the file.
if run scroll abc >/dev/null 2>&1; then echo 'expected bad value to fail' >&2; exit 1; fi
cmp -s "$tmp/config.kdl" "$tmp/before-fail.kdl"; ok

# reset removes only the active lines this tool manages.
run reset >/dev/null
cmp -s "$tmp/config.kdl" "$tmp/original.kdl"; ok

echo "RESULT passed=${passed} failed=0 skipped=0"
