-- Elite fights, fights you shouldn't have lived through, emergency buttons and PvP time. Run from
-- the repo root:
--   lua5.1 tests/test_risky.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

local target -- { class, level, threat, player }
local health, pvp = 1000, false
local controlled = false
local grouped = false
function IsInGroup()
  return grouped
end
function UnitPlayerControlled()
  return controlled
end
function UnitExists()
  return target ~= nil
end
function UnitIsPlayer()
  return target ~= nil and target.player == true
end
function UnitThreatSituation()
  return target and target.threat
end
function UnitClassification()
  return target and target.class
end
function UnitLevel(unit)
  if unit == "target" then
    return target and target.level
  end
  return game.level
end
function UnitHealthMax()
  return health
end
function UnitIsPVP()
  return pvp
end
local names = { [5277] = "Evasion", [26669] = "Evasion", [1311015] = "Templar's Bulwark" }
C_Spell = { GetSpellName = function(id)
  return names[id] or ("Spell " .. id)
end }

-- The damage meter: sessions[id] = damage taken by the player.
local sessions = {}
C_DamageMeter = {
  GetAvailableCombatSessions = function()
    local list = {}
    for id in pairs(sessions) do
      list[#list + 1] = { sessionID = id }
    end
    return list
  end,
  GetCombatSessionFromID = function(id, type)
    return { combatSources = { { isLocalPlayer = true, totalAmount = type == 7 and sessions[id] or 0 } } }
  end,
  GetCombatSessionSourceFromID = function()
    return { combatSpells = {} }
  end,
}

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.pending = {}
game.level = 10

local function stat(id)
  return ns.char.stats[id] or 0
end

local function fightStart()
  wow.clock = wow.clock + 100
  wow.fire("PLAYER_REGEN_DISABLED")
end
local function fightEnd()
  wow.fire("PLAYER_REGEN_ENABLED")
  C_Timer.RunPending()
end

t.test("an elite counts once per fight, also when targeted mid-fight", function()
  target = { class = "normal", level = 10, threat = 1 }
  fightStart()
  t.eq(stat("eliteFights"), 0, "normal mob")
  target = { class = "elite", level = 11, threat = 1 }
  wow.fire("PLAYER_TARGET_CHANGED")
  wow.fire("PLAYER_TARGET_CHANGED")
  t.eq(stat("eliteFights"), 1, "once")
  t.eq(stat("highestMob"), 11, "record")
  t.eq(stat("highLevelFights"), 0, "1 level above")
  fightEnd()
  fightStart()
  t.eq(stat("eliteFights"), 2, "the next fight")
  fightEnd()
end)

t.test("3 levels above, a skull, a player and a mob that isn't fighting you", function()
  target = { class = "normal", level = 13, threat = 0 }
  fightStart()
  t.eq(stat("highLevelFights"), 1, "3 above")
  fightEnd()
  target = { class = "worldboss", level = -1, threat = 3 }
  fightStart()
  t.eq(stat("highLevelFights"), 2, "skull")
  t.eq(stat("highestMob"), 13, "a skull has no level")
  fightEnd()
  target = { class = "elite", level = 60, threat = 1, player = true }
  fightStart()
  fightEnd()
  target = { class = "elite", level = 60 }
  fightStart()
  fightEnd()
  t.eq(stat("highLevelFights"), 2, "neither counts")
  t.eq(stat("highestMob"), 13, "nor records")
  target = nil
end)

local function damage(id, amount)
  sessions[id] = amount
end

t.test("more damage than health, and alive: counted once, with how much", function()
  fightStart()
  damage(1, 1300)
  fightEnd()
  t.eq(stat("beatings"), 1, "counted")
  t.eq(stat("biggestBeating"), 130, "percent")
  fightStart()
  damage(2, 999)
  fightEnd()
  t.eq(stat("beatings"), 1, "under 100%")
  t.eq(ns.FormatStat(ns.METRIC_BY_ID.biggestBeating, 130), "130%", "shown")
end)

t.test("damage split over the two reads is added up", function()
  fightStart()
  damage(3, 600)
  wow.fire("PLAYER_REGEN_ENABLED")
  damage(3, 1100) -- late data, for the second read
  C_Timer.RunPending()
  t.eq(stat("beatings"), 2, "counted")
  t.eq(stat("biggestBeating"), 130, "the record stays")
end)

t.test("a death isn't a survival", function()
  fightStart()
  damage(4, 2000)
  game.dead = true
  fightEnd()
  game.dead = false
  t.eq(stat("beatings"), 2, "not counted")
end)

t.test("a group session covering two fights counts each fight's own damage", function()
  fightStart()
  damage(5, 600)
  fightEnd()
  fightStart()
  damage(5, 1200) -- the same session grew
  fightEnd()
  t.eq(stat("beatings"), 2, "600 each, neither over")
end)

t.test("a new fight before the second read closes the old one", function()
  fightStart()
  damage(6, 1500)
  wow.fire("PLAYER_REGEN_ENABLED")
  fightStart()
  t.eq(stat("beatings"), 3, "closed by the new fight")
  fightEnd()
  t.eq(stat("beatings"), 3, "once")
end)

local function cast(id)
  wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c", id)
end

t.test("emergency buttons: in combat only, other ranks by name", function()
  wow.clock = wow.clock + 100
  cast(5277)
  t.eq(ns.char.stats.emergencyButtons, nil, "not out of combat")
  fightStart()
  cast(5277)
  wow.clock = wow.clock + 2
  cast(26669) -- another rank
  cast(1311015) -- Templar's Bulwark
  cast(133) -- not one
  wow.clock = wow.clock + 2
  wow.fire("PLAYER_REGEN_ENABLED")
  wow.clock = wow.clock + 0.4
  cast(5277) -- Vanish ends the fight as it's pressed
  wow.clock = wow.clock + 5
  cast(5277)
  C_Timer.RunPending()
  t.eq(ns.char.stats.emergencyButtons["5277"], 3, "Evasion")
  cast(5277)
  t.eq(ns.char.stats.emergencyButtons["5277"], 3, "out of combat again")
  t.eq(ns.char.stats.emergencyButtons["1311015"], 1, "Bulwark")
  local metric = ns.METRIC_BY_ID.emergencyButtons
  t.eq(ns.FormatStat(metric, ns.GetStat(ns.charKey, "emergencyButtons")), "4", "presses, not abilities")
  t.eq(metric.details(nil, ns.charKey)[1].label, "Evasion", "one row each")
end)

t.test("a hidden spell ID isn't counted", function()
  local secret = {}
  issecretvalue = function(v)
    return v == secret
  end
  fightStart()
  cast(secret)
  fightEnd()
  issecretvalue = nil
  t.eq(ns.char.stats.emergencyButtons["5277"], 3, "unchanged")
end)

t.test("damage from before a fight isn't credited to it", function()
  local before = stat("beatings")
  damage(10, 2000) -- between fights, such as a fall
  fightStart()
  damage(11, 500)
  fightEnd()
  t.eq(stat("beatings"), before, "between fights")
  fightStart()
  damage(12, 900)
  wow.fire("PLAYER_REGEN_ENABLED")
  damage(12, 900)
  fightStart() -- before the second read
  damage(13, 700)
  fightEnd()
  t.eq(stat("beatings"), before, "late data of the fight before")
end)

t.test("a fight with a duel in it isn't a beating survived", function()
  local before = stat("beatings")
  fightStart()
  damage(14, 1500)
  wow.fire("DUEL_FINISHED")
  fightEnd()
  t.eq(stat("beatings"), before, "duel")
  fightStart()
  damage(15, 1500)
  fightEnd()
  t.eq(stat("beatings"), before + 1, "the next fight counts")
end)

t.test("a player's pet isn't a mob", function()
  local before = stat("eliteFights")
  controlled = true
  target = { class = "elite", level = 20, threat = 1 }
  fightStart()
  fightEnd()
  controlled, target = false, nil
  t.eq(stat("eliteFights"), before, "not counted")
end)

t.test("one press with a second spell of the same name counts once", function()
  names[1856], names[11327] = "Vanish", "Vanish"
  local before = ns.char.stats.emergencyButtons and ns.char.stats.emergencyButtons["1856"] or 0
  wow.clock = wow.clock + 100
  fightStart()
  cast(1856)
  cast(11327)
  fightEnd()
  t.eq(ns.char.stats.emergencyButtons["1856"], before + 1, "once")
end)

t.test("only fights alone count as a beating survived", function()
  local before, biggest = stat("beatings"), stat("biggestBeating")
  grouped = true
  fightStart()
  damage(20, 5000)
  fightEnd()
  grouped = false
  t.eq(stat("beatings"), before, "grouped at the start")
  fightStart()
  grouped = true
  wow.fire("GROUP_ROSTER_UPDATE")
  grouped = false -- and out again before the fight ends
  wow.fire("GROUP_ROSTER_UPDATE")
  damage(21, 5000)
  fightEnd()
  t.eq(stat("beatings"), before, "joined mid-fight")
  grouped = true
  fightStart()
  grouped = false
  wow.fire("GROUP_ROSTER_UPDATE")
  damage(22, 5000)
  fightEnd()
  t.eq(stat("beatings"), before, "left mid-fight")
  fightStart()
  damage(23, 5000)
  wow.fire("PLAYER_REGEN_ENABLED")
  grouped = true -- joined before it was judged, with no event seen yet
  C_Timer.RunPending()
  grouped = false
  t.eq(stat("beatings"), before, "grouped when judged")
  t.eq(stat("biggestBeating"), biggest, "no record from any of them")
  fightStart()
  damage(24, 1200)
  fightEnd()
  t.eq(stat("beatings"), before + 1, "the next fight alone")
end)

t.test("time flagged for PvP", function()
  pvp = true
  wow.fire("UNIT_FACTION", "player")
  wow.clock = wow.clock + 30
  wow.fire("UNIT_FACTION", "target")
  pvp = false
  wow.fire("UNIT_FACTION", "player")
  t.eq(stat("timePvP"), 30, "seconds")
end)

t.done()
