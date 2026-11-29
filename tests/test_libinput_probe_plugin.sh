#!/usr/bin/env bash
# Load the libinput probe plugin in a Lua 5.4 sandbox that mimics libinput's plugin API v1
# (same allowed globals, mocked libinput/evdev objects) and check that it only logs.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PLUGIN="$ROOT/libinput/.config/libinput/plugins/00-niri-probe.lua"

if ! command -v lua5.4 >/dev/null 2>&1; then
  echo 'RESULT passed=0 failed=0 skipped=1'
  exit 0
fi

lua5.4 - "$PLUGIN" <<'EOF'
local path = arg[1]
local f = assert(io.open(path, "r"), "plugin file missing: " .. path)
local src = f:read("a"); f:close()

local logs, registered, connected, frame_hooks, timers = {}, nil, {}, 0, 0
local libinput = {}
function libinput:register(versions) registered = versions; return 1 end
function libinput:log_info(m) logs[#logs + 1] = tostring(m) end
function libinput:log_debug(m) logs[#logs + 1] = tostring(m) end
function libinput:log_error(m) logs[#logs + 1] = "ERROR " .. tostring(m) end
function libinput:now() return 0 end
function libinput:version() return 1 end
function libinput:connect(name, fn) connected[name] = fn end
function libinput:timer_set_relative() timers = timers + 1 end
function libinput:timer_set_absolute() timers = timers + 1 end

-- Only the globals libinput documents as available to plugins.
local env = {
  assert = assert, error = error, ipairs = ipairs, next = next, pairs = pairs,
  tonumber = tonumber, pcall = pcall, select = select, print = print,
  tostring = tostring, type = type, xpcall = xpcall, table = table,
  string = string, math = math, _VERSION = _VERSION,
  libinput = libinput, evdev = { REL_WHEEL = (2 << 16) | 8, REL_WHEEL_HI_RES = (2 << 16) | 11 },
}
local chunk = assert(load(src, "=probe", "t", env))
chunk()

local function check(cond, msg) if not cond then error("FAIL: " .. msg, 0) end end
check(type(registered) == "table" and registered[1] == 1, "registers plugin API version 1")
check(#logs >= 1 and logs[1]:find("niri%-probe"), "logs a load line naming niri-probe")
check(type(connected["new-evdev-device"]) == "function", "connects new-evdev-device")

local device = {}
function device:name() return "Compx VGN Mouse 2.4G Receiver" end
function device:info() return { bustype = 3, vid = 0x1234, pid = 0x5678 } end
function device:connect(name) if name == "evdev-frame" then frame_hooks = frame_hooks + 1 end end
connected["new-evdev-device"](device)

local seen = false
for _, m in ipairs(logs) do if m:find("Compx VGN Mouse", 1, true) then seen = true end end
check(seen, "logs each new device name")
check(frame_hooks == 0, "does not hook evdev frames (no-op)")
check(timers == 0, "sets no timer (no-op)")
for _, m in ipairs(logs) do check(not m:find("^ERROR"), "no error logs") end
print("ok")
EOF
echo 'RESULT passed=1 failed=0 skipped=0'
