-- The Hardcore page and the Hall of the fallen. Run from the repo root:
--   lua5.1 tests/test_hardcore.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")
game.hardcore = true
C_PlayerInfo = {
  IsSelfFoundActive = function()
    return true
  end,
}

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
local KEY = ns.charKey

local function die()
  game.dead = true
  wow.fire("PLAYER_DEAD")
  game.dead = false
  wow.fire("PLAYER_ALIVE")
end

local function shown()
  local list = {}
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() then
      list[#list + 1] = line.label:GetText() or line.title:GetText()
    end
  end
  return list
end
local function has(text)
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() and (line.label:GetText() == text or line.title:GetText() == text) then
      return line
    end
  end
end
local function click(button)
  button:GetScript("OnClick")(button, "LeftButton")
end
-- Picks a character (false: all) from the menu.
local function pick(key)
  local parts = ns.GetWindowParts()
  click(parts.picker)
  for _, b in ipairs(parts.menuButtons) do
    if b:IsShown() and b.header == nil and b.key == key then
      click(b)
      return
    end
  end
  error("no menu entry")
end

t.test("a Hardcore character: self-found saved, page open", function()
  t.eq(ns.char.ruleset, "Hardcore", "ruleset")
  t.eq(ns.char.selfFound, true, "self-found")
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  t.eq(parts.hardcoreButton.unavailable, false, "available")
  click(parts.hardcoreButton)
  t.eq(parts.hardcoreButton.selected:IsShown(), true, "lit")
  t.eq(has("Time without dying") ~= nil, true, "this life")
  t.eq(has("Hall of the fallen") ~= nil, true, "the Hall")
  t.eq(has("Falls") ~= nil, true, "falls")
end)

t.test("a death goes into the Hall once, with what's known", function()
  game.zone, game.subzone, game.level = "Redridge Mountains", "Lakeshire", 23
  ns.char.game.sessionTime = 97200
  ns.char.game.questsCompleted = 1 -- the statistics are in: no deaths among them
  die()
  local entry = CountlessDB.fallen[KEY]
  t.eq(entry.level, 23, "level")
  t.eq(entry.zone, "Redridge Mountains", "zone")
  t.eq(entry.cause, "unknown", "cause")
  t.eq(entry.selfFound, true, "self-found")
  die()
  t.eq(entry.time, CountlessDB.fallen[KEY].time, "not replaced")
  t.eq(#ns.GetFallen(), 1, "once")
  local row = ns.FallenRows()[1]
  t.eq(row.label:find("Level 23, Lakeshire, Redridge Mountains", 1, true) ~= nil, true, "label")
  t.eq(row.value:find("played", 1, true) ~= nil, true, "played")
  t.eq(ns.GetStat(KEY, "fallen"), 1, "count")
end)

t.test("a dead Hardcore character's life is over: ghost time and levels don't count", function()
  local lived = ns.GetStat(KEY, "aliveNow")
  t.eq(lived, 97200, "the life that ended")
  ns.char.stats.sessionTime = (ns.char.stats.sessionTime or 0) + 3600
  ns.char.game.sessionTime = 97200 + 3600
  t.eq(ns.GetStat(KEY, "aliveNow"), lived, "not the ghost's hour")
  t.eq(ns.GetStat(KEY, "aliveLongest"), lived, "nor in the record")
  die()
  t.eq(ns.GetStat(KEY, "aliveNow"), lived, "a second death changes nothing")
end)

t.test("moved to another ruleset, a new life starts then", function()
  ns.char.ruleset = "Normal"
  game.hardcore = false
  wow.fire("PLAYER_LOGIN")
  t.eq(ns.GetStat(KEY, "aliveNow"), 0, "from the move")
  t.eq(ns.GetStat(KEY, "aliveLongest"), 97200, "the old record stays")
  game.hardcore = true
  wow.fire("PLAYER_LOGIN")
end)

t.test("announced deaths are counted, names not saved", function()
  wow.fire("HARDCORE_DEATHS", "Somebody")
  t.eq(ns.char.stats.hardcoreDeaths, 1, "counted")
end)

t.test("the Hall outlives the character, and a move to another ruleset", function()
  CountlessDB.chars["Player-1-DEAD"] = { name = "Gone", level = 9, ruleset = "Hardcore", stats = {} }
  ns.RecordFallen("Player-1-DEAD", { name = "Gone", level = 9, time = 5 })
  t.eq(ns.RemoveCharacter("Player-1-DEAD"), true, "removed")
  t.eq(#ns.GetFallen(), 2, "still there")
  ns.char.ruleset = "Normal"
  ns.RefreshWindow()
  t.eq(ns.GetWindowParts().hardcoreButton.unavailable, false, "it's in the Hall")
  ns.char.ruleset = "Hardcore"
end)

t.test("all characters: only the Hardcore world and the Hall", function()
  pick(false)
  local parts = ns.GetWindowParts()
  click(parts.hardcoreButton)
  t.eq(has("Hardcore deaths announced") ~= nil, true, "announced")
  t.eq(has("Hall of the fallen") ~= nil, true, "Hall")
  t.eq(has("Falls"), nil, "no shared stats: " .. table.concat(shown(), ", "))
  pick(KEY)
end)

t.test("a normal character without a dead one: greyed, and the page closes", function()
  CountlessDB.fallen = {}
  ns.char.ruleset = "Normal"
  ns.RefreshWindow()
  local parts = ns.GetWindowParts()
  t.eq(parts.hardcoreButton.unavailable, true, "greyed")
  t.eq(parts.summary.frame:IsShown(), true, "back on the Dashboard")
  ns.char.ruleset = "Hardcore"
end)

t.test("search shows each stat once", function()
  local parts = ns.GetWindowParts()
  parts.searchBox:SetText("hardcore")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  local seen = 0
  for _, line in ipairs(shown()) do
    if line == "Hardcore deaths announced" then
      seen = seen + 1
    end
  end
  t.eq(seen, 1, "once")
  parts.searchBox:SetText("falls")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  seen = 0
  for _, line in ipairs(shown()) do
    if line == "Falls" then
      seen = seen + 1
    end
  end
  t.eq(seen, 1, "not twice for the Hardcore copy")
end)

t.done()
