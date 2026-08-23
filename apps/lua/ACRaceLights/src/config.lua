local Config = {}

Config.defaults = {
  masterEnabled = true,
  yellowEnabled = true,
  incidentEnabled = true,
  slowEnabled = true,
  lappingEnabled = true,
  showNotifications = false,
  debugEnabled = false,

  yellowReleaseDelay = 0.50,
  spinThresholdDeg = 60,
  spinDebounce = 0.25,
  reversedThresholdDeg = 120,
  stoppedSpeedKmh = 5,
  stoppedDelay = 1.0,
  incidentRecoverySpeedKmh = 40,
  incidentRecoveryDelay = 2.0,
  incidentFlashInterval = 3.0,
  slowSpeedKmh = 25,
  slowActivationDelay = 3.0,
  slowRecoverySpeedKmh = 40,
  slowRecoveryDelay = 2.0,
  lappingGapSeconds = 0.8,
  lappingRepeatInterval = 5.0,
  manualOverrideSeconds = 10.0
}

Config.bounds = {
  yellowReleaseDelay = { 0, 3 },
  spinThresholdDeg = { 30, 100 },
  spinDebounce = { 0.05, 2 },
  reversedThresholdDeg = { 100, 179 },
  stoppedSpeedKmh = { 0.5, 15 },
  stoppedDelay = { 0.25, 10 },
  incidentRecoverySpeedKmh = { 10, 100 },
  incidentRecoveryDelay = { 0.25, 10 },
  incidentFlashInterval = { 1, 10 },
  slowSpeedKmh = { 10, 50 },
  slowActivationDelay = { 0.5, 15 },
  slowRecoverySpeedKmh = { 20, 100 },
  slowRecoveryDelay = { 0.25, 10 },
  lappingGapSeconds = { 0.2, 3 },
  lappingRepeatInterval = { 2, 20 },
  manualOverrideSeconds = { 3, 30 }
}

local function clamp(value, minimum, maximum)
  value = tonumber(value) or minimum
  return math.max(minimum, math.min(maximum, value))
end

function Config.clamp(settings)
  for key, range in pairs(Config.bounds) do
    settings[key] = clamp(settings[key], range[1], range[2])
  end
  if settings.reversedThresholdDeg <= settings.spinThresholdDeg then
    settings.reversedThresholdDeg = math.min(179, settings.spinThresholdDeg + 20)
  end
  if settings.slowRecoverySpeedKmh <= settings.slowSpeedKmh then
    settings.slowRecoverySpeedKmh = math.min(100, settings.slowSpeedKmh + 5)
  end
  if settings.incidentRecoverySpeedKmh <= settings.stoppedSpeedKmh then
    settings.incidentRecoverySpeedKmh = math.min(100, settings.stoppedSpeedKmh + 5)
  end
  return settings
end

return Config
