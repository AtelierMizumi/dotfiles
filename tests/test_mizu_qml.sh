#!/usr/bin/env bash
# Runs the QML tests of the parts that need nothing but QtQuick (tests/qml/tst_*.qml), without a screen.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
RUNNER=/usr/lib/qt6/bin/qmltestrunner      # /usr/bin has Qt 5's
if [[ ! -x "$RUNNER" ]]; then
  echo "SKIP all (no qmltestrunner)"
  echo "RESULT passed=0 failed=0 skipped=1"
  exit 0
fi
output=$(env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 60 "$RUNNER" -input "$ROOT/tests/qml" 2>&1)
code=$?
grep -E '^(FAIL|XPASS|QFATAL|   (Actual|Expected|Loc))|Error|error' <<<"$output"
passed=$(grep -c '^PASS ' <<<"$output")
failed=$(grep -c '^FAIL' <<<"$output")
[[ $code -ne 0 && $failed -eq 0 ]] && failed=1
[[ $passed -eq 0 && $failed -eq 0 ]] && failed=1
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
