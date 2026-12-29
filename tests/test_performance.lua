-- Countless's own CPU time and memory (Performance.lua). Run from the repo root:
--   lua5.1 tests/test_performance.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local cpu, mem = { [0] = 0.002, [4] = 9.5 }, { used = 812, updates = 0, combat = false }
local function install()
  C_AddOnProfiler = {
    IsEnabled = function() return true end,
    GetAddOnMetric = function(name, metric)
      assert(name == "Countless", "asked about " .. tostring(name))
      return cpu[metric]
    end,
  }
  UpdateAddOnMemoryUsage = function() mem.updates = mem.updates + 1 end
  GetAddOnMemoryUsage = function() return mem.used end
end
function InCombatLockdown()
  return mem.combat
end
install()

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)

local function text(id, key)
  local metric = ns.METRIC_BY_ID[id]
  local value, holder = ns.GetStat(key, id)
  return ns.FormatStat(metric, value, holder, not ns.HasValue(key, metric, value))
end
local function dash(id, key)
  return text(id, key):find("%-%-") ~= nil
end
local function at(seconds)
  wow.clock = wow.clock + seconds
end

t.test("the live values and formats", function()
  ns.ReadCPU()
  ns.ReadMemory()
  t.eq(text("cpuAverage", ns.charKey), "0.002 ms")
  t.eq(text("cpuPeak", ns.charKey), "9.5 ms")
  t.eq(text("memoryNow", ns.charKey), "812 KB")
  t.eq(text("memoryPeak", ns.charKey), "812 KB")
  local ms, memory = ns.METRIC_BY_ID.cpuAverage, ns.METRIC_BY_ID.memoryNow
  t.eq(ns.FormatStat(ms, 0.0001), "<0.001 ms")
  t.eq(ns.FormatStat(ms, 0.0123), "0.012 ms")
  t.eq(ns.FormatStat(ms, 0.9994), "0.999 ms")
  t.eq(ns.FormatStat(ms, 0.9996), "1.0 ms")
  t.eq(ns.FormatStat(ms, 12.64), "12.6 ms")
  t.eq(ns.FormatStat(memory, 1023.4), "1,023 KB")
  t.eq(ns.FormatStat(memory, 1023.7), "1.0 MB")
  t.eq(ns.FormatStat(memory, 3481.6), "3.4 MB")
end)

t.test("memory is read at most every 30 s, and never in combat", function()
  at(31)
  mem.updates = 0
  ns.ReadMemory()
  for _ = 1, 29 do
    at(1)
    ns.ReadMemory()
  end
  t.eq(mem.updates, 1, "one read in 30 s")
  at(1)
  ns.ReadMemory()
  t.eq(mem.updates, 2, "the next after 30 s")
  mem.combat, mem.used = true, 5000
  at(60)
  ns.ReadMemory()
  ns.ReadMemory(true)
  t.eq(mem.updates, 2, "not in combat, forced or not")
  t.eq(text("memoryNow", ns.charKey), "812 KB", "the last value stays")
  mem.combat, mem.used = false, 812
end)

t.test("the window reads while it is open", function()
  at(60)
  mem.updates, cpu[4] = 0, 11
  ns.ToggleWindow()
  t.eq(mem.updates, 1, "read on opening")
  t.eq(ns.char.stats.cpuPeak, 11, "peak read on opening")
  ns.ToggleWindow()
end)

t.test("the records never go down, also after the profiler starts over", function()
  cpu[4], mem.used = 34.9, 4096
  ns.ReadCPU()
  ns.ReadMemory(true)
  cpu[4], mem.used = 1.5, 900
  ns.ReadCPU()
  ns.ReadMemory(true)
  t.eq(ns.char.stats.cpuPeak, 34.9)
  t.eq(ns.char.stats.memoryPeak, 4096)
  t.eq(text("memoryNow", ns.charKey), "900 KB")
end)

t.test("logout saves both records, whatever the 30 s limit", function()
  cpu[4], mem.used = 50, 6000
  wow.fire("PLAYER_LOGOUT")
  t.eq(ns.char.stats.cpuPeak, 50)
  t.eq(ns.char.stats.memoryPeak, 6000)
end)

t.test("another character: no live values, its own records; all characters: the highest", function()
  CountlessDB.chars.alt = { name = "Alt Ernate", stats = { cpuPeak = 70, memoryPeak = 100 }, since = {} }
  t.eq(dash("cpuAverage", "alt"), true)
  t.eq(dash("memoryNow", "alt"), true)
  t.eq(text("cpuPeak", "alt"), "70.0 ms")
  t.eq(text("memoryPeak", "alt"), "100 KB")
  t.eq(text("cpuAverage", nil), "0.002 ms")
  t.eq(text("memoryNow", nil), "5.9 MB")
  local value, holder = ns.GetStat(nil, "cpuPeak")
  t.eq(value, 70)
  t.eq(holder, "Alt Ernate")
  CountlessDB.chars.alt = nil
end)

t.test("a secret value or a missing API gives --, with no error", function()
  local secret = {}
  issecretvalue = function(v) return v == secret end
  cpu[0], cpu[4], mem.used = secret, secret, secret
  ns.ReadCPU()
  ns.ReadMemory(true)
  t.eq(dash("cpuAverage", ns.charKey), true)
  t.eq(dash("memoryNow", ns.charKey), true)
  t.eq(ns.char.stats.cpuPeak, 50, "the record stays")
  issecretvalue = nil
  C_AddOnProfiler.IsEnabled = function() return false end
  cpu[0] = 0.002
  t.eq(dash("cpuAverage", ns.charKey), true, "profiler off")
  C_AddOnProfiler, UpdateAddOnMemoryUsage, GetAddOnMemoryUsage = nil, nil, nil
  ns.ReadCPU()
  ns.ReadMemory(true)
  wow.fire("PLAYER_LOGOUT")
  t.eq(dash("cpuAverage", ns.charKey), true)
  install()
end)

t.done()
