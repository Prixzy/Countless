-- The Performance page's numbers: the game's FPS and ping, with their highs and lows, and Countless's
-- own CPU time and memory use. CPU comes from the game's addon profiler, which starts over at each
-- login and /reload; memory from GetAddOnMemoryUsage. All of it stops while "Hide performance" is
-- ticked (Settings): nothing is read and every record pauses.
local addonName, ns = ...

-- Enum.AddOnProfilerMetric (kit reference, AddOnProfiler). Times are in milliseconds.
local SESSION_AVERAGE, PEAK = 0, 4
-- UpdateAddOnMemoryUsage goes through every addon, so it isn't called more often than this.
local MEMORY_EVERY = 30
-- Highs and lows: how often FPS and ping are measured, and how long after a loading screen each
-- counts again. The game works ping out only now and then (about every 30 s in other clients), so
-- a number from the loading screen stays that long.
local SAMPLE_EVERY, FPS_SETTLE, PING_SETTLE = 5, 10, 40 -- seconds

local memory, memoryReadAt -- KB, and GetTime() of the last read
local sampling -- whether the sampling chain is pending
local fpsFrom, pingFrom = 0, 0 -- no readings before these GetTime()s: a loading screen
local lastFPS, lastPing -- the previous reading, or nil if it was skipped

local function Number(v)
  if ns.IsReadable(v) and type(v) == "number" then
    return v
  end
end

function ns.PerformanceHidden()
  return ns.Profile().hidePerformance and true or false
end

-- Frames per second now, or nil.
function ns.FPS()
  if ns.PerformanceHidden() or not GetFramerate then
    return nil
  end
  local fps = Number(GetFramerate())
  if fps and fps > 0 then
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
  return world and world > 0 and world or nil, home and home > 0 and home or nil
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

-- Reads the memory in use, at most every MEMORY_EVERY seconds unless forced, and never in combat:
-- the last value stays. Saves the most seen as the character's record.
function ns.ReadMemory(force)
  if ns.PerformanceHidden() then
    memory, memoryReadAt = nil, nil -- not shown again until read anew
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
  if memory then
    ns.SetMax("memoryPeak", memory)
  end
end

-- Highs and lows ------------------------------------------------------------------------------

-- Keeps the lower of two readings in a row as a high and the higher of them as a low, so that
-- one hiccup doesn't set an FPS record. Ping readings mostly repeat the game's last number, so
-- this filters little there.
local function Keep(records, kind, first, second)
  local high, low = kind .. "High", kind .. "Low"
  local lower, higher = math.min(first, second), math.max(first, second)
  if not records[high] or lower > records[high] then
    records[high] = lower
  end
  if not records[low] or higher < records[low] then
    records[low] = higher
  end
end

local function Record(kind, previous, value)
  if not (previous and value) then
    return
  end
  -- This character's session (Tracker.lua clears it at login), and this computer's all time.
  local session = CountlessCharDB.session
  session.performance = session.performance or {}
  CountlessDB.performance = CountlessDB.performance or {}
  Keep(session.performance, kind, previous, value)
  Keep(CountlessDB.performance, kind, previous, value)
end

-- FPS counts only while the player moves or fights: the game limits it in the background, and
-- nothing says that the player tabbed out. Not on a flight path, where nobody has to be there.
local function Playing()
  if UnitOnTaxi and UnitOnTaxi("player") then
    return false
  end
  return ns.IsMoving() or (InCombatLockdown and InCombatLockdown()) and true or false
end

local function Sample()
  if ns.PerformanceHidden() then
    sampling, lastFPS, lastPing = false, nil, nil
    return
  end
  local fps, ping
  local now = GetTime()
  if now >= fpsFrom then
    fps = Playing() and ns.FPS() or nil
  end
  if now >= pingFrom then
    ping = ns.Ping()
  end
  Record("fps", lastFPS, fps)
  Record("ping", lastPing, ping)
  lastFPS, lastPing = fps, ping
  C_Timer.After(SAMPLE_EVERY, Sample)
end

-- Starts measuring, unless it already is or the player hid it.
function ns.StartPerformanceSampling()
  if not sampling and not ns.PerformanceHidden() then
    sampling = true
    C_Timer.After(SAMPLE_EVERY, Sample)
  end
end

function ns.PerformanceLeavingWorld()
  fpsFrom, pingFrom, lastFPS, lastPing = math.huge, math.huge, nil, nil
end

function ns.PerformanceEnteredWorld()
  fpsFrom, pingFrom = GetTime() + FPS_SETTLE, GetTime() + PING_SETTLE
  ns.StartPerformanceSampling()
end

-- A high or low ("fpsHigh", "pingLow", ...) of this session, or of all time.
function ns.PerformanceRecord(key, allTime)
  local records
  if allTime then
    records = CountlessDB.performance
  else
    records = CountlessCharDB.session and CountlessCharDB.session.performance
  end
  return records and records[key]
end
