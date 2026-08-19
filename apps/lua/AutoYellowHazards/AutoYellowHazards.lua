-- Auto Yellow Hazards v0.1.0
-- CSP Lua app. The initial monitor intentionally observes only the race flag;
-- the controller is added once the API surface has been validated.

local sim = ac.getSim()
local wasYellow = false

local function log(message)
  ac.log('[AutoYellowHazards] ' .. message)
end

function script.update(_)
  -- raceFlagType is the flag CSP is currently presenting to this client.
  local isYellow = sim.raceFlagType == ac.FlagType.Caution
  if isYellow == wasYellow then return end

  wasYellow = isYellow
  log(isYellow and 'Yellow flag detected' or 'Yellow flag cleared')
end

function script.windowMain(_)
  ui.text('Auto Yellow Hazards')
  ui.separator()
  ui.text('Flag monitor proof of concept')
  ui.text(wasYellow and 'Yellow flag: active' or 'Yellow flag: inactive')
end
