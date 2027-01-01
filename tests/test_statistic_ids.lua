-- Every game statistic ID in Metrics.lua, against the name the game itself gives that ID: a wrong ID
-- would show another statistic's number. Run from the repo root:
--   lua5.1 tests/test_statistic_ids.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local names = dofile("tests/support/statistics.lua")
local ns = {}
assert(loadfile("Metrics.lua"))("Countless", ns)

-- Where the game's name differs from Countless's label by more than "Highest", "learned" or "known".
local GAME_NAME = {
  factionsEncountered = "Total factions encountered",
  factionsHonored = "Most factions at Honored or higher",
  mostMoney = "Most gold ever owned",
  goldFromAuctions = "Gold earned from auctions",
  biggestBid = "Most expensive bid on auction",
  hearthstones = "Number of times hearthed",
  kills = "Total kills",
  xpKills = "Total kills that grant experience or honor",
  creatureTypes = "Different creature types killed",
  continentMost = "Continent with the most Killing Blows",
  killingBlows = "Total Killing Blows",
  worldKillingBlows = "World Killing Blows",
  deaths = "Total deaths",
  raidDungeonDeaths = "Total raid and dungeon deaths",
  dungeonDeaths = "Total deaths in 5-player dungeons",
  dungeonsEntered = "Total 5-player dungeons entered",
}

local function plain(name)
  return (name:lower():gsub("^highest ", ""):gsub(" learned$", ""):gsub(" known$", ""))
end

t.test("every statistic ID names the statistic its stat says it is", function()
  local checked = 0
  for _, metric in ipairs(ns.METRICS) do
    if type(metric.game) == "number" then
      local name = names[metric.game]
      assert(name, metric.id .. ": the game lists no statistic " .. metric.game)
      t.eq(plain(name), plain(GAME_NAME[metric.id] or metric.label), metric.id)
      checked = checked + 1
    end
  end
  assert(checked > 60, "the statistics were read: " .. checked)
end)

t.done()
