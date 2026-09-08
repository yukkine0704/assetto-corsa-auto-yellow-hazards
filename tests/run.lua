package.path = './apps/lua/ACRaceLights/?.lua;./apps/lua/ACRaceLights/?/init.lua;' .. package.path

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
local Progress = require('src/race/progress')
local Timing = require('src/race/timing')

local tests, failures = 0, 0

local function fail(message)
  error(message, 2)
end

local function equal(actual, expected, message)
  if actual ~= expected then
    fail((message or 'values differ') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual))
  end
end

local function near(actual, expected, epsilon, message)
  if math.abs(actual - expected) > (epsilon or 0.0001) then
    fail((message or 'values differ') .. (': expected %.4f, got %.4f'):format(expected, actual))
  end
end

local function check(value, message)
  if not value then fail(message or 'expected truthy value') end
end

local function test(name, callback)
  tests = tests + 1
  local ok, err = pcall(callback)
  if ok then
    print('ok ' .. tests .. ' - ' .. name)
  else
    failures = failures + 1
    print('not ok ' .. tests .. ' - ' .. name)
    print('  ' .. tostring(err):gsub('\n', '\n  '))
  end
end

local function config(overrides)
  local result = {}
  for key, value in pairs(Config.defaults) do result[key] = value end
  for key, value in pairs(overrides or {}) do result[key] = value end
  return Config.clamp(result)
end

test('priority is manual, incident, yellow, slow, lapping', function()
  local base = {
    masterEnabled = true,
    incident = true,
    yellow = true,
    slow = true,
    lapping = true,
    lappingTarget = 42,
    lappingToken = 1
  }
  equal(Arbiter.resolve(base).state, 'INCIDENT')
  base.incident = false
  equal(Arbiter.resolve(base).state, 'YELLOW')
  base.yellow = false
  equal(Arbiter.resolve(base).state, 'SLOW')
  base.slow = false
  equal(Arbiter.resolve(base).state, 'LAPPING')
  base.manualOverride = true
  equal(Arbiter.resolve(base).state, 'MANUAL')
  base.guardReason = 'PIT_LANE'
  equal(Arbiter.resolve(base).state, 'GUARDED')
end)

test('all modules default on while notifications and debug default off', function()
  check(Config.defaults.masterEnabled)
  check(Config.defaults.yellowEnabled)
  check(Config.defaults.incidentEnabled)
  check(Config.defaults.slowEnabled)
  check(Config.defaults.lappingEnabled)
  check(not Config.defaults.showNotifications)
  check(not Config.defaults.debugEnabled)
end)

test('yellow activates immediately and clears only after delay', function()
  local yellow = Yellow.new()
  check(yellow:update(true, 0, 0.5))
  check(yellow:update(false, 0.49, 0.5))
  check(yellow:update(true, 0.01, 0.5), 'reappearance must cancel release')
  check(yellow:update(false, 0.49, 0.5))
  check(not yellow:update(false, 0.01, 0.5))
end)

test('spin debounce, reversed trigger, and stopped trigger', function()
  local cfg = config()
  local incident = Incident.new()
  check(not incident:update({ speedKmh = 80, orientationErrorDeg = 61 }, 0.24, cfg))
  local active, cause = incident:update({ speedKmh = 80, orientationErrorDeg = 61 }, 0.01, cfg)
  check(active); equal(cause, 'SPIN')

  incident:reset()
  active, cause = incident:update({ speedKmh = 50, orientationErrorDeg = 121 }, 0, cfg)
  check(active); equal(cause, 'REVERSED')

  incident:reset()
  check(not incident:update({ speedKmh = 4, orientationErrorDeg = 0 }, 0.99, cfg))
  active, cause = incident:update({ speedKmh = 4, orientationErrorDeg = 0 }, 0.01, cfg)
  check(active); equal(cause, 'STOPPED')
end)

test('off-track alone and reverse gear do not trigger incident', function()
  local incident, cfg = Incident.new(), config()
  for _ = 1, 20 do
    check(not incident:update({ speedKmh = 60, orientationErrorDeg = 0, offTrack = true, gear = -1 }, 0.1, cfg))
  end
end)

