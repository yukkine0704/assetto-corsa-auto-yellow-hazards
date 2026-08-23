---@ext:basic

local Config = require('src/config')
local Yellow = require('src/detectors/yellow')
local Incident = require('src/detectors/incident')
local Slow = require('src/detectors/slow')
local Lapping = require('src/detectors/lapping')
local Arbiter = require('src/state/arbiter')
local ManualOverride = require('src/state/manual_override')
local Scheduler = require('src/lights/scheduler')
local Ownership = require('src/lights/ownership')
local ManualInput = require('src/lights/manual_input')
local Timing = require('src/race/timing')
local Progress = require('src/race/progress')

local APP = '[ACRaceLights] '
local sim = ac.getSim()
local settings = ac.storage(Config.defaults)

local yellow = Yellow.new()
local incident = Incident.new()
local slow = Slow.new()
local lapping = Lapping.new()
local manualOverride = ManualOverride.new()
local scheduler = Scheduler.new()
local hazardOwnership = Ownership.new(0.50)
local manualInput = ManualInput.new()
local timing = Timing.new()

local function log(message)
  ac.log(APP .. message)
end

local function warn(message)
  ac.warn(APP .. message)
end

local function read(object, key, fallback)
  if object == nil then return fallback end
  local ok, value = pcall(function() return object[key] end)
  if not ok or value == nil then return fallback end
  return value
end

local hasSessionStarted = pcall(function() return sim.isSessionStarted end)
local hasReplayActive = pcall(function() return sim.isReplayActive end)
local hasPaused = pcall(function() return sim.isPaused end)
local hasResultsState = pcall(function() return sim.isLookingAtSessionResults end)

local function makeControlButton(id)
  if not ac.ControlButton then return nil end
  local ok, button = pcall(function() return ac.ControlButton(id) end)
  return ok and button or nil
end

local manualButtons = {
  { makeControlButton('ACTION_HEADLIGHTS_FLASH'), 'MANUAL_FLASH' },
  { makeControlButton('__EXT_HAZARDS'), 'MANUAL_HAZARDS' },
  { makeControlButton('__EXT_TURNSIGNAL_LEFT'), 'MANUAL_LEFT_INDICATOR' },
  { makeControlButton('__EXT_TURNSIGNAL_RIGHT'), 'MANUAL_RIGHT_INDICATOR' }
}

local flashControls
do
  local ok, result = pcall(ac.overrideCarControls)
  if ok then flashControls = result end
end

local function buttonPressed(button)
  if not button then return false end
  local ok, pressed = pcall(function() return button:pressed() end)
  return ok and pressed == true
end

local function explicitManualReason()
  for _, entry in ipairs(manualButtons) do
    if buttonPressed(entry[1]) then return entry[2] end
  end
  return nil
end

local function signalMode(car)
  if read(car, 'hazardLights', false) then return 'HAZARDS' end
  if read(car, 'turningLeftOnly', false) then return 'LEFT' end
  if read(car, 'turningRightOnly', false) then return 'RIGHT' end
  local left = read(car, 'turningLeftLights', false)
  local right = read(car, 'turningRightLights', false)
  if left and right then return 'HAZARDS' end
  if left then return 'LEFT' end
  if right then return 'RIGHT' end
  return 'NONE'
end

local expectedSignalMode
local function setHazards(enabled)
  local mode = enabled and ac.TurningLights.Hazards or ac.TurningLights.None
  local ok, err = pcall(ac.setTurningLights, mode)
  if not ok then
    warn('Turning-light setter failed: ' .. tostring(err))
    return false
  end
  expectedSignalMode = enabled and 'HAZARDS' or 'NONE'
  manualInput:expectSignal(expectedSignalMode, 0.75)
  return true
end

local currentSessionIndex
local drivingArmed = false
local telemetryAccumulator = 0
local timingAccumulator = 0
local appClock = 0
local metadata = {}
local opponents = {}
local opponentCount = 0
local playerRow
local previousCarID
local lastFlashCommanded = false
local lastResolvedState = Arbiter.State.OFF
local lastNotifiedLappingTarget
local currentRequest = Arbiter.resolve({ masterEnabled = false })
local lastGuardReason = 'SESSION_UNAVAILABLE'
local orientationErrorDeg
local gridRefreshGeneration = 0

