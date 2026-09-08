local Progress = require('src/race/progress')

local Lapping = {}
Lapping.__index = Lapping

function Lapping.new()
  return setmetatable({
    target = nil,
    token = 0,
    lastFlashByTarget = {},
    debug = {}
  }, Lapping)
end

function Lapping:reset()
  self.target = nil
  self.token = 0
  self.lastFlashByTarget = {}
  self.debug = {}
end

function Lapping:suppress()
  self.target = nil
  self.debug.active = false
end

local function isSideBySide(player, opponent)
  if opponent.sideBySide ~= nil then return opponent.sideBySide end
  local longitudinal = opponent.longitudinalMeters
  local distance = opponent.worldDistanceMeters
  local overlap = opponent.overlapLengthMeters or 5
  return longitudinal ~= nil and distance ~= nil and math.abs(longitudinal) <= overlap and distance <= 10
end

function Lapping:update(player, opponents, now, timing, config)
  local closest, closestDelta
  for _, opponent in ipairs(opponents) do
    if opponent.index ~= player.index and not opponent.inPit and (player.lap - opponent.lap) >= 1 then
      local delta = Progress.circularDelta(player.spline, opponent.spline)
      if delta > 0 and (not closestDelta or delta < closestDelta) then
        closest, closestDelta = opponent, delta
      end
    end
  end

  self.debug = { active = false, ahead = closest ~= nil, physicalDelta = closestDelta }
  if not closest then
    self.target = nil
    return false, nil, false, nil
  end

  local sideBySide = isSideBySide(player, closest)
  local gap, historical
  if closest.gapSeconds ~= nil then
    gap, historical = closest.gapSeconds, true
  else
    gap, historical = timing:relativeGap(player.index, closest.index, now, closestDelta)
  end
  local gapAbs = gap and math.abs(gap) or math.huge
  self.debug = {
    active = false,
    target = closest,
    lapDifference = player.lap - closest.lap,
    ahead = true,
    sideBySide = sideBySide,
    gapSeconds = gapAbs,
    historicalGap = historical,
    physicalDelta = closestDelta
  }

  if sideBySide or gapAbs > config.lappingGapSeconds then
    self.target = nil
    return false, closest, false, gapAbs
  end

  local changed = self.target ~= closest.index
  self.target = closest.index
  local lastFlash = self.lastFlashByTarget[closest.index]
  local due = changed or lastFlash == nil or now - lastFlash >= config.lappingRepeatInterval
  self.debug.active = true
  self.debug.repeatRemaining = due and config.lappingRepeatInterval
    or math.max(0, config.lappingRepeatInterval - (now - lastFlash))
  return true, closest, due, gapAbs
end

-- Commit a repeat time only when arbitration actually allows the sequence.
function Lapping:start(targetIndex, now)
  self.token = self.token + 1
  self.lastFlashByTarget[targetIndex] = now
  return self.token
end

function Lapping:prune(validIndices)
  for index in pairs(self.lastFlashByTarget) do
    if not validIndices[index] then self.lastFlashByTarget[index] = nil end
  end
end

return Lapping
