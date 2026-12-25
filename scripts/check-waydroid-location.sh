#!/usr/bin/env bash
# Read-only check of Waydroid's rootfs and user data mount locations.
set -uo pipefail
ROOT_PATH=${WAYDROID_ROOT:-/var/lib/waydroid}
USER_PATH=${WAYDROID_USER_DATA:-${HOME}/.local/share/waydroid}
external_mounts=$(findmnt -rn -o TARGET,SOURCE 2>/dev/null | awk '$1 ~ /^\/mnt\// {print $1" "$2}')
unknown=0 external=0
check_path(){
  local p=$1 fs dev target on_ext=no mnt src
  if [[ ! -e $p ]]; then printf 'UNKNOWN  %-40s (path missing; storage location not established)\n' "$p"; unknown=1; return; fi
  fs=$(findmnt -no FSTYPE -T "$p" 2>/dev/null) || fs=unknown
  dev=$(findmnt -no SOURCE -T "$p" 2>/dev/null) || dev=unknown
  target=$(findmnt -no TARGET -T "$p" 2>/dev/null) || target=unknown
  while read -r mnt src; do [[ -n ${mnt:-} && $target == "$mnt" ]] && on_ext="yes ($mnt on $src)"; done <<<"$external_mounts"
  if [[ $on_ext == yes* ]]; then printf 'EXTERNAL %-40s fs=%s dev=%s mount=%s\n' "$p" "$fs" "$dev" "$target"; external=1
  elif [[ $target == unknown || $fs == unknown || $dev == unknown ]]; then printf 'UNKNOWN  %-40s fs=%s dev=%s mount=%s\n' "$p" "$fs" "$dev" "$target"; unknown=1
  else printf 'INTERNAL %-40s fs=%s dev=%s mount=%s\n' "$p" "$fs" "$dev" "$target"; fi
}
echo '== external /mnt mounts =='; [[ -n $external_mounts ]] && echo "$external_mounts" || echo '(none currently mounted)'
echo; echo '== waydroid paths =='; check_path "$ROOT_PATH"; check_path "$USER_PATH"
echo
if (( unknown )); then echo 'UNKNOWN: one or more locations could not be established; no move instructions are provided.'; exit 3
elif (( external )); then echo 'ATTENTION: data is on an external mount. This checker is read-only; plan any migration separately.'; exit 2
else echo 'OK: Waydroid data is on the internal disk.'; exit 0; fi
