-- No-op libinput plugin: proves that niri loads plugins from ~/.config/libinput/plugins.
-- It logs one line when loaded and one per input device, and never touches events.
-- See docs/research/smooth-scrolling.md, section 4 (Option B).

libinput:register({ 1 })

local function say(message)
  local line = "niri-probe: " .. message
  libinput:log_info(line)
  print(line) -- stdout too, in case the compositor drops libinput info logs
end

say("loaded")

libinput:connect("new-evdev-device", function(device)
  local info = device:info()
  say(string.format(
    "device %q bus=0x%x vid=0x%04x pid=0x%04x",
    device:name(),
    info.bustype or 0,
    info.vid or 0,
    info.pid or 0
  ))
end)
