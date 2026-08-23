local Sequences = require('src/lights/sequences')

local Scheduler = {}
Scheduler.__index = Scheduler

local EPSILON = 0.000000001

function Scheduler.new()
  return setmetatable({
    requestKind = nil,
    requestKey = nil,
    requestToken = nil,
    activeKind = nil,
    phase = 0,
    phaseTime = 0,
    repeatWait = 0,
    flashOn = false
  }, Scheduler)
end

function Scheduler:cancel()
  self.requestKind = nil
  self.requestKey = nil
  self.requestToken = nil
  self.activeKind = nil
  self.phase = 0
  self.phaseTime = 0
  self.repeatWait = 0
  self.flashOn = false
end

function Scheduler:_start(kind)
  self.activeKind = kind
  self.phase = 1
  self.phaseTime = 0
  self.repeatWait = 0
  self.flashOn = Sequences[kind][1].on
end

local function sequenceDuration(kind)
  local total = 0
  for _, phase in ipairs(Sequences[kind]) do total = total + phase.duration end
  return total
end

function Scheduler:update(dt, request, incidentInterval)
  dt = math.max(0, dt or 0)
  if not request or not request.kind or not Sequences[request.kind] then
    self:cancel()
    return false
  end

  local changed = request.kind ~= self.requestKind or request.key ~= self.requestKey
  local retriggered = request.token ~= nil and request.token ~= self.requestToken
  self.requestKind = request.kind
  self.requestKey = request.key
  self.requestToken = request.token

  if changed or retriggered then self:_start(request.kind) end

  if not self.activeKind then
    if request.kind == 'INCIDENT' then
      self.repeatWait = self.repeatWait - dt
      if self.repeatWait <= 0 then self:_start('INCIDENT') end
    end
    return self.flashOn
  end

  local remaining = dt
  while self.activeKind and remaining > 0 do
    local definition = Sequences[self.activeKind]
    local phase = definition[self.phase]
    local left = phase.duration - self.phaseTime
    if remaining + EPSILON < left then
      self.phaseTime = self.phaseTime + remaining
      remaining = 0
    else
      remaining = remaining - left
      self.phase = self.phase + 1
      self.phaseTime = 0
      if self.phase > #definition then
        local completedKind = self.activeKind
        self.activeKind = nil
        self.phase = 0
        self.flashOn = false
        if completedKind == 'INCIDENT' and self.requestKind == 'INCIDENT' then
          self.repeatWait = math.max(0, (incidentInterval or 3) - sequenceDuration('INCIDENT'))
          if remaining > 0 then
            self.repeatWait = self.repeatWait - remaining
            remaining = 0
          end
        end
      else
        self.flashOn = definition[self.phase].on
      end
    end
  end
  return self.flashOn
end

function Scheduler:activeSequence()
  return self.activeKind or self.requestKind
end

return Scheduler
