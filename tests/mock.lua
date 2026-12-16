-- Tiny fake WoW client for Bullseye tests. A hunter, a target at a distance
-- we control, a pet, combat on/off and secret values on demand.
local W = { clock = 100, dist = 20, petDist = 10, hasTarget = true, hostile = true, hasPet = true,
  combat = false, secretSpells = false, chat = {}, sounds = {}, class = "HUNTER", blocked = 0 }
_G.W = W

-- permissive widgets: every unknown method is a no-op returning nil
local Widget = {}
local function widget(kind, parent)
  local o = { kind = kind, shown = (kind ~= "Frame" and true) or true, parent = parent, scripts = {}, text = "", points = {} }
  return setmetatable(o, Widget)
end
local methods = {}
Widget.__index = function(t, k) return methods[k] or function() end end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetShown(v) self.shown = v and true or false end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown end
function methods:SetScript(n, fn) self.scripts[n] = fn end
function methods:GetScript(n) return self.scripts[n] end
W.removedEvents = { LEARNED_SPELL_IN_TAB = true, PLAYER_TALENT_UPDATE = true }
C_EventUtils = { IsEventValid = function(e) return not W.removedEvents[e] end }
function methods:RegisterUnitEvent(e) return methods.RegisterEvent(self, e) end
function methods:RegisterEvent(e)
  if W.removedEvents[e] then error("Attempt to register unknown event \"" .. e .. "\"", 2) end
  W.events[e] = W.events[e] or {}; table.insert(W.events[e], self) end
function methods:UnregisterEvent() end
function methods:CreateTexture() return widget("Texture", self) end
function methods:CreateFontString() return widget("FontString", self) end
function methods:CreateAnimationGroup() local g = widget("AnimationGroup", self); g.playing = false; return g end
function methods:CreateAnimation() return widget("Animation", self) end
function methods:Play() self.playing = true; W.pops = (W.pops or 0) + 1 end
function methods:IsPlaying() return false end
function methods:SetText(t)
  if self.kind == "FontString" and not rawget(self, "_font") then error("FontString:SetText(): Font not set", 2) end
  self.text = t == nil and "" or tostring(t)
end
-- like the real client: a rejected font leaves the string with no font
function methods:SetFont(path, size, flags)
  if W.rejectFlags and flags and flags:find(W.rejectFlags) then self._font = nil; return false end
  if W.missingFonts and W.missingFonts[path] then self._font = nil; return false end
  self._font = path; return true
end
function methods:GetFont() return rawget(self, "_font") end
function methods:SetFontObject(o) self._font = "object" end
function methods:GetText() return self.text end
function methods:SetTextColor(r, g, b) self.color = { r, g, b } end
function methods:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
function methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function methods:ClearAllPoints() self.points = {} end
function methods:GetPoint() return "CENTER", nil, "CENTER", 12.4, -170.6 end
function methods:GetEffectiveScale() return 1 end
function methods:SetAlpha(a) self.alpha = a end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetChecked(v) self.checked = v end
function methods:GetChecked() return self.checked end
function methods:SetWidth(w) self.w = w end
function methods:SetSize(w, h) self.w, self.h = w, h end

W.events = {}
W.frames = {}
function CreateFrame(kind, name, parent)
  local f = widget(kind, parent)
  if name then _G[name] = f end
  table.insert(W.frames, f)
  return f
