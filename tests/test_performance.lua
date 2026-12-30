-- Countless's own CPU time and memory (Performance.lua). Run from the repo root:
--   lua5.1 tests/test_performance.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

local cpu, mem = { [0] = 0.002, [4] = 9.5 }, { used = 812, updates = 0, combat = false, others = {} }
local function install()
  C_AddOnProfiler = {
    IsEnabled = function() return true end,
    GetAddOnMetric = function(name, metric)
      assert(name == "Countless", "asked about " .. tostring(name))
      return cpu[metric]
    end,
  }
  UpdateAddOnMemoryUsage = function() mem.updates = mem.updates + 1 end
  -- By name: Countless. By index: each of the addons, the first being Countless.
  GetAddOnMemoryUsage = function(addon)
    if type(addon) == "number" and addon > 1 then
      return mem.others[addon - 1]
    end
    return mem.used
  end
  C_AddOns = C_AddOns or {}
  C_AddOns.GetNumAddOns = function() return 1 + #mem.others end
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

t.test("Countless's memory among all addons, from the same read", function()
  mem.used, mem.others = 2048, { 122634, 340172 }
  mem.updates = 0
  ns.ReadMemory(true)
  t.eq(mem.updates, 1, "no extra read")
  t.eq(text("memoryShare", ns.charKey), "2.0 MB of 454 MB")
  t.eq(text("memoryShare", nil), "2.0 MB of 454 MB")
  mem.used, mem.others = 812, { 100 }
  ns.ReadMemory(true)
  t.eq(text("memoryShare", ns.charKey), "812 KB of 912 KB")
  local secret = {}
  issecretvalue = function(v) return v == secret end
  mem.others = { secret }
  ns.ReadMemory(true)
  t.eq(dash("memoryShare", ns.charKey), true, "no total with one unreadable")
  t.eq(text("memoryNow", ns.charKey), "812 KB")
  issecretvalue, mem.others = nil, {}
  ns.ReadMemory(true)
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

t.test("live values are this computer's; records are a character's, the highest for all", function()
  CountlessDB.chars.alt = { name = "Alt Ernate", stats = { cpuPeak = 70, memoryPeak = 100 }, since = {} }
  t.eq(text("cpuAverage", "alt"), "0.002 ms")
  t.eq(text("memoryNow", "alt"), "5.9 MB")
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

-- Highs and lows -------------------------------------------------------------------------------

local net = { fps = 100, home = 28, world = 32 }
function GetFramerate()
  return net.fps
end
function GetNetStats()
  return 1, 2, net.home, net.world
end

-- The next measurement, 5 s later.
local function sample(fps, ping)
  net.fps, net.world = fps or net.fps, ping or net.world
  at(5)
  C_Timer.RunPending()
end
local function session(key)
  return ns.PerformanceRecord(key)
end
local function allTime(key)
  return ns.PerformanceRecord(key, true)
end
local function move()
  wow.fire("PLAYER_STARTED_MOVING")
end
local function stand()
  wow.fire("PLAYER_STOPPED_MOVING")
end
-- Forgets every record, also the previous reading.
local function clear()
  CountlessDB.performance, CountlessCharDB.session.performance = nil, nil
  ns.PerformanceLeavingWorld()
  ns.PerformanceEnteredWorld()
  at(40)
end

t.test("what the page shows as now is within the records, also standing still", function()
  stand()
  game.onTaxi, mem.combat = false, false
  clear()
  t.eq(allTime("fpsHigh"), nil, "a save without the table")
  CountlessDB.performance = { fpsHigh = 133, pingHigh = 24, pingLow = 21 }
  CountlessCharDB.session.performance = { fpsHigh = 133, pingHigh = 24, pingLow = 21 }
  net.fps, net.world = 142, 26
  t.eq(ns.FPS(), 142)
  t.eq((ns.Ping()), 26)
  for _, get in ipairs({ session, allTime }) do
    t.eq(get("fpsHigh"), 142, "shown, so counted")
    t.eq(get("pingHigh"), 26)
  end
  net.fps, net.world = 50, 18
  ns.FPS()
  ns.Ping()
  t.eq(session("fpsHigh"), 142)
  t.eq(allTime("pingLow"), 18)
  game.onTaxi = true
  sample(150)
  t.eq(session("fpsHigh"), 150, "also on a flight path, and without the window")
  game.onTaxi = false
end)

t.test("FPS keeps only a high: tabbing out saves no low", function()
  clear()
  for _, fps in ipairs({ 106.15, 55.80, 46.57, 27.92, 21.51 }) do -- check 172's readings
    sample(fps)
  end
  t.eq(session("fpsHigh"), 106.15)
  t.eq(allTime("fpsHigh"), 106.15)
  t.eq(session("fpsLow"), nil)
  t.eq(allTime("fpsLow"), nil)
  t.eq(ns.METRIC_BY_ID.fpsLow, nil, "no row")
  t.eq(ns.METRIC_BY_ID.fpsSessionLow, nil, "no row")
end)

t.test("a saved lowest FPS from before is left as it is", function()
  CountlessDB.performance = { fpsHigh = 106, fpsLow = 21.1, pingHigh = 80, pingLow = 20 }
  CountlessCharDB.session.performance = { fpsHigh = 20, fpsLow = 30, pingHigh = 33, pingLow = 60 }
  wow.fire("PLAYER_ENTERING_WORLD", false, true) -- /reload
  t.eq(allTime("fpsHigh"), 106)
  t.eq(allTime("fpsLow"), 21.1)
  t.eq(session("fpsHigh"), 20, "an old low never becomes the high")
  t.eq(session("fpsLow"), 30)
  t.eq(session("pingHigh"), 60, "ping still swaps back")
  t.eq(session("pingLow"), 33)
  t.eq(allTime("pingHigh"), 80)
  clear()
  CountlessDB.performance = { fpsHigh = 106, fpsLow = 21.1 }
  sample(5)
  t.eq(allTime("fpsLow"), 21.1, "not written either")
end)

t.test("ping counts from 40 s after a loading screen, FPS from 10 s", function()
  clear()
  wow.fire("PLAYER_ENTERING_WORLD", false, false)
  for _ = 1, 7 do
    sample(100, 900) -- 5 to 35 s after: the loading screen's number
  end
  t.eq(session("fpsHigh"), 100, "FPS counts")
  t.eq(session("pingHigh"), nil, "ping doesn't yet")
  sample(100, 40)
  t.eq(session("pingHigh"), 40)
  t.eq(allTime("pingHigh"), 40)
end)

t.test("nothing around loading screens, and ping 0 is not measured yet", function()
  clear()
  wow.fire("PLAYER_LEAVING_WORLD")
  sample(5, 900)
  t.eq(ns.FPS(), 5, "still shown")
  t.eq(session("fpsHigh"), nil, "during the loading screen")
  t.eq(session("pingHigh"), nil)
  wow.fire("PLAYER_ENTERING_WORLD", false, false)
  sample(5, 900) -- 5 s after
  t.eq(session("fpsHigh"), nil, "just after it")
  for _ = 1, 8 do
    sample(100, 40)
  end
  t.eq(session("pingHigh"), 40)
  t.eq(session("fpsHigh"), 100)
  sample(100, 0)
  t.eq(session("pingLow"), 40, "ping 0")
  t.eq((ns.Ping()), nil)
  net.world = 32
end)

t.test("/reload keeps the session, a login starts it over, all time survives both", function()
  clear()
  sample(100, 40)
  wow.fire("PLAYER_ENTERING_WORLD", false, true)
  t.eq(session("fpsHigh"), 100, "after /reload")
  wow.fire("PLAYER_ENTERING_WORLD", true, false)
  t.eq(session("fpsHigh"), nil, "after a login")
  t.eq(allTime("fpsHigh"), 100)
end)

local function count()
  C_Timer.RunPending() -- what was waiting from before
  local n = 0
  for _ = 1, 3 do
    at(5)
    n = #C_Timer.pending
    C_Timer.RunPending()
  end
  return n
end

t.test("one sampling chain, however often it is started", function()
  stand()
  local before = count()
  ns.StartPerformanceSampling()
  ns.StartPerformanceSampling()
  wow.fire("PLAYER_ENTERING_WORLD", false, false)
  t.eq(count(), before)
end)

-- The button and the page ----------------------------------------------------------------------

ns.ToggleWindow()
local parts = ns.GetWindowParts()
local button = ns.GetPerformanceButton()

local function click(b, which)
  b:GetScript("OnClick")(b, which or "LeftButton")
end
local function row(label)
  for _, line in ipairs(parts.lines) do
    if line:IsShown() and line.metric and line.label:GetText() == label then
      return line
    end
  end
end
local function shown()
  local n = 0
  for _, line in ipairs(parts.lines) do
    if line:IsShown() and line.metric then
      n = n + 1
    end
  end
  return n
end

t.test("the button shows what can be read", function()
  net.fps, net.world, mem.used = 144, 32, 6041.6
  at(60)
  ns.ReadMemory()
  ns.RefreshWindow()
  t.eq(button:IsShown(), true)
  t.eq(button:GetText(), "144 FPS · 32 ms · 5.9 MB")
  local secret = {}
  issecretvalue = function(v) return v == secret end
  net.fps, net.world = secret, secret
  ns.RefreshWindow()
  t.eq(button:GetText(), "5.9 MB")
  issecretvalue = nil
  net.fps, net.world = 144, 0
  ns.RefreshWindow()
  t.eq(button:GetText(), "144 FPS · 5.9 MB")
  net.world = 32
  wow.tooltip = {}
  button:GetScript("OnEnter")(button)
  local tip = table.concat(wow.tooltip, "\n")
  t.eq(tip:find("The whole game", 1, true) ~= nil, true)
  t.eq(tip:find("Countless itself", 1, true) ~= nil, true)
  t.eq(tip:find("Click for details", 1, true) ~= nil, true)
end)

t.test("a click opens the page, another goes back", function()
  clear()
  move()
  sample(100, 40)
  sample(100, 40)
  sample(100, 40)
  click(button)
  t.eq(shown(), 14, "fourteen rows")
  t.eq(row("FPS now").value:GetText(), "100")
  t.eq(row("Ping now, home").value:GetText(), "28 ms")
  t.eq(row("Highest world ping of all time").value:GetText(), "40 ms")
  t.eq(parts.summaryButton.selected:IsShown(), false)
  click(button)
  t.eq(parts.summary.frame:IsShown(), true, "the Dashboard")
end)

t.test("the page is the same whoever is picked; only the records open per character", function()
  CountlessDB.chars.alt = { name = "Alt Ernate", stats = { cpuPeak = 70, memoryPeak = 100 }, since = {} }
  click(button)
  local function values()
    local list = {}
    for _, line in ipairs(parts.lines) do
      if line:IsShown() and line.metric then
        list[#list + 1] = line.value:GetText()
      end
    end
    return table.concat(list, ";")
  end
  local before = values()
  t.eq(row("Highest CPU spike").toggle:IsShown(), true)
  t.eq(row("Most memory in use").toggle:IsShown(), true)
  t.eq(row("Memory in use").toggle:IsShown(), false)
  t.eq(row("Highest FPS of all time").toggle:IsShown(), false)
  click(row("Highest CPU spike"))
  t.eq(shown() > 15, true, "one row per character")
  click(row("Highest CPU spike"))
  click(parts.picker)
  for _, entry in ipairs(parts.menuButtons) do
    if entry.key == "alt" then
      click(entry)
    end
  end
  t.eq(values(), before)
  ns.compared = { char = { name = "Some One", stats = {}, game = {}, since = {} } }
  ns.ShowCompared()
  t.eq(button:IsShown(), true, "while inspecting")
  click(button)
  t.eq(values(), before)
  click(parts.removeButton) -- stop inspecting
  CountlessDB.chars.alt = nil
  ns.RefreshWindow()
end)

t.test("a Dashboard tile with an old ID shows the number and opens the page", function()
  CountlessDB.profiles.Default.summary = { "cpuPeak", "memoryNow", "fpsNow" }
  click(parts.summaryButton)
  local tile = parts.summary.tiles[1]
  t.eq(tile.label:GetText(), "Highest CPU spike")
  click(tile)
  t.eq(row("FPS now") ~= nil, true)
end)

t.test("a tile agrees with the page, whoever is picked, and names the record's holder", function()
  CountlessDB.chars.alt = { name = "Alt Ernate", stats = { cpuPeak = 700 }, since = {} }
  click(parts.picker)
  for _, entry in ipairs(parts.menuButtons) do
    if entry.key == ns.charKey then
      click(entry)
    end
  end
  click(parts.summaryButton)
  local tile = parts.summary.tiles[1]
  t.eq(tile.value:GetText(), "700.0 ms")
  wow.tooltip = {}
  tile:GetScript("OnEnter")(tile)
  local tip = table.concat(wow.tooltip, "\n")
  t.eq(tip:find("Character: Alt Ernate", 1, true) ~= nil, true, "the holder")
  t.eq(tip:find("Click to open the Performance page", 1, true) ~= nil, true)
  CountlessDB.chars.alt = nil
  ns.RefreshWindow()
end)

t.test("a saved Dashboard pick of a removed row leaves no tile", function()
  local saved = CountlessDB.profiles.Default.summary
  CountlessDB.profiles.Default.summary = { "fpsLow", "fpsNow" }
  click(parts.summaryButton)
  local tiles = parts.summary.tiles
  t.eq(tiles[1].label:GetText(), "FPS now", "the next pick moves up")
  t.eq(tiles[2].metric, nil, "the other slots are the usual empty ones")
  t.eq(tiles[2].label:GetText():find("Right-click any stat", 1, true) ~= nil, true)
  CountlessDB.profiles.Default.summary = saved
  ns.RefreshWindow()
end)

t.test("the memory among all addons is smaller on a tile, or it wouldn't fit", function()
  local saved = CountlessDB.profiles.Default.summary
  CountlessDB.profiles.Default.summary = { "memoryShare", "memoryNow" }
  click(parts.summaryButton)
  local tiles, used = parts.summary.tiles, {}
  for i = 1, 2 do
    tiles[i].valueFont, tiles[i].moneyFont = "big", "small"
    tiles[i].value.SetFontObject = function(_, font) used[i] = font end
  end
  ns.RefreshWindow()
  t.eq(used[1], "small", "Countless of all")
  t.eq(used[2], "big")
  CountlessDB.profiles.Default.summary = saved
  ns.RefreshWindow()
end)

t.test("hidden: no button, page or search match, and nothing is read", function()
  click(button) -- back to the Dashboard
  click(button)
  CountlessDB.profiles.Default.hideWow = true
  CountlessDB.profiles.Default.hideOwn = false
  ns.RefreshWindow()
  t.eq(shown(), 14, "the source boxes change nothing here")
  CountlessDB.profiles.Default.hideWow, CountlessDB.profiles.Default.hideOwn = false, true
  CountlessDB.profiles.Default.hideEmpty = true
  ns.RefreshWindow()
  t.eq(shown(), 14)
  CountlessDB.profiles.Default.hideOwn, CountlessDB.profiles.Default.hideEmpty = false, false
  local page = parts.settings
  page.hidePerformanceCheck:SetChecked(true)
  click(page.hidePerformanceCheck)
  t.eq(CountlessDB.profiles.Default.hidePerformance, true)
  t.eq(button:IsShown(), false)
  t.eq(parts.summary.frame:IsShown(), true, "the page goes back to the Dashboard")
  local records = CountlessDB.performance.pingHigh
  mem.updates = 0
  at(60)
  sample(1, 999)
  sample(1, 999)
  sample(1, 999)
  t.eq(CountlessDB.performance.pingHigh, records, "records pause")
  t.eq(ns.FPS(), nil)
  t.eq(ns.CPUAverage(), nil)
  ns.ReadCPU()
  ns.ReadMemory(true)
  wow.fire("PLAYER_LOGOUT")
  t.eq(mem.updates, 0, "memory is not read, also at logout")
  parts.searchBox:SetText("memory")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox, true)
  t.eq(row("Memory in use"), nil)
  ns.ClearSearch()
  local tile = parts.summary.tiles[1]
  ns.RefreshWindow()
  click(tile)
  t.eq(parts.summary.frame:IsShown(), true, "a hidden stat's tile doesn't open")
  page.hidePerformanceCheck:SetChecked(false)
  click(page.hidePerformanceCheck)
  t.eq(button:IsShown(), true)
  move()
  net.fps, net.world = 100, 999
  sample()
  sample()
  sample()
  t.eq(CountlessDB.performance.pingHigh, 999, "measuring again")
end)

t.done()
