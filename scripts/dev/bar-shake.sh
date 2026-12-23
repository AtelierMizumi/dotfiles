#!/usr/bin/env bash
# Shakes the glass bar with changing data for a while and checks that nothing in it moves (check-still.py).
#   bar-shake.sh [rounds]        40 rounds take about 25 seconds
set -euo pipefail

ROUNDS=${1:-40}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
work=$(mktemp -d)
export MIZU_DEV_STATE="$work/state"
pgrep -f com.YoStarEN.AzurLane >/dev/null && export LIBGL_ALWAYS_SOFTWARE=1
nested() { bash "$HERE/nested-shell.sh" "$@"; }
trap 'nested stop || true; rm -rf -- "$work"' EXIT

nested start "$SHELL_DIR" >/dev/null
sleep 6
nested ipc call barstyle set glass
nested ipc call options set bar.resources true >/dev/null
sleep 2
python3 -I - "$ROUNDS" >"$work/feeds" <<'PY'
import json, random, sys
rng = random.Random(3)
titles = ["", "a", "On The Way", "Harugatomori, bản dài có tên rất dài để thử xem khung có chạy theo chữ hay không, thật là dài", "春がきて、ぼくら"]
for n in range(int(sys.argv[1])):
    print(json.dumps({"cpu": rng.choice([0, 7, 48, 100]), "mem": rng.choice([3, 56, 99, 100]), "down": 10 ** rng.uniform(0, 9.4),
                      "up": 10 ** rng.uniform(0, 9.4), "title": rng.choice(titles), "window": rng.choice(titles + ["Claude", "Visual Studio Code"]),
                      "unread": rng.choice([0, 1, 9, 10, 250]), "tray": rng.choice([0, 1, 3, 4, 5, 9, 14]), "mic": rng.random() < 0.5,
                      "workspace": rng.randint(1, 9)}, ensure_ascii=False))
PY
n=0
while IFS= read -r feed <&3; do
  nested ipc call barprobe feed "$feed" >/dev/null
  ((n % 5 == 2)) && nested ipc call barprobe notice "{\"key\": $n, \"app\": \"Discord\", \"title\": \"Tin nhắn số $n, dài ngắn khác nhau\", \"critical\": $([[ $((n % 15)) == 2 ]] && echo true || echo false)}" >/dev/null
  nested ipc call barprobe geometry | tail -1 >>"$work/samples.jsonl"
  n=$((n + 1))
done 3<"$work/feeds"
[[ -z "${SHAKE_SHOT:-}" ]] || { shot=$(nested shot shake); sleep 1; cp "$shot" "$SHAKE_SHOT"; }
python3 -B "$HERE/check-still.py" "$work/samples.jsonl"
