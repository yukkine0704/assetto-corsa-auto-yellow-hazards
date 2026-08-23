local Progress = require('src/race/progress')

local Timing = {}
Timing.__index = Timing

local CAPACITY = 128

local function ringIndex(state, chronological)
  return (state.head + chronological - 2) % CAPACITY + 1
end

local function push(state, time, progress)
  local index
  if state.count < CAPACITY then
    state.count = state.count + 1
    index = ringIndex(state, state.count)
  else
    index = state.head
    state.head = state.head % CAPACITY + 1
  end
  state.times[index] = time
  state.progress[index] = progress
end

function Timing.new()
  return setmetatable({ cars = {} }, Timing)
end

function Timing:reset()
  self.cars = {}
end

function Timing:update(index, now, lap, spline, inPit)
  local state = self.cars[index]
  if not state then
    state = { times = {}, progress = {}, head = 1, count = 0 }
    self.cars[index] = state
  end
  local total = Progress.total(lap, spline)
  local teleported = state.total ~= nil and total - state.total < -0.20 and lap == state.lap
  if teleported then
    state.times, state.progress, state.head, state.count = {}, {}, 1, 0
  end
  state.total, state.lap, state.spline, state.inPit, state.lastUpdate = total, lap, spline, inPit, now
  push(state, now, total)
  return state, teleported
end

function Timing:prune(now)
  for index, state in pairs(self.cars) do
    if now - (state.lastUpdate or now) > 5 then self.cars[index] = nil end
  end
end

function Timing:crossingTime(index, target)
  local state = self.cars[index]
  if not state or state.count < 2 then return nil end
  for chronological = state.count, 2, -1 do
    local ai = ringIndex(state, chronological - 1)
    local bi = ringIndex(state, chronological)
    local ap, bp = state.progress[ai], state.progress[bi]
    if ap <= target and target <= bp and bp > ap then
      local at, bt = state.times[ai], state.times[bi]
      return at + (target - ap) * (bt - at) / (bp - ap)
    end
  end
  return nil
end

function Timing:estimateRate(index)
  local state = self.cars[index]
  if not state or state.count < 2 then return 0 end
  local newest = ringIndex(state, state.count)
  local oldest = ringIndex(state, math.max(1, state.count - 12))
  local dt = state.times[newest] - state.times[oldest]
  if dt <= 0 then return 0 end
  return math.max(0, (state.progress[newest] - state.progress[oldest]) / dt)
end

-- Signed seconds: negative is physically ahead, positive is behind.
function Timing:relativeGap(playerIndex, otherIndex, now, physicalDelta)
  local player, other = self.cars[playerIndex], self.cars[otherIndex]
  if not player or not other then return nil, false end
  local delta = physicalDelta
  if math.abs(delta) < 0.000001 then return 0, true end
  local crossing
  if delta > 0 then
    crossing = self:crossingTime(otherIndex, other.total - delta)
    if crossing then return -(now - crossing), true end
  else
    crossing = self:crossingTime(playerIndex, player.total + delta)
    if crossing then return now - crossing, true end
  end
  local rate = self:estimateRate(playerIndex)
  if rate <= 0 then return nil, false end
  return (delta > 0 and -1 or 1) * math.abs(delta) / rate, false
end

return Timing
