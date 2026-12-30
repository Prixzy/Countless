-- WoW's own statistics (MoreStats.lua): every game statistic without a stat of its own, made from
-- the game's list at run time and placed in Countless's categories. Run from the repo root:
--   lua5.1 tests/test_morestats.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local lists = { [1] = {}, [2] = {}, [3] = {}, [4] = {} } -- category ID -> { { statistic ID, name } }
local values = {}
local function statistic(category, id, name, text)
  lists[category][#lists[category] + 1] = { id, name }
  values[id] = text
end
local listed = false -- at login the list can still be empty
function GetStatisticsCategoryList()
  return listed and { 1, 2, 3, 4 } or {}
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
local titles = { [1] = "Battlegrounds", [3] = "Oddities" }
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
statistic(3, 99998, "Something odd", "6") -- no known statistic beside it
statistic(4, 63572, "Mr. Smite Kills (Deadmines)", "1")
statistic(4, 99997, "Something about bosses", "2") -- only boss kills beside it

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.RunPending()
local KEY = "Player-1-0000000A"
local function metric(id)
  return ns.METRIC_BY_ID["wow" .. id]
end
local function categoryButton(name)
  for _, button in ipairs(ns.GetWindowParts().categoryButtons) do
    if button:IsShown() and button.text:GetText() == name then
      return button
    end
  end
end
local function click(button)
  button:GetScript("OnClick")(button)
end
local function labels()
  local found = {}
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() and line.metric then
      found[line.metric.label] = true
    end
  end
  return found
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

t.test("the list arrives with the window open: a new button, and the same page stays", function()
  ns.ToggleWindow()
  click(categoryButton("Combat"))
  listed = true
  reads = {}
  ns.ReadGameStats()
  ns.RefreshWindow()
  for id, n in pairs(reads) do
    t.eq(n, 1, "one read of " .. id)
  end
  t.eq(reads[839], 1, "read")
  local parts = ns.GetWindowParts()
  t.eq(parts.categoryButtons[#parts.categoryButtons].text:GetText(), "More from WoW", "button added")
  t.eq(categoryButton("Combat").selected:IsShown(), true, "still on Combat")
  t.eq(labels()["Largest heal cast"], nil, "never filled in: hidden")
  t.eq(labels()["Fights"], true, "Combat's rows")
  ns.ToggleWindow()
end)

t.test("known ones go to their place, new ones beside their neighbours", function()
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
  local function place(id)
    return metric(id).category .. " > " .. metric(id).section
  end
  t.eq(place(839), "PvP > Battlegrounds", "from the table")
  t.eq(place(1147), "Wealth > Spending", "into an existing section")
  t.eq(place(99999), "Travel > Getting around", "beside 2277")
  t.eq(place(99998), "More from WoW > Oddities", "no neighbours: the game's section name")
  t.eq(place(99997), "Dungeons and raids > Bosses", "boss kills are neighbours on English clients too")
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

t.test("the window: hidden statistics stay away until they have a value", function()
  ns.ToggleWindow()
  click(categoryButton("Travel"))
  t.eq(labels()["Summons accepted"], true, "shown")
  click(categoryButton("Combat"))
  t.eq(labels()["Largest heal cast"], nil, "never filled in: hidden")
  values[189] = "120"
  ns.ReadGameStats()
  ns.RefreshWindow()
  t.eq(labels()["Largest heal cast"], true, "filled in: shown")
  ns.ToggleWindow()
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
  t.eq(metric(63571).category, "Dungeons and raids", "category")
  t.eq(metric(63571).section, "Bosses", "section")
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
    if m.category ~= "Performance" and (not m.onlyWithValue or select(3, ns.GetStat(nil, m.id))) then
      withValue = withValue + 1
    end
  end
  t.eq((ns.MetricCounts()), withValue, "all the window can show, with or without a value")
  local some, zeros, dashes = ns.ValueCounts()
  t.eq(some + zeros + dashes, withValue, "each is one of the three")
  t.eq(ns.METRIC_BY_ID.wow100001.onlyWithValue, nil, "an unknown statistic is shown without a value")
end)

-- The table in MoreStats.lua: the 97 statistics Forever had, and the 30 boss kills.
t.test("every known statistic has a place, once, and no section shows twice", function()
  local ids = [[
    49 51 52 53 55 56 57 58 59 105 112 113 114 115 181 183 189 193 197 198 318 319 320 336 338 339
    341 342 377 378 381 382 393 394 395 527 528 586 594 796 798 799 800 801 829 830 839 840 917 927
    928 933 934 1042 1045 1047 1065 1066 1067 1092 1093 1094 1095 1096 1098 1113 1114 1115 1125 1147
    1149 1150 1229 1456 1458 1466 1491 1495 1496 1497 1501 1518 1525 1526 1539 1716 1719 1735 1976
    2277 6137 6139 6140 6141 6142 6143 6144 6145 6146 6786 15027 15028 15029 15030 15031 63570 63571
    63572 63573 63574 63575 63580 63581 63589 64176 64179 64180 64181 64182 64183 64184 64185 64348
    64349 64350 64351 64352
  ]]
  local list = {}
  for id in ids:gmatch("%d+") do
    list[#list + 1] = { id = tonumber(id), name = "Statistic " .. id, category = 1 }
  end
  t.eq(#list, 127, "97 and 30 bosses")
  while #list < 200 do -- longer than the list above, so it's read
    list[#list + 1] = { id = 1, category = 1, own = ns.METRIC_BY_ID.deaths }
  end
  ns.SyncWowStats(list)
  local made = 0
  for _, m in ipairs(ns.METRICS) do
    if m.wow then
      made = made + 1
      t.eq(m.category ~= "More from WoW", true, "placed: " .. m.wow)
    end
  end
  t.eq(made, 127, "each once")
  local rows = {}
  for _, m in ipairs(ns.METRICS) do
    if m.wow and m.section == "Battlegrounds" then
      rows[#rows + 1] = m.wow
    end
  end
  t.eq(table.concat(rows, " "), "839 840 382 1719 1491 1716", "rows in the table's order, not the list's")
  ns.ToggleWindow()
  t.eq(categoryButton("More from WoW"), nil, "gone: nothing left for it")
  for _, button in ipairs(ns.GetWindowParts().categoryButtons) do
    if button:IsShown() and not button.unavailable then
      click(button)
      local headers = {}
      for _, line in ipairs(ns.GetWindowParts().lines) do
        if line:IsShown() and not line.metric and not line.detail and (line.title:GetText() or "") ~= "" then
          local header = line.title:GetText()
          t.eq(headers[header], nil, button.text:GetText() .. ": " .. tostring(header) .. " once")
          headers[header] = true
        end
      end
    end
  end
  ns.ToggleWindow()
end)

t.test("a new statistic goes where most of its neighbours are, not the first", function()
  local list = {
    { id = 1, category = 7, own = ns.METRIC_BY_ID.deaths },
    { id = 2, category = 7, own = ns.METRIC_BY_ID.jumps },
    { id = 3, category = 7, own = ns.METRIC_BY_ID.jumps },
    { id = 88888, category = 7, name = "Newest" },
  }
  while #list < 300 do
    list[#list + 1] = { id = 1, category = 8, own = ns.METRIC_BY_ID.deaths }
  end
  ns.SyncWowStats(list)
  t.eq(metric(88888).category, "Travel", "category")
  t.eq(metric(88888).section, "Movement", "section")
end)

t.done()
