-- "Hide stats from WoW" and "Hide stats from Countless" (Settings). Run from the repo root:
--   lua5.1 tests/test_hidesource.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")
game.hardcore = true

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.RunPending()

ns.ToggleWindow()
local parts = ns.GetWindowParts()
local page = parts.settings

local function click(button)
  button:GetScript("OnClick")(button, "LeftButton")
end
local function set(box, checked)
  box:SetChecked(checked)
  click(box)
end
local function category(name)
  for _, button in ipairs(parts.categoryButtons) do
    if button.text:GetText() == name then
      return button
    end
  end
end
local function has(label)
  for _, line in ipairs(parts.lines) do
    if line:IsShown() and line.metric and line.label:GetText() == label then
      return true
    end
  end
  return false
end
local function message()
  return parts.lines[1].title:GetText()
end
local function search(text)
  parts.searchBox:SetText(text)
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
end
local function reset()
  local profile = ns.Profile()
  profile.hideWow, profile.hideOwn, profile.hideEmpty = false, false, false
  search("")
  click(parts.settingsButton) -- the boxes are refreshed while their page shows
end

t.test("off by default", function()
  t.eq(CountlessDB.profiles.Default.hideWow, false, "WoW")
  t.eq(CountlessDB.profiles.Default.hideOwn, false, "Countless")
end)

t.test("each box hides its stats; a stat both count goes with WoW's", function()
  reset()
  set(page.hideWowCheck, true)
  click(category("Deaths"))
  t.eq(has("Deaths"), false, "counted by both: WoW's")
  t.eq(has("Deaths in instances"), true, "Countless's own")
  set(page.hideWowCheck, false)
  set(page.hideOwnCheck, true)
  click(category("Deaths"))
  t.eq(has("Deaths"), true, "WoW's number")
  t.eq(has("Deaths in instances"), false, "own hidden")
end)

t.test("stats whose game value isn't a statistic go with WoW's", function()
  reset()
  for _, id in ipairs({ "sessionTime", "levelUps", "honorKills" }) do
    ns.Profile().hideWow, ns.Profile().hideOwn = true, false
    t.eq(ns.SourceHidden(ns.METRIC_BY_ID[id]), true, id .. " hidden with WoW's")
    ns.Profile().hideWow, ns.Profile().hideOwn = false, true
    t.eq(ns.SourceHidden(ns.METRIC_BY_ID[id]), false, id .. " not Countless's")
  end
end)

t.test("ticking one unticks the other", function()
  reset()
  set(page.hideWowCheck, true)
  set(page.hideOwnCheck, true)
  t.eq(ns.Profile().hideWow, false, "WoW's box")
  t.eq(page.hideWowCheck:GetChecked(), false, "shown unticked")
  t.eq(ns.Profile().hideOwn, true, "Countless's box")
  set(page.hideWowCheck, true)
  t.eq(ns.Profile().hideOwn, false, "and back")
end)

t.test("both set in an edited profile counts as neither", function()
  reset()
  ns.Profile().hideWow, ns.Profile().hideOwn = true, true
  ns.RefreshWindow()
  t.eq(page.hideWowCheck:GetChecked(), false, "unticked")
  t.eq(page.hideOwnCheck:GetChecked(), false, "unticked")
  click(category("Deaths"))
  t.eq(has("Deaths"), true, "WoW's")
  t.eq(has("Deaths in instances"), true, "own")
end)

t.test("a category with nothing left is grey, and the open page leaves it", function()
  reset()
  click(category("Consumables"))
  set(page.hideWowCheck, true)
  t.eq(category("Consumables").unavailable, true, "grey")
  t.eq(parts.summary.frame:IsShown(), true, "back to the Dashboard")
  wow.tooltip = {}
  category("Consumables"):GetScript("OnEnter")(category("Consumables"))
  t.eq(wow.tooltip[2], "Its stats are hidden in Settings.", "says why")
end)

t.test("search says when a checkbox hid the matches", function()
  reset()
  set(page.hideWowCheck, true)
  search("food eaten")
  t.eq(message(), "|cffd8d0c0Matching stats are hidden in Settings|r", "hidden")
  search("qqqq")
  t.eq(message(), "|cffd8d0c0No stats match|r", "nothing at all")
end)

t.test("together with Hide stats with no value", function()
  reset()
  set(page.hideOwnCheck, true)
  ns.Profile().hideEmpty = true
  search("food eaten")
  t.eq(message(), "|cffd8d0c0No matching stats have a value yet|r", "WoW's, without a value")
end)

t.test("Hardcore: Countless's stats hidden greys it; WoW's hidden leaves it", function()
  reset()
  set(page.hideOwnCheck, true)
  t.eq(parts.hardcoreButton.unavailable, true, "grey")
  wow.tooltip = {}
  parts.hardcoreButton:GetScript("OnEnter")(parts.hardcoreButton)
  t.eq(wow.tooltip[2], "Its stats are hidden in Settings.", "says why")
  set(page.hideWowCheck, true)
  click(parts.hardcoreButton)
  t.eq(parts.hardcoreButton.selected:IsShown(), true, "opens")
end)

t.test("a Dashboard tile of a hidden stat says so, and a click does nothing", function()
  reset()
  CountlessDB.profiles.Default.summary = { "food" }
  set(page.hideWowCheck, true)
  click(parts.summaryButton)
  local tile = parts.summary.tiles[1]
  t.eq(tile.metric.id, "food", "the pick stays")
  wow.tooltip = {}
  tile:GetScript("OnEnter")(tile)
  local tip = table.concat(wow.tooltip, "\n")
  t.eq(tip:find("Hidden from its category in Settings", 1, true) ~= nil, true, "says so")
  t.eq(tip:find("Click to open its category", 1, true), nil, "no click offered")
  click(tile)
  t.eq(parts.summary.frame:IsShown(), true, "still the Dashboard")
  -- Its category still has other stats: the click must not open it either.
  CountlessDB.profiles.Default.summary = { "deaths" }
  ns.RefreshWindow()
  click(parts.summary.tiles[1])
  t.eq(parts.summary.frame:IsShown(), true, "Deaths: still the Dashboard")
end)

t.test("per profile: a copy takes them, an older profile gets them off", function()
  reset()
  set(page.hideWowCheck, true)
  ns.CreateProfile("Mine")
  t.eq(ns.Profile().hideWow, true, "copied")
  set(page.hideWowCheck, false)
  t.eq(CountlessDB.profiles.Default.hideWow, true, "its own")
  CountlessDB.profiles.Old = { hideEmpty = true }
  ns.InitDB()
  t.eq(CountlessDB.profiles.Old.hideWow, false, "filled in")
  ns.UseProfile("Default")
end)

t.test("never while inspecting", function()
  reset()
  set(page.hideWowCheck, true)
  SetAchievementComparisonUnit = function() end
  ClearAchievementComparisonUnit = function() end
  GetStatisticsCategoryList = function()
    return {}
  end
  GetComparisonStatistic = function() end
  UnitExists = function()
    return true
  end
  UnitIsPlayer = function()
    return true
  end
  UnitIsUnit = function()
    return false
  end
  UnitGUID = function()
    return "Player-1-0000000B"
  end
  UnitName = function()
    return "Other"
  end
  ns.CompareWith("target")
  wow.fire("INSPECT_ACHIEVEMENT_READY", "Player-1-0000000B")
  click(category("Consumables"))
  t.eq(has("Food eaten"), true, "their stats show")
end)

t.done()
