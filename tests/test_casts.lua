-- "Most cast spell": casts per spell, effects that go off by themselves left out. Run from the repo
-- root:
--   lua5.1 tests/test_casts.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

local NAMES = {
  [680] = "Holy Strike",
  [20271] = "Judgement",
  [20915] = "Seal of Command",
  [20424] = "Seal of Command",
  [100] = "Fireball",
  [101] = "Fireball", -- another rank
  [3365] = "Opening",
}
local nameCalls = 0
C_Spell = {
  GetSpellName = function(id)
    nameCalls = nameCalls + 1
    return NAMES[id]
  end,
}

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)

local KEY = game.guid
local metric = ns.METRIC_BY_ID.spellCasts
local function stats()
  return CountlessDB.chars[KEY].stats
end
local function reset()
  local s = stats()
  s.spellsCast, s.spellCasts, s.spellEffects = nil, nil, nil
end
local function count(tbl, key)
  return (stats()[tbl] or {})[key] or 0
end

local n = 0
local function guid()
  n = n + 1
  return "Cast-3-0-0-0-1-" .. n
end
local function sent(id, cast, target)
  wow.fire("UNIT_SPELLCAST_SENT", "player", target or "", cast, id)
end
local function succeeded(id, cast)
  wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", cast, id)
end
local function press(id)
  local cast = guid()
  sent(id, cast)
  succeeded(id, cast)
end

t.test("a cast the player sent counts for its spell", function()
  reset()
  press(680)
  press(680)
  t.eq(count("spellCasts", "680"), 2, "casts")
  t.eq(count("spellEffects", "680"), 0, "effects")
  t.eq(stats().spellsCast, 2, "spells cast")
end)

t.test("without SENT it's an effect, not a cast", function()
  reset()
  succeeded(20424, guid())
  t.eq(count("spellEffects", "20424"), 1, "effects")
  t.eq(stats().spellCasts, nil, "casts")
  t.eq(stats().spellsCast, 1, "spells cast still counts it")
end)

t.test("casts waiting together succeed in any order, and only once", function()
  reset()
  local a, b = guid(), guid()
  sent(680, a)
  sent(20271, b)
  succeeded(20271, b)
  succeeded(680, a)
  succeeded(680, a)
  t.eq(count("spellCasts", "680"), 1, "first")
  t.eq(count("spellCasts", "20271"), 1, "second")
  t.eq(count("spellEffects", "680"), 1, "the repeat isn't a second cast")
end)

t.test("failed casts don't pile up: 20 are remembered", function()
  reset()
  local first = guid()
  sent(680, first)
  for _ = 1, 24 do
    sent(680, guid())
  end
  press(20271)
  t.eq(count("spellCasts", "20271"), 1, "a normal cast after them")
  succeeded(680, first) -- long forgotten
  t.eq(count("spellCasts", "680"), 0, "the oldest is gone")
end)

t.test("a cast still counts after 19 others were sent", function()
  reset()
  local first = guid()
  sent(680, first)
  for _ = 1, 19 do
    sent(20271, guid())
  end
  succeeded(680, first)
  t.eq(count("spellCasts", "680"), 1)
end)

t.test("names are asked once per spell; a name that comes later replaces the ID", function()
  reset()
  stats().spellCasts = { ["680"] = 1, ["555"] = 2, ["556"] = 1 }
  NAMES[556] = "" -- no name yet, as an empty string
  local value = ns.GetStat(KEY, "spellCasts")
  t.eq(value["Spell 555"], 2)
  t.eq(value["Spell 556"], 1, "an empty name isn't one")
  NAMES[555], NAMES[556] = "Smite", "Renew"
  value = ns.GetStat(KEY, "spellCasts")
  t.eq(value.Smite, 2)
  t.eq(value["Spell 555"], nil)
  local before = nameCalls
  ns.GetStat(KEY, "spellCasts")
  metric.details(nil, KEY)
  t.eq(nameCalls, before, "no new calls")
end)

t.test("an Opening cast is recognised by a name that comes later", function()
  game.lootSlots = nil
  sent(6000, guid(), "Battered Chest")
  local before = nameCalls
  NAMES[6000] = "Opening"
  sent(6000, guid(), "Battered Chest")
  t.eq(nameCalls > before, true, "asked again while there was no name")
  before = nameCalls
  sent(6000, guid(), "Battered Chest")
  t.eq(nameCalls, before, "kept once given")
end)

t.test("secret spell ID or castGUID: only Spells cast grows", function()
  reset()
  local hidden = {}
  issecretvalue = function(v) return v == hidden end
  local cast = guid()
  sent(680, cast)
  succeeded(hidden, cast)
  sent(680, hidden)
  succeeded(680, hidden)
  issecretvalue = nil
  t.eq(stats().spellsCast, 2, "spells cast")
  t.eq(stats().spellCasts, nil, "casts")
  t.eq(stats().spellEffects, nil, "effects")
end)

t.test("ranks are added up under one name, and the top is chosen after that", function()
  reset()
  stats().spellCasts = { ["100"] = 3, ["101"] = 3, ["680"] = 5 }
  local value = ns.GetStat(KEY, "spellCasts")
  t.eq(value.Fireball, 6, "sum of ranks")
  t.eq(ns.FormatStat(metric, value):find("Fireball (6)", 1, true) ~= nil, true, "top")
  local rows = metric.details(nil, KEY)
  t.eq(#rows, 2, "one row per name")
  t.eq(rows[1].label, "Fireball", "most cast first")
  t.eq(rows[1].value, "6")
  t.eq(rows[2].label, "Holy Strike")
end)

t.test("a spell the game has no name for shows its ID", function()
  reset()
  press(999)
  t.eq(ns.GetStat(KEY, "spellCasts")["Spell 999"], 1)
end)

t.test("all characters add the same spell up", function()
  reset()
  stats().spellCasts = { ["680"] = 2 }
  CountlessDB.chars["Player-1-OTHER"] = { stats = { spellCasts = { ["680"] = 5 } } }
  t.eq(ns.GetStat(nil, "spellCasts")["Holy Strike"], 7)
  CountlessDB.chars["Player-1-OTHER"] = nil
end)

t.test("nothing cast shows --", function()
  reset()
  local value = ns.GetStat(KEY, "spellCasts")
  t.eq(ns.HasValue(KEY, metric, value), false)
  t.eq(ns.FormatStat(metric, value, nil, true):find("--", 1, true) ~= nil, true)
end)

t.test("500 spells at most; a known one still counts", function()
  reset()
  local full = {}
  for i = 1, 500 do
    full[tostring(100000 + i)] = 1
  end
  stats().spellCasts = full
  press(680)
  press(100001)
  t.eq(full["680"], nil, "no new one")
  t.eq(full["100001"], 2, "a known one")
  t.eq(stats().spellsCast, 2)
end)

t.test("the Opening lookup asks for names once per spell", function()
  sent(20271, guid())
  local before = nameCalls
  sent(20271, guid())
  sent(20271, guid())
  t.eq(nameCalls, before, "no new lookups")
end)

t.done()
