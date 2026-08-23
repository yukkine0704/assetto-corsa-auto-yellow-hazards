local ManualOverride = {}
ManualOverride.__index = ManualOverride

function ManualOverride.new()
  return setmetatable({ remaining = 0, reason = nil }, ManualOverride)
end

function ManualOverride:trigger(seconds, reason)
  self.remaining = math.max(0, seconds or 0)
  self.reason = reason or 'MANUAL_LIGHT_INPUT'
end

function ManualOverride:reset()
  self.remaining = 0
  self.reason = nil
end

function ManualOverride:update(dt)
  if self.remaining <= 0 then return false end
  local wasActive = self.remaining > 0
  self.remaining = math.max(0, self.remaining - math.max(0, dt or 0))
  if wasActive and self.remaining == 0 then
    self.reason = nil
    return true
  end
  return false
end

function ManualOverride:isActive()
  return self.remaining > 0
end

return ManualOverride
