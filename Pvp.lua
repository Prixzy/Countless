-- Player kills, duels and 1v1 wins. Pure logic, times passed in; Tracker.lua reads the game
-- (PARTY_KILL, the fight's start and end, the low health warning) and calls in.
--
-- How much damage a fight cost is only known when it has ended (the game's damage meter, Damage.lua),
-- so each fight keeps a record that is judged after the last read of the meter. Nothing is counted
-- from a number that couldn't be read. A fight also answers for the damage and the low health warnings
-- of the fights that ended less than ns.PVP.CARRY seconds before it began: dropping out of combat
-- (Vanish) and back doesn't wipe them.
--
-- A 1v1 win is a duel won, or the only player killed in a fight you were in no group for. How many
-- others were hitting you can't be known.
--
-- Saved per character beside the stats: playerKillClasses = { [class token or "unknown"] = n } and
-- playerKillLevels = { ["<victim level>:<own level>"] = n } (a level the game didn't give is "?"),
-- the raw facts the level rows are worked out from.
local _, ns = ...

ns.PVP = {
  CARRY = 30, -- seconds; tune in game
  EARLY = 1, -- seconds before a fight in which a killing blow is still that fight's (a one-shot)
  SHARES = { -- stat -> the most damage taken, as a share of the maximum health
    { "wins1v1Quarter", 0.25 },
    { "wins1v1Half", 0.5 },
    { "wins1v1Most", 0.75 },
  },
}

-- The fight going on, or ended and not judged yet:
-- { kills, solo, taken, unknown, low, unseen (its own), before = the same four added up from earlier
--   fights, dealt, early, health, duelWon, died, ended }
local record
local recent = {} -- earlier fights that still count: { ended, taken, unknown, low, unseen }
local early -- { time, kills, solo }: killing blows made outside a live fight

local function Remember(fight, ended, unknown)
  if unknown or fight.unknown or fight.taken > 0 or fight.low or fight.unseen then
    recent[#recent + 1] = { ended = ended, taken = fight.taken, unknown = unknown or fight.unknown,
      low = fight.low, unseen = fight.unseen }
  end
end

-- What the fights that ended less than CARRY before now add up to. Older ones are removed.
local function Before(now)
  local before = { taken = 0 }
  for i = #recent, 1, -1 do
    local fight = recent[i]
    if now - fight.ended >= ns.PVP.CARRY then
      table.remove(recent, i)
    else
      before.taken = before.taken + fight.taken
      before.unknown = before.unknown or fight.unknown
      before.low = before.low or fight.low
      before.unseen = before.unseen or fight.unseen
    end
  end
  return before
end

-- A fight begins. health: the maximum, nil if unreadable. seen: whether a low health warning would
-- be seen. low: the warning is already up. A record not judged yet is dropped, its damage unknown.
function ns.PvpFightStart(now, health, seen, low)
  if record then
    Remember(record, record.ended or now, true)
  end
  record = { kills = 0, solo = 0, taken = 0, health = health, unseen = not seen, low = low, before = Before(now) }
  if early and now - early.time <= ns.PVP.EARLY then
    record.kills, record.solo, record.early = early.kills, early.solo, true
  end
  early = nil
end

-- The damage meter grew (Damage.lua). Damage taken counts also when it's late data from before the
-- fight (a clean fight can be missed, never made up); damage done only once the fight has ended, or
-- after a one-shot, whose damage can be read as the fight starts.
function ns.PvpDamage(metric, amount)
  if not record then
    return
  end
  if metric == "damageTaken" then
    record.taken = record.taken + amount
  elseif metric == "damageDone" and (record.ended or record.early) then
    record.dealt = true
  end
end

-- The red low health warning came up.
function ns.PvpLowHealth()
  if record then
    record.low = true
  end
end

-- A low health warning could be missed from here on (the interface hidden, the map over the screen).
function ns.PvpUnseen()
  if record then
    record.unseen = true
  end
end

-- The meter was reset: what this fight cost can't be known any more.
function ns.PvpMeterReset()
  if record then
    record.unknown = true
  end
end

function ns.PvpFightEnd(now)
  if record then
    record.ended = now
  end
end

local function Win(id, how)
  ns.AddKeyed(id, how)
end

-- After the meter's last read. complete: everything in it could be read.
function ns.PvpJudge(complete)
  local fight = record
  if not (fight and fight.ended) then
    return
  end
  record, early = nil, nil
  Remember(fight, fight.ended, not complete)
  ns.SetMax("mostKillsFight", fight.kills)
  local before = fight.before
  local known = complete and not (fight.unknown or before.unknown)
  local taken = fight.taken + before.taken
  -- The meter must show damage done: an empty or unloaded one isn't "no damage".
  local measured = known and fight.dealt
  if measured and taken == 0 and not fight.died then
    if fight.kills > 0 then
      ns.Add("untouchedKills", fight.kills)
    end
    if fight.duelWon then
      ns.Add("duelsWonUntouched")
    end
  end
  local how
  if fight.duelWon then
    how = "duel"
  elseif fight.duelWon == nil and fight.kills == 1 and fight.solo == 1 then
    how = "kill"
  end
  if not how or fight.died then
    return
  end
  Win("wins1v1", how)
  if not (fight.low or fight.unseen or before.low or before.unseen) then
    Win("wins1v1Healthy", how)
  end
  if measured and fight.health and fight.health > 0 then
    for _, share in ipairs(ns.PVP.SHARES) do
      if taken <= fight.health * share[2] then
        Win(share[1], how)
      end
    end
  end
end

-- A duel of yours ended.
function ns.PvpDuel(won)
  local char = ns.char
  if not char then
    return
  end
  if won then
    ns.Add("duelStreak")
    ns.SetMax("bestDuelStreak", char.stats.duelStreak)
  else
    char.stats.duelStreak = 0
  end
  if record then
    record.duelWon = won
  end
end

function ns.PvpWinName(how)
  return how == "duel" and "Duels" or "Kills"
end

-- A killing blow of yours (or your pet's) on an enemy player. class and the levels can be nil.
function ns.PlayerKilled(class, victimLevel, ownLevel, solo, now)
  local char = ns.char
  if not char then
    return
  end
  ns.Add("playerKills")
  ns.AddKeyed("playerKillClasses", class or "unknown")
  ns.AddKeyed("playerKillLevels", (victimLevel or "?") .. ":" .. (ownLevel or "?"))
  if solo then
    ns.Add("soloKills")
  end
  ns.Add("killStreak")
  ns.SetMax("bestKillStreak", char.stats.killStreak)
  if record then
    record.kills = record.kills + 1
    record.solo = record.solo + (solo and 1 or 0)
  end
  if record and not record.ended then
    ns.SetMax("mostKillsFight", record.kills)
  else
    -- Outside a live fight: a late one of the fight not judged yet, or a one-shot whose fight is
    -- about to start. Kept for that one too; whichever comes takes it.
    if not (early and now - early.time <= ns.PVP.EARLY) then
      early = { kills = 0, solo = 0 }
    end
    early.time, early.kills, early.solo = now, early.kills + 1, early.solo + (solo and 1 or 0)
    ns.SetMax("mostKillsFight", early.kills)
  end
end

-- A counted death ends the streak, and a fight you died in isn't won.
function ns.PvpDeath()
  if record then
    record.died = true
  end
  if ns.char then
    ns.char.stats.killStreak = 0
  end
end

-- Reading ---------------------------------------------------------------------------------------

function ns.ClassName(token)
  local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
  return name or token == "unknown" and "Unknown" or token
end

-- { [victim level - own level] = kills } for one character or all (charKey nil), the kills with a
-- level the game didn't give, and the total.
local function Gaps(charKey)
  local gaps, unknown, total = {}, 0, 0
  local function Take(char)
    local t = type(char) == "table" and type(char.stats) == "table" and char.stats.playerKillLevels
    for key, n in pairs(type(t) == "table" and t or {}) do
      local victim, own = key:match("^(%d+):(%d+)$")
      if victim then
        local gap = tonumber(victim) - tonumber(own)
        gaps[gap] = (gaps[gap] or 0) + n
      else
        unknown = unknown + n
      end
      total = total + n
    end
  end
  if charKey then
    Take(ns.LookupChar(charKey))
  else
    for _, char in pairs(CountlessDB.chars) do
      Take(char)
    end
  end
  return gaps, unknown, total
end

function ns.KillsByLevel(charKey)
  local _, _, total = Gaps(charKey)
  return total > 0 and total or nil
end

local function GapLabel(gap)
  if gap == 0 then
    return "Same level as you"
  end
  local levels = math.abs(gap)
  return levels .. (levels == 1 and " level " or " levels ") .. (gap > 0 and "above you" or "below you")
end

-- From the highest above you to the lowest below, unknown last.
function ns.KillLevelRows(charKey)
  local gaps, unknown = Gaps(charKey)
  local order = {}
  for gap in pairs(gaps) do
    order[#order + 1] = gap
  end
  table.sort(order, function(a, b)
    return a > b
  end)
  local rows = {}
  for i, gap in ipairs(order) do
    rows[i] = { label = GapLabel(gap), value = ns.FormatNumber(gaps[gap]) }
  end
  if unknown > 0 then
    rows[#rows + 1] = { label = "Level unknown", value = ns.FormatNumber(unknown) }
  end
  return rows
end

-- The most levels above you that a killed player was (nil: none was), and for all characters whose.
function ns.BiggestLevelGap(charKey)
  local best, holder
  for key, char in pairs(CountlessDB.chars) do
    if charKey == nil or key == charKey then
      for gap in pairs((Gaps(key))) do
        if gap > 0 and (not best or gap > best) then
          best, holder = gap, char.name
        end
      end
    end
  end
  return best, charKey == nil and holder or nil
end

-- The streak belongs to one character: all characters have no total, only "per character".
function ns.KillStreak(charKey)
  if charKey then
    local char = CountlessDB.chars[charKey]
    return char and char.stats.killStreak
  end
  for _, char in pairs(CountlessDB.chars) do
    if char.since and char.since.playerKills then
      return nil, nil, true
    end
  end
end
