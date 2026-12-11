#!/usr/bin/env bash
# Reproducible UFW firewall setup for this Arch/Niri system:
# - Default policies: deny incoming, allow outgoing, deny routed
# - Waydroid bridge (waydroid0: DHCP 67/udp, DNS 53, forward in/out)
# - KDE Connect (1714:1764 TCP/UDP)
# - Minecraft Simple Voice Chat (24454/udp)
# - libvirt NAT bridge (virbr0: DHCP 67/udp, DNS 53, forward in/out)
# - Optional Tailscale (--with-tailscale: 41641/udp + tailscale0)
#
# Usage:
#   bash scripts/setup-firewall.sh [--dry-run] [--with-tailscale]
#   sudo bash scripts/setup-firewall.sh --apply [--with-tailscale]
set -euo pipefail

DRY_RUN=1
WITH_TAILSCALE=0

usage() {
  cat <<'EOF'
Usage: scripts/setup-firewall.sh [--dry-run | --apply] [--with-tailscale] [--help]
  --dry-run         Print ufw commands without modifying the firewall (default)
  --apply           Apply rules with ufw (requires root / sudo)
  --with-tailscale  Also allow Tailscale UDP 41641 and tailscale0 interface
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --apply)
      DRY_RUN=0
      shift
      ;;
    --with-tailscale)
      WITH_TAILSCALE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ $DRY_RUN -eq 0 && $EUID -ne 0 && "${UFW_TEST_ALLOW_NONROOT:-0}" != "1" ]]; then
  echo "Applying UFW rules requires root privileges. Run with sudo:" >&2
  echo "  sudo bash scripts/setup-firewall.sh --apply" >&2
  exit 1
fi

run_ufw() {
  if [[ $DRY_RUN -eq 1 ]]; then
    printf 'ufw'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  ufw "$@"
}

# Base policies
run_ufw default deny incoming
run_ufw default allow outgoing
run_ufw default deny routed

# Waydroid (192.168.240.0/24 on waydroid0)
run_ufw allow in on waydroid0 to any port 67 proto udp comment "waydroid dhcp"
run_ufw allow in on waydroid0 to any port 53 comment "waydroid dns"
run_ufw route allow in on waydroid0 comment "waydroid forward in"
run_ufw route allow out on waydroid0 comment "waydroid forward out"

# KDE Connect (discovery, pairing, file transfer)
run_ufw allow 1714:1764/udp comment "kdeconnect"
run_ufw allow 1714:1764/tcp comment "kdeconnect"

# Minecraft Simple Voice Chat
run_ufw allow 24454/udp comment "minecraft-simple-voice-chat"

# QEMU / KVM libvirt NAT bridge (virbr0)
run_ufw allow in on virbr0 to any port 67 proto udp comment "libvirt dhcp"
run_ufw allow in on virbr0 to any port 53 comment "libvirt dns"
run_ufw route allow in on virbr0 comment "libvirt forward in"
run_ufw route allow out on virbr0 comment "libvirt forward out"

if [[ $WITH_TAILSCALE -eq 1 ]]; then
  run_ufw allow 41641/udp comment "tailscale"
  run_ufw allow in on tailscale0 comment "tailscale-mesh"
fi

run_ufw --force enable
run_ufw reload
