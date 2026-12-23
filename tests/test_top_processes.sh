#!/usr/bin/env bash
# Tests for the shell's scripts/system/top-processes.sh, on processes this test starts itself.
set -uo pipefail
SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/quickshell/.config/quickshell/mizu/scripts/system/top-processes.sh"
passed=0 failed=0
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; passed=$((passed + 1)); else echo "FAIL $1: got '$2', expected '$3'"; failed=$((failed + 1)); fi; }
start_of() { local line; local -a part; line=$(<"/proc/$1/stat"); read -ra part <<<"${line##*) }"; echo "${part[19]}"; }
alive() { kill -0 "$1" 2>/dev/null && [[ $(ps -o stat= -p "$1") != Z* ]] && echo yes || echo no; }

sleep 60 & one=$!; sleep 60 & two=$!; sleep 60 & three=$!
trap 'kill "$one" "$two" "$three" 2>/dev/null' EXIT
s1=$(start_of "$one") s2=$(start_of "$two") s3=$(start_of "$three")

check "look lists this test's process" "$(sh "$SCRIPT" look | grep -c "^$one (sleep)")" 1
check "look names it as our own" "$(sh "$SCRIPT" look | sed -n 1p | tr ' ' '\n' | grep -cx "$one")" 1
check "look leaves init to others" "$(sh "$SCRIPT" look | sed -n 1p | tr ' ' '\n' | grep -cx 1)" 0
check "a wrong start time is another process" "$(sh "$SCRIPT" close "$one:$((s1 + 1))")" 0
check "  and it lives on" "$(alive "$one")" yes
check "two are asked, the third entry's check still works" "$(sh "$SCRIPT" close "$one:$s1" "$two:$((s2 + 1))" "$three:$s3")" 2
sleep 0.3
check "  the first ended" "$(alive "$one")" no
check "  the wrong one did not" "$(alive "$two")" yes
check "  the third ended" "$(alive "$three")" no
check "nonsense is ignored" "$(sh "$SCRIPT" close "1:1" "-1:5" "abc:1" "$two" ":" "")" 0
check "  and nothing happened" "$(alive "$two")" yes
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
