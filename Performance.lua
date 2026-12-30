-- The Performance page's numbers: the game's FPS with its highs, ping with its highs and lows, and
-- Countless's own CPU time and memory use. CPU comes from the game's addon profiler, which starts over at each
-- login and /reload; memory from GetAddOnMemoryUsage. All of it stops while "Hide performance" is
-- ticked (Settings): nothing is read and every record pauses.
local addonName, ns = ...

-- Enum.AddOnProfilerMetric (kit reference, AddOnProfiler). Times are in milliseconds.
local SESSION_AVERAGE, PEAK = 0, 4
-- UpdateAddOnMemoryUsage goes through every addon, so it isn't called more often than this.
local MEMORY_EVERY = 30
-- Records: how often FPS and ping are measured, and how long after a loading screen each
-- counts again. The game works ping out only now and then (about every 30 s in other clients), so
-- a number from the loading screen stays that long.
local SAMPLE_EVERY, FPS_SETTLE, PING_SETTLE = 5, 10, 40 -- seconds

local memory, memoryReadAt -- KB, and GetTime() of the last read
local allMemory -- KB of all addons together, from the same read
local sampling -- whether the sampling chain is pending
-- No records before these GetTime()s: a loading screen.
local fpsFrom, pingFrom = math.huge, math.huge

local function Number(v)
  if ns.IsReadable(v) and type(v) == "number" then
    return v
  end
end

function ns.PerformanceHidden()
  return ns.Profile().hidePerformance and true or false
end

-- Highs and lows ------------------------------------------------------------------------------

-- Every reading that is shown is also counted, so "now" is never above the highest, and ping is
-- never below its lowest. FPS has no lowest: the game limits it while tabbed out and no addon can
-- ask whether it is, so a low couldn't be trusted. Saves from before may still hold an fpsLow,
-- which is neither read nor written (a later lowest FPS must use another key).
local function Keep(records, kind, value)
  local high, low = kind .. "High", kind .. "Low"
  if not records[high] or value > records[high] then
    records[high] = value
  end
  if kind == "ping" and (not records[low] or value < records[low]) then
    records[low] = value
  end
end

local function Record(kind, value)
  -- This character's session (Tracker.lua clears it at login), and this computer's all time.
  local session = CountlessCharDB.session
  session.performance = session.performance or {}
  CountlessDB.performance = CountlessDB.performance or {}
  Keep(session.performance, kind, value)
  Keep(CountlessDB.performance, kind, value)
end

-- Frames per second now, or nil.
function ns.FPS()
  if ns.PerformanceHidden() or not GetFramerate then
    return nil
  end
  local fps = Number(GetFramerate())
  if fps and fps > 0 then
    if GetTime() >= fpsFrom then
      Record("fps", fps)
    end
    return fps
  end
end

-- The latency in ms to the world server and to the home server, each nil if unreadable or not
-- measured yet (0).
function ns.Ping()
  if ns.PerformanceHidden() or not GetNetStats then
    return nil
  end
  local _, _, home, world = GetNetStats()
  home, world = Number(home), Number(world)
  world = world and world > 0 and world or nil
  if world and GetTime() >= pingFrom then
    Record("ping", world)
  end
  return world, home and home > 0 and home or nil
end

local function ProfilerMetric(metric)
  local profiler = C_AddOnProfiler
  if not (profiler and profiler.GetAddOnMetric) or (profiler.IsEnabled and profiler.IsEnabled() == false) then
    return nil
  end
  return Number(profiler.GetAddOnMetric(addonName, metric))
end

function ns.CPUAverage()
  if ns.PerformanceHidden() then
    return nil
  end
  return ProfilerMetric(SESSION_AVERAGE)
end

-- Saves this session's highest spike as the character's record, if it beats it.
function ns.ReadCPU()
  if ns.PerformanceHidden() then
    return
  end
  local peak = ProfilerMetric(PEAK)
  if peak then
    ns.SetMax("cpuPeak", peak)
  end
end

-- The memory in use as last read (ns.ReadMemory), or nil.
function ns.MemoryInUse()
  return memory
end

-- All addons' memory together as last read (ns.ReadMemory), or nil.
function ns.MemoryOfAllAddons()
  return allMemory
end

-- Adds up every addon's memory, as the game's own performance box does. nil if one can't be read.
local function AllAddons()
  if not (C_AddOns and C_AddOns.GetNumAddOns) then
    return nil
  end
  local total = 0
  for i = 1, C_AddOns.GetNumAddOns() do
    local used = Number(GetAddOnMemoryUsage(i))
    if not used then
      return nil
    end
    total = total + used
  end
  return total
end

-- Reads the memory in use, at most every MEMORY_EVERY seconds unless forced, and never in combat:
-- the last value stays. Saves the most seen as the character's record.
function ns.ReadMemory(force)
  if ns.PerformanceHidden() then
    memory, memoryReadAt, allMemory = nil, nil, nil -- not shown again until read anew
    return
  end
  if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) or (InCombatLockdown and InCombatLockdown()) then
    return
  end
  local now = GetTime()
  if not force and memoryReadAt and now - memoryReadAt < MEMORY_EVERY then
    return
  end
  memoryReadAt = now
  UpdateAddOnMemoryUsage()
  memory = Number(GetAddOnMemoryUsage(addonName))
  allMemory = AllAddons()
  if memory then
    ns.SetMax("memoryPeak", memory)
  end
end

-- Reads both, which counts them, with the window closed too.
local function Sample()
  if ns.PerformanceHidden() then
    sampling = false
    return
  end
  ns.FPS()
  ns.Ping()
  C_Timer.After(SAMPLE_EVERY, Sample)
end

-- Starts measuring, unless it already is or the player hid it.
function ns.StartPerformanceSampling()
  if not sampling and not ns.PerformanceHidden() then
    sampling = true
    C_Timer.After(SAMPLE_EVERY, Sample)
  end
end

-- Ping records saved by an earlier rule could have a high below its low. Both numbers were read,
-- so they only trade places.
local function Repair(records)
  if records and records.pingHigh and records.pingLow and records.pingHigh < records.pingLow then
    records.pingHigh, records.pingLow = records.pingLow, records.pingHigh
  end
end

function ns.PerformanceLeavingWorld()
  fpsFrom, pingFrom = math.huge, math.huge
end

function ns.PerformanceEnteredWorld()
  Repair(CountlessDB.performance)
  Repair(CountlessCharDB.session and CountlessCharDB.session.performance)
  fpsFrom, pingFrom = GetTime() + FPS_SETTLE, GetTime() + PING_SETTLE
  ns.StartPerformanceSampling()
end

-- A record ("fpsHigh", "pingLow", ...) of this session, or of all time.
function ns.PerformanceRecord(key, allTime)
  local records
  if allTime then
    records = CountlessDB.performance
  else
    records = CountlessCharDB.session and CountlessCharDB.session.performance
  end
  return records and records[key]
end
