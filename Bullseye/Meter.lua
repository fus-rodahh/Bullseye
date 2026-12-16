-- Bullseye: the meter. A big live yardage number that glides from red to
-- yellow to green, a ruler with your zones painted on it, and a pet tether.
local _, ns = ...
local M = {}
ns.Meter = M
local R = ns.Range

local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local NUMBER_FONT = "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, H = 270, 104
local BAR_W, BAR_H = 246, 12
local UPDATE = 0.05

local f -- main frame
local state = { est = nil, shown = nil, r = 0.75, g = 0.75, b = 0.75, tr = 0.75, tg = 0.75, tb = 0.75, zone = "NONE" }
M.state = state
local test -- demo sweep state

-- Set a font that is guaranteed to stick. On Forever's client a font call the
-- client rejects leaves the string with no font, and every SetText after that
-- throws an error. Try the wanted font, then plain OUTLINE, then a game font.
local function setFont(fs, path, size, flags)
  local ok, res = pcall(fs.SetFont, fs, path, size, flags)
  if ok and res ~= false and fs:GetFont() then return end
  ok, res = pcall(fs.SetFont, fs, FONT, size, "OUTLINE")
  if ok and res ~= false and fs:GetFont() then return end
  fs:SetFontObject(size >= 20 and GameFontNormalHuge or GameFontNormal)
end
M.setFont = setFont