local orientationBefore = vec3()
local orientationAfter = vec3()

local function resetSessionState(reason)
  yellow:reset()
  incident:reset()
  slow:reset()
  lapping:reset()
  timing:reset()
  scheduler:cancel()
  manualOverride:reset()
  manualInput:reset()
  hazardOwnership:resetCapability()
  drivingArmed = false
  telemetryAccumulator = 0
  timingAccumulator = 0
  metadata = {}
  opponentCount = 0
  playerRow = nil
  orientationErrorDeg = nil
  lastNotifiedLappingTarget = nil
  if reason then log('State reset: ' .. reason) end
end

local function sessionType(session)
  if not session then return 'UNAVAILABLE' end
  if session.type == ac.SessionType.Race then return 'RACE' end
  if session.type == ac.SessionType.Qualify then return 'QUALIFYING' end
  if session.type == ac.SessionType.Practice then return 'PRACTICE' end
  return 'OTHER'
end

local function updateDrivingArm(car, session)
  if drivingArmed or not car or not session then return end
  local kind = sessionType(session)
  local started = hasSessionStarted and read(sim, 'isSessionStarted', false) or false
  if started or read(sim, 'raceFlagType', nil) == ac.FlagType.Start then
    drivingArmed = true
    log('Valid driving state armed')
  elseif not hasSessionStarted and kind ~= 'RACE' and read(car, 'speedKmh', 0) > 10 then
    -- Conservative fallback for CSP builds without isSessionStarted. Race
    -- still waits for the explicit Start flag to avoid formation/grid output.
    drivingArmed = true
    log('Valid driving state armed by non-race movement fallback')
  end
end

local function guardReason(car, session)
  if not car then return 'PLAYER_UNAVAILABLE' end
  if not session then return 'SESSION_UNAVAILABLE' end
  if read(sim, 'isInMainMenu', false) then return 'MAIN_MENU_OR_LOADING' end
  if hasPaused and read(sim, 'isPaused', false) then return 'PAUSED' end
  if hasReplayActive and read(sim, 'isReplayActive', false) then return 'REPLAY' end
  if hasResultsState and read(sim, 'isLookingAtSessionResults', false) then return 'SESSION_RESULTS' end
  if read(sim, 'isSessionFinished', false) then return 'SESSION_FINISHED' end
  if sessionType(session) == 'OTHER' then return 'UNSUPPORTED_SESSION' end
  if read(car, 'isInPit', false) or read(car, 'isInPitlane', false) then return 'PIT_LANE' end
  if read(car, 'justJumped', false) then return 'RESET_OR_TELEPORT' end
  if read(car, 'isAIControlled', false) then return 'AI_CONTROLLED' end
  if not drivingArmed then return 'WAITING_FOR_ACTIVE_DRIVING' end
  return nil
end

local function carMetadata(car)
  local index = read(car, 'index', -1)
  local okID, id = pcall(function() return car:id() end)
  id = okID and id or ('car-' .. tostring(index))
  local cached = metadata[index]
  if cached and cached.id == id then return cached end
  local okDriver, driver = pcall(function() return car:driverName() end)
  local okNumber, number = pcall(function() return car:driverNumber() end)
  cached = {
    id = id,
    driver = okDriver and driver or ('Car ' .. tostring(index)),
    number = okNumber and number or tostring(index)
  }
  metadata[index] = cached
  return cached
end

local function rowForCar(car, row)
  row = row or {}
  local static = carMetadata(car)
  row.index = read(car, 'index', -1)
  row.lap = math.max(0, read(car, 'lapCount', 0))
  row.spline = Progress.clampSpline(read(car, 'splinePosition', 0))
  row.speedKmh = read(car, 'speedKmh', 0)
  row.inPit = read(car, 'isInPit', false) or read(car, 'isInPitlane', false)
  row.driver = static.driver
  row.number = static.number
  row.id = static.id
  row.generation = gridRefreshGeneration
  return row
end

local function carIsUsable(car)
  if not car then return false end
  if read(car, 'index', -1) == 0 then return true end
  return read(car, 'isConnected', false) or read(car, 'isActive', false)
end

