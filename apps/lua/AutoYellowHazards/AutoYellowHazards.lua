-- Auto Yellow Hazards v0.2.0
--
-- A client-side CSP Lua app. It reads only the flag which CSP presents to this
-- client and changes only the player car's turning-light state. It never
-- changes car physics, race rules, AI, or server state.
--
-- API basis (official CSP Lua SDK):
--   ac.getSim().raceFlagType, ac.FlagType.Caution
--   ac.getCar(0).hasTurningLights, .hazardLights, .isInPit, .isInPitlane
--   ac.setTurningLights(ac.TurningLights.Hazards|None)

local sim = ac.getSim()

local settings = ac.storage({
  enabled = true,
  enableRace = true,
  enableQualifying = true,
  enablePractice = true,
  enableInPitLane = false,
  activationDelay = 0.25,
  releaseDelay = 0.10,
  showNotifications = false,
  enableRollingStartHazards = true,
  rollingStartSpeedKmh = 5,
  -- Test-only source override. It affects only this Lua app's decision; it
  -- never writes to race flags, physics, AI, or a server.
  simulateYellow = false
})

-- `ac.StateSim.isReplay` is optional in older CSP builds. Probe it once so an
-- unsupported field cannot crash the update loop.
local hasReplayState = pcall(function() return sim.isReplay end)

local stableYellow = false
local candidateYellow = nil
local candidateTime = 0
local rollingStartActive = false
local rollingStartLatched = false

local automaticControlActive = false
local appTurnedHazardsOn = false
local hazardActivationCheckTime = nil
local controlReason = nil
local unsupportedWarningShown = false
local lastNotificationState = nil
local statusText = 'Waiting for an eligible session'
local simulationWasEnabled = false

local function log(message)
  ac.log('[AutoYellowHazards] ' .. message)
end

local function warn(message)
  ac.warn('[AutoYellowHazards] ' .. message)
end

local function notify(icon, message)
  if settings.showNotifications then ui.toast(icon, message) end
end

local function notifyHazardState(state, icon, message)
  if lastNotificationState == state then return end
  lastNotificationState = state
  notify(icon, message)
end

local function setTurningLights(state)
  local ok, err = pcall(ac.setTurningLights, state)
  if not ok then
    warn('Unable to set turning lights: ' .. tostring(err))
  end
  return ok
end

local function currentSessionIsEnabled()
  local session = ac.getSession(sim.currentSessionIndex)
  if not session then return false, 'No active session' end

  if session.type == ac.SessionType.Race then
    return settings.enableRace, 'Race disabled in settings'
  end
  if session.type == ac.SessionType.Qualify then
    return settings.enableQualifying, 'Qualifying disabled in settings'
  end
  if session.type == ac.SessionType.Practice then
    return settings.enablePractice, 'Practice disabled in settings'
  end
  return false, 'Session type is not enabled'
end

local function hardGuardReason(car)
  if not settings.enabled then return 'Automatic hazards are disabled' end
  if sim.isInMainMenu then return 'Main menu or loading screen' end
  if sim.isSessionFinished then return 'Session has finished' end
  if hasReplayState and sim.isReplay then return 'Replay mode' end
  if not car then return 'Player car is unavailable' end
  if car.justJumped then return 'Car reset or teleport' end
  if not settings.enableInPitLane and (car.isInPit or car.isInPitlane) then
    return 'Pit area excluded by settings'
  end
  local sessionEnabled, sessionReason = currentSessionIsEnabled()
  if not sessionEnabled then return sessionReason end
  return nil
end

local function releaseAutomaticControl(reason)
  if not automaticControlActive then return end

  local car = ac.getCar(0)
  -- We only turn hazards off when this app turned them on and they are still
  -- active. This preserves pre-existing manual hazards and avoids a toggle.
  if appTurnedHazardsOn and car and car.hazardLights then
    if setTurningLights(ac.TurningLights.None) then
      log('Hazards disabled' .. (reason and ': ' .. reason or ''))
      notifyHazardState('clear', ui.Icons.Confirm, 'AUTO HAZARDS\nCLEAR')
    end
  elseif reason then
    log('Automatic control released: ' .. reason)
  end

  automaticControlActive = false
  appTurnedHazardsOn = false
  hazardActivationCheckTime = nil
  controlReason = nil
  -- Record every control release, including ones where there was nothing left
  -- to switch off, so a later activation can produce one fresh notice.
  lastNotificationState = 'clear'