local function gradient(tex, orient, r1, g1, b1, a1, r2, g2, b2, a2)
  tex:SetTexture(WHITE)
  if CreateColor and tex.SetGradient then
    local ok = pcall(tex.SetGradient, tex, orient, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
    if ok then return end
  end
  tex:SetVertexColor(r1, g1, b1, (a1 + a2) / 2)
end

local function xFor(yd)
  local m = R.SCALE_MAX
  if yd < 0 then yd = 0 elseif yd > m then yd = m end
  return yd / m * BAR_W
end

-- Ruler segments --------------------------------------------------------------
local segments = {}
local function segmentDefs()
  local lo, hi, m = R.edges.min, R.edges.max, R.SCALE_MAX
  if R.hunterMode then
    return {
      { 0, R.MELEE, R.BLUE[1], R.BLUE[2], R.BLUE[3], "MELEE" },
      { R.MELEE, lo, 1, 0.12, 0.1, "DEAD" },
      { lo, lo + 3, 1, 0.82, 0.08, "CLOSE" },
      { lo + 3, hi - 5, 0.32, 1, 0.3, "SWEET" },
      { hi - 5, hi, 1, 0.82, 0.08, "EDGE" },
      { hi, m, 1, 0.16, 0.12, "FAR" },
    }
  end
  return {
    { 0, 30, 0.32, 1, 0.3, "NEAR" },
    { 30, 40, 1, 0.82, 0.08, "EDGE" },
    { 40, m, 1, 0.16, 0.12, "FAR" },
  }
end

function M.LayoutRuler()
  if not f then return end
  for _, s in ipairs(segments) do s:Hide() end
  local defs = segmentDefs()
  for i, d in ipairs(defs) do
    local s = segments[i]
    if not s then
      s = f.bar:CreateTexture(nil, "ARTWORK")
      s:SetTexture(WHITE)
      segments[i] = s
    end
    local x1, x2 = xFor(d[1]), xFor(d[2])
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", f.bar, "TOPLEFT", x1, 0)
    s:SetSize(math.max(1, x2 - x1), BAR_H)
    s:SetVertexColor(d[3], d[4], d[5], 0.32)
    s.zone = d[6]
    s.rgb = { d[3], d[4], d[5] }
    s:Show()
  end
  -- edge ticks with yardage labels
  f.tickMin:SetPoint("TOP", f.bar, "BOTTOMLEFT", xFor(R.hunterMode and R.edges.min or 30), -1)
  f.tickMax:SetPoint("TOP", f.bar, "BOTTOMLEFT", xFor(R.hunterMode and R.edges.max or 40), -1)
  f.tickMin:SetText(R.hunterMode and R.edges.min or 30)
  f.tickMax:SetText(R.hunterMode and R.edges.max or 40)
end

-- Frame -------------------------------------------------------------------
function M.Create()
  if f then return f end
  f = CreateFrame("Frame", "BullseyeMeter", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  M.frame = f
  f:SetSize(W, H)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not ns.S.locked then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.S.point = { p, "UIParent", rp, math.floor(x + 0.5), math.floor(y + 0.5) }
  end)

  -- background: dark glass with a colored rim that follows the zone
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.bg:SetAllPoints()
  gradient(f.bg, "VERTICAL", 0.02, 0.02, 0.03, 0.82, 0.08, 0.08, 0.1, 0.72)
  f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -6)
  f.glow:SetPoint("TOPLEFT", 0, 0)
  f.glow:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -64)
  f.rim = {}
  for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(WHITE)
    if side == "TOP" or side == "BOTTOM" then
      t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT"); t:SetHeight(2)
    else
      t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side); t:SetWidth(2)
    end
    f.rim[i] = t
  end

  -- reticle icon
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(42, 42)
  f.icon:SetPoint("TOPLEFT", 12, -12)
  f.icon:SetTexture("Interface\\Icons\\Ability_Marksmanship")
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.iconRing = f:CreateTexture(nil, "OVERLAY")
  f.iconRing:SetPoint("TOPLEFT", f.icon, -2, 2)
  f.iconRing:SetPoint("BOTTOMRIGHT", f.icon, 2, -2)
  f.iconRing:SetTexture(WHITE)
  f.iconRing:SetDrawLayer("ARTWORK", -1)

  -- the number
  f.num = f:CreateFontString(nil, "OVERLAY")
  setFont(f.num, NUMBER_FONT, 38, "THICKOUTLINE")
  f.num:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, 4)
  f.num:SetJustifyH("LEFT")
  f.yd = f:CreateFontString(nil, "OVERLAY")
  setFont(f.yd, FONT, 14, "OUTLINE")
  f.yd:SetPoint("BOTTOMLEFT", f.num, "BOTTOMRIGHT", 4, 5)
  f.yd:SetText("yd")
  f.yd:SetTextColor(0.85, 0.85, 0.85)

  f.label = f:CreateFontString(nil, "OVERLAY")
  setFont(f.label, FONT, 12, "OUTLINE")
  f.label:SetPoint("TOPLEFT", f.num, "BOTTOMLEFT", 1, -1)
  f.label:SetJustifyH("LEFT")

  -- pet tether, top right
  f.pet = f:CreateFontString(nil, "OVERLAY")
  setFont(f.pet, FONT, 11, "OUTLINE")
  f.pet:SetPoint("TOPRIGHT", -12, -12)
  f.pet:SetJustifyH("RIGHT")
  f.petIcon = f:CreateTexture(nil, "OVERLAY")
  f.petIcon:SetSize(14, 14)
  f.petIcon:SetPoint("RIGHT", f.pet, "LEFT", -3, 0)
  f.petIcon:SetTexture("Interface\\Icons\\Ability_Hunter_MendPet")
  f.petIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  -- compact style: one slim bar filled with the zone color and a line of
  -- text, for people who want something tiny
  f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -5)
  f.fill:SetAllPoints()
  f.fill:SetTexture(WHITE)
  f.compactText = f:CreateFontString(nil, "OVERLAY")
  setFont(f.compactText, FONT, 14, "OUTLINE")
  f.compactText:SetPoint("CENTER", 0, 0)
  f.compactText:SetTextColor(1, 1, 1)

  -- ruler
  f.bar = CreateFrame("Frame", nil, f)
  f.bar:SetSize(BAR_W, BAR_H)
  f.bar:SetPoint("BOTTOM", 0, 16)
  f.barBg = f.bar:CreateTexture(nil, "BACKGROUND")
  f.barBg:SetAllPoints()
  f.barBg:SetTexture(WHITE)
  f.barBg:SetVertexColor(0, 0, 0, 0.6)
  f.span = f.bar:CreateTexture(nil, "ARTWORK", nil, 2) -- the bracket the game gave us
  f.span:SetTexture(WHITE)
  f.span:SetHeight(BAR_H)
  f.marker = f.bar:CreateTexture(nil, "OVERLAY", nil, 2)
  f.marker:SetTexture(WHITE)
  f.marker:SetSize(3, BAR_H + 10)
  f.markerGlow = f.bar:CreateTexture(nil, "OVERLAY", nil, 1)
  f.markerGlow:SetSize(16, BAR_H + 10)
  f.markerGlow:SetPoint("CENTER", f.marker)
  f.tickMin = f.bar:CreateFontString(nil, "OVERLAY")
  setFont(f.tickMin, FONT, 9, "OUTLINE")
  f.tickMin:SetTextColor(0.8, 0.8, 0.8)
  f.tickMax = f.bar:CreateFontString(nil, "OVERLAY")
  setFont(f.tickMax, FONT, 9, "OUTLINE")
  f.tickMax:SetTextColor(0.8, 0.8, 0.8)

  -- flash when you step into the sweet spot (an alpha flash on a texture:
  -- the most widely supported animation on every client)
  f.flash = f:CreateTexture(nil, "ARTWORK", nil, 3)
  f.flash:SetAllPoints()
  f.flash:SetTexture(WHITE)
  -- hidden except while the flash plays, so it can never get stuck on
  f.flash:SetVertexColor(0.32, 1, 0.3, 0.35)
  f.flash:Hide()
  ns.try("flash animation", function()
    local g = f.flash:CreateAnimationGroup()
    local a1 = g:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.08); a1:SetOrder(1)
    local a2 = g:CreateAnimation("Alpha")
    a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(0.3); a2:SetOrder(2)
    g:SetScript("OnPlay", function() f.flash:Show() end)
    g:SetScript("OnFinished", function() f.flash:Hide() end)
    g:SetScript("OnStop", function() f.flash:Hide() end)
    f.pop = g
  end)

  -- mouseover readout next to the cursor
  M.cursor = CreateFrame("Frame", "BullseyeCursor", UIParent)
  M.cursor:Hide()
  M.cursor:SetSize(60, 16)
  M.cursor:SetFrameStrata("TOOLTIP")
  M.cursor.text = M.cursor:CreateFontString(nil, "OVERLAY")
  setFont(M.cursor.text, FONT, 12, "OUTLINE")
  M.cursor.text:SetPoint("LEFT")
  M.cursor:Hide()

  -- a separate driver keeps ticking while the meter is hidden, so it can
  -- pop back up the moment you pick a target
  local acc = 0
  M.driver = CreateFrame("Frame")
  M.driver:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc >= UPDATE then
      ns.try("update", M.Tick, acc)
      if ns.Coach then ns.try("coach", ns.Coach.Update, acc) end
      if ns.Plates then
        ns.try("nameplates", ns.Plates.Tick, acc)
        ns.try("portrait", ns.Plates.UpdatePortrait, M.last)
      end
      acc = 0
    end
    if f:IsShown() then ns.try("animate", M.Animate, elapsed) end
  end)

  ns.try("ruler", M.LayoutRuler)
  ns.try("settings", M.ApplySettings)
  f:Show()
  return f
