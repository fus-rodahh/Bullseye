-- Bullseye: shot coach. An Auto Shot timer under the meter that tells you
-- when you may move and when to stand still, and a loud "NOT SHOOTING" when
-- your target is in range but Auto Shot has stopped (after a Tab, a moved
-- step during the aim, or a silent Forever stop).
--
-- Forever's client (measured): PLAYER_SWING(duration, swingType) fires for
-- every auto attack, swingType 2 = ranged; your own casts stay readable in
-- combat. Auto Shot needs about half a second of standing still before it
-- fires, which is the yellow end of the bar.
local _, ns = ...
local C = {}
ns.Coach = C
local R = ns.Range

local WHITE = "Interface\\Buttons\\WHITE8x8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local RANGED = 2
local AIM = 0.5          -- seconds of standing still before the shot
local IDLE_GRACE = 0.8   -- in range and silent this long before we shout

C.shotAt, C.shotDur = nil, nil   -- last ranged swing and its length
C.autoOn = nil                   -- Auto Shot toggled on (from events), nil = unknown
C.idleSince = nil
C.idleTotal = 0
local bar, alerted

local function now() return GetTime() end

local function moving()
  if IsPlayerMoving then
    local ok, v = pcall(IsPlayerMoving)
    v = ok and ns.plain(v)
    if v ~= nil then return v and true or false end
  end
  if GetUnitSpeed then
    local ok, v = pcall(GetUnitSpeed, "player")
    v = ok and ns.plain(v)
    if type(v) == "number" then return v > 0 end
  end
  return false
end
C.Moving = moving

ns:On("PLAYER_SWING", function(_, duration, kind)
  duration, kind = ns.plain(duration), ns.plain(kind)
  if kind == RANGED and type(duration) == "number" and duration > 0 then
    C.shotAt, C.shotDur = now(), duration
    C.autoOn = true
    C.idleSince = nil
    alerted = nil
  end
end)
ns:On("START_AUTOREPEAT_SPELL", function() C.autoOn = true end)
ns:On("STOP_AUTOREPEAT_SPELL", function() C.autoOn = false end)
ns:On("PLAYER_REGEN_ENABLED", function() C.idleSince = nil; alerted = nil end)
ns:On("PLAYER_TARGET_CHANGED", function() C.idleSince = nil; alerted = nil end)

-- Is Auto Shot firing right now? true / false / nil (can't tell)
function C.Firing()
  local t = now()
  if C.shotAt and C.shotDur and t - C.shotAt < C.shotDur + 0.6 then return true end
  if C.autoOn == false then return false end
  if C.shotAt and C.shotDur then return false end -- a shot was due and didn't come
  return nil
end

-- What the bar says: phase, fill 0..1, text, r, g, b
function C.State()
  local s = ns.S
  local m = ns.Meter and ns.Meter.last
  local inCombat = InCombatLockdown and InCombatLockdown() or false
  local t = now()
  local inRange = m and m.hostile and m.shoot == true
  local firing = C.Firing()
  local casting = false
  if UnitCastingInfo then
    local ok, name = pcall(UnitCastingInfo, "player")
    casting = ok and name ~= nil -- Aimed Shot etc. pause Auto Shot on purpose
  end
  if UnitChannelInfo and not casting then
    local ok, name = pcall(UnitChannelInfo, "player")
    casting = ok and name ~= nil
  end
  if inCombat and inRange and firing == false and not casting and s.idleAlert then
    C.idleSince = C.idleSince or t
    if t - C.idleSince >= IDLE_GRACE then
      return "IDLE", 1, "NOT SHOOTING  start Auto Shot!", 1, 0.16, 0.12
    end
  else
    C.idleSince = nil
  end
  if C.shotAt and C.shotDur then
    local el = t - C.shotAt
    local dur = C.shotDur
    if el <= dur + 0.6 then
      local fill = math.min(1, el / dur)
      if el < dur - AIM then
        return "MOVE", fill, "MOVE", 0.32, 1, 0.3
      elseif moving() then
        return "STOP", fill, "STOP!  hold still to shoot", 1, 0.16, 0.12
      else
        return "STILL", fill, "STAND STILL", 1, 0.82, 0.08
      end
    end
  end
  return nil
end

function C.Create()
  if bar or not ns.Meter.frame then return end
  local f = ns.Meter.frame
  bar = CreateFrame("Frame", "BullseyeCoach", f)
  C.bar = bar
  bar:SetSize(246, 14)
  bar:SetPoint("TOP", f, "BOTTOM", 0, -4)
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetAllPoints()
  bar.bg:SetTexture(WHITE)
  bar.bg:SetVertexColor(0, 0, 0, 0.7)
  bar.aim = bar:CreateTexture(nil, "BORDER") -- the stand-still window at the end
  bar.aim:SetTexture(WHITE)
  bar.aim:SetVertexColor(1, 0.82, 0.08, 0.25)
  bar.aim:SetPoint("TOPRIGHT"); bar.aim:SetPoint("BOTTOMRIGHT")
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetTexture(WHITE)
  bar.fill:SetPoint("TOPLEFT"); bar.fill:SetPoint("BOTTOMLEFT")
  bar.text = bar:CreateFontString(nil, "OVERLAY")
  ns.Meter.setFont(bar.text, FONT, 11, "OUTLINE")
  bar.text:SetPoint("CENTER")
  bar:Hide()
end

function C.Update(dt)
  local s = ns.S
  if not s.coach or not R.hunterMode or not s.enabled then
    if bar then bar:Hide() end
    return
  end
  if not bar then C.Create() end
  if not bar then return end
  local phase, fill, text, r, g, b = C.State()
  local inCombat = InCombatLockdown and InCombatLockdown() or false
  if phase == "IDLE" and inCombat then C.idleTotal = C.idleTotal + (dt or 0) end
  if not phase then bar:Hide(); bar.phase = false; return end
  bar:Show()
  local gw = bar:GetWidth()
  local w = (type(gw) == "number" and gw > 0) and gw or 246
  if C.shotDur and C.shotDur > 0 then bar.aim:SetWidth(math.min(1, AIM / C.shotDur) * w) end
  bar.fill:SetWidth(math.max(1, fill * w))
  bar.fill:SetVertexColor(r, g, b, phase == "IDLE" and 0.9 or 0.75)
  bar.text:SetText(text)
  bar.text:SetTextColor(1, 1, 1)
  bar.phase = phase
  if phase == "IDLE" and not alerted then
    alerted = true
    if s.sounds then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "SFX") end
  end
end

-- idle seconds this fight, read and reset by the fight report
function C.TakeIdle()
  local v = C.idleTotal
  C.idleTotal = 0
  return v
end
ns:On("PLAYER_REGEN_DISABLED", function() C.idleTotal = 0 end)
