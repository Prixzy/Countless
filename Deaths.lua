-- Where and when the character died: the place name, and the log of the last deaths. Pure logic
-- apart from saving to ns.char; Tracker.lua calls it on PLAYER_DEAD.
--
-- char.deathLog = { { time, level, zone, subzone, instance, cause }, ... } oldest first, at most
-- ns.DEATH_LOG_MAX. cause: a key from Dangers.lua, absent in deaths saved before it existed.
local _, ns = ...

ns.DEATH_LOG_MAX = 20

-- The place name ("Places visited", deaths): "Subzone, Zone", or the zone alone when there is no
-- subzone (or it is the zone's name).
-- nil if the zone can't be read.
function ns.PlaceName(zone, subzone)
  if not (ns.IsReadable(zone) and type(zone) == "string" and zone ~= "") then
    return nil
  end
  if ns.IsReadable(subzone) and type(subzone) == "string" and subzone ~= "" and subzone ~= zone then
    return subzone .. ", " .. zone
  end
  return zone
end

-- Saves a death in this character's log, dropping the oldest beyond the limit.
-- zone, subzone: names or nil (unreadable); level: number or nil.
function ns.RecordDeath(time, level, zone, subzone, instance, cause)
  local char = ns.char
  if not char then
    return
  end
  local log = char.deathLog
  if type(log) ~= "table" then
    log = {}
    char.deathLog = log
  end
  log[#log + 1] = {
    time = time,
    level = level,
    zone = ns.IsReadable(zone) and zone ~= "" and zone or nil,
    subzone = ns.IsReadable(subzone) and subzone ~= "" and subzone or nil,
    instance = instance and true or nil,
    cause = cause,
  }
  while #log > ns.DEATH_LOG_MAX do
    table.remove(log, 1)
  end
end

-- Hall of the fallen: CountlessDB.fallen[guid] = { name, class, level, zone, subzone, cause,
-- played, time, selfFound }. Kept outside the characters, so it survives the Remove button and a
-- dead character moving to another ruleset. A guid already there isn't changed.
function ns.RecordFallen(guid, entry)
  if guid and type(CountlessDB.fallen) == "table" and not CountlessDB.fallen[guid] then
    CountlessDB.fallen[guid] = entry
  end
end

-- The fallen, newest first.
function ns.GetFallen()
  local list = {}
  for guid, entry in pairs(CountlessDB.fallen or {}) do
    if type(entry) == "table" and type(entry.time) == "number" then
      list[#list + 1] = { guid = guid, entry = entry }
    end
  end
  table.sort(list, function(a, b)
    if a.entry.time ~= b.entry.time then
      return a.entry.time > b.entry.time
    end
    return a.guid < b.guid
  end)
  return list
end

-- The Hall's rows: who, where and how, then how long they lived and when.
function ns.FallenRows()
  local rows = {}
  for i, fallen in ipairs(ns.GetFallen()) do
    local e = fallen.entry
    local value = ns.FormatDay(e.time)
    local tooltip = { { "Died", ns.FormatDate(e.time) }, { "Cause", ns.CauseName(e.cause) } }
    if e.played then
      value = ns.FormatDuration(e.played) .. " played, " .. value
    end
    if e.selfFound then
      tooltip[#tooltip + 1] = { "Self-Found", "yes" }
    end
    rows[i] = {
      label = ns.ClassColored(e.name or "?", e.class) .. ": " .. ns.DescribeDeath(e),
      value = value,
      tooltip = tooltip,
    }
  end
  return rows
end

local function Newer(a, b)
  if a.time ~= b.time then
    return a.time > b.time
  end
  return (a.key or "") < (b.key or "")
end

-- The last deaths, newest first, at most ns.DEATH_LOG_MAX. charKey: one character; nil: all
-- characters merged by time, each death with `name` (the character's) added. Built when called.
-- The compared player (ns.COMPARED_KEY) has none. Returns an empty list if there are none.
function ns.GetDeathLog(charKey)
  local list = {}
  local function Collect(key, char)
    for _, death in ipairs(type(char.deathLog) == "table" and char.deathLog or {}) do
      if type(death) == "table" and type(death.time) == "number" then
        list[#list + 1] = { time = death.time, level = death.level, zone = death.zone, subzone = death.subzone,
          instance = death.instance, cause = death.cause, name = char.name, key = key }
      end
    end
  end
  if charKey then
    local char = CountlessDB.chars[charKey]
    if char then
      Collect(charKey, char)
    end
  else
    for key, char in pairs(CountlessDB.chars) do
      Collect(key, char)
    end
  end
  table.sort(list, Newer)
  for i = ns.DEATH_LOG_MAX + 1, #list do
    list[i] = nil
  end
  return list
end

-- One death as a row's text: "Level 23, Lakeshire, Redridge Mountains" (the parts known).
-- withName: put the character's name first, for the all-characters view.
function ns.DescribeDeath(death, withName)
  local parts = {}
  if death.level then
    parts[#parts + 1] = "level " .. death.level
  end
  local place = ns.PlaceName(death.zone, death.subzone)
  if place then
    parts[#parts + 1] = place
  end
  local text = #parts > 0 and table.concat(parts, ", ") or "Unknown place"
  text = text:sub(1, 1):upper() .. text:sub(2)
  if death.cause and death.cause ~= "unknown" then
    text = text .. ", " .. ns.CauseName(death.cause):lower()
  end
  if withName and death.name then
    text = death.name .. ": " .. text
  end
  return text
end