local function refreshGrid(playerCar, sampleTiming)
  gridRefreshGeneration = gridRefreshGeneration + 1
  playerRow = rowForCar(playerCar, playerRow)
  if sampleTiming then
    timing:update(0, appClock, playerRow.lap, playerRow.spline, playerRow.inPit)
  end

  opponentCount = 0
  local px, py, pz = playerCar.position.x, playerCar.position.y, playerCar.position.z
  local lookX, lookZ = playerCar.look.x, playerCar.look.z
  local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
  if lookLength > 0.0001 then lookX, lookZ = lookX / lookLength, lookZ / lookLength end
  local playerLength = math.max(2, math.abs(read(read(playerCar, 'aabbSize', nil), 'z', 4.5)))

  for _, car in ac.iterateCars() do
    local index = read(car, 'index', -1)
    if index > 0 and carIsUsable(car) then
      opponentCount = opponentCount + 1
      local row = rowForCar(car, opponents[opponentCount])
      opponents[opponentCount] = row
      if sampleTiming then timing:update(index, appClock, row.lap, row.spline, row.inPit) end

      local dx, dy, dz = car.position.x - px, car.position.y - py, car.position.z - pz
      row.worldDistanceMeters = math.sqrt(dx * dx + dy * dy + dz * dz)
      row.longitudinalMeters = dx * lookX + dz * lookZ
      local otherLength = math.max(2, math.abs(read(read(car, 'aabbSize', nil), 'z', 4.5)))
      row.overlapLengthMeters = (playerLength + otherLength) * 0.5
      row.sideBySide = math.abs(row.longitudinalMeters) <= row.overlapLengthMeters
        and row.worldDistanceMeters <= 10
    end
  end
  for i = opponentCount + 1, #opponents do opponents[i] = nil end
  if sampleTiming then timing:prune(appClock) end
end

local function orientationError(car)
  local trackLength = read(sim, 'trackLengthM', 0)
  if trackLength < 100 then return nil end
  local spline = Progress.clampSpline(read(car, 'splinePosition', 0))
  local offset = math.max(0.00005, 2 / trackLength)
  local before = (spline - offset) % 1
  local after = (spline + offset) % 1
  local ok = pcall(function()
    ac.trackProgressToWorldCoordinateTo(before, orientationBefore)
    ac.trackProgressToWorldCoordinateTo(after, orientationAfter)
  end)
  if not ok then return nil end

  local directionX = orientationAfter.x - orientationBefore.x
  local directionZ = orientationAfter.z - orientationBefore.z
  local lookX, lookZ = car.look.x, car.look.z
  local directionLength = math.sqrt(directionX * directionX + directionZ * directionZ)
  local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
  if directionLength < 0.001 or lookLength < 0.001 then return nil end
  local dot = (directionX * lookX + directionZ * lookZ) / (directionLength * lookLength)
  dot = math.max(-1, math.min(1, dot))
  return math.acos(dot) * 180 / math.pi
end

local function notify(icon, message)
  if settings.showNotifications then ui.toast(icon, message) end
end

local function targetLabel(target)
  if not target then return 'unknown car' end
  local number = target.number and target.number ~= '' and ('#' .. target.number) or ('car ' .. target.index)
  return number
end

local function handleNotification(request, lappingStarted, lappingTarget)
  if request.state ~= lastResolvedState then
    if request.state == Arbiter.State.MANUAL then
      notify(ui.Icons.Warning, 'AC Race Lights\nManual override — automation paused')
    elseif request.state == Arbiter.State.INCIDENT then
      notify(ui.Icons.Warning, 'AC Race Lights\nIncident warning active')
    elseif request.state == Arbiter.State.YELLOW then
      notify(ui.Icons.Warning, 'AC Race Lights\nYellow flag → hazards')
    elseif request.state == Arbiter.State.SLOW then
      notify(ui.Icons.Warning, 'AC Race Lights\nSlow vehicle → hazards')
    end
    lastResolvedState = request.state
  end
  if lappingStarted and lappingTarget and lastNotifiedLappingTarget ~= lappingTarget.index then
    lastNotifiedLappingTarget = lappingTarget.index
    notify(ui.Icons.Info, 'AC Race Lights\nLapping flash → ' .. targetLabel(lappingTarget))
  elseif request.state ~= Arbiter.State.LAPPING then
    lastNotifiedLappingTarget = nil
  end
