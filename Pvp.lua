-- Player kills: what Countless counts about the enemy players you finish off. Pure logic, no WoW
-- API; Tracker.lua reads the game (PARTY_KILL) and calls in.
--
-- Saved per character beside the stats: playerKillClasses = { [class token or "unknown"] = n } and
-- playerKillLevels = { ["<victim level>:<own level>"] = n } (a level the game didn't give is "?"),
-- the raw facts the level rows are worked out from.
local _, ns = ...

local fightKills = 0 -- killing blows since the latest fight began

function ns.PvpFightStart()
  fightKills = 0
end

-- A killing blow of yours (or your pet's) on an enemy player. class and the levels can be nil.
function ns.PlayerKilled(class, victimLevel, ownLevel, solo)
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
  fightKills = fightKills + 1
  ns.SetMax("mostKillsFight", fightKills)
end

-- A counted death ends the streak.
function ns.PvpDeath()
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
