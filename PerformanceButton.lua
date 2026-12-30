-- The button under the categories with FPS, ping and Countless's memory now. Its tooltip names
-- them; a click opens the Performance page (Window.lua).
local _, ns = ...

local WIDTH = 174 -- as wide as the category buttons
local TEXT_ROOM = WIDTH - 12

local button

local function Format(id, value)
  return ns.FormatStat(ns.METRIC_BY_ID[id], value)
end

local function ShowTooltip(self)
  local fps, ping, cpu, memory = ns.FPS(), ns.Ping(), ns.CPUAverage(), ns.MemoryInUse()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine("Performance", 1, 1, 1)
  GameTooltip:AddLine("The whole game", 1, 0.82, 0)
  if fps then
    GameTooltip:AddDoubleLine("Frames per second", Format("fpsNow", fps), 1, 1, 1, 1, 1, 1)
  end
  if ping then
    GameTooltip:AddDoubleLine("Ping, world", Format("pingWorld", ping), 1, 1, 1, 1, 1, 1)
  end
  GameTooltip:AddLine("Countless itself", 1, 0.82, 0)
  if cpu then
    GameTooltip:AddDoubleLine("CPU time per frame", Format("cpuAverage", cpu), 1, 1, 1, 1, 1, 1)
  end
  if memory then
    GameTooltip:AddDoubleLine("Memory in use", Format("memoryNow", memory), 1, 1, 1, 1, 1, 1)
  end
  GameTooltip:AddLine("Click for details", 0, 1, 0)
  GameTooltip:Show()
end

-- "144 FPS · 32 ms · 5.9 MB"; a value that can't be read is left out.
local function Label()
  local parts = {}
  local fps, ping, memory = ns.FPS(), ns.Ping(), ns.MemoryInUse()
  if fps then
    parts[#parts + 1] = Format("fpsNow", fps) .. " FPS"
  end
  if ping then
    parts[#parts + 1] = Format("pingWorld", ping)
  end
  if memory then
    parts[#parts + 1] = Format("memoryNow", memory)
  end
  return #parts > 0 and table.concat(parts, " · ") or "Performance"
end

-- Shows the current numbers, or hides the button (Settings). Window.lua calls this every second
-- while the window is open.
function ns.RefreshPerformanceButton()
  if not button then
    return
  end
  local hidden = ns.PerformanceHidden()
  button:SetShown(not hidden)
  if hidden then
    return
  end
  button:SetNormalFontObject("GameFontNormal")
  button:SetHighlightFontObject("GameFontHighlight")
  button:SetText(Label())
  local text = button:GetFontString()
  local width = text and text.GetStringWidth and text:GetStringWidth()
  if type(width) == "number" and width > TEXT_ROOM then
    button:SetNormalFontObject("GameFontNormalSmall")
    button:SetHighlightFontObject("GameFontHighlightSmall")
  end
  if GameTooltip:IsOwned(button) then
    ShowTooltip(button)
  end
end

function ns.CreatePerformanceButton(window, inset)
  button = ns.CreateButton(window, WIDTH, "Performance", ns.TogglePerformance)
  button:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", inset, inset)
  button:SetScript("OnEnter", ShowTooltip)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

-- For tests.
function ns.GetPerformanceButton()
  return button
end
