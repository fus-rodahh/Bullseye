-- Bullseye: dead zone alarm, sounds and the after-fight report.
local _, ns = ...
local A = {}
ns.Alerts = A
local R = ns.Range

local SOUND = {
  dead = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959,
  back = (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856,
  pet = (SOUNDKIT and SOUNDKIT.UI_PET_BATTLES_TRAP_READY) or 8960,
}

local function play(id)
  if not ns.S.sounds or not id then return end
  pcall(PlaySound, id, "SFX")
end

-- Screen edge pulse -------------------------------------------------------
local edge
local function makeEdge()
  edge = CreateFrame("Frame", "BullseyeEdge", UIParent)
  edge:SetAllPoints(UIParent)
  edge:SetFrameStrata("BACKGROUND")
  edge:EnableMouse(false)
  local depth = 110
  local function side(p1, p2, w, h, orient, flip)
    local t = edge:CreateTexture(nil, "BACKGROUND")
    t:SetTexture("Interface\\Buttons\\WHITE8x8")
    t:SetPoint(p1); t:SetPoint(p2)
    if w then t:SetWidth(w) else t:SetHeight(h) end
    local a, b = CreateColor and CreateColor(1, 0.05, 0.02, 0.85), CreateColor and CreateColor(1, 0.05, 0.02, 0)
    if a and t.SetGradient then
      if flip then pcall(t.SetGradient, t, orient, b, a) else pcall(t.SetGradient, t, orient, a, b) end
    else
      t:SetVertexColor(1, 0.05, 0.02, 0.4)
    end
  end
  side("TOPLEFT", "BOTTOMLEFT", depth, nil, "HORIZONTAL", false)
  side("TOPRIGHT", "BOTTOMRIGHT", depth, nil, "HORIZONTAL", true)
  side("TOPLEFT", "TOPRIGHT", nil, depth, "VERTICAL", true)
  side("BOTTOMLEFT", "BOTTOMRIGHT", nil, depth, "VERTICAL", false)
  edge.t = 0
  edge:SetScript("OnUpdate", function(self, el)
    self.t = self.t + el
    self:SetAlpha(0.35 + 0.45 * (0.5 + 0.5 * math.sin(self.t * 9)))
  end)
  edge:Hide()
end

-- Fight tracking ----------------------------------------------------------
local fight
local last = { zone = nil, at = 0 }
local lastDeadSound = 0

ns:On("PLAYER_REGEN_DISABLED", function()
  fight = { start = GetTime(), time = {}, slips = 0, far = 0, tracked = 0 }
end)

ns:On("PLAYER_REGEN_ENABLED", function()
  if edge then edge:Hide() end
  local fi = fight
  fight = nil
  if not fi or not R.hunterMode or not ns.S.fightReport then return end
  local total = fi.tracked
  if total < 8 then return end
  local good = (fi.time.SWEET or 0) + (fi.time.CLOSE or 0) + (fi.time.EDGE or 0)
  local pct = math.floor(good / total * 100 + 0.5)
  local st = ns.stats
  st.fights = (st.fights or 0) + 1
  st.totalPct = (st.totalPct or 0) + pct
  local record = pct > (st.best or 0)
  if record then st.best = pct end
  local r, g, b = R.Color(pct >= 85 and 1 or (pct >= 60 and 0.5 or 0))
  local hex = string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
  local idle = ns.Coach and ns.Coach.TakeIdle() or 0
  local idleText = idle >= 1 and string.format(", %ds in range but not shooting", math.floor(idle + 0.5)) or ""
  ns.Print(string.format("%s%d%%|r of the fight in shooting range, %d dead zone slip%s, %d out of range%s.%s",
    hex, pct, fi.slips, fi.slips == 1 and "" or "s", fi.far, idleText, record and " |cffffd100New personal best!|r" or ""))
end)

function A.PrintStats()
  local st = ns.stats
  if (st.fights or 0) == 0 then return ns.Print("no fights tracked yet. Fight something with a target selected.") end
  ns.Print(string.format("%d fights tracked. Best: %d%% in shooting range. Average: %d%%.",
    st.fights, st.best or 0, math.floor((st.totalPct or 0) / st.fights + 0.5)))
end

function A.PetFar()
  play(SOUND.pet)
end

-- Called by the meter every tick with the latest measurement (or nil).
function A.Update(m, inCombat)
  if not edge then makeEdge() end
  local zone = m and m.zone or nil
  local testing = ns.Meter.IsTesting and ns.Meter.IsTesting()
  local hunt = R.hunterMode and m and m.hostile
  local now = GetTime()

  local alarm = hunt and ns.S.deadZoneAlarm and zone == "DEAD" and (inCombat or testing)
  if alarm then
    if not edge:IsShown() then edge.t = 0; edge:Show() end
  elseif edge:IsShown() then
    edge:Hide()
  end

  if hunt and zone ~= last.zone then
    if zone == "DEAD" and (inCombat or testing) and now - lastDeadSound > 4 then
      play(SOUND.dead); lastDeadSound = now
    elseif (zone == "SWEET" or zone == "CLOSE" or zone == "EDGE") and (last.zone == "DEAD" or last.zone == "FAR" or last.zone == "MELEE") and (inCombat or testing) then
      play(SOUND.back)
    end
    if fight then
      if zone == "DEAD" then fight.slips = fight.slips + 1 end
      if zone == "FAR" then fight.far = fight.far + 1 end
    end
  end

  if fight and hunt and inCombat and last.zone and last.at > 0 then
    local dt = now - last.at
    if dt > 0 and dt < 1 then
      fight.time[last.zone] = (fight.time[last.zone] or 0) + dt
      fight.tracked = fight.tracked + dt
    end
  end
  last.zone = hunt and zone or nil
  last.at = now
end