end

local function flashSupported(car)
  return flashControls ~= nil and read(car, 'hasFlashingLights', false)
end

local function hazardsSupported()
  return hazardOwnership.state ~= Ownership.State.UNSUPPORTED
end

local function triggerManualOverride(reason, car)
  manualOverride:trigger(settings.manualOverrideSeconds, reason)
  scheduler:cancel()
  local actualHazards = read(car, 'hazardLights', false)
  local wasOwned = hazardOwnership.state == Ownership.State.AUTO
    or hazardOwnership.state == Ownership.State.PENDING
  hazardOwnership:releaseOwned(actualHazards, setHazards)
  if not wasOwned and actualHazards then hazardOwnership:markManual(true) end
  log('Manual override: ' .. tostring(reason))
end

local function updateManualInput(car, dt)
  local reason = manualInput:update({
    signalMode = signalMode(car),
    flashActive = read(car, 'flashingLightsActive', false),
    automaticFlashExpected = lastFlashCommanded,
    explicitReason = explicitManualReason()
  }, dt)
  if reason then triggerManualOverride(reason, car) end
end

local function writeFlash(active)
  lastFlashCommanded = false
  if not active or not flashControls then return end
  local ok, err = pcall(function() flashControls.headlightsFlash = true end)
  if ok then
    lastFlashCommanded = true
  else
    warn('Flash control failed and has been disabled: ' .. tostring(err))
    flashControls = nil
    scheduler:cancel()
  end
end

local function disabledOrGuardedSafety(guard)
  return not settings.masterEnabled or guard ~= nil
end