end

function M.ApplySettings()
  if not f then return end
  local s = ns.S
  f:SetScale(s.scale or 1)
  f:SetAlpha(s.alpha or 1)
  f:ClearAllPoints()
  local p = s.point
  f:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  f:EnableMouse(not s.locked)
  local compact = s.compact and true or false
  M.compact = compact
  f.bar:SetShown(s.showBar and not compact)
  f.label:SetShown(s.showLabel and not compact)
  for _, region in ipairs({ f.icon, f.iconRing, f.num, f.yd, f.glow }) do region:SetShown(not compact) end
  f.fill:SetShown(compact)
  f.compactText:SetShown(compact)
  if compact then
    f:SetSize(220, 28)
    f.pet:ClearAllPoints(); f.pet:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
  else
    f:SetSize(W, s.showBar and H or 70)
    f.pet:ClearAllPoints(); f.pet:SetPoint("TOPRIGHT", -12, -12)
  end
  R.Refresh()
  M.LayoutRuler()
  M.Tick(0)
  if ns.Plates then ns.try("nameplates", ns.Plates.Rescan) end
end

-- Test sweep: a fake target walks from 0 to 45 yards and back -------------
local BRACKETS = { 0, 5, 8, 10, 15, 20, 25, 28, 30, 35, 40 }
local function fakeBracket(d)
  local lo, hi = 0, nil
  for i = 1, #BRACKETS do
    if BRACKETS[i] <= d then lo = BRACKETS[i]; hi = BRACKETS[i + 1] end
  end
  return lo, hi