test('incident requires two continuous recovered seconds', function()
  local incident, cfg = Incident.new(), config()
  incident:update({ speedKmh = 50, orientationErrorDeg = 121 }, 0, cfg)
  check(incident:update({ speedKmh = 41, orientationErrorDeg = 0 }, 1.99, cfg))
  check(not incident:update({ speedKmh = 41, orientationErrorDeg = 0 }, 0.01, cfg))

  incident:update({ speedKmh = 50, orientationErrorDeg = 121 }, 0, cfg)
  incident:update({ speedKmh = 41, orientationErrorDeg = 0 }, 1.5, cfg)
  incident:update({ speedKmh = 39, orientationErrorDeg = 0 }, 0.1, cfg)
  check(incident:update({ speedKmh = 41, orientationErrorDeg = 0 }, 1.9, cfg))
end)

test('incident hands directly to established slow without hazard gap', function()
  local incident, slow, cfg = Incident.new(), Slow.new(), config()
  incident:update({ speedKmh = 50, orientationErrorDeg = 121 }, 0, cfg)
  local transition
  for _ = 1, 30 do
    local slowActive = slow:update(18, 0.1, cfg)
    local _, _, nextTransition = incident:update({ speedKmh = 18, orientationErrorDeg = 0 }, 0.1, cfg, slowActive)
    transition = nextTransition or transition
  end
  check(slow.active)
  check(not incident.active)
  equal(transition, 'DOWNGRADED_TO_SLOW')
  check(Arbiter.resolve({ masterEnabled = true, incident = incident.active, slow = slow.active }).wantsHazards)
end)

test('slow activates and recovers at configured thresholds', function()
  local slow, cfg = Slow.new(), config()
  check(not slow:update(24, 2.9, cfg))
  check(slow:update(24, 0.1, cfg))
  check(slow:update(41, 1.99, cfg))
  check(not slow:update(41, 0.01, cfg))
end)

test('progress handles start finish wrap', function()
  near(Progress.circularDelta(0.99, 0.01), 0.02)
  near(Progress.circularDelta(0.01, 0.99), -0.02)
  near(Progress.total(5, 0.01) - Progress.total(4, 0.99), 0.02)
end)

test('bounded timing history provides signed gaps', function()
  local timing = Timing.new()
  for n = 0, 20 do
    local now = n * 0.1
    timing:update(0, now, 5, 0.10 + n * 0.001, false)
    timing:update(1, now, 4, 0.11 + n * 0.001, false)
  end
  local gap, historical = timing:relativeGap(0, 1, 2, 0.01)
  check(historical)
  near(gap, -1, 0.001)
  check(timing.cars[0].count <= 128)
end)

local function player(spline, lap)
  return { index = 0, spline = spline or 0.50, lap = lap or 5 }
end

local function opponent(index, lap, spline, gap, sideBySide)
  return {
    index = index,
    lap = lap,
    spline = spline,
    gapSeconds = gap,
    sideBySide = sideBySide,
    number = tostring(index)
  }
end

local timingStub = { relativeGap = function() return nil, false end }

test('lapping accepts 0.8 seconds and rejects invalid targets', function()
  local detector, cfg = Lapping.new(), config()
  local active = detector:update(player(), { opponent(1, 4, 0.51, 0.9, false) }, 0, timingStub, cfg)
  check(not active)
  active = detector:update(player(), { opponent(1, 4, 0.51, 0.8, false) }, 1, timingStub, cfg)
  check(active)
  detector:reset()
  check(detector:update(player(), { opponent(1, 4, 0.51, 0.4, false) }, 0, timingStub, cfg))
  detector:reset()
  check(not detector:update(player(), { opponent(1, 5, 0.51, 0.4, false) }, 0, timingStub, cfg))
  check(not detector:update(player(), { opponent(1, 4, 0.49, 0.4, false) }, 0, timingStub, cfg))
  check(not detector:update(player(), { opponent(1, 4, 0.51, 0.2, true) }, 0, timingStub, cfg))
  check(not detector:update(player(), { opponent(1, 6, 0.49, 0.2, false) }, 0, timingStub, cfg), 'unlapping car behind must not trigger')
end)

test('lapping treats multiple laps identically and excludes pit targets', function()
  local detector, cfg = Lapping.new(), config()
  local target = opponent(1, 2, 0.51, 0.4, false)
  target.inPit = true
  target.closingSpeed = -50
  local validTarget = opponent(2, 4, 0.53, 0.6, false)
  local active, selected, due = detector:update(player(0.50, 5), { target, validTarget }, 0, timingStub, cfg)
  check(active and due, 'a valid on-track target should still be eligible')
  equal(selected.index, 2)

  detector:reset()
  active, selected = detector:update(player(0.50, 5), { target }, 0, timingStub, cfg)
  check(not active, 'a car in pits must never trigger lapping flash')
  equal(selected, nil)
  equal(detector.target, nil)
end)