function script.update(dt)
  dt = math.max(0, dt or 0)
  local logicDt = math.min(dt, 0.25)
  appClock = appClock + dt
  Config.clamp(settings)

  local car = ac.getCar(0)
  local sessionIndex = read(sim, 'currentSessionIndex', -1)
  local session = sessionIndex >= 0 and ac.getSession(sessionIndex) or nil
  local currentCarID
  if car then
    local okID, id = pcall(function() return car:id() end)
    if okID then currentCarID = id end
  end
  if currentSessionIndex ~= sessionIndex then
    local sameCar = not previousCarID or not currentCarID or previousCarID == currentCarID
    if car and sameCar then
      hazardOwnership:releaseOwned(read(car, 'hazardLights', false), setHazards)
    end
    currentSessionIndex = sessionIndex
    resetSessionState('session changed')
  end

  if not car then
    scheduler:cancel()
    writeFlash(false)
    currentRequest = Arbiter.resolve({ masterEnabled = settings.masterEnabled, guardReason = 'PLAYER_UNAVAILABLE' })
    return
  end

  if previousCarID and currentCarID and previousCarID ~= currentCarID then
    -- Ownership belonged to the previous car. Never send its release command
    -- to a newly loaded car, whose current signal state might be manual.
    resetSessionState('player car changed')
  end
  previousCarID = currentCarID or previousCarID

  manualOverride:update(dt)
  updateManualInput(car, logicDt)
  updateDrivingArm(car, session)
  local guard = guardReason(car, session)
  lastGuardReason = guard

  local caution = read(sim, 'raceFlagType', nil) == ac.FlagType.Caution
  if settings.yellowEnabled then
    yellow:update(caution, logicDt, settings.yellowReleaseDelay)
  else
    yellow:reset()
  end

  if disabledOrGuardedSafety(guard) then
    incident:reset()
    slow:reset()
    lapping:suppress()
    orientationErrorDeg = nil
  else
    orientationErrorDeg = orientationError(car)
    if settings.slowEnabled then
      slow:update(read(car, 'speedKmh', 0), logicDt, settings)
    else
      slow:reset()
    end
    if settings.incidentEnabled then
      incident:update({
        speedKmh = read(car, 'speedKmh', 0),
        orientationErrorDeg = orientationErrorDeg
      }, logicDt, settings, settings.slowEnabled and slow.active)
    else
      incident:reset()
    end
  end

  telemetryAccumulator = telemetryAccumulator + dt
  timingAccumulator = timingAccumulator + dt
  if not guard and telemetryAccumulator >= 0.05 then
    local sampleTiming = timingAccumulator >= 0.10
    telemetryAccumulator = 0
    if sampleTiming then timingAccumulator = 0 end
    refreshGrid(car, sampleTiming)
  end

  local kind = sessionType(session)
  local canFlash = flashSupported(car)
  local canHazards = hazardsSupported()
  local lappingActive, lappingTarget, lappingDue = false, nil, false
  if not guard and settings.masterEnabled and settings.lappingEnabled and kind == 'RACE'
      and canFlash and playerRow then
    lappingActive, lappingTarget, lappingDue = lapping:update(
      playerRow, opponents, appClock, timing, settings)
  else
    lapping:suppress()
  end

  local context = {
    masterEnabled = settings.masterEnabled,
    guardReason = guard,
    manualOverride = manualOverride:isActive(),
    incident = settings.incidentEnabled and incident.active and (canHazards or canFlash),
    yellow = settings.yellowEnabled and yellow.active and canHazards,
    slow = settings.slowEnabled and slow.active and canHazards,
    lapping = lappingActive,
    lappingTarget = lappingTarget and lappingTarget.index or nil,
    lappingToken = lapping.token
  }

  local preliminary = Arbiter.resolve(context)
  local lappingStarted = false
  if preliminary.state == Arbiter.State.LAPPING and lappingDue and lappingTarget then
    context.lappingToken = lapping:start(lappingTarget.index, appClock)
    lappingStarted = true
  end
  currentRequest = Arbiter.resolve(context)
  if currentRequest.state ~= Arbiter.State.LAPPING then lapping:suppress() end

  local sequenceRequest
  if canFlash and currentRequest.sequence == 'INCIDENT' then
    sequenceRequest = { kind = 'INCIDENT', key = 'incident' }
  elseif canFlash and currentRequest.sequence == 'LAPPING' then
    sequenceRequest = {
      kind = 'LAPPING',
      key = currentRequest.sequenceTarget,
      token = currentRequest.sequenceToken
    }
  end
  local flashOn = scheduler:update(logicDt, sequenceRequest, settings.incidentFlashInterval)
  writeFlash(flashOn)

  local ownershipEvent = hazardOwnership:update(
    currentRequest.wantsHazards and canHazards,
    read(car, 'hazardLights', false),
    logicDt,
    setHazards)
  if ownershipEvent == 'UNSUPPORTED' then
    warn(hazardOwnership.lastFailure or 'Hazards unavailable for this car')
  elseif ownershipEvent == 'LOST' and not manualOverride:isActive() then
    triggerManualOverride('SIGNAL_STATE_CHANGED', car)
  end

  handleNotification(currentRequest, lappingStarted, lappingTarget)
end

local function checkbox(label, key)
  if ui.checkbox(label, settings[key]) then settings[key] = not settings[key] end
end

local function slider(key, label, format, integer)
  local bounds = Config.bounds[key]
  settings[key] = ui.slider(label, settings[key], bounds[1], bounds[2], format, integer == true and true or 1)
end

local function boolText(value)
  return value and 'true' or 'false'
end

local function drawAdvanced()
  slider('yellowReleaseDelay', 'Yellow release delay', 'Yellow release: %.2f s')
  ui.separator()
  slider('spinThresholdDeg', 'Spin threshold', 'Spin threshold: %.0f°', true)
  slider('spinDebounce', 'Spin debounce', 'Spin debounce: %.2f s')
  slider('reversedThresholdDeg', 'Strong reversed threshold', 'Strong reversed: %.0f°', true)
  slider('stoppedSpeedKmh', 'Stopped speed', 'Stopped speed: %.1f km/h')
  slider('stoppedDelay', 'Stopped delay', 'Stopped delay: %.2f s')
  slider('incidentRecoverySpeedKmh', 'Incident recovery speed', 'Incident recovery: %.0f km/h')
  slider('incidentRecoveryDelay', 'Incident recovery delay', 'Incident recovery: %.2f s')
  slider('incidentFlashInterval', 'Incident flash interval', 'Incident repeat: %.1f s')
  ui.separator()
  slider('slowSpeedKmh', 'Slow speed threshold', 'Slow threshold: %.0f km/h')
  slider('slowActivationDelay', 'Slow activation delay', 'Slow activation: %.1f s')
  slider('slowRecoverySpeedKmh', 'Slow recovery speed', 'Slow recovery: %.0f km/h')
  slider('slowRecoveryDelay', 'Slow recovery delay', 'Slow recovery: %.1f s')
  ui.separator()
  slider('lappingGapSeconds', 'Lapping trigger gap', 'Lapping gap: %.2f s')
  slider('lappingRepeatInterval', 'Lapping repeat interval', 'Lapping repeat: %.1f s')
  slider('manualOverrideSeconds', 'Manual override', 'Manual override: %.1f s')
  Config.clamp(settings)
