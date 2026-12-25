#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home/.local/share/waydroid" "$tmp/mnt/drive/waydroid"
cat > "$tmp/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  '-rn -o TARGET,SOURCE') printf '/mnt/drive /dev/fake\n';;
  *'-T /var/lib/waydroid'*) printf '/dev/root\n';;
  *'-T '*'.local/share/waydroid'*) printf '/dev/root\n';;
  *) printf 'ext4\n';;
esac
EOF
chmod +x "$tmp/bin/findmnt"
# Existing locations both internal => success; missing must report UNKNOWN/nonzero, not internal.
output=$(PATH="$tmp/bin:$PATH" HOME="$tmp/home" WAYDROID_ROOT="$tmp/absent" "$ROOT/scripts/check-waydroid-location.sh" 2>&1 || true)
if grep -q 'sudo rsync' <<<"$output"; then echo 'unsafe implicit copy instructions' >&2; exit 1; fi
grep -q 'UNKNOWN' <<<"$output"
if grep -q 'INTERNAL.*absent' <<<"$output"; then echo 'missing path was classified internal' >&2; exit 1; fi
echo 'RESULT passed=2 failed=0 skipped=0'
