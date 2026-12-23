#!/usr/bin/env bash
# Tests for scripts/dev/try-shell.sh: it takes the place of every Mizu that runs, however that one was started, and brings
# back exactly one. (Two at once drew every bar and widget twice, 2026-12-23.)
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
passed=0 failed=0
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; passed=$((passed + 1)); else echo "FAIL $1: got '$2', want '$3'"; failed=$((failed + 1)); fi; }

mkdir -p "$TMP/bin" "$TMP/config/quickshell/mizu" "$TMP/config/quickshell/mizu-user" "$TMP/run"
touch "$TMP/run/11" "$TMP/run/22" "$TMP/run/33"        # three shells: by name, by path, and somebody else's config
cat >"$TMP/bin/qs" <<EOF
#!/usr/bin/env bash
case "\$1" in
  list) out=""
    for f in "$TMP"/run/*; do
      [[ -e "\$f" ]] || continue; p=\$(basename "\$f")
      case \$p in 11) c=/home/x/.config/quickshell/mizu/shell.qml;; 22) c=/home/x/worktree/quickshell/mizu/shell.qml;; *) c=/home/x/.config/quickshell/other/shell.qml;; esac
      out+="\${out:+,}{\"config_path\":\"\$c\",\"pid\":\$p}"
    done
    echo "[\$out]" ;;
  kill) [[ "\$2" == --pid ]] && rm -f "$TMP/run/\$3" && echo "\$3" >>"$TMP/killed" ;;
esac
EOF
printf '#!/usr/bin/env bash\nls "%s/run" | tr "\\n" " " >"%s/at-start"; exec sleep 30\n' "$TMP" "$TMP" >"$TMP/bin/bwrap"
printf '#!/usr/bin/env bash\necho "$*" >>"%s/spawned"\n' "$TMP" >"$TMP/bin/niri"
printf '#!/usr/bin/env bash\n' >"$TMP/shell-start"
chmod +x "$TMP/bin/"* "$TMP/shell-start"

env PATH="$TMP/bin:$PATH" XDG_CONFIG_HOME="$TMP/config" NIRI_SOCKET=/nowhere MIZU_SHELL_START="$TMP/shell-start" \
  timeout 20 bash "$ROOT/scripts/dev/try-shell.sh" 1 >"$TMP/out" 2>&1
check "it ends well" "$?" 0
check "every Mizu made room, and only Mizu" "$(cat "$TMP/at-start" 2>/dev/null)" "33 "
check "each was asked to quit by its own number" "$(sort "$TMP/killed" 2>/dev/null | tr '\n' ' ')" "11 22 "
check "one shell comes back" "$(grep -c shell-start "$TMP/spawned" 2>/dev/null)" 1
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