test('lapping selects ahead correctly across start finish', function()
  local detector, cfg = Lapping.new(), config()
  local active, target = detector:update(player(0.99, 5), {
    opponent(1, 4, 0.01, 0.4, false), opponent(2, 4, 0.97, 0.2, false)
  }, 0, timingStub, cfg)
  check(active)
  equal(target.index, 1)
end)

test('lapping repeat is per target and overtake completion is immediate', function()
  local detector, cfg = Lapping.new(), config()
  local active, target, due = detector:update(player(), {
    opponent(1, 4, 0.51, 0.4, false), opponent(2, 4, 0.52, 0.7, false)
  }, 0, timingStub, cfg)
  check(active and due); equal(target.index, 1)
  detector:start(target.index, 0)
  active, target, due = detector:update(player(), {
    opponent(1, 4, 0.51, 0.4, false), opponent(2, 4, 0.52, 0.7, false)
  }, 4.99, timingStub, cfg)
  check(active and not due); equal(target.index, 1)
  active, target, due = detector:update(player(), {
    opponent(1, 4, 0.51, 0.4, false), opponent(2, 4, 0.52, 0.7, false)
  }, 5.00, timingStub, cfg)
  check(active and due)
  detector:start(target.index, 5.00)

  -- A moves physically behind. B becomes a fresh target immediately.
  active, target, due = detector:update(player(), {
    opponent(1, 4, 0.49, 0.1, false), opponent(2, 4, 0.52, 0.7, false)
  }, 5.01, timingStub, cfg)
  check(active and due); equal(target.index, 2)
end)

test('side by side closest target blocks flashes to a farther target', function()
  local detector, cfg = Lapping.new(), config()
  local active, closest = detector:update(player(), {
    opponent(1, 4, 0.505, 0.1, true), opponent(2, 4, 0.52, 0.5, false)
  }, 0, timingStub, cfg)
  check(not active); equal(closest.index, 1)
end)

test('flash scheduler follows incident pattern and repeats every three seconds', function()
  local scheduler = Scheduler.new()
  local request = { kind = 'INCIDENT', key = 'incident' }
  check(scheduler:update(0, request, 3))
  check(scheduler:update(0.149, request, 3))
  check(not scheduler:update(0.001, request, 3))
  check(scheduler:update(0.100, request, 3))
  check(not scheduler:update(0.150, request, 3))
  check(scheduler:update(0.100, request, 3))
  check(not scheduler:update(0.150, request, 3))
  check(not scheduler:update(2.349, request, 3))
  check(scheduler:update(0.001, request, 3), 'incident must repeat at three seconds')
end)

test('lapping scheduler runs once per token and cancels immediately', function()
  local scheduler = Scheduler.new()
  local request = { kind = 'LAPPING', key = 42, token = 1 }
  check(scheduler:update(0, request, 3))
  check(not scheduler:update(0.150, request, 3))
  check(scheduler:update(0.250, request, 3))
  check(not scheduler:update(0.120, request, 3))
  check(scheduler:update(0.100, request, 3))
  check(not scheduler:update(0.120, request, 3))
  check(not scheduler:update(4, request, 3), 'same token must not repeat')
  request.token = 2
  check(scheduler:update(0, request, 3))
  check(not scheduler:update(0, nil, 3), 'higher priority cancellation must be immediate')
  equal(scheduler:activeSequence(), nil)
end)

