-- Countless's own CPU time and memory use (the "Countless itself" stats). CPU comes from the game's
-- addon profiler, which starts over at each login and /reload; memory from GetAddOnMemoryUsage.
local addonName, ns = ...

-- Enum.AddOnProfilerMetric (kit reference, AddOnProfiler). Times are in milliseconds.
local SESSION_AVERAGE, PEAK = 0, 4
-- UpdateAddOnMemoryUsage goes through every addon, so it isn't called more often than this.
local MEMORY_EVERY = 30

local memory, memoryReadAt -- KB, and GetTime() of the last read

local function Number(v)
  if ns.IsReadable(v) and type(v) == "number" then
    return v
  end
end

local function ProfilerMetric(metric)
  local profiler = C_AddOnProfiler
  if not (profiler and profiler.GetAddOnMetric) or (profiler.IsEnabled and profiler.IsEnabled() == false) then
    return nil
  end
  return Number(profiler.GetAddOnMetric(addonName, metric))
end

function ns.CPUAverage()
  return ProfilerMetric(SESSION_AVERAGE)
end

-- Saves this session's highest spike as the character's record, if it beats it.
function ns.ReadCPU()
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