end
M.FakeBracket = fakeBracket

function M.ToggleTest(on)
  if on == nil then on = not test end
  if on then
    test = { t = 0 }
    ns.Print("demo on: a fake target walks out to 45 yards and back. /bullseye test again to stop.")
  else
    test = nil
    ns.Print("demo off.")
  end
  M.Tick(0)
end
M.IsTesting = function() return test ~= nil end

local fake = {}
local function measureFake(dt)
  test.t = test.t + dt
  local period = 16
  local ph = (test.t % period) / period
  local d = (ph < 0.5 and ph * 2 or (1 - ph) * 2) * R.SCALE_MAX
  if test.fixed then d = test.fixed end
  wipe(fake)
  local lo, hi = fakeBracket(d)
  fake.min, fake.max, fake.hostile = lo, hi, true
  fake.melee = d <= R.MELEE
  fake.shoot = d >= R.edges.min and d < R.edges.max
  fake.est = hi and (lo + hi) / 2 or lo + 4
  if R.hunterMode then
    fake.zone = R.HunterZone(fake.est, fake.shoot, fake.melee)
    fake.q = R.ZoneQuality(fake.zone, fake.est)
  else
    fake.zone = fake.est > 40 and "FAR" or (fake.est > 30 and "EDGE" or "NEAR")
    fake.q = fake.zone == "FAR" and 0 or (fake.zone == "EDGE" and 0.6 or 1)
  end
  fake.text = R.Text(lo, hi)
  fake.fakeDistance = d
  return fake
end
M.MeasureFake = function(d) test = test or { t = 0 }; test.fixed = d; local r = measureFake(0); return r end

-- Every 0.05s: ask the game, decide what to show ---------------------------
local petWarned
function M.Tick(dt)
  if not f then return end
  local s = ns.S
  local m
  if test then m = measureFake(dt) else m = R.Measure("target") end
  M.last = m
  local inCombat = InCombatLockdown and InCombatLockdown() or false
  local show = s.enabled and (test or (m.zone ~= "NONE" and not m.dead and (m.hostile or s.showFriendly)))
  if show and s.hideOutOfCombat and not inCombat and not test then show = false end
  local placeholder = s.enabled and not show and not s.locked
  if not show and not placeholder then
    if f:IsShown() then f:Hide() end
    state.est = nil
    if ns.Alerts then ns.Alerts.Update(nil) end
    M.UpdateCursor()
    return
  end
  if not f:IsShown() then f:Show() end

  if placeholder then
    f.num:SetText("--")
    f.label:SetText("BULLSEYE  drag me, then /bullseye lock")
    f.compactText:SetText("Bullseye: drag me")
    state.tr, state.tg, state.tb = 0.75, 0.75, 0.75
    state.target = nil
    f.span:Hide(); f.marker:Hide(); f.markerGlow:Hide()
    f.pet:SetText(""); f.petIcon:Hide()
    if ns.Alerts then ns.Alerts.Update(nil) end
    return
  end

  f.num:SetText(m.text or "??")
  local z = R.ZONES[m.zone] or R.ZONES.UNSURE
  local label = z.label
  if m.zone == "MELEE" and R.hunterMode then label = "MELEE  Raptor Strike range" end
  if m.zone == "DEAD" then label = "DEAD ZONE  step back!" end
  f.label:SetText(label)
  if f.compactText then f.compactText:SetText((label ~= "" and (label:match("^(.-)  ") or label) .. "   " or "") .. (m.text or "??") .. " yd") end
  state.tr, state.tg, state.tb = R.ZoneColor(m)
  if m.zone ~= state.zone then
    if m.zone == "SWEET" and f.pop and not f.pop:IsPlaying() then ns.try("flash", f.pop.Play, f.pop) end
    state.zone = m.zone
  end

  -- ruler: the bracket and the marker target
  if m.min then
    local x1 = xFor(m.min)
    local x2 = xFor(m.max or R.SCALE_MAX)
    f.span:ClearAllPoints()
    f.span:SetPoint("TOPLEFT", f.bar, "TOPLEFT", x1, 0)
    f.span:SetWidth(math.max(2, x2 - x1))
    f.span:Show()
    state.target = m.fakeDistance or m.est
    f.marker:Show(); f.markerGlow:Show()
  else
    f.span:Hide()
    state.target = nil
    f.marker:Hide(); f.markerGlow:Hide()
  end
  for _, seg in ipairs(segments) do
    if seg:IsShown() then seg:SetAlpha(seg.zone == m.zone and 1 or 0.45) end
  end

  -- pet tether
  if s.showPet and R.hunterMode and not test then
    local p = R.Pet()
    if p then
      local r, g, b = R.Color(p.q)
      local txt = "Pet " .. (p.text or "??")
      if p.mend == false then txt = "Pet OUT OF MEND RANGE" end
      f.pet:SetText(txt); f.pet:SetTextColor(r, g, b); f.petIcon:Show()
      if p.mend == false and not petWarned and ns.Alerts then ns.Alerts.PetFar(); petWarned = true end
      if p.mend ~= false then petWarned = nil end
    else
      f.pet:SetText(""); f.petIcon:Hide()
    end
  elseif test and s.showPet and R.hunterMode then
    f.pet:SetText("Pet 10-15"); f.pet:SetTextColor(R.Color(1)); f.petIcon:Show()
  else
    f.pet:SetText(""); f.petIcon:Hide()
  end

  if ns.Alerts then ns.Alerts.Update(m, inCombat) end
  M.UpdateCursor()
