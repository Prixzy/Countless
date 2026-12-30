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
  LOW_HEALTH_AGAIN = 10, -- a warning back within this many seconds is the same one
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

-- Low health warnings ------------------------------------------------------------------------
-- The game's own red warning (LowHealthFrame). The health it starts at isn't known to addons.

local warningGone -- when the last warning went away
local warningUnseen -- still on, only the interface is hidden
local notLowHealth -- the frame is flashing for something else

function ns.LowHealthShown(now, otherReason)
  if warningUnseen then
    warningUnseen = false
    return
  end
  notLowHealth = otherReason
  if otherReason or (warningGone and now - warningGone <= DANGER.LOW_HEALTH_AGAIN) then
    return
  end
  ns.Add("lowHealth")
end

-- stillShown: the frame is still shown, so it was only hidden with the rest of the interface.
function ns.LowHealthHidden(now, stillShown)
  if stillShown then
    warningUnseen = true
  elseif not notLowHealth then
    warningGone = now
  end
end

-- The interface is back. A warning that ended while it was hidden fired no OnHide.
function ns.LowHealthInterfaceBack(now, shown)
  if warningUnseen and not shown then
    warningUnseen = false
    ns.LowHealthHidden(now, false)
  end
end

-- Time without dying ---------------------------------------------------------------------------
-- char.life = { from = Countless's own time logged in when this life began, level = the level then }:
-- set when the addon first sees the character and again at each counted death. A character that has
-- never died (the game's lifetime deaths and Countless's own) has lived its whole /played time.

local function Number(value)
  return type(value) == "number" and value or 0
end

-- Whether any of the game's statistics have been read for the character. "0 deaths" and "not read
-- yet" look the same (no value), so only with other statistics there does no value mean no deaths.
local function HasStatistics(game)
  if game.wow or game.bossKills then
    return true
  end
  for _, metric in ipairs(ns.METRICS) do
    if type(metric.game) == "number" and game[metric.id] ~= nil then
      return true
    end
  end
  return false
end

-- A Hardcore character that has died (in the Hall of the fallen, and still Hardcore).
function ns.IsDeadForGood(char)
  return char.ruleset == "Hardcore" and char.guid ~= nil and CountlessDB.fallen ~= nil
    and CountlessDB.fallen[char.guid] ~= nil
end

-- The current life's seconds and levels gained, or nil if it isn't known (a character with older
-- deaths that hasn't logged in since this was added).
function ns.CurrentLife(char)
  if ns.IsDeadForGood(char) then
    local last = type(char.life) == "table" and char.life.last
    if last then
      return last.seconds, last.levels -- the life that ended: time as a ghost isn't part of it
    end
    return nil
  end
  local stats = type(char.stats) == "table" and char.stats or {}
  local game = type(char.game) == "table" and char.game or {}
  if Number(game.deaths) == 0 and Number(stats.deaths) == 0 and char.level and HasStatistics(game) then
    local played = game.sessionTime or stats.sessionTime
    if played then
      return played, char.level - 1
    end
  end
  local life = char.life
  if type(life) ~= "table" then
    return nil
  end
  local seconds = math.max(0, Number(stats.sessionTime) - Number(life.from))
  return seconds, math.max(0, Number(char.level) - Number(life.level or char.level))
end

-- A counted death, before it's added to "Deaths": keeps the records, and a new life begins.
function ns.LifeEnds()
  local char = ns.char
  if not char or ns.IsDeadForGood(char) then
    return
  end
  local seconds, levels = ns.CurrentLife(char)
  if seconds then
    ns.SetMax("aliveLongest", seconds)
    ns.SetMax("aliveLevels", levels)
  end
  char.life = { from = Number(char.stats.sessionTime), level = char.level }
  if seconds and char.ruleset == "Hardcore" then
    char.life.last = { seconds = seconds, levels = levels }
  end
end

-- Time without dying, for one character. All characters have no total: nil, and true if any
-- character has one.
function ns.AliveNow(charKey)
  if charKey then
    local char = CountlessDB.chars[charKey]
    return char and (ns.CurrentLife(char))
  end
  for _, char in pairs(CountlessDB.chars) do
    if ns.CurrentLife(char) then
      return nil, nil, true
    end
  end
end

-- A record: the longest of the saved one and the current life. part: 1 seconds, 2 levels.
local function Record(id, part, charKey)
  local best, holder
  for key, char in pairs(CountlessDB.chars) do
    if charKey == nil or key == charKey then
      local current = select(part, ns.CurrentLife(char))
      local saved = type(char.stats) == "table" and char.stats[id]
      local value = current and math.max(current, Number(saved)) or saved
      if value and (not best or value > best) then
        best, holder = value, char.name
      end
    end
  end
  return best, charKey == nil and holder or nil
end

function ns.LongestAlive(charKey)
  return Record("aliveLongest", 1, charKey)
end

function ns.LevelsAlive(charKey)
  return Record("aliveLevels", 2, charKey)
end
