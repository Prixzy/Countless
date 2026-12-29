-- "More from WoW" (MoreStats.lua): every game statistic without a stat of its own, made from the
-- game's list at run time. Run from the repo root:
--   lua5.1 tests/test_morestats.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local lists = { [1] = {}, [2] = {} } -- category ID -> { { statistic ID, name } }
local values = {}
local function statistic(category, id, name, text)
  lists[category][#lists[category] + 1] = { id, name }
  values[id] = text
end
local listed = false -- at login the list can still be empty
function GetStatisticsCategoryList()
  return listed and { 1, 2 } or {}
end
function GetCategoryNumAchievements(category)
  return #lists[category], 0, 0
end
function GetAchievementInfo(category, i)
  local s = lists[category][i]
  return s[1], s[2]
end
local reads = {}
function GetStatistic(id)
  reads[id] = (reads[id] or 0) + 1
  return values[id]
end
local compared = {}
function GetComparisonStatistic(id)
  return compared[id]
end
local titles = { [1] = "Battlegrounds" }
function GetCategoryInfo(id)
  return titles[id]
end

statistic(1, 839, "Battlegrounds played", "3")
statistic(1, 189, "Largest heal cast", "--")
statistic(1, 1125, "Bandage used most", "2 (Linen Bandage, (Old))")
statistic(1, 1147, "Gold spent at barber shops", "2" .. GOLD)
statistic(1, 95, "Average quests completed per day", "293")
statistic(1, 588, "Total Honorable Kills", "7")
statistic(1, 60, "Total deaths", "3")
statistic(2, 99999, "Something new", "5")
statistic(2, 2277, "Summons accepted", "--")
statistic(2, 63570, "Edwin VanCleef Kills (Deadmines)", "1")

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.RunPending()
local KEY = "Player-1-0000000A"
local function metric(id)
  return ns.METRIC_BY_ID["wow" .. id]
end
local function shown(id, key)
  local value, holder, _, name = ns.GetStat(key, "wow" .. id)
  return ns.FormatStat(metric(id), value, holder, not ns.HasValue(key, metric(id), value), name)
end

t.test("an empty list at login: nothing yet; a picked stat survives", function()
  t.eq(metric(839), nil, "no metrics")
  CountlessDB.profiles.Default.summary = { "wow839", "deaths" }
  ns.ToggleSummary("jumps")
  t.eq(table.concat(CountlessDB.profiles.Default.summary, " "), "wow839 deaths jumps", "kept")
end)

t.test("the list arrives as the window opens the first time: one read each, and the category's button", function()
  listed = true
  reads = {}
  ns.ToggleWindow()
  for id, n in pairs(reads) do
    t.eq(n, 1, "one read of " .. id)
  end
  t.eq(reads[839], 1, "read")
  local parts = ns.GetWindowParts()
  t.eq(parts.categoryButtons[#parts.categoryButtons].text:GetText(), "More from WoW", "button added")
  ns.ToggleWindow()
end)

t.test("the list arrives later: metrics under the game's category names", function()
  listed = true
  reads = {}
  ns.ReadGameStats()
  for id, n in pairs(reads) do
    t.eq(n, 1, "one read of " .. id)
  end
  t.eq(reads[95], nil, "never shown: not read")
  t.eq(reads[588], nil, "never shown: not read")
  t.eq(metric(95), nil, "95")
  t.eq(metric(588), nil, "588")
  t.eq(metric(60), nil, "has a stat of its own")
  t.eq(metric(63570), nil, "English client: under Different bosses killed")
  t.eq(metric(839).category, "More from WoW", "category")
  t.eq(metric(839).section, "Battlegrounds", "the game's section")
  t.eq(metric(99999).section, "Other", "no name from the game")
  t.eq(metric(839).label, "Battlegrounds played", "the game's name")
  t.eq(shown(839, KEY), "3", "value")
  t.eq(shown(1125, KEY), "2 (Linen Bandage, (Old))", "name with brackets and a comma")
  t.eq(metric(1147).format, "money", "coins")
  t.eq(shown(2277, KEY):find("--", 1, true) ~= nil, true, "no value")
end)

t.test("-- never erases; a new value appears", function()
  values[839], values[2277] = "--", "4"
  ns.ReadGameStats()
  t.eq(shown(839, KEY), "3", "kept")
  t.eq(shown(2277, KEY), "4", "appears")
end)

t.test("all characters: known ones add up or take the highest, new ones show per character", function()
  CountlessDB.chars.Alt = { name = "Alt", stats = {}, since = {},
    game = { wow = { [839] = 2, [1125] = 9, [99999] = 1 }, names = { wow1125 = "Silk Bandage" } } }
  t.eq(shown(839), "5", "summed")
  t.eq((shown(1125)):find("9 (Silk Bandage)", 1, true) ~= nil, true, "the highest, with its name")
  t.eq((shown(99999)):find("per character", 1, true) ~= nil, true, "no total")
  t.eq((shown(189)):find("--", 1, true) ~= nil, true, "nobody has it")
  CountlessDB.chars.Alt = nil
  t.eq(shown(99999), "5", "one character: its value")
end)

t.test("a decimal isn't read as a big number", function()
  local P = ns.ParseStatistic
  t.eq(P("12.5"), 12.5, "point")
  t.eq(P("3,75 (Something)"), 3.75, "comma, with a name")
  t.eq(P("1.400 (Humanoid)"), 1400, "thousands")
  t.eq(P("1,234,567"), 1234567, "millions")
  t.eq(P("12,34,567"), 1234567, "groups of two")
end)

t.test("a picked stat the game doesn't list doesn't take a place on the Dashboard", function()
  CountlessDB.profiles.Default.summary = { "wow424242", "wow839", "deaths" }
  ns.ToggleSummary("jumps")
  t.eq(table.concat(CountlessDB.profiles.Default.summary, " "), "wow839 deaths jumps", "dropped")
end)

t.test("the window: its own category, hidden statistics stay away until they have a value", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  local button = parts.categoryButtons[#parts.categoryButtons]
  t.eq(button.text:GetText(), "More from WoW", "last category")
  button:GetScript("OnClick")(button)
  local function labels()
    local found = {}
    for _, line in ipairs(parts.lines) do
      if line:IsShown() and line.metric then
        found[line.metric.label] = true
      end
    end
    return found
  end
  t.eq(labels()["Summons accepted"], true, "shown")
  t.eq(labels()["Largest heal cast"], nil, "never filled in: hidden")
  values[189] = "120"
  ns.ReadGameStats()
  ns.RefreshWindow()
  t.eq(labels()["Largest heal cast"], true, "filled in: shown")
end)

t.test("a longer list makes the category again, without doubles", function()
  statistic(2, 100000, "Newer still", "1")
  ns.ReadGameStats()
  local count = 0
  for _, m in ipairs(ns.METRICS) do
    if m.wow == 99999 then
      count = count + 1
    end
  end
  t.eq(count, 1, "once")
  t.eq(metric(100000) ~= nil, true, "the new one")
end)

t.test("an inspected player: their values, nothing saved", function()
  compared = { [839] = "8" }
  local target = { guid = "Player-1-0000000B" }
  SetAchievementComparisonUnit = function() end
  ClearAchievementComparisonUnit = function() end
  UnitExists = function()
    return true
  end
  UnitIsPlayer = function()
    return true
  end
  UnitIsUnit = function()
    return false
  end
  local guid, name = UnitGUID, UnitName
  UnitGUID = function()
    return target.guid
  end
  UnitName = function()
    return "Other"
  end
  ns.CompareWith("target")
  wow.fire("INSPECT_ACHIEVEMENT_READY", target.guid)
  UnitGUID, UnitName = guid, name
  t.eq(ns.IsInspectable(metric(839)), true, "inspectable")
  t.eq(ns.GetStat(ns.COMPARED_KEY, "wow839"), 8, "theirs")
  t.eq(CountlessDB.chars[KEY].game.wow[839], 3, "mine unchanged")
  t.eq(CountlessDB.chars[target.guid], nil, "not saved")
end)

t.test("other languages' boss statistics are listed; a game without GetCategoryInfo too", function()
  local get = GetCategoryInfo
  GetCategoryInfo = nil
  statistic(2, 63571, "Siege über Rath'mael (Ruinen von Lordaeron)", "2")
  ns.ReadGameStats()
  GetCategoryInfo = get
  t.eq(shown(63571, KEY), "2", "its own row")
  t.eq(metric(63571).kind, "sum", "a known one: added up")
  t.eq(metric(63571).section, "Other", "no category names")
end)

t.test("a picked stat shows on the Dashboard and counts in Countless in numbers", function()
  statistic(2, 100001, "Nothing yet", "--")
  ns.ReadGameStats()
  CountlessDB.profiles.Default.summary = { "wow839" }
  local parts = ns.GetWindowParts()
  parts.removeButton:GetScript("OnClick")(parts.removeButton) -- stop inspecting
  parts.summaryButton:GetScript("OnClick")(parts.summaryButton)
  t.eq(parts.summary.tiles[1].value:GetText(), "3", "tile")
  local withValue = 0
  for _, m in ipairs(ns.METRICS) do
    if not m.wow or select(3, ns.GetStat(nil, m.id)) then
      withValue = withValue + 1
    end
  end
  t.eq((ns.MetricCounts()), withValue, "only the ones with a value")
  t.eq(withValue < #ns.METRICS, true, "some have none")
end)

t.done()
