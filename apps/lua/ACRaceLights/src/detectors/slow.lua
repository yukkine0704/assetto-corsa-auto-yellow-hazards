local Slow = {}
Slow.__index = Slow

function Slow.new()
  return setmetatable({ active = false, slowFor = 0, recoveredFor = 0 }, Slow)
end

function Slow:reset()
  self.active = false
  self.slowFor = 0
  self.recoveredFor = 0
end

function Slow:update(speedKmh, dt, config)
  speedKmh = speedKmh or 0
  dt = math.max(0, dt or 0)
  if self.active then
    self.slowFor = 0
    if speedKmh > config.slowRecoverySpeedKmh then
      self.recoveredFor = self.recoveredFor + dt
      if self.recoveredFor >= config.slowRecoveryDelay then
        self.active = false
        self.recoveredFor = 0
      end
    else
      self.recoveredFor = 0
    end
  else
    self.recoveredFor = 0
    if speedKmh < config.slowSpeedKmh then
      self.slowFor = self.slowFor + dt
      if self.slowFor >= config.slowActivationDelay then
        self.active = true
        self.slowFor = 0
      end
    else
      self.slowFor = 0
    end
  end
  return self.active
end

return Slow
