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

-- The game's low health warning frame: hooks run when it shows and hides.
local function hookable()
  local frame = { shown = false, scripts = {} }
  function frame:HookScript(name, fn)
    self.scripts[name] = self.scripts[name] or {}
    table.insert(self.scripts[name], fn)
  end
  function frame:IsShown()
    return self.shown
  end
  function frame:run(name)
    self.shown = name == "OnShow"
    for _, fn in ipairs(self.scripts[name] or {}) do
      fn(self)
    end
  end
  return frame
end
LowHealthFrame, WorldMapFrame = hookable(), hookable()
function WorldMapFrame:IsMaximized()
  return true
end
local uiShown, uiHooks = true, {}
UIParent.HookScript = function(_, name, fn)
  uiHooks[name] = fn
end
UIParent.IsShown = function()
  return uiShown
end
local flashOff = false
function GetCVarBool()
  return flashOff
end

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
  wow.clock = (wow.clock or 0) + 10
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

-- Fights judged after the damage meter's last read -------------------------------------------

-- A fake meter: one session per fight.
local sessions, nextID, secret = {}, 100, false
Enum.DamageMeterType = { DamageDone = 0, HealingDone = 2, Absorbs = 4, Interrupts = 5, Dispels = 6,
  DamageTaken = 7, AvoidableDamageTaken = 8 }
