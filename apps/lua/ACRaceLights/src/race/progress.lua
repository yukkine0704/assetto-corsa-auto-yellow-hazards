local Progress = {}

function Progress.clampSpline(value)
  return math.max(0, math.min(1, tonumber(value) or 0))
end

function Progress.total(lap, spline)
  return math.max(0, tonumber(lap) or 0) + Progress.clampSpline(spline)
end

-- Shortest signed physical delta on a closed lap. Positive is ahead.
function Progress.circularDelta(playerSpline, otherSpline)
  local delta = Progress.clampSpline(otherSpline) - Progress.clampSpline(playerSpline)
  if delta > 0.5 then delta = delta - 1 end
  if delta < -0.5 then delta = delta + 1 end
  return delta
end

return Progress