end

local mo = {}
function M.UpdateCursor()
  local c = M.cursor
  if not c then return end
  if not ns.S.showMouseover or not UnitExists("mouseover") or (UnitIsUnit and UnitIsUnit("mouseover", "target")) then
    if c:IsShown() then c:Hide() end
    return
  end
  local m = R.Measure("mouseover", mo)
  if m.zone == "NONE" then c:Hide(); return end
  local x, y = GetCursorPosition()
  local sc = UIParent:GetEffectiveScale()
  c:ClearAllPoints()
  c:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / sc + 18, y / sc - 4)
  c.text:SetText((m.text or "??") .. " yd")
  c.text:SetTextColor(R.ZoneColor(m))
  c:Show()
end

-- Every frame: glide the color and the marker ------------------------------
function M.Animate(elapsed)
  local k = math.min(1, elapsed * 10)
  state.r = state.r + (state.tr - state.r) * k
  state.g = state.g + (state.tg - state.g) * k
  state.b = state.b + (state.tb - state.b) * k
  local r, g, b = state.r, state.g, state.b
  f.num:SetTextColor(r, g, b)
  f.label:SetTextColor(r, g, b)
  for _, t in ipairs(f.rim) do t:SetVertexColor(r, g, b, 0.9) end
  f.iconRing:SetVertexColor(r, g, b, 1)
  if M.compact then f.fill:SetVertexColor(r * 0.55, g * 0.55, b * 0.55, 0.85) end
  gradient(f.glow, "VERTICAL", r, g, b, 0, r, g, b, 0.28)
  f.span:SetVertexColor(r, g, b, 0.35)
  f.marker:SetVertexColor(1, 1, 1, 1)
  gradient(f.markerGlow, "HORIZONTAL", r, g, b, 0, r, g, b, 0.9)
  if state.target then
    if not state.shown then state.shown = state.target end
    state.shown = state.shown + (state.target - state.shown) * math.min(1, elapsed * 8)
    f.marker:ClearAllPoints()
    f.marker:SetPoint("CENTER", f.bar, "LEFT", xFor(state.shown), 0)
  else
    state.shown = nil
  end
end

ns:On("PLAYER_TARGET_CHANGED", function() if f then M.Tick(0) end end)
