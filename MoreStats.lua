-- WoW's own statistics that have no stat of their own in Metrics.lua, under the game's names.
-- The metrics are made at run time from the list GameStats.lua reads, so a statistic added by a
-- game patch shows up without a Countless update. Their values: char.game.wow[statistic ID]
-- (GameStats.lua).
local _, ns = ...

-- Only for a new statistic that can't be placed (PlaceUnknown).
ns.WOW_CATEGORY = "More from WoW"

local function Set(text)
  local set = {}
  for id in text:gmatch("%d+") do
    set[tonumber(id)] = true
  end
  return set
end

-- Where the statistics Forever had in December 2026 go: category, section, statistic IDs, in the
-- order their rows are added. Written down, so it's the same in every client language.
local PLACES = {
  { "PvP", "Honor and duels", "381 1458 319 320" },
  { "PvP", "Battlegrounds", "839 840 382 1719 1491 1716" },
  { "PvP", "Warsong Gulch", "52 105 395 586 1115 1497 56" },
  { "PvP", "Arathi Basin", "55 51 64348 64349 1114 1496 59" },
  { "PvP", "Alterac Valley", "53 49 393 394 1113 1495 57 58" },
  { "PvP", "Darkspear Islands", "64179 64176 64350 64351 64352 64180 64181 64182" },
  { "Deaths", "Deaths", "1501 318 917 64183 64185" },
  { "Deaths", "Causes of death", "112 113 114 115 594" },
  { "Deaths", "Coming back", "796 798 1229 799 800 801" },
  { "Combat", "Damage and healing", "193 527 197 528 189 829 198 830" },
  { "Character", "Reputation", "377 378 1466" },
  { "Character", "Gear", "927" },
  { "Character", "Other", "1149 339 338" },
  { "Loot", "Items", "342 341 336" },
  { "Wealth", "Spending", "1147 1150 928" },
  { "Skills", "Professions", "1518 1456 1525 1526 1976 181 183" },
  { "Skills", "Skill levels", "1539" },
  { "Skills", "Recipes known", "1735" },
  { "Consumables", "Consumables", "1125" },
  { "Dungeons and raids", "Instances", "933 934 64184" },
  -- The boss kills: listed only by clients that aren't English (see "Different bosses killed").
  { "Dungeons and raids", "Bosses", [[
    1092 1093 1094 1095 1096 1098 6137 6139 6140 6141 6142 6143 6144 6145 6146 6786 15027 15028
    15029 15030 15031 63570 63571 63572 63573 63574 63575 63580 63581 63589
  ]] },
  { "Travel", "Getting around", "2277" },
  { "Social", "Emotes", "1042 1045 1047 1065 1066 1067" },
}
local placeOf, orderOf = {}, {} -- [statistic ID] = { category, section }, and its place in PLACES
local placed = 0
for _, entry in ipairs(PLACES) do
  local place = { category = entry[1], section = entry[2] }
  for id in entry[3]:gmatch("%d+") do
    placed = placed + 1
    placeOf[tonumber(id)], orderOf[tonumber(id)] = place, placed
  end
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

-- For each of the game's categories, the place most of its statistics have in Countless (on a tie,
-- the one that comes first in the game's list). A new statistic goes there.
local function NeighbourPlaces(list)
  local tallies = {} -- [game category ID] = { { category, section, count }, ... } as first met
  for _, stat in ipairs(list) do
    local place = stat.own or placeOf[stat.id]
    if place then
      local tally = tallies[stat.category] or {}
      tallies[stat.category] = tally
      local found
      for _, entry in ipairs(tally) do
        if entry.category == place.category and entry.section == place.section then
          found = entry
        end
      end
      if not found then
        found = { category = place.category, section = place.section, count = 0 }
        tally[#tally + 1] = found
      end
      found.count = found.count + 1
    end
  end
  local places = {}
  for gameCategory, tally in pairs(tallies) do
    local best = tally[1]
    for _, entry in ipairs(tally) do
      if entry.count > best.count then
        best = entry
      end
    end
    places[gameCategory] = best
  end
  return places
end

local made = 0 -- how many statistics the metrics were made from

-- True once the game's list has been read.
function ns.WowStatsListed()
  return made > 0
end

-- list: every statistic the game lists, in its order: { id = statistic ID, name = its name,
-- category = the game's category ID }, or { id, category, own = metric } for one that has a stat
-- of its own. Makes the metrics again only when the list has grown (at login it can be empty).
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
  local neighbours = NeighbourPlaces(list)
  local sections, metrics, rank = {}, {}, {}
  for i, stat in ipairs(list) do
    if not stat.own then
      local place = placeOf[stat.id] or neighbours[stat.category]
      if not place then
        sections[stat.category] = sections[stat.category] or SectionName(stat.category)
        place = { category = ns.WOW_CATEGORY, section = sections[stat.category] }
      end
      local metric = {
        id = "wow" .. stat.id,
        wow = stat.id,
        category = place.category,
        section = place.section,
        label = stat.name,
        kind = KindOf(stat.id),
        format = "number",
        gameOnly = true,
        onlyWithValue = ONLY_WITH_VALUE[stat.id],
        about = "One of WoW's own statistics.",
      }
      rank[metric] = orderOf[stat.id] or placed + i -- new ones after the known ones
      metrics[#metrics + 1] = metric
    end
  end
  table.sort(metrics, function(a, b)
    return rank[a] < rank[b]
  end)
  for _, metric in ipairs(metrics) do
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
