-- What's coming, and where to send feedback: data and pure logic for the Hardcore teaser and the
-- "Coming next" and "Feedback" pages. No frames here (see Window.lua).
local _, ns = ...

-- Hardcore goes live on Forever on 2027-02-04 at 23:00 UTC.
ns.HARDCORE_LAUNCH = 1801782000

local DAY = 86400
local TEASER_AFTER_LAUNCH = 7 * DAY -- "Hardcore is here" shows this long after launch
local TEASER_TAIL = " Countless will be counting your close calls."

-- True if any saved character plays on the Hardcore ruleset.
function ns.HasHardcoreCharacter()
  for _, char in pairs(CountlessDB and CountlessDB.chars or {}) do
    if char.ruleset == "Hardcore" then
      return true
    end
  end
  return false
end

-- Whether the Hardcore page has something to show for whoever is shown (charKey nil: all
-- characters): a Hardcore character, or a dead one in the Hall of the fallen.
function ns.HardcoreAvailable(charKey, inspecting)
  if inspecting then
    return false
  end
  local fallen = CountlessDB.fallen or {}
  if charKey then
    local char = CountlessDB.chars[charKey]
    return (char and char.ruleset == "Hardcore" or fallen[charKey] ~= nil) and true or false
  end
  return ns.HasHardcoreCharacter() or next(fallen) ~= nil
end

-- The teaser line for the summary page, or nil when there's nothing to say.
-- now: server time (seconds); hasHardcore: whether a Hardcore character exists.
function ns.HardcoreTeaser(now, hasHardcore)
  local left = ns.HARDCORE_LAUNCH - now
  if left > DAY then
    -- Counted in dates (UTC), so on December 22 it's 44 days to February 4 at any hour.
    local days = math.floor(ns.HARDCORE_LAUNCH / DAY) - math.floor(now / DAY)
    return "Hardcore arrives " .. (days > 1 and "in " .. days .. " days." or "tomorrow.") .. TEASER_TAIL
  elseif left > 0 then
    return "Hardcore arrives within a day." .. TEASER_TAIL
  elseif left > -TEASER_AFTER_LAUNCH and not hasHardcore then
    return "Hardcore is here."
  end
  return nil
end

-- Plain words, no dates, no promises. Drop what a release builds (docs/release-workflow.md).
ns.COMING = {
  {
    title = "Travel and time",
    items = {
      "Your most flown routes and most visited flight masters",
      "Boat, zeppelin and tram trips",
      "How far you've travelled while dead",
      "Time spent in each dungeon",
      "A calendar of when you play",
    },
  },
  {
    title = "Combat and loot",
    items = {
      "Your odds of winning while a loot roll is open",
      "Rolls where you were highest but didn't get the item",
      "Mobs left with loot",
      "Which monster or player killed you",
      "PvP fights and player kills by area, such as Gadgetzan",
      "Duels to the Death, fought and won",
      "T-bags",
    },
  },
  {
    title = "Comparing",
    items = {
      "Stats per hour played, to compare characters fairly",
      "Comparing Countless stats with other Countless players",
      "A guild page: leaderboard and comparing with guild members",
    },
  },
  {
    title = "Window and chat",
    items = {
      "Your own stats, made from two others",
      "Drag Dashboard tiles to reorder them",
      "Choose what an expanded stat shows: your characters or its breakdown",
      "A chat message when someone you play with has a newer version",
    },
  },
}

-- Places to send feedback. An entry without a url isn't shown.
ns.FEEDBACK = {
  { label = "GitHub (bugs and stat requests)", url = "https://github.com/Prixzy/Countless/issues" },
  { label = "CurseForge (comments)", url = "https://www.curseforge.com/wow/addons/countless" },
}

-- The feedback entries that have an address, in order.
function ns.FeedbackLinks()
  local links = {}
  for _, entry in ipairs(ns.FEEDBACK) do
    if entry.url then
      links[#links + 1] = entry
    end
  end
  return links
end

-- The tooltip of the greyed Hardcore category button, in order.
function ns.HardcoreTooltipLines(now)
  local lines = { "Hardcore" }
  if now < ns.HARDCORE_LAUNCH then
    lines[#lines + 1] = "Coming with Hardcore on February 4"
  end
  lines[#lines + 1] = "Play a Hardcore character to fill this in."
  return lines
end

-- The current server time, in seconds.
function ns.ServerNow()
  return GetServerTime and GetServerTime() or time()
end
