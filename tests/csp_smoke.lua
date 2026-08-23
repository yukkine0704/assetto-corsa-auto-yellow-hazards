package.path = './apps/lua/ACRaceLights/?.lua;./apps/lua/ACRaceLights/?/init.lua;' .. package.path

local function vec(x, y, z)
  return { x = x or 0, y = y or 0, z = z or 0 }
end

function vec3(x, y, z) return vec(x, y, z) end

local function setTrackPose(car)
  local angle = car.splinePosition * math.pi * 2
  car.position.x = math.cos(angle) * 100
  car.position.y = 0
  car.position.z = math.sin(angle) * 100
  car.look.x = -math.sin(angle)
  car.look.y = 0
  car.look.z = math.cos(angle)
end

local player = {
  index = 0, speedKmh = 80, lapCount = 5, splinePosition = 0.25,
  position = vec(), look = vec(), side = vec(), aabbSize = vec(2, 1, 4.5),
  isActive = true, isConnected = true, isAIControlled = false,
  isInPit = false, isInPitlane = false, justJumped = false,
  hasTurningLights = true, hazardLights = false,
  turningLeftOnly = false, turningRightOnly = false,
  turningLeftLights = false, turningRightLights = false,
  hasFlashingLights = true, flashingLightsActive = false,
  headlightsActive = false, lowBeams = true
}
function player:id() return 'mock_player' end
function player:driverName() return 'Player' end
function player:driverNumber() return '7' end

local other = {
  index = 1, speedKmh = 100, lapCount = 4, splinePosition = 0.272,
  position = vec(), look = vec(), side = vec(), aabbSize = vec(2, 1, 4.5),
  isActive = true, isConnected = true, isInPit = false, isInPitlane = false
}
function other:id() return 'mock_target' end
function other:driverName() return 'Target' end
function other:driverNumber() return '42' end

setTrackPose(player)
setTrackPose(other)

local sim = {
  currentSessionIndex = 0,
  raceFlagType = 0,
  isSessionStarted = true,
  isSessionFinished = false,
  isInMainMenu = false,
  isPaused = false,
  isReplayActive = false,
  isLookingAtSessionResults = false,
  trackLengthM = math.pi * 200,
  carsCount = 2
}
local sessions = {
  { type = 0 },
  { type = 2 },
  { type = 2 }
}
local cars = { player, other }
local flashControls = { headlightsFlash = false }
local turningCalls = {}
local logs = {}

ac = {
  SessionType = { Practice = 0, Qualify = 1, Race = 2 },
  FlagType = { None = 0, Caution = 1, Start = 2 },
  TurningLights = { None = 0, Left = 1, Right = 2, Hazards = 3 }
}

function ac.getSim() return sim end
function ac.getSession(index) return sessions[index + 1] end
function ac.getCar(index) return cars[index + 1] end
function ac.iterateCars() return ipairs(cars) end
function ac.storage(defaults) return defaults end
function ac.overrideCarControls() return flashControls end
function ac.ControlButton()
  return { pressed = function() return false end }
end
function ac.setTurningLights(mode)
  turningCalls[#turningCalls + 1] = mode
  player.hazardLights = mode == ac.TurningLights.Hazards
  player.turningLeftLights = mode == ac.TurningLights.Left or mode == ac.TurningLights.Hazards
  player.turningRightLights = mode == ac.TurningLights.Right or mode == ac.TurningLights.Hazards
end
function ac.trackProgressToWorldCoordinateTo(progress, destination)
  local angle = (progress % 1) * math.pi * 2
  destination.x = math.cos(angle) * 100
  destination.y = 0
  destination.z = math.sin(angle) * 100
end
function ac.log(message) logs[#logs + 1] = message end
function ac.warn(message) logs[#logs + 1] = message end

ui = { Icons = { Warning = 'warning', Info = 'info' } }
function ui.toast() end

script = {}
dofile('apps/lua/ACRaceLights/ACRaceLights.lua')

local function update(dt)
  flashControls.headlightsFlash = false
  script.update(dt)
end

-- Valid Practice session stays invisible with no condition.
update(0.1)
assert(not player.hazardLights)
assert(not flashControls.headlightsFlash, 'lapping must stay disabled in Practice')

-- Yellow is immediate, but release needs a stable 0.5 seconds.
sim.raceFlagType = ac.FlagType.Caution
update(0.01)
assert(player.hazardLights, 'yellow should activate hazards immediately')
update(0.01)
sim.raceFlagType = ac.FlagType.None
update(0.25)
assert(player.hazardLights, 'yellow should hold through release delay')
update(0.25)
assert(not player.hazardLights, 'yellow should release after 0.5 seconds')

-- Player pit entry releases app-owned output immediately.
sim.raceFlagType = ac.FlagType.Caution
update(0.01)
assert(player.hazardLights)
player.isInPitlane = true
update(0.01)
assert(not player.hazardLights, 'pit entry should release automatic hazards')
player.isInPitlane = false
sim.raceFlagType = ac.FlagType.None
update(0.5)

-- A stationary pre-green Race grid remains guarded.
sim.currentSessionIndex = 1
sim.isSessionStarted = false
player.speedKmh = 0
for _ = 1, 8 do update(0.25) end
assert(not player.hazardLights, 'stationary pre-race grid must not become an incident')
sim.isSessionStarted = true
player.speedKmh = 80

-- Strong reversed orientation triggers Incident hazards and flash immediately.
player.look.x, player.look.z = -player.look.x, -player.look.z
update(0.01)
assert(player.hazardLights, 'reversed incident should request hazards')
assert(flashControls.headlightsFlash, 'reversed incident should start flash sequence')

-- The Race session then detects
-- a genuine one-lap-behind target around 0.5 seconds physically ahead.
sim.currentSessionIndex = 2
sim.raceFlagType = ac.FlagType.None
setTrackPose(player)
player.hazardLights = false
local lappingFlashSeen = false
for _ = 1, 8 do
  player.splinePosition = player.splinePosition + 0.0044
  other.splinePosition = other.splinePosition + 0.0044
  setTrackPose(player)
  setTrackPose(other)
  update(0.1)
  lappingFlashSeen = lappingFlashSeen or flashControls.headlightsFlash
end
assert(lappingFlashSeen, 'valid lapped target should receive a flash sequence')
assert(not player.hazardLights, 'lapping should never request hazards')

print(('csp_smoke: ok (%d turning-light commands, %d log entries)'):format(#turningCalls, #logs))
