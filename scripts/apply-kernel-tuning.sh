#!/usr/bin/env bash
# Apply CachyOS kernel & runtime tuning (tuned ZRAM-friendly profile, scx_lavd, disable ananicy-cpp).
# Usage:
#   bash scripts/apply-kernel-tuning.sh --dry-run
#   sudo bash scripts/apply-kernel-tuning.sh
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SRC_ETC="$ROOT/system/etc"
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    --dry-run|-n)
      DRY_RUN=1
      ;;
    --help|-h)
      echo "Usage: [sudo] bash scripts/apply-kernel-tuning.sh [--dry-run]"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

run() {
  if [[ $DRY_RUN -eq 1 ]]; then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

if [[ $DRY_RUN -eq 0 && $EUID -ne 0 ]]; then
  echo "This script installs system files into /etc and manages systemd units." >&2
  echo "Run with sudo:" >&2
  echo "  sudo bash scripts/apply-kernel-tuning.sh" >&2
  exit 1
fi

if [[ -f /etc/tuned/ppd.conf && ! -f /etc/tuned/ppd.conf.orig ]]; then
  run cp -a /etc/tuned/ppd.conf /etc/tuned/ppd.conf.orig
fi

run install -Dm644 \
  "$SRC_ETC/tuned/profiles/cachyos-performance/tuned.conf" \
  /etc/tuned/profiles/cachyos-performance/tuned.conf
run install -Dm644 "$SRC_ETC/tuned/ppd.conf" /etc/tuned/ppd.conf
run install -Dm644 "$SRC_ETC/scx_loader.toml" /etc/scx_loader.toml
run install -Dm644 "$SRC_ETC/sysctl.d/99-osu-latency.conf" /etc/sysctl.d/99-osu-latency.conf

run sysctl --system
run systemctl restart tuned.service tuned-ppd.service
run tuned-adm profile cachyos-performance
run systemctl enable --now scx_loader.service
run systemctl disable --now ananicy-cpp.service