C_DamageMeter = {
  GetAvailableCombatSessions = function()
    local list = {}
    for id in pairs(sessions) do
      list[#list + 1] = { sessionID = id }
    end
    return list
  end,
  GetCombatSessionFromID = function(id, typeNumber)
    local total = sessions[id][typeNumber] or 0
    return { combatSources = { { isLocalPlayer = true, totalAmount = secret and SECRET or total } } }
  end,
  GetCombatSessionSourceFromID = function()
    return { combatSpells = {} }
  end,
}
function UnitHealthMax()
  return 1000
end
local clock = 5000
local function duel(opts)
  clock = clock + (opts.after or 100)
  wow.clock = clock
  wow.fire("PLAYER_REGEN_DISABLED")
  if opts.during then
    opts.during()
  end
  for _, target in ipairs(opts.kills or {}) do
    wow.fire("PARTY_KILL", ME, target)
  end
  if opts.won ~= nil then
    ns.PvpDuel(opts.won)
  end
  nextID = nextID + 1
  sessions[nextID] = { [0] = opts.done or 500, [7] = opts.taken or 0 }
  wow.fire("PLAYER_REGEN_ENABLED")
  C_Timer.RunPending()
end
local function reset()
  for _, id in ipairs({ "untouchedKills", "duelsWonUntouched", "duelStreak", "bestDuelStreak", "wins1v1",
    "wins1v1Healthy", "wins1v1Quarter", "wins1v1Half", "wins1v1Most" }) do
    ns.char.stats[id] = nil
  end
end
local function wins(id, how)
  return (ns.char.stats[id] or {})[how or "duel"] or 0
end
-- The meter's first session, read before the tests so none of theirs counts as old.
duel({})

t.test("a win counts as healthy only if a warning would have been seen and none came", function()
  reset()
  local function flash()
    LowHealthFrame:run("OnShow")
    LowHealthFrame:run("OnHide")
  end
  duel({ won = true })
  t.eq(wins("wins1v1Healthy"), 1, "no warning")
  duel({ won = true, during = flash })
  t.eq(wins("wins1v1Healthy"), 1, "a warning")
  LowHealthFrame.shown = true
  duel({ won = true })
  LowHealthFrame.shown = false
  t.eq(wins("wins1v1Healthy"), 1, "already low at the start")
  flashOff = true
  duel({ won = true })
  flashOff = false
  t.eq(wins("wins1v1Healthy"), 1, "the flash turned off")
  duel({ won = true, during = function()
    uiHooks.OnHide()
  end })
  uiShown = false
  duel({ won = true })
  uiShown = true
  t.eq(wins("wins1v1Healthy"), 1, "the interface hidden")
  duel({ won = true, during = function()
    WorldMapFrame:run("OnShow")
    WorldMapFrame:run("OnHide")
  end })
  t.eq(wins("wins1v1Healthy"), 1, "the map over the screen")
  duel({ won = true, during = function()
    wow.fire("PLAYER_DEAD")
  end })
  t.eq(wins("wins1v1Healthy"), 1, "died")
  t.eq(wins("wins1v1"), 7, "every one a win but the one you died in")
end)

t.test("a duel won untouched", function()
  reset()
  duel({ won = true })
  t.eq(stat("duelsWonUntouched"), 1, "untouched")
  t.eq(wins("wins1v1Quarter"), 1, "25")
  t.eq(wins("wins1v1Most"), 1, "75")
end)

t.test("damage taken decides the share; the streak ends with a loss", function()
  reset()
  duel({ won = true, taken = 250 })
  duel({ won = true, taken = 251 })
  duel({ won = true, taken = 750 })
  duel({ won = true, taken = 751 })
  t.eq(wins("wins1v1"), 4, "four")
  t.eq(wins("wins1v1Quarter"), 1, "25")
  t.eq(wins("wins1v1Half"), 2, "50")
  t.eq(wins("wins1v1Most"), 3, "75")
  t.eq(stat("duelsWonUntouched"), 0, "none untouched")
  duel({ won = false, taken = 900 })
  t.eq(stat("duelStreak"), 0, "ended")
  t.eq(stat("bestDuelStreak"), 4, "longest")
  t.eq(wins("wins1v1"), 4, "a loss isn't a win")
end)

t.test("a solo kill is a 1v1; two in a fight and a group kill aren't", function()
  reset()
  duel({ kills = { "Player-1-ROGUE" } })
  t.eq(wins("wins1v1", "kill"), 1, "one")
  t.eq(stat("untouchedKills"), 1, "untouched")
  duel({ kills = { "Player-1-ROGUE", "Player-1-MAGE" } })
  t.eq(stat("untouchedKills"), 3, "both untouched")
  grouped = true
  duel({ kills = { "Player-1-ROGUE" } })
  grouped = false
  t.eq(wins("wins1v1", "kill"), 1, "still one")
  t.eq(stat("untouchedKills"), 4, "a group kill can be untouched")
end)

t.test("damage then a new fight within 30 s still counts; later it doesn't", function()
  reset()
  duel({ taken = 300 })
  duel({ after = 10, kills = { "Player-1-ROGUE" } })
  t.eq(stat("untouchedKills"), 0, "vanished and back")
  t.eq(wins("wins1v1Quarter", "kill"), 0, "the 300 carried")
  t.eq(wins("wins1v1Half", "kill"), 1, "under half")
  duel({ after = 31, kills = { "Player-1-ROGUE" } })
  t.eq(stat("untouchedKills"), 1, "a new fight")
end)

t.test("a low health warning before vanishing counts for the fight after", function()
  reset()
  duel({ during = function()
    LowHealthFrame:run("OnShow")
    LowHealthFrame:run("OnHide")
  end })
  duel({ after = 10, won = true })
  t.eq(wins("wins1v1Healthy"), 0, "carried")
  duel({ after = 31, won = true })
  t.eq(wins("wins1v1Healthy"), 1, "a new fight")
end)

t.test("an unreadable or empty meter counts nothing about damage", function()
  reset()
  secret = true
  duel({ won = true })
  secret = false
  t.eq(stat("duelsWonUntouched"), 0, "secret")
  t.eq(wins("wins1v1Most"), 0, "no share")
  t.eq(wins("wins1v1"), 1, "still a win")
  sessions = {}
  nextID = nextID + 10
  duel({ won = true, done = 0, after = 100 })
  t.eq(stat("duelsWonUntouched"), 0, "no damage done")
end)

t.test("a new fight before the judging drops the record", function()
  reset()
  wow.fire("PLAYER_REGEN_DISABLED")
  ns.PvpDuel(true)
  wow.fire("PLAYER_REGEN_ENABLED")
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.fire("PLAYER_REGEN_ENABLED")
  C_Timer.RunPending()
  t.eq(wins("wins1v1"), 0, "dropped")
  t.eq(stat("duelStreak"), 1, "the streak counts at once")
end)

t.test("damage doesn't add up along a chain of fights", function()
  reset()
  for _ = 1, 8 do
    duel({ after = 20, taken = 100 })
  end
  duel({ after = 20, kills = { "Player-1-ROGUE" } })
  t.eq(wins("wins1v1Quarter", "kill"), 1, "only the last one's 100 is within 30 s")
  t.eq(stat("untouchedKills"), 0, "but it isn't clean")
end)

t.test("an old warning and an old dropped fight run out too", function()
  reset()
  duel({ during = function()
    LowHealthFrame:run("OnShow")
    LowHealthFrame:run("OnHide")
  end })
  for _ = 1, 3 do
    duel({ after = 20 })
  end
  duel({ after = 20, won = true })
  t.eq(wins("wins1v1Healthy"), 1, "warning gone")
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.fire("PLAYER_REGEN_ENABLED")
  duel({ after = 1, won = true })
  t.eq(stat("duelsWonUntouched"), 1, "right after a dropped fight: unknown")
  duel({ after = 20 })
  duel({ after = 20, won = true })
  t.eq(stat("duelsWonUntouched"), 2, "40 s after it")
end)

t.test("resetting the meter in a fight counts nothing about damage", function()
  reset()
  duel({ kills = { "Player-1-ROGUE" }, during = function()
    sessions = {}
    wow.fire("DAMAGE_METER_RESET")
  end })
  t.eq(stat("untouchedKills"), 0, "not untouched")
  t.eq(wins("wins1v1Most", "kill"), 0, "no share")
  t.eq(wins("wins1v1", "kill"), 1, "still a win")
end)

t.test("a one-shot just before combat starts is that fight's", function()
  reset()
  clock = clock + 100
  wow.clock = clock
  wow.fire("PARTY_KILL", ME, "Player-1-ROGUE")
  duel({ after = 0.2 })
  t.eq(wins("wins1v1", "kill"), 1, "a win")
  t.eq(stat("untouchedKills"), 1, "untouched")
  clock = clock + 100
  wow.clock = clock
  wow.fire("PARTY_KILL", ME, "Player-1-ROGUE")
  duel({ after = 5 })
  t.eq(wins("wins1v1", "kill"), 1, "too early for the fight")
end)

t.test("a one-shot right after another kill's fight doesn't make two in one fight", function()
  reset()
  ns.char.stats.mostKillsFight = nil
  clock = clock + 100
  wow.clock = clock
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.fire("PARTY_KILL", ME, "Player-1-ROGUE")
  wow.fire("PLAYER_REGEN_ENABLED")
  wow.fire("PARTY_KILL", ME, "Player-1-MAGE")
  duel({ after = 0.2 })
  t.eq(stat("mostKillsFight"), 1, "one each")
end)

t.test("dying in the fight is no 1v1 win", function()
  reset()
  duel({ kills = { "Player-1-ROGUE" }, taken = 700, during = function()
    wow.fire("PLAYER_DEAD")
  end })
  t.eq(wins("wins1v1", "kill"), 0, "no win")
  t.eq(stat("untouchedKills"), 0, "nor untouched")
end)

t.test("damage taken that can't be read counts nothing, even with damage done readable", function()
  reset()
  local real = C_DamageMeter.GetCombatSessionFromID
  C_DamageMeter.GetCombatSessionFromID = function(id, typeNumber)
    if typeNumber == 7 then
      return { combatSources = { { isLocalPlayer = true, totalAmount = SECRET } } }
    end
    return real(id, typeNumber)
  end
  duel({ won = true })
  C_DamageMeter.GetCombatSessionFromID = real
  t.eq(stat("duelsWonUntouched"), 0, "not untouched")
  t.eq(wins("wins1v1Most"), 0, "no share")
end)

t.done()