end

local function beginAutomaticControl(reason)
  local car = ac.getCar(0)
  if not car then
    automaticControlActive = false
    appTurnedHazardsOn = false
    statusText = 'Yellow flag detected; player car is unavailable'
    return
  end

  automaticControlActive = true
  controlReason = reason
  statusText = reason == 'rolling start' and 'Rolling start active' or 'Yellow flag active'
  log('Automatic hazards requested: ' .. reason)

  -- Use actual CSP state before acting. A driver who already has hazards on
  -- retains them; the app does not claim ownership and will not clear them.
  if car.hazardLights then
    appTurnedHazardsOn = false
    hazardActivationCheckTime = nil
    log('Hazards already enabled; preserving manual state')
    return
  end

  -- `hasTurningLights` is useful metadata, but some car configs report it
  -- incorrectly despite accepting the explicit CSP command. Do not use it as
  -- a hard compatibility gate; verify the observable hazard state instead.
  if not car.hasTurningLights then
    log('Car reports no turning lights; trying explicit hazard control anyway')
    statusText = 'Trying explicit hazard control for this car'
  end

  if setTurningLights(ac.TurningLights.Hazards) then
    appTurnedHazardsOn = true
    hazardActivationCheckTime = 0.50
    unsupportedWarningShown = false
    log('Hazards enabled')
    notifyHazardState('active', ui.Icons.Warning, reason == 'rolling start'
      and 'AUTO HAZARDS\nROLLING START'
      or 'AUTO HAZARDS\nYELLOW FLAG')
  end
end

local function requestedControlReason()
  if stableYellow then return 'yellow flag' end
  if rollingStartActive then return 'rolling start' end
  return nil
end

local function updateAutomaticControl()
  local reason = requestedControlReason()
  if reason and not automaticControlActive then
    beginAutomaticControl(reason)
  elseif not reason and automaticControlActive then
    releaseAutomaticControl('all automatic conditions cleared')
  elseif reason then
    controlReason = reason
  end
end

local function applyStableYellowState(isYellow)
  if stableYellow == isYellow then return end
  stableYellow = isYellow

  if isYellow then
    log('Yellow flag detected')
  else
    log('Yellow flag cleared')
  end
end

local function updateYellowDebounce(rawYellow, dt)
  if rawYellow == stableYellow then
    candidateYellow = nil
    candidateTime = 0
    return
  end

  if candidateYellow ~= rawYellow then
    candidateYellow = rawYellow
    candidateTime = 0
  end

  -- Ignore pathological hitch lengths: one long loading hitch must not satisfy
  -- a debounce interval by itself.
  candidateTime = candidateTime + math.min(math.max(dt or 0, 0), 0.25)
  local required = rawYellow and math.max(settings.activationDelay, 0)
    or math.max(settings.releaseDelay, 0)
  if candidateTime >= required then
    candidateYellow = nil
    candidateTime = 0
    applyStableYellowState(rawYellow)
  end
end

local function releaseForHardGuard(reason)
  candidateYellow = nil
  candidateTime = 0
  stableYellow = false
  rollingStartActive = false
  rollingStartLatched = false
  statusText = reason
  releaseAutomaticControl(reason)
end

local function updateRollingStartPhase(car)
  local session = ac.getSession(sim.currentSessionIndex)
  local isPreGreenRace = session ~= nil
    and settings.enableRollingStartHazards
    and session.type == ac.SessionType.Race
    and not sim.isSessionStarted
    and sim.raceFlagType ~= ac.FlagType.Start

  if isPreGreenRace and not rollingStartLatched
      and car.speedKmh >= math.max(settings.rollingStartSpeedKmh, 1) then
    rollingStartLatched = true
    log('Rolling start movement detected')
  end

  local nextRollingStartActive = isPreGreenRace and rollingStartLatched or false
  if nextRollingStartActive ~= rollingStartActive then
    rollingStartActive = nextRollingStartActive
    log(rollingStartActive and 'Rolling start phase active' or 'Rolling start phase ended')
  end

  if not isPreGreenRace then
    rollingStartLatched = false
  end
