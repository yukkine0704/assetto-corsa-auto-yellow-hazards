local Yellow = {}
Yellow.__index = Yellow

function Yellow.new()
  return setmetatable({ active = false, clearFor = 0 }, Yellow)
end

function Yellow:reset()
  self.active = false
  self.clearFor = 0
end

function Yellow:update(caution, dt, releaseDelay)
  dt = math.max(0, dt or 0)
  if caution then
    self.active = true
    self.clearFor = 0
  elseif self.active then
    self.clearFor = self.clearFor + dt
    if self.clearFor >= math.max(0, releaseDelay or 0) then
      self.active = false
      self.clearFor = 0
    end
  else
    self.clearFor = 0
  end
  return self.active
end

return Yellow
