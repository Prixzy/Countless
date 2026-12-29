-- Profiles: named sets of settings (Database.lua). Each character uses one, several can share
-- one, and the logged-in character's always applies, whoever the window shows. No frames.
local _, ns = ...

local MAX_LETTERS = 40
ns.PROFILE_MAX_LETTERS = MAX_LETTERS

-- The name of the logged-in character's profile ("Default" before login, or if theirs is gone).
function ns.ProfileName()
  local name = ns.char and ns.char.profile
  if name and CountlessDB.profiles[name] then
    return name
  end
  return ns.DEFAULT_PROFILE
end

-- The settings in use. Read and write them through this, never keep the table.
function ns.Profile()
  return CountlessDB.profiles[ns.ProfileName()]
end

local function CharName(key)
  local char = CountlessDB.chars[key]
  return char and char.name or tostring(key)
end

-- Every profile, "Default" first and then by name, each as { name = , chars = { keys } }: the
-- logged-in character first, then the others by name.
function ns.ProfileList()
  local list, byName = {}, {}
  for name in pairs(CountlessDB.profiles) do
    byName[name] = { name = name, chars = {} }
    list[#list + 1] = byName[name]
  end
  table.sort(list, function(a, b)
    if (a.name == ns.DEFAULT_PROFILE) ~= (b.name == ns.DEFAULT_PROFILE) then
      return a.name == ns.DEFAULT_PROFILE
    end
    return a.name:lower() < b.name:lower()
  end)
  for key, char in pairs(CountlessDB.chars) do
    local profile = byName[char.profile] or byName[ns.DEFAULT_PROFILE]
    profile.chars[#profile.chars + 1] = key
  end
  for _, profile in ipairs(list) do
    table.sort(profile.chars, function(a, b)
      if (a == ns.charKey) ~= (b == ns.charKey) then
        return a == ns.charKey
      end
      return CharName(a) < CharName(b)
    end)
  end
  return list
end

-- Puts the logged-in character on a profile. Returns false if there's no such profile.
function ns.UseProfile(name)
  if not (ns.char and CountlessDB.profiles[name]) then
    return false
  end
  ns.char.profile = name ~= ns.DEFAULT_PROFILE and name or nil
  return true
end

-- A copy that shares no table with the original.
local function Copy(value)
  if type(value) ~= "table" then
    return value
  end
  local copy = {}
  for k, v in pairs(value) do
    copy[k] = Copy(v)
  end
  return copy
end

-- Makes a copy of the profile in use under a new name, and switches to it. Returns true, or
-- false and why: "empty", "long" or "taken" (in any case).
function ns.CreateProfile(name)
  name = strtrim(name or "")
  if name == "" then
    return false, "empty"
  end
  -- Letters, not bytes: UTF-8 continuation bytes don't count.
  local _, letters = name:gsub("[^\128-\191]", "")
  if letters > MAX_LETTERS then
    return false, "long"
  end
  for other in pairs(CountlessDB.profiles) do
    if other:lower() == name:lower() then
      return false, "taken"
    end
  end
  if not ns.char then
    return false
  end
  CountlessDB.profiles[name] = Copy(ns.Profile())
  return ns.UseProfile(name)
end

-- Removes a profile ("Default" stays); its characters go back to Default. Returns true if removed.
function ns.DeleteProfile(name)
  if name == ns.DEFAULT_PROFILE or not CountlessDB.profiles[name] then
    return false
  end
  CountlessDB.profiles[name] = nil
  for _, char in pairs(CountlessDB.chars) do
    if char.profile == name then
      char.profile = nil
    end
  end
  return true
end