end

function script.update(dt)
  local car = ac.getCar(0)
  local guardReason = hardGuardReason(car)
  if guardReason then
    releaseForHardGuard(guardReason)
    return
  end

  -- If the driver changes the indicator state while the app-owned hazards are
  -- active, stop claiming ownership. This means a manual override will not be
  -- reversed when the yellow flag later clears.
  if automaticControlActive and appTurnedHazardsOn and hazardActivationCheckTime then
    if car.hazardLights then
      hazardActivationCheckTime = nil
    else
      hazardActivationCheckTime = hazardActivationCheckTime - math.max(dt or 0, 0)
      if hazardActivationCheckTime <= 0 then
        hazardActivationCheckTime = nil
        appTurnedHazardsOn = false
        statusText = 'Hazard control unavailable for this car'
        if not unsupportedWarningShown then
          unsupportedWarningShown = true
          warn('Hazard command had no observable effect; automatic control skipped')
          notify(ui.Icons.Warning, 'AUTO HAZARDS\nUNAVAILABLE')
        end
      end
    end
  elseif automaticControlActive and appTurnedHazardsOn and not car.hazardLights then
    appTurnedHazardsOn = false
    log('Manual turning-light change detected; releasing ownership')
  end

  if settings.simulateYellow ~= simulationWasEnabled then
    simulationWasEnabled = settings.simulateYellow
    log(simulationWasEnabled and 'Local yellow simulation enabled' or 'Local yellow simulation disabled')
  end

  -- `raceFlagType` is a single enum: it is the current flag CSP is presenting
  -- to this client, rather than a list of all track-sector or server flags.
  -- The test setting changes only this local boolean, not CSP race state.
  local rawYellow = settings.simulateYellow or sim.raceFlagType == ac.FlagType.Caution
  updateYellowDebounce(rawYellow, dt)
  updateRollingStartPhase(car)
  updateAutomaticControl()

  if not rawYellow and not stableYellow and not rollingStartActive then
    statusText = 'Monitoring for a yellow flag'
  elseif settings.simulateYellow and not stableYellow then
    statusText = 'Local yellow simulation pending'
  elseif settings.simulateYellow then
    statusText = 'Local yellow simulation active'
  end
end

local function checkbox(label, key)
  if ui.checkbox(label, settings[key]) then settings[key] = not settings[key] end
end

function script.windowMain(_)
  ui.header('Auto Yellow Hazards')
  checkbox('Enable automatic hazards', 'enabled')

  ui.separator()
  ui.text('Enabled sessions')
  checkbox('Race', 'enableRace')
  checkbox('Qualifying', 'enableQualifying')
  checkbox('Practice', 'enablePractice')

  ui.separator()
  checkbox('Activate in pit lane', 'enableInPitLane')
  checkbox('Show notifications', 'showNotifications')
  settings.activationDelay = ui.slider('Yellow activation delay', settings.activationDelay, 0, 2, '%.2f s', 2)
  settings.releaseDelay = ui.slider('Yellow release delay', settings.releaseDelay, 0, 2, '%.2f s', 2)

  ui.separator()
  ui.text('Rolling starts')
  checkbox('Automatic hazards during rolling starts', 'enableRollingStartHazards')
  if settings.enableRollingStartHazards then
    settings.rollingStartSpeedKmh = ui.slider(
      'Formation movement threshold', settings.rollingStartSpeedKmh, 1, 30, '%.0f km/h')
  end
  ui.textWrapped('After formation movement is detected, hazards stay on until the green/start flag or race start.')

  ui.separator()
  ui.text('Testing')
  checkbox('Simulate yellow flag locally', 'simulateYellow')
  ui.textWrapped('This tests only Auto Yellow Hazards. It does not set a CSP race flag, change physics, or affect a server.')

  if settings.showNotifications then
    ui.separator()
    ui.textWrapped(statusText)
    if automaticControlActive then
      ui.text('Reason: ' .. (controlReason or 'unknown'))
      ui.text(appTurnedHazardsOn and 'Hazard state: app-owned' or 'Hazard state: manual/unowned')
    end
  end
end