test('hazard ownership never clears pre-existing manual hazards', function()
  local ownership, calls = Ownership.new(0.5), {}
  local function setter(value) calls[#calls + 1] = value; return true end
  ownership:update(true, true, 0, setter)
  equal(ownership.state, 'MANUAL')
  ownership:update(false, true, 0, setter)
  equal(#calls, 0)
end)

test('hazard ownership verifies, releases, and degrades safely', function()
  local ownership, calls = Ownership.new(0.5), {}
  local function setter(value) calls[#calls + 1] = value; return true end
  equal(ownership:update(true, false, 0, setter), 'REQUESTED')
  equal(calls[1], true); equal(ownership.state, 'PENDING')
  equal(ownership:update(true, true, 0.1, setter), 'ACQUIRED')
  equal(ownership.state, 'AUTO')
  equal(ownership:update(false, true, 0, setter), 'RELEASED')
  equal(calls[2], false)

  ownership:resetCapability(); calls = {}
  ownership:update(true, false, 0, setter)
  equal(ownership:update(true, false, 0.5, setter), 'UNSUPPORTED')
  equal(ownership.state, 'UNSUPPORTED')
  ownership:update(false, true, 0, setter)
  equal(#calls, 1, 'unsupported output must never send an OFF command')
end)

test('incident yellow slow transitions keep one continuous hazard request', function()
  local ownership, calls = Ownership.new(0.5), {}
  local function setter(value) calls[#calls + 1] = value; return true end
  ownership:update(true, false, 0, setter)
  ownership:update(true, true, 0, setter)
  -- Incident -> Yellow -> Slow all resolve to the same level request.
  ownership:update(Arbiter.resolve({ masterEnabled = true, incident = true }).wantsHazards, true, 0, setter)
  ownership:update(Arbiter.resolve({ masterEnabled = true, yellow = true }).wantsHazards, true, 0, setter)
  ownership:update(Arbiter.resolve({ masterEnabled = true, slow = true }).wantsHazards, true, 0, setter)
  equal(#calls, 1, 'no OFF/ON command is allowed between hazard-owning states')
  ownership:update(false, true, 0, setter)
  equal(#calls, 2); equal(calls[2], false)
end)

test('manual override releases owned output and expires after ten seconds', function()
  local ownership, manual, calls = Ownership.new(0.5), ManualOverride.new(), {}
  local function setter(value) calls[#calls + 1] = value; return true end
  ownership:update(true, false, 0, setter)
  ownership:update(true, true, 0, setter)
  manual:trigger(10, 'FLASH')
  check(ownership:releaseOwned(true, setter))
  equal(calls[#calls], false)
  check(manual:isActive())
  check(not manual:update(9.99))
  check(manual:update(0.01), 'timeout crossing should request immediate reevaluation')
  check(not manual:isActive())
end)

test('manual input distinguishes expected automation and ignores headlights', function()
  local input = ManualInput.new()
  equal(input:update({ signalMode = 'NONE', flashActive = false, headlightsActive = false }, 0), nil)
  input:expectSignal('HAZARDS')
  equal(input:update({ signalMode = 'HAZARDS', flashActive = false, headlightsActive = true }, 0.1), nil)
  equal(input:update({ signalMode = 'LEFT', flashActive = false, headlightsActive = false }, 0.1), 'SIGNAL_STATE_CHANGED')
  equal(input:update({ signalMode = 'LEFT', flashActive = true, automaticFlashExpected = true }, 0.1), nil)
  input:update({ signalMode = 'LEFT', flashActive = false }, 0.1)
  equal(input:update({ signalMode = 'LEFT', flashActive = true }, 0.1), 'MANUAL_FLASH')
  equal(input:update({ signalMode = 'LEFT', explicitReason = 'HAZARD_BUTTON' }, 0.1), 'HAZARD_BUTTON')
end)

test('pit guard suppresses every automatic output', function()
  local result = Arbiter.resolve({
    masterEnabled = true,
    guardReason = 'PIT_LANE',
    incident = true,
    yellow = true,
    slow = true,
    lapping = true
  })
  equal(result.state, 'GUARDED')
  check(not result.wantsHazards)
  equal(result.sequence, nil)
end)

test('manual timeout recomputes an existing condition without an edge', function()
  local manual = ManualOverride.new()
  manual:trigger(10, 'MANUAL_FLASH')
  local context = { masterEnabled = true, manualOverride = manual:isActive(), yellow = true }
  equal(Arbiter.resolve(context).state, 'MANUAL')
  check(manual:update(10))
  context.manualOverride = manual:isActive()
  equal(Arbiter.resolve(context).state, 'YELLOW')
end)

test('advanced settings clamp unsafe values', function()
  local cfg = config({
    spinThresholdDeg = 500,
    reversedThresholdDeg = 20,
    slowSpeedKmh = 99,
    slowRecoverySpeedKmh = 1,
    manualOverrideSeconds = 0
  })
  equal(cfg.spinThresholdDeg, 100)
  check(cfg.reversedThresholdDeg > cfg.spinThresholdDeg)
  check(cfg.slowRecoverySpeedKmh > cfg.slowSpeedKmh)
  equal(cfg.manualOverrideSeconds, 3)
end)

print(('1..%d'):format(tests))
if failures > 0 then
  error(('%d of %d tests failed'):format(failures, tests))
end
print(('all %d deterministic Lua tests passed'):format(tests))