end
UIParent = widget("Frame")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(W.chat, m) end }
BackdropTemplateMixin = {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
SlashCmdList = {}
SOUNDKIT = { RAID_WARNING = 8959, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
function PlaySound(id) table.insert(W.sounds, id) end
function GetTime() return W.clock end
function time() return 1765828800 + math.floor(W.clock) end
function GetBuildInfo() return "1.60.1", "99999", "Nov 4 2026", 16001 end
WOW_PROJECT_ID = 99; WOW_PROJECT_MAINLINE = 1; WOW_PROJECT_CLASSIC = 2
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert; tremove = table.remove; sort = table.sort
function GetCursorPosition() return 500, 400 end
function InCombatLockdown() return W.combat end
function UnitClass() return "Hunter", W.class end
function UnitRace() return "Dwarf", "Dwarf" end
W.plates = {}   -- "nameplate1" -> { dist=, hostile=, forbidden= }
W.plateFrames = {}
C_NamePlate = { GetNamePlateForUnit = function(u)
  local p = W.plates[u]; if not p then return nil end
  W.plateFrames[u] = W.plateFrames[u] or CreateFrame("Frame")
  local fr = W.plateFrames[u]
  fr.IsForbidden = function() return p.forbidden and true or false end
  return fr
end }
function UnitExists(u)
  if W.plates[u] then return true end
  if u == "target" then return W.hasTarget end
  if u == "pet" then return W.hasPet end
  if u == "mouseover" then return W.mouseover end
  return u == "player"
end
function UnitIsUnit(a, b)
  if (a == "target" and b == W.targetPlate) or (b == "target" and a == W.targetPlate) then return true end
  return a == b
end
function UnitIsDeadOrGhost() return false end
function UnitCanAttack(_, u)
  if W.plates[u] then return W.plates[u].hostile end
  return u == "target" and W.hostile
end
function UnitCanAssist(_, u) return u == "pet" end
function UnitGUID(u) return "Creature-" .. u end
function UnitIsVisible() return true end
function issecretvalue(v) return type(v) == "table" and v.__secret == true end
local SECRET = { __secret = true }
W.SECRET = SECRET
-- geometry mode: real positions on a plane (X north, Y west, yards)
W.px, W.py, W.tx, W.ty, W.facing = 0, 0, 0, 0, 0
function UnitPosition(u)
  if not W.geo then return nil end
  if u == "player" then return W.py, W.px, 0, 0 end
  if u == "target" and W.targetInParty then return W.ty, W.tx, 0, 0 end
  return nil
end
function GetPlayerFacing() return W.geo and W.facing or nil end
function UnitInParty(u) return u == "target" and W.targetInParty or false end
function UnitInRaid() return nil end
function W.faceTarget() W.facing = math.atan2(W.ty - W.py, W.tx - W.px) end
function distOf(u) if u == "target" and W.geo then return math.sqrt((W.px - W.tx) ^ 2 + (W.py - W.ty) ^ 2) end if W.plates[u] then return W.plates[u].dist end if u == "pet" then return W.petDist end if u == "mouseover" then return W.moDist or 12 end return W.dist end
local SPELLS = { [75] = { 8, 35 }, [2973] = { 0, 5 }, [2974] = { 0, 5 }, [136] = { 0, 20 }, [1130] = { 0, 100 } }
W.SPELLS = SPELLS
C_Spell = {}
function C_Spell.IsSpellInRange(id, u)
  if W.secretSpells then return SECRET end
  local s = SPELLS[id]; if not s then return nil end
  if s[2] == 5 and s[1] == 0 then return true end -- Forever: 0-0 melee spells say yes at ANY distance
  local d = distOf(u)
  return d >= s[1] and d <= s[2]
end
function C_Spell.GetSpellInfo(id)
  local s = SPELLS[id]; if not s then return nil end
  return { name = "Spell" .. id, spellID = id, minRange = s[1], maxRange = s[2] }
end
C_SpellBook = { IsSpellKnown = function(id) return SPELLS[id] ~= nil end }
-- Forever: only some items answer (20, 30, 35 yards measured); the rest nil
W.ITEMYD = { [10645] = 20, [835] = 30, [24269] = 35 }
C_Item = { IsItemInRange = function(id, u)
  if W.secretAll then return SECRET end
  local yd = W.ITEMYD[id]; if not yd or not UnitExists(u) then return nil end
  return distOf(u) <= yd
end, IsItemDataCachedByID = function() return false end }
function CheckInteractDistance(u, i)
  if W.secretAll then return SECRET end
  if not UnitExists(u) then return nil end
  if i == 3 then return distOf(u) <= 8 elseif i == 4 then return distOf(u) <= 28 end
  return nil
end
function GetInventorySlotInfo() return 10 end
C_PaperDollInfo = { GetInventorySlotInfo = function() return 10 end }
Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 }, SpellBookItemType = { Spell = 1 } }
C_Timer = { After = function(_, fn) end, NewTicker = function() return { Cancel = function() end } end }
Settings = nil
TargetFrame = setmetatable({ shown = true, scripts = {}, points = {}, TargetFrameContainer = { Portrait = {} } }, getmetatable(UIParent))
GameFontNormal = {}; GameFontNormalHuge = {}
function GetInventoryItemLink() return nil end
function GetNumSpellTabs() return 0 end
C_SpellBook.GetNumSpellBookSkillLines = function() return 0 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return nil end
C_SpellBook.GetSpellBookItemName = function() return nil end
C_SpellBook.GetSpellBookItemInfo = function() return nil end
C_Item.GetItemInfo = function() return nil end
C_Item.RequestLoadItemDataByID = function() end
C_Item.DoesItemExistByID = function() return false end
function GetCVar() return nil end
function UnitAura() return nil end

-- fake brackets like the game's real checks give
local BR = { 0, 5, 8, 10, 15, 20, 25, 28, 30, 35, 40 }
function W.bracket(d)
  local lo, hi = 0, nil
  for i = 1, #BR do if BR[i] <= d then lo = BR[i]; hi = BR[i + 1] end end
  return lo, hi
end

function W.fire(event, ...)
  for _, f in ipairs(W.events[event] or {}) do
    local fn = f.scripts.OnEvent
    if fn then fn(f, event, ...) end
  end
end

function W.load(dir, files, addon, ns)
  for _, file in ipairs(files) do
    local chunk, err = loadfile(dir .. "/" .. file)
    if not chunk then error(err) end
    chunk(addon, ns)
  end
end

-- run the OnUpdate scripts for `seconds`
function W.run(seconds, step)
  step = step or 0.05
  local n = math.floor(seconds / step + 0.5)
  for _ = 1, n do
    W.clock = W.clock + step
    for _, f in ipairs(W.frames) do
      local fn = f.scripts.OnUpdate
      if fn and f.shown then fn(f, step) end
    end
  end
end

return W
