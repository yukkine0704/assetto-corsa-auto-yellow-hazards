local Arbiter = {}

Arbiter.State = {
  OFF = 'OFF',
  GUARDED = 'GUARDED',
  MANUAL = 'MANUAL',
  INCIDENT = 'INCIDENT',
  YELLOW = 'YELLOW',
  SLOW = 'SLOW',
  LAPPING = 'LAPPING'
}

local function request(state, hazards, sequence, target, token)
  return {
    state = state,
    wantsHazards = hazards,
    sequence = sequence,
    sequenceTarget = target,
    sequenceToken = token
  }
end

function Arbiter.resolve(context)
  if not context.masterEnabled then return request(Arbiter.State.OFF, false) end
  if context.guardReason then
    local result = request(Arbiter.State.GUARDED, false)
    result.guardReason = context.guardReason
    return result
  end
  if context.manualOverride then return request(Arbiter.State.MANUAL, false) end
  if context.incident then return request(Arbiter.State.INCIDENT, true, 'INCIDENT') end
  if context.yellow then return request(Arbiter.State.YELLOW, true) end
  if context.slow then return request(Arbiter.State.SLOW, true) end
  if context.lapping then
    return request(Arbiter.State.LAPPING, false, 'LAPPING', context.lappingTarget, context.lappingToken)
  end
  return request(Arbiter.State.OFF, false)
end

return Arbiter
