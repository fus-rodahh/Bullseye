-- Bullseye: yardage on the enemy itself. A colored number over enemy
-- nameplates (bigger on your target) and on the target frame portrait.
-- Everything here is optional and guarded: nameplates the client marks as
-- forbidden (some friendly plates in instances) are left alone.
local _, ns = ...
local P = {}
ns.Plates = P
local R = ns.Range

local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local UPDATE = 0.2
local active = {}   -- unit token -> holder frame
local holders = {}  -- nameplate frame -> holder frame
local scratch = {}

local function plateFor(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if not ok or not plate then return nil end
  if plate.IsForbidden then
    local okF, forbidden = pcall(plate.IsForbidden, plate)
    if not okF or forbidden then return nil end
  end
  return plate
end

local function holderFor(plate)
  local h = holders[plate]
  if h then return h end
  h = CreateFrame("Frame", nil, plate)
  h:SetSize(60, 20)
  h:SetPoint("BOTTOM", plate, "TOP", 0, -2)
  h:SetFrameStrata("HIGH")
  h.text = h:CreateFontString(nil, "OVERLAY")
  ns.Meter.setFont(h.text, FONT, 12, "OUTLINE")
  h.text:SetPoint("CENTER")
  holders[plate] = h
  return h
end

local function enabled()
  return ns.S and ns.S.enabled and ns.S.plates
end

function P.Add(unit)
  if not enabled() then return end
  local plate = plateFor(unit)
  if not plate then return end
  local h = holderFor(plate)
  h.unit = unit
  active[unit] = h
  P.UpdateOne(unit, h)
end

function P.Remove(unit)
  local h = active[unit]
  if h then h:Hide(); h.unit = nil end
  active[unit] = nil
end

function P.UpdateOne(unit, h)
  local s = ns.S
  if not UnitExists(unit) then h:Hide(); return end
  local isTarget = UnitIsUnit and ns.plain(UnitIsUnit(unit, "target")) or false
  local hostile = ns.plain(UnitCanAttack("player", unit))
  if not hostile and not isTarget then h:Hide(); return end
  if not isTarget and not s.platesAll then h:Hide(); return end
  local m = R.Measure(unit, scratch)
  if m.zone == "NONE" or m.dead or not m.min then h:Hide(); return end
  local size = isTarget and 17 or 12
  if h.size ~= size then
    ns.Meter.setFont(h.text, FONT, size, isTarget and "THICKOUTLINE" or "OUTLINE")
    h.size = size
  end
  h.text:SetText(m.text .. (isTarget and " yd" or ""))
  h.text:SetTextColor(R.ZoneColor(m))
  h:Show()
end

function P.UpdateAll()
  if not enabled() then
    for unit in pairs(active) do P.Remove(unit) end
    return
  end
  for unit, h in pairs(active) do
    ns.try("nameplate", P.UpdateOne, unit, h)
  end
end

-- Rescan the plates already on screen (after a settings change or /reload)
function P.Rescan()
  for unit in pairs(active) do P.Remove(unit) end
  if not enabled() then return end
  for i = 1, 40 do
    local unit = "nameplate" .. i
    if UnitExists(unit) then ns.try("nameplate", P.Add, unit) end
  end
end

ns:On("NAME_PLATE_UNIT_ADDED", function(_, unit) P.Add(unit) end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(_, unit) P.Remove(unit) end)
ns:On("PLAYER_TARGET_CHANGED", function() P.UpdateAll() end)
ns:On("PLAYER_ENTERING_WORLD", function() ns.try("nameplates", P.Rescan) end)

-- Target frame portrait --------------------------------------------------
local portrait
local function findPortrait()
  local tf = _G.TargetFrame
  if not tf then return nil end
  local c = tf.TargetFrameContainer
  return (c and c.Portrait) or _G.TargetFramePortrait or tf.portrait or tf
end

function P.UpdatePortrait(m)
  local s = ns.S
  if not portrait then
    local anchor = findPortrait()
    if not anchor then return end
    portrait = CreateFrame("Frame", "BullseyePortrait", UIParent)
    portrait:SetSize(64, 24)
    portrait:SetFrameStrata("HIGH")
    portrait:SetPoint("CENTER", anchor, "BOTTOM", 0, 10)
    portrait.text = portrait:CreateFontString(nil, "OVERLAY")
    ns.Meter.setFont(portrait.text, FONT, 16, "THICKOUTLINE")
    portrait.text:SetPoint("CENTER")
    P.portrait = portrait
  end
  local tf = _G.TargetFrame
  local visible = tf and tf.IsVisible and tf:IsVisible()
  if not (s.enabled and s.portrait and visible and m and m.min and m.zone ~= "NONE" and not m.dead) then
    portrait:Hide()
    return
  end
  portrait.text:SetText(m.text)
  portrait.text:SetTextColor(R.ZoneColor(m))
  portrait:Show()
end

-- driven by the meter's ticker
local acc = 0
function P.Tick(dt)
  acc = acc + dt
  if acc < UPDATE then return end
  acc = 0
  P.UpdateAll()
end
