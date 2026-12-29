-- Time and levels without dying. Run from the repo root:
--   lua5.1 tests/test_alive.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
local KEY = ns.charKey

local function value(id, key)
  return ns.GetStat(key or KEY, id)
end
local function die()
  game.dead = true
  wow.fire("PLAYER_DEAD")
  game.dead = false
  wow.fire("PLAYER_ALIVE")
end

t.test("a character that never died has lived its whole /played time", function()
  ns.char.game.sessionTime = 5000
  t.eq(value("aliveNow"), 5000, "time")
  t.eq(value("aliveLevels"), ns.char.level - 1, "levels")
  t.eq(value("aliveLongest"), 5000, "the current life is the longest")
end)

t.test("a death ends the life and keeps its records", function()
  die()
  t.eq(value("aliveNow"), 0, "a new life")
  t.eq(value("aliveLongest"), 5000, "kept")
  t.eq(value("aliveLevels"), ns.char.level - 1 >= 0 and ns.char.level - 1, "kept")
  ns.char.stats.sessionTime = (ns.char.stats.sessionTime or 0) + 700
  t.eq(value("aliveNow"), 700, "counts up again")
  wow.fire("PLAYER_LEVEL_UP", ns.char.level + 2)
  t.eq(select(2, ns.CurrentLife(ns.char)), 2, "levels this life")
end)

t.test("a character with older deaths starts at the update", function()
  local char = { name = "Old", level = 30, stats = { sessionTime = 900 }, game = { deaths = 4, sessionTime = 90000 },
    life = { from = 800, level = 28 } }
  CountlessDB.chars["Player-1-OLD"] = char
  t.eq(value("aliveNow", "Player-1-OLD"), 100, "since the update")
  t.eq(value("aliveLevels", "Player-1-OLD"), 2, "levels since")
  char.life = nil
  t.eq(value("aliveNow", "Player-1-OLD"), nil, "not logged in since: unknown")
  t.eq(value("aliveLongest", "Player-1-OLD"), nil, "no record")
  CountlessDB.chars["Player-1-OLD"] = nil
end)

t.test("all characters: no total for now, records with the holder", function()
  CountlessDB.chars["Player-1-ALT"] = { name = "Alt", level = 5, stats = { sessionTime = 20000 }, game = {} }
  local now, holder, any = ns.GetStat(nil, "aliveNow")
  t.eq(now, nil, "no total")
  t.eq(any, true, "but per character")
  t.eq(ns.HasValue(nil, ns.METRIC_BY_ID.aliveNow, nil), true, "not '--'")
  local longest, by = ns.GetStat(nil, "aliveLongest")
  t.eq(longest, 20000, "the longest")
  t.eq(by, "Alt", "whose")
  t.eq(holder, nil, "nobody for now")
  CountlessDB.chars["Player-1-ALT"] = nil
end)

t.done()
