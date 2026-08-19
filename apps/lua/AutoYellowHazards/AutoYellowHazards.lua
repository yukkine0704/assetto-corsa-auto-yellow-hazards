-- Auto Yellow Hazards v0.1.0
-- CSP Lua app. This runs in the client process and never alters car physics or
-- race rules. CSP's explicit turning-light setter avoids emulating a key press.

local sim = ac.getSim()
local wasYellow = false
local automaticControlActive = false
local appTurnedHazardsOn = false

local function log(message)
  ac.log('[AutoYellowHazards] ' .. message)
end

local function setTurningLights(state)
  local ok, err = pcall(ac.setTurningLights, state)
  if not ok then
    ac.warn('[AutoYellowHazards] Unable to set turning lights: ' .. tostring(err))
  end
  return ok
end

local function beginAutomaticControl()
  local car = ac.getCar(0)
  if not car or not car.hasTurningLights then
    log('Hazards unavailable for this car; automatic control skipped')
    return
  end

  automaticControlActive = true

  -- Never toggle. If the driver already enabled hazards, leave that manual state
  -- alone and do not claim ownership of it.
  if car.hazardLights then
    appTurnedHazardsOn = false
    log('Yellow flag detected; hazards were already enabled')
    return
  end

  if setTurningLights(ac.TurningLights.Hazards) then
    appTurnedHazardsOn = true
    log('Yellow flag detected; hazards enabled')
  end
end

local function endAutomaticControl()
  if not automaticControlActive then return end

  local car = ac.getCar(0)
  -- Only clear a state this app set. If manual input took over, do nothing.
  if appTurnedHazardsOn and car and car.hazardLights then
    if setTurningLights(ac.TurningLights.None) then
      log('Yellow flag cleared; hazards disabled')
    end
  else
    log('Yellow flag cleared')
  end

  automaticControlActive = false
  appTurnedHazardsOn = false
end

function script.update(_)
  -- raceFlagType is the flag CSP is currently presenting to this client.
  local isYellow = sim.raceFlagType == ac.FlagType.Caution
  if isYellow == wasYellow then return end

  wasYellow = isYellow
  if isYellow then
    beginAutomaticControl()
  else
    endAutomaticControl()
  end
end

function script.windowMain(_)
  ui.text('Auto Yellow Hazards')
  ui.separator()
  ui.text('CSP-native hazard controller')
  ui.text(wasYellow and 'Yellow flag: active' or 'Yellow flag: inactive')
  ui.text(automaticControlActive and 'Automatic mode: active' or 'Automatic mode: idle')
end
