#!/usr/bin/env bash
# The login theme and its installer: what it writes, where, and that it can be taken back.
# check() evals its second argument, so the single quotes and the "unused" variables are intended.
# shellcheck disable=SC2016,SC2034
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
T=$(mktemp -d); trap 'rm -r -- "${T:?}"' EXIT
fail=0
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
export MIZU_SDDM_THEMES=$T/themes MIZU_SDDM_CONF=$T/conf HOME=$T/home XDG_CACHE_HOME=
mkdir -p "$T/conf" "$T/home/.cache/mizu/state"
printf '[Theme]\nCurrent=other\n' >"$T/conf/20-other.conf"
before=$(cat "$T/conf/20-other.conf")

bash "$ROOT/scripts/install-sddm-mizu.sh" >"$T/out" 2>&1
check "installs without a wallpaper" '[[ -f $T/themes/mizu/Main.qml && -f $T/themes/mizu/metadata.desktop ]]'
check "says the background stays plain" 'grep -q "stays plain" "$T/out"'
check "is read after every other choice" '[[ $(ls "$T/conf" | sort | tail -1) == 30-mizu.conf ]]'
check "selects the theme" 'grep -qx "Current=mizu" "$T/conf/30-mizu.conf"'
check "leaves the other choice alone" '[[ $(cat "$T/conf/20-other.conf") == "$before" ]]'
bash "$ROOT/scripts/install-sddm-mizu.sh" --remove >/dev/null 2>&1
check "--remove gives the choice back" '[[ ! -e $T/conf/30-mizu.conf && -f $T/conf/20-other.conf ]]'
bash "$ROOT/scripts/install-sddm-mizu.sh" --nonsense >/dev/null 2>&1
check "an unknown option is refused" '[[ $? -eq 64 ]]'
check "root is needed for the real folders" '! env -u MIZU_SDDM_THEMES -u MIZU_SDDM_CONF bash "$ROOT/scripts/install-sddm-mizu.sh" >/dev/null 2>&1 || [[ $EUID -eq 0 ]]'
Q=$ROOT/sddm/mizu/Main.qml
check "the theme needs nothing but QtQuick" '[[ $(grep -c "^import " "$Q") -eq 1 ]]'
check "the password is never shown as text" 'grep -q "echoMode: TextInput.Password" "$Q"'
exit $fail