end

local function drawDebug(car)
  checkbox('Enable debug telemetry', 'debugEnabled')
  if not settings.debugEnabled then
    ui.textWrapped('Debug telemetry is off by default.')
    return
  end
  ui.text('Master: ' .. (settings.masterEnabled and 'ON' or 'OFF'))
  ui.text('Current state: ' .. tostring(currentRequest.state))
  ui.text(string.format('Manual override: %.1f s', manualOverride.remaining))
  ui.text('Guard: ' .. tostring(lastGuardReason or 'none'))
  ui.separator()
  ui.text('Yellow: ' .. boolText(yellow.active))
  ui.text('Incident: ' .. boolText(incident.active))
  ui.text('Incident cause: ' .. tostring(incident.cause))
  ui.text('Incident transition: ' .. tostring(incident.lastTransition or 'none'))
  ui.text('Slow: ' .. boolText(slow.active))
  ui.separator()
  ui.text(string.format('Speed: %.1f km/h', read(car, 'speedKmh', 0)))
  ui.text(string.format('Lap: %d', read(car, 'lapCount', 0)))
  ui.text(string.format('Spline: %.5f', read(car, 'splinePosition', 0)))
  ui.text('Pit: ' .. boolText(read(car, 'isInPit', false) or read(car, 'isInPitlane', false)))
  ui.text(orientationErrorDeg and string.format('Orientation error: %.1f°', orientationErrorDeg)
    or 'Orientation error: unavailable')
  ui.separator()
  local ld = lapping.debug or {}
  ui.text('Lapping target: ' .. (ld.target and targetLabel(ld.target) or 'none'))
  ui.text('Lap difference: ' .. tostring(ld.lapDifference or 0))
  ui.text(ld.gapSeconds and string.format('Gap: %.3f s', ld.gapSeconds) or 'Gap: unavailable')
  ui.text('Ahead: ' .. boolText(ld.ahead == true))
  ui.text('Side-by-side: ' .. boolText(ld.sideBySide == true))
  ui.text(ld.repeatRemaining and string.format('Repeat: %.2f s', ld.repeatRemaining) or 'Repeat: n/a')
  ui.separator()
  local hazardCapability = hazardOwnership.state == Ownership.State.UNSUPPORTED and 'no' or 'probing/yes'
  ui.text('Hazards supported: ' .. hazardCapability)
  ui.text('Flash supported: ' .. (flashSupported(car) and 'yes' or 'no'))
  ui.text('Hazards actual: ' .. boolText(read(car, 'hazardLights', false)))
  ui.text('Hazards ownership: ' .. hazardOwnership.state)
  ui.text('Signal mode: ' .. signalMode(car))
  ui.text('Active sequence: ' .. tostring(scheduler:activeSequence() or 'none'))
end

function script.windowMain(_)
  local car = ac.getCar(0)
  ui.header('AC RACE LIGHTS')
  checkbox('Master Automation', 'masterEnabled')
  ui.separator()
  ui.header('SAFETY')
  checkbox('Yellow Hazards', 'yellowEnabled')
  checkbox('Incident Warning', 'incidentEnabled')
  checkbox('Slow Vehicle', 'slowEnabled')
  ui.separator()
  ui.header('TRAFFIC')
  checkbox('Automatic Lapping Flash', 'lappingEnabled')
  ui.separator()
  checkbox('Show notifications', 'showNotifications')
  ui.separator()
  ui.treeNode('Advanced', drawAdvanced)
  ui.treeNode('Debug', function() drawDebug(car) end)
  if not car then
    ui.separator()
    ui.textWrapped('Waiting for player-car telemetry.')
  end
end
