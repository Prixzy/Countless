-- The "More from WoW" category: every statistic the game lists that has no stat of its own in
-- Metrics.lua, under the game's own names. The metrics are made at run time from the list
-- GameStats.lua reads, so a statistic added by a game patch shows up without a Countless update.
-- Their values: char.game.wow[statistic ID] (GameStats.lua).
local _, ns = ...

ns.WOW_CATEGORY = "More from WoW"

local function Set(text)
  local set = {}
  for id in text:gmatch("%d+") do
    set[tonumber(id)] = true
  end
  return set
end

-- Never shown: 95 (average quests per day) always equals the total, 588 is Honorable kills again.
ns.WOW_NEVER = Set("95 588")

-- Shown only once some character has a value: Countless counts these itself (319 320 1456 197 528
-- 198), the game has never filled them in (193 527 189), or Forever has no Inscription (1539 1735).
local ONLY_WITH_VALUE = Set("193 197 198 189 319 320 527 528 1456 1539 1735")

-- The statistics Forever had in December 2026 that are listed here (boss kills too: other client
-- languages show them here). For all characters they're added up, except the ones in HIGHEST.
-- Countless can't tell which a statistic added later is, so it gets no total.
local KNOWN = Set([[
  49 51 52 53 55 56 57 58 59 105 112 113 114 115 181 183 189 193 197 198 318 319 320 336 338 339 341 342 377
  378 381 382 393 394 395 527 528 586 594 796 798 799 800 801 829 830 839 840 917 927 928 933 934 1042 1045
  1047 1065 1066 1067 1092 1093 1094 1095 1096 1098 1113 1114 1115 1125 1147 1149 1150 1229 1456 1458 1466
  1491 1495 1496 1497 1501 1518 1525 1526 1539 1716 1719 1735 1976 2277 6137 6139 6140 6141 6142 6143 6144
  6145 6146 6786 15027 15028 15029 15030 15031 63570 63571 63572 63573 63574 63575 63580 63581 63589 64176
  64179 64180 64181 64182 64183 64184 64185 64348 64349 64350 64351 64352
]])
-- Levels, records, averages and "the most" ones: all characters show the highest.
local HIGHEST = Set("189 193 338 339 377 378 527 829 927 928 1125 1458 1466 1539 1716 1719 1735")

local function KindOf(statID)
  if HIGHEST[statID] then
    return "max"
  end
  return KNOWN[statID] and "sum" or "none"
end

-- The game's category name, or "Other". GetCategoryInfo isn't in Blizzard's documentation.
local function SectionName(categoryID)
  if GetCategoryInfo then
    local ok, title = pcall(GetCategoryInfo, categoryID)
    if ok and ns.IsReadable(title) and type(title) == "string" and title ~= "" then
      return title
    end
  end
  return "Other"
end

local made = 0 -- how many statistics the metrics were made from

-- True once the game's list has been read.
function ns.WowStatsListed()
  return made > 0
end

-- list: { { id = statistic ID, name = its name, category = category ID }, ... } in the game's
-- order. Makes the metrics again only when the list has grown (at login it can still be empty).
function ns.SyncWowStats(list)
  if #list <= made then
    return
  end
  made = #list
  for i = #ns.METRICS, 1, -1 do
    local metric = ns.METRICS[i]
    if metric.wow then
      ns.METRIC_BY_ID[metric.id] = nil
      table.remove(ns.METRICS, i)
    end
  end
  local sections = {}
  for _, stat in ipairs(list) do
    sections[stat.category] = sections[stat.category] or SectionName(stat.category)
    local metric = {
      id = "wow" .. stat.id,
      wow = stat.id,
      category = ns.WOW_CATEGORY,
      section = sections[stat.category],
      label = stat.name,
      kind = KindOf(stat.id),
      format = "number",
      gameOnly = true,
      onlyWithValue = ONLY_WITH_VALUE[stat.id],
      about = "One of WoW's own statistics.",
    }
    ns.METRICS[#ns.METRICS + 1] = metric
    ns.METRIC_BY_ID[metric.id] = metric
  end
  -- Money is known by the coins in a value, maybe one saved by another character.
  for _, char in pairs(CountlessDB and CountlessDB.chars or {}) do
    ns.MarkWowMoney(char.game)
  end
  if ns.OnWowStatsChanged then
    ns.OnWowStatsChanged()
  end
end

-- Shows as money the statistics whose values in this game table had coins.
function ns.MarkWowMoney(game)
  for statID in pairs(type(game) == "table" and game.wowMoney or {}) do
    local metric = ns.METRIC_BY_ID["wow" .. statID]
    if metric then
      metric.format = "money"
    end
  end
end
