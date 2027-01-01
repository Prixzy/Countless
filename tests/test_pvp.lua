-- Player kills (Pvp.lua and PARTY_KILL in Tracker.lua). Run from the repo root:
--   lua5.1 tests/test_pvp.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

local SECRET = {}
issecretvalue = function(v)
  return v == SECRET
end
local ME, PET, MATE = game.guid, "Pet-0-1", "Player-1-0000000B"
local guids = { player = ME, pet = PET }
function UnitGUID(unit)
  return guids[unit]
end
local grouped = false
function IsInGroup()
  return grouped
end
local players = { ["Player-1-ROGUE"] = { "ROGUE", 8 }, ["Player-1-MAGE"] = { "MAGE", 22 },
  ["Player-1-SKULL"] = { "WARRIOR", -1 } }
function GetPlayerInfoByGUID(guid)
  local p = players[guid]
  if p then
    return "x", p[1], "x", "x", 2, "x", "x", p[2]
  end
end
LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue", MAGE = "Mage" }

game.level = 10
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)

local function stat(id)
  return ns.char.stats[id] or 0
end
local function fight(...)
  wow.fire("PLAYER_REGEN_DISABLED")
  for _, target in ipairs({ ... }) do
    wow.fire("PARTY_KILL", ME, target)
  end
  wow.fire("PLAYER_REGEN_ENABLED")
end
local function value(id, key)
  return (ns.GetStat(key or ns.charKey, id))
end

t.test("your killing blow on a player is counted, with class and levels", function()
  fight("Player-1-ROGUE")
  t.eq(stat("playerKills"), 1, "kills")
  t.eq(stat("soloKills"), 1, "solo")
  t.eq(ns.char.stats.playerKillClasses.ROGUE, 1, "class")
  t.eq(ns.char.stats.playerKillLevels["8:10"], 1, "levels")
  t.eq(stat("killStreak"), 1, "streak")
  t.eq(stat("mostKillsFight"), 1, "one fight")
end)

t.test("your pet's killing blow counts; a group mate's, a mob's and secret ones don't", function()
  wow.fire("PARTY_KILL", PET, "Player-1-MAGE")
  t.eq(stat("playerKills"), 2, "pet")
  wow.fire("PARTY_KILL", MATE, "Player-1-MAGE")
  wow.fire("PARTY_KILL", ME, "Creature-0-1")
  wow.fire("PARTY_KILL", SECRET, "Player-1-MAGE")
  wow.fire("PARTY_KILL", ME, SECRET)
  wow.fire("PARTY_KILL", ME, ME)
  guids.pet = nil
  wow.fire("PARTY_KILL", PET, "Player-1-MAGE")
  guids.pet = PET
  t.eq(stat("playerKills"), 2, "nothing else")
  t.eq(stat("bestKillStreak"), 2, "best")
end)

t.test("in a group it isn't solo; two kills in one fight; an unknown level", function()
  grouped = true
  fight("Player-1-SKULL", "Player-1-NOINFO")
  grouped = false
  t.eq(stat("playerKills"), 4, "kills")
  t.eq(stat("soloKills"), 2, "solo unchanged")
  t.eq(stat("mostKillsFight"), 2, "two in one")
  t.eq(ns.char.stats.playerKillLevels["?:10"], 2, "unknown levels")
  t.eq(ns.char.stats.playerKillClasses.unknown, 1, "no info")
end)

t.test("a death ends the streak once and keeps the longest", function()
  wow.fire("PLAYER_DEAD")
  t.eq(value("killStreak"), 0, "ended")
  t.eq(value("bestKillStreak"), 4, "longest")
  fight("Player-1-ROGUE")
  t.eq(value("killStreak"), 1, "again")
  t.eq(value("bestKillStreak"), 4, "longest stays")
end)

t.test("kills by level and the biggest gap", function()
  t.eq(value("killLevels"), 5, "every kill")
  t.eq(value("levelGap"), 12, "the level 22 mage")
  local rows = ns.METRIC_BY_ID.killLevels.details(nil, ns.charKey)
  t.eq(rows[1].label, "12 levels above you", "first")
  t.eq(rows[1].value, "1", "count")
  t.eq(rows[2].label, "2 levels below you", "below")
  t.eq(rows[2].value, "2", "two rogues")
  t.eq(rows[3].label, "Level unknown", "last")
  local classes = ns.METRIC_BY_ID.playerKills.details(nil, ns.charKey)
  t.eq(classes[1].label, "Rogue", "by class")
  t.eq(ns.GetStat(nil, "levelGap"), 12, "all characters")
end)

t.test("before any kill the rows show 0, and no gap", function()
  ns.char.stats.playerKillLevels, ns.char.stats.killStreak = nil, nil
  t.eq(value("killLevels"), nil, "no value")
  t.eq(value("levelGap"), nil, "no gap")
  t.eq(ns.HasValue(ns.charKey, ns.METRIC_BY_ID.killLevels, nil), true, "counted")
end)

t.done()
