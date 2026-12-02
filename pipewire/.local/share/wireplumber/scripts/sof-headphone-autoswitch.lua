-- Auto-switch ALSA UCM HiFi profile between Headphones and Speaker on sof-hda-dsp
-- when the 3.5mm jack availability changes (EnumRoute "[Out] Headphones").

local cutils = require ("common-utils")
local log = Log.open_topic ("s-device")

local TARGET_DEVICE = "alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic"
local last_hp_avail = nil

local function getHeadphoneAvailability (device)
  for p in device:iterate_params ("EnumRoute") do
    local route = cutils.parseParam (p, "EnumRoute")
    if route and route.name == "[Out] Headphones" then
      return route.available
    end
  end
  return nil
end

local function getActiveProfile (device)
  for p in device:iterate_params ("Profile") do
    local profile = cutils.parseParam (p, "Profile")
    if profile then
      return profile
    end
  end
  return nil
end

local function findProfileIndexBySubstring (device, needle)
  for p in device:iterate_params ("EnumProfile") do
    local profile = cutils.parseParam (p, "EnumProfile")
    if profile and profile.name and profile.available ~= "no" then
      if string.sub (profile.name, 1, 4) == "HiFi" and
          string.find (profile.name, needle, 1, true) then
        return profile.index, profile.name
      end
    end
  end
  return nil, nil
end

SimpleEventHook {
  name = "custom/sof-headphone-autoswitch-init",
  after = "device/select-profile-on-device-added",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "device-added" },
    },
  },
  execute = function (event)
    local device = event:get_subject ()
    if device.properties["device.name"] ~= TARGET_DEVICE then
      return
    end
    local hp_avail = getHeadphoneAvailability (device)
    if hp_avail ~= nil then
      last_hp_avail = hp_avail
      log:info (device, "Initial [Out] Headphones availability: " .. tostring (hp_avail))
    end
  end
}:register ()

SimpleEventHook {
  name = "custom/sof-headphone-autoswitch-on-route",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "device-params-changed" },
      Constraint { "event.subject.param-id", "c", "EnumRoute" },
    },
  },
  execute = function (event)
    local device = event:get_subject ()
    if device.properties["device.name"] ~= TARGET_DEVICE then
      return
    end

    local hp_avail = getHeadphoneAvailability (device)
    if hp_avail == nil then
      return
    end

    if last_hp_avail == nil then
      last_hp_avail = hp_avail
      return
    end

    if hp_avail == last_hp_avail then
      return
    end

    last_hp_avail = hp_avail

    local active_profile = getActiveProfile (device)
    if active_profile and (active_profile.name == "off" or active_profile.name == "pro-audio") then
      return
    end

    local needle = nil
    if hp_avail == "yes" then
      needle = "Headphones"
    elseif hp_avail == "no" then
      needle = "Speaker"
    else
      return
    end

    local target_idx, target_name = findProfileIndexBySubstring (device, needle)
    if target_idx ~= nil and (not active_profile or tonumber (active_profile.index) ~= tonumber (target_idx)) then
      local param = Pod.Object {
        "Spa:Pod:Object:Param:Profile", "Profile",
        index = tonumber (target_idx),
        save = false,
      }
      log:info (device, "Jack availability changed (" .. hp_avail .. "), switching profile to " .. target_name)
      device:set_param ("Profile", param)
    end
  end
}:register ()
