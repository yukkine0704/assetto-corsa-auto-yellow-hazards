local ManualInput = {}
ManualInput.__index = ManualInput

function ManualInput.new()
  return setmetatable({
    previousSignalMode = nil,
    previousFlashActive = false,
    expectedSignalMode = nil,
    expectedFor = 0
  }, ManualInput)
end

function ManualInput:reset()
  self.previousSignalMode = nil
  self.previousFlashActive = false
  self.expectedSignalMode = nil
  self.expectedFor = 0
end

function ManualInput:expectSignal(mode, seconds)
  self.expectedSignalMode = mode
  self.expectedFor = seconds or 0.75
end

-- Persistent normal-headlight state is intentionally absent from this input.
function ManualInput:update(input, dt)
  local signalMode = input.signalMode or 'NONE'
  local flashActive = input.flashActive == true
  local reason = input.explicitReason

  if not reason and self.previousSignalMode ~= nil and signalMode ~= self.previousSignalMode then
    if self.expectedFor > 0 and signalMode == self.expectedSignalMode then
      self.expectedSignalMode = nil
      self.expectedFor = 0
    else
      reason = 'SIGNAL_STATE_CHANGED'
    end
  end

  if not reason and flashActive and not self.previousFlashActive and not input.automaticFlashExpected then
    reason = 'MANUAL_FLASH'
  end

  self.previousSignalMode = signalMode
  self.previousFlashActive = flashActive
  self.expectedFor = math.max(0, self.expectedFor - math.max(0, dt or 0))
  if self.expectedFor == 0 then self.expectedSignalMode = nil end
  return reason
end

return ManualInput
