-- Falls, breath and fatigue, and what killed the character. Pure logic, times passed in;
-- Tracker.lua reads the game and calls in.
--
-- A fall is IsFalling() true for longer than ns.DANGER.FALL_MIN, so a plain jump isn't one.
-- What killed the character is only what can be told without the game's death recap: a fall,
-- drowning or fatigue. Anything else is "unknown".
local _, ns = ...

ns.DANGER = {
  FALL_MIN = 1, -- seconds in the air before it's a fall (a jump takes less; tune in game)
  DEADLY_FALL = 1.5, -- a shorter fall isn't taken to have killed
  LANDED_JUST = 0.5, -- seconds after landing in which a death is the fall's
  BREATH_LOW = 10, -- seconds of breath left that count as "nearly gone"
}
local DANGER = ns.DANGER

-- Fixed keys saved in "Causes of death" and the death log, shown as these words.
local CAUSES = { fall = "Falling", drown = "Drowning", fatigue = "Fatigue", unknown = "Unknown" }

function ns.CauseName(key)
  return CAUSES[key] or CAUSES.unknown
end

local fallStart -- when the fall that is going on was first seen
local landedAt, landedFor -- the last fall that ended: when, and how long it was

-- One look at whether the character is falling. since: when the fall began, if it's known to be
-- earlier than now (a jump). Returns true while still falling.
function ns.FallLook(falling, now, since)
  if falling then
    fallStart = fallStart or since or now
    return true
  end
  if fallStart then
    local seconds = now - fallStart
    fallStart = nil
    if seconds > DANGER.FALL_MIN then
      ns.Add("falls")
      ns.SetMax("longestFall", seconds)
      landedAt, landedFor = now, seconds
    end
  end
  return false
end

-- A loading screen or a flight: the fall that was going on isn't one.
function ns.FallForget()
  fallStart, landedAt = nil, nil
end

-- When the breath and fatigue bars run out, while they go down. nil while they don't.
local emptyAt = {}
local emptiedAt = {} -- when a bar that had run out was stopped

-- A bar started: value in milliseconds, scale the milliseconds gained per millisecond (negative
-- while it runs down).
function ns.BarStart(name, value, scale, now)
  if scale < 0 then
    emptyAt[name] = now + value / -scale / 1000
  else
    emptyAt[name] = nil
  end
end

-- A second's slack everywhere: the bar's end, its stop and the death don't come in the same frame.
function ns.BarStop(name, now)
  if emptyAt[name] and now >= emptyAt[name] - 1 then
    emptiedAt[name] = now
  end
  emptyAt[name] = nil
end

-- No bar is known to run any more: a loading screen or a death.
function ns.BarsForget()
  for _, name in ipairs({ "BREATH", "EXHAUSTION" }) do
    emptyAt[name], emptiedAt[name] = nil, nil
  end
end

local function RanOut(name, now)
  return (emptyAt[name] and now >= emptyAt[name] - 1) or (emptiedAt[name] and now - emptiedAt[name] <= 1)
end

-- What killed the character, at PLAYER_DEAD. Call ns.FallLook first, so that a fall that just
-- ended is known.
function ns.DeathCause(now)
  if fallStart and now - fallStart >= DANGER.DEADLY_FALL then
    return "fall"
  end
  if landedAt and now - landedAt <= DANGER.LANDED_JUST and landedFor >= DANGER.DEADLY_FALL then
    return "fall"
  end
  if RanOut("BREATH", now) then
    return "drown"
  end
  if RanOut("EXHAUSTION", now) then
    return "fatigue"
  end
  return "unknown"
end
