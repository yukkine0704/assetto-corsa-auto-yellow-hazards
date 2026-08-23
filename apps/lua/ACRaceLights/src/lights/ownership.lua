local Ownership = {}
Ownership.__index = Ownership

Ownership.State = {
  NONE = 'NONE',
  PENDING = 'PENDING',
  AUTO = 'AUTO',
  MANUAL = 'MANUAL',
  UNKNOWN = 'UNKNOWN',
  UNSUPPORTED = 'UNSUPPORTED'
}

function Ownership.new(verifyTimeout)
  return setmetatable({
    state = Ownership.State.NONE,
    verifyRemaining = 0,
    verifyTimeout = verifyTimeout or 0.50,
    lastFailure = nil
  }, Ownership)
end

function Ownership:resetCapability()
  self.state = Ownership.State.NONE
  self.verifyRemaining = 0
  self.lastFailure = nil
end

function Ownership:markManual(actualHazards)
  self.verifyRemaining = 0
  self.state = actualHazards and Ownership.State.MANUAL or Ownership.State.NONE
end

function Ownership:releaseOwned(actualHazards, setHazards)
  local owned = self.state == Ownership.State.AUTO or self.state == Ownership.State.PENDING
  if owned and actualHazards then setHazards(false) end
  self.verifyRemaining = 0
  self.state = Ownership.State.NONE
  return owned
end

-- Returns an event name when capability/ownership changes materially.
function Ownership:update(wantsHazards, actualHazards, dt, setHazards)
  dt = math.max(0, dt or 0)
  if self.state == Ownership.State.UNSUPPORTED then return nil end

  if not wantsHazards then
    if self.state == Ownership.State.AUTO or self.state == Ownership.State.PENDING then
      if actualHazards then setHazards(false) end
      self.state = Ownership.State.NONE
      self.verifyRemaining = 0
      return 'RELEASED'
    end
    if not actualHazards and (self.state == Ownership.State.MANUAL or self.state == Ownership.State.UNKNOWN) then
      self.state = Ownership.State.NONE
    end
    return nil
  end

  if self.state == Ownership.State.AUTO then
    if not actualHazards then
      self.state = Ownership.State.NONE
      return 'LOST'
    end
    return nil
  end

  if self.state == Ownership.State.PENDING then
    if actualHazards then
      self.state = Ownership.State.AUTO
      self.verifyRemaining = 0
      return 'ACQUIRED'
    end
    self.verifyRemaining = self.verifyRemaining - dt
    if self.verifyRemaining <= 0 then
      self.state = Ownership.State.UNSUPPORTED
      self.lastFailure = 'Hazard command had no observable effect'
      return 'UNSUPPORTED'
    end
    return nil
  end

  if actualHazards then
    if self.state == Ownership.State.NONE then self.state = Ownership.State.MANUAL end
    return nil
  end

  if setHazards(true) then
    self.state = Ownership.State.PENDING
    self.verifyRemaining = self.verifyTimeout
    return 'REQUESTED'
  end
  self.state = Ownership.State.UNSUPPORTED
  self.lastFailure = 'Hazard setter failed'
  return 'UNSUPPORTED'
end

return Ownership
