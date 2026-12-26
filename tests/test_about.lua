-- Every stat says what it counts (About.lua). Run from the repo root:
--   lua5.1 tests/test_about.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local ns = wow.loadAddon("Countless")

-- Longer texts make the tooltip hard to read.
local MAX = { about = 110, note = 120 }

t.test("every stat has a text", function()
  for _, metric in ipairs(ns.METRICS) do
    t.eq(type(metric.about), "string", metric.id .. " needs a text in About.lua")
  end
end)

t.test("no text for a stat that doesn't exist", function()
  for id in pairs(ns.ABOUT) do
    t.eq(ns.METRIC_BY_ID[id] ~= nil, true, id .. " is in About.lua but isn't a stat")
  end
end)

t.test("the texts are short, whole sentences", function()
  for _, metric in ipairs(ns.METRICS) do
    for field, max in pairs(MAX) do
      local text = metric[field]
      if text then
        t.eq(#text <= max, true, metric.id .. " " .. field .. " is " .. #text .. " characters, at most " .. max)
        t.eq(text:sub(-1), ".", metric.id .. " " .. field .. " ends with a full stop")
      end
    end
  end
end)

t.done()
