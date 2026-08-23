local Incident = {}
Incident.__index = Incident

Incident.Cause = {
  NONE = 'NONE',
  SPIN = 'SPIN',
  REVERSED = 'REVERSED',
  STOPPED = 'STOPPED'
}

function Incident.new()
  return setmetatable({
    active = false,
    cause = Incident.Cause.NONE,
    spinFor = 0,
    stoppedFor = 0,
    recoveredFor = 0,
    lastTransition = nil
  }, Incident)
end

function Incident:reset()
  self.active = false
  self.cause = Incident.Cause.NONE
  self.spinFor = 0
  self.stoppedFor = 0
  self.recoveredFor = 0
  self.lastTransition = nil
end

function Incident:_activate(cause)
  self.active = true
  self.cause = cause
  self.spinFor = 0
  self.stoppedFor = 0
  self.recoveredFor = 0
  self.lastTransition = 'ACTIVATED'
end

function Incident:_clear(transition)
  self.active = false
  self.cause = Incident.Cause.NONE
  self.spinFor = 0
  self.stoppedFor = 0
  self.recoveredFor = 0
  self.lastTransition = transition or 'RECOVERED'
end

function Incident:update(input, dt, config, slowActive)
  local speed = input.speedKmh or 0
  local error = input.orientationErrorDeg
  dt = math.max(0, dt or 0)
  self.lastTransition = nil

  local orientationKnown = type(error) == 'number'
  local aligned = orientationKnown and error <= config.spinThresholdDeg
  if not orientationKnown and self.cause == Incident.Cause.STOPPED then aligned = true end

  if self.active then
    if orientationKnown and error > config.reversedThresholdDeg then
      self.cause = Incident.Cause.REVERSED
    end

    -- Explicit Incident -> Slow hand-off: the car is aligned, moving, and the
    -- independent Slow detector is already established. Hazards stay requested.
    if aligned and speed >= config.stoppedSpeedKmh and slowActive then
      self:_clear('DOWNGRADED_TO_SLOW')
      return self.active, self.cause, self.lastTransition
    end

    if aligned and speed > config.incidentRecoverySpeedKmh then
      self.recoveredFor = self.recoveredFor + dt
      if self.recoveredFor >= config.incidentRecoveryDelay then
        self:_clear('RECOVERED')
      end
    else
      self.recoveredFor = 0
    end
    return self.active, self.cause, self.lastTransition
  end

  if orientationKnown and error > config.reversedThresholdDeg then
    self:_activate(Incident.Cause.REVERSED)
    return self.active, self.cause, self.lastTransition
  end

  if orientationKnown and error > config.spinThresholdDeg then
    self.spinFor = self.spinFor + dt
    if self.spinFor >= config.spinDebounce then
      self:_activate(Incident.Cause.SPIN)
      return self.active, self.cause, self.lastTransition
    end
  else
    self.spinFor = 0
  end

  if speed < config.stoppedSpeedKmh then
    self.stoppedFor = self.stoppedFor + dt
    if self.stoppedFor >= config.stoppedDelay then
      self:_activate(Incident.Cause.STOPPED)
    end
  else
    self.stoppedFor = 0
  end

  return self.active, self.cause, self.lastTransition
end

return Incident
