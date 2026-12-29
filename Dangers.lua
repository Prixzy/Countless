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

-- Risky fights -------------------------------------------------------------------------------

local ELITE = { elite = true, rareelite = true, worldboss = true }
local counted = {} -- which of the stats below this fight has already counted

-- A new fight: each stat counts once again.
function ns.RiskyReset()
  counted.elite, counted.high = nil, nil
end

-- A mob that is fighting the player: its classification, level (-1: a skull) and the player's.
function ns.RiskyTarget(classification, level, playerLevel)
  if ELITE[classification] and not counted.elite then
    counted.elite = true
    ns.Add("eliteFights")
  end
  if not level then
    return
  end
  if level > 0 then
    ns.SetMax("highestMob", level)
  end
  if not counted.high and (level == -1 or (playerLevel and level - playerLevel >= 3)) then
    counted.high = true
    ns.Add("highLevelFights")
  end
end

-- Took more damage than your health, and lived ------------------------------------------------

local beating -- the fight being added up: { health, taken }
local beatingOver -- true once that fight has ended: the meter's numbers can be read

-- A fight starts with this much health (the maximum).
function ns.BeatingStart(health)
  beating = health and health > 0 and { health = health, taken = 0 } or nil
  beatingOver = false
end

function ns.BeatingEnd()
  beatingOver = true
end

-- The damage meter grew (Damage.lua). Only what is read after the fight belongs to it.
function ns.BeatingDamage(amount)
  if beating and beatingOver then
    beating.taken = beating.taken + amount
  end
end

-- This fight isn't one to judge (a duel, a group).
function ns.BeatingSkip()
  beating = nil
end

-- The last read is done, or a new fight begins. alive: whether the character lived.
function ns.BeatingClose(alive)
  local fight = beating
  if not (fight and beatingOver) then
    return
  end
  beating = nil
  local percent = math.floor(fight.taken / fight.health * 100)
  if alive and percent >= 100 then
    ns.Add("beatings")
    ns.SetMax("biggestBeating", percent)
  end
end
