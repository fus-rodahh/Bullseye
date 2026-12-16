-- Bullseye: live range meter for hunters on WoW Forever.
-- Built on the ideas of RangeDisplay by mitch0 (public domain) and the range
-- data of LibRangeCheck-3.0 (MIT, WoWUIDev Community).
local ADDON, ns = ...
ns.VERSION = "0.5.0"
ns.NAME = ADDON

local issecret = issecretvalue or function() return false end
ns.issecret = issecret

-- Values the game may hide from add-ons (Midnight secret values) are never
-- compared or stored: they count as "unknown".
function ns.plain(v)
  if v == nil or issecret(v) then return nil end
  return v
end

function ns.Print(msg)
  local f = DEFAULT_CHAT_FRAME or ChatFrame1
  if f then f:AddMessage("|cff9be15dBullseye|r: " .. tostring(msg)) end
end

-- Errors are always reported once per place (and kept in BullseyeDB.errors),
-- so a client difference never fails silently.
local reported = {}
function ns.Error(where, err)
  if BullseyeDB then
    BullseyeDB.errors = BullseyeDB.errors or {}
    if #BullseyeDB.errors < 20 then
      table.insert(BullseyeDB.errors, { where = where, err = tostring(err), v = ns.VERSION })
    end
  end
  ns.lastError = where .. ": " .. tostring(err)
  if reported[where] then return end
  reported[where] = true
  ns.Print("|cffff5040error in " .. where .. ":|r " .. tostring(err) .. "  (please send this line to the author)")
end

function ns.try(where, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then ns.Error(where, err) end
  return ok
end

-- Events ------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.eventFrame = frame
local handlers = {}
function ns:On(event, fn)
  if not handlers[event] then
    -- Forever's client dropped some events (LEARNED_SPELL_IN_TAB, ...), and
    -- registering an unknown event throws. Check first, and never let one
    -- event stop the rest of the add-on from loading.
    if C_EventUtils and C_EventUtils.IsEventValid then
      local okValid, valid = pcall(C_EventUtils.IsEventValid, event)
      if okValid and valid == false then return end
    end
    local ok = pcall(frame.RegisterEvent, frame, event)
    if not ok then return end
    handlers[event] = {}
  end
  table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], event, ...)
    if not ok then ns.Error(event, err) end
  end
end)

-- Settings ----------------------------------------------------------------
ns.DEFAULTS = {
  enabled = true,
  locked = false,
  scale = 1.0,
  alpha = 1.0,
  point = { "CENTER", "UIParent", "CENTER", 0, -170 },
  coach = true,           -- Auto Shot timer with move / stand still cue
  idleAlert = true,       -- shout when in range but Auto Shot stopped
  plates = true,          -- yardage over enemy nameplates
  platesAll = true,       -- every enemy plate, not only your target's
  portrait = true,        -- yardage on the target frame portrait
  compact = false,        -- slim one-line bar instead of the full meter
  showBar = true,         -- the yardage ruler under the number
  showLabel = true,       -- "SWEET SPOT", "DEAD ZONE"...
  showPet = true,         -- pet tether line (hunters)
  showMouseover = false,  -- small readout next to the cursor
  showFriendly = true,    -- also show for friendly targets
  hideOutOfCombat = false,
  deadZoneAlarm = true,   -- red screen edge pulse in the dead zone
  sounds = true,
  fightReport = true,     -- one line in chat after each fight
  autoShotMin = nil,      -- nil: read from the game, else override
  autoShotMax = nil,
  debug = false,
}

local function fill(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      if type(v) == "table" then
        local t = {}
        for i, x in pairs(v) do t[i] = x end
        dst[k] = t
      else
        dst[k] = v
      end
    end
  end
end

ns:On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  BullseyeDB = BullseyeDB or {}
  BullseyeDB.settings = BullseyeDB.settings or {}
  fill(BullseyeDB.settings, ns.DEFAULTS)
  BullseyeDB.stats = BullseyeDB.stats or { fights = 0, best = 0 }
  ns.S = BullseyeDB.settings
  ns.stats = BullseyeDB.stats
  local _, class = UnitClass("player")
  ns.class = class
  ns.isHunter = class == "HUNTER"
  if ns.OnLoaded then ns.OnLoaded() end
end)

ns:On("PLAYER_LOGIN", function()
  if not ns.Range then ns.Error("load", "range module missing (LibRangeCheck-3.0 failed to load?)") end
  if not ns.Meter then ns.Error("load", "meter module missing") end
  if ns.Range then ns.try("range setup", ns.Range.Refresh) end
  if ns.Meter then ns.try("meter setup", ns.Meter.Create) end
  if not BullseyeDB.welcomed then
    BullseyeDB.welcomed = true
    ns.Print("loaded. Target something to see the meter. Drag it where you like, then type |cffffd100/bullseye lock|r. |cffffd100/bullseye test|r shows a demo.")
  end
end)

-- Slash commands ----------------------------------------------------------
local HELP = {
  "|cffffd100/bullseye|r opens settings",
  "|cffffd100/bullseye lock|r / |cffffd100unlock|r lets the meter be dragged",
  "|cffffd100/bullseye test|r sweeps a fake target from 0 to 45 yards",
  "|cffffd100/bullseye scale 1.2|r resizes the meter",
  "|cffffd100/bullseye compact|r / |cffffd100full|r switches between the slim bar and the big meter",
  "|cffffd100/bullseye reset|r puts the meter back in the middle",
  "|cffffd100/bullseye stats|r shows your sweet spot record",
  "|cffffd100/bullseye status|r says where the meter is and why it is hidden",
  "|cffffd100/bullseye selftest|r checks which range checks work on this client",
}

SLASH_BULLSEYE1 = "/bullseye"
SLASH_BULLSEYE2 = "/bull"
SlashCmdList.BULLSEYE = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, arg = msg:match("^(%S*)%s*(.-)$")
  if cmd == "" then
    if ns.OpenOptions then ns.OpenOptions() end
  elseif cmd == "lock" then
    ns.S.locked = true; ns.Meter.ApplySettings(); ns.Print("meter locked. Clicks pass through it now.")
  elseif cmd == "unlock" then
    ns.S.locked = false; ns.Meter.ApplySettings(); ns.Print("meter unlocked. Drag it, then /bullseye lock.")
  elseif cmd == "compact" or cmd == "full" then
    ns.S.compact = cmd == "compact"; ns.Meter.ApplySettings()
    ns.Print(ns.S.compact and "slim bar style. /bullseye full brings the big meter back." or "full meter style.")
  elseif cmd == "test" or cmd == "demo" then
    ns.Meter.ToggleTest()
  elseif cmd == "scale" then
    local v = tonumber(arg)
    if v and v >= 0.5 and v <= 3 then ns.S.scale = v; ns.Meter.ApplySettings() else ns.Print("scale must be between 0.5 and 3") end
  elseif cmd == "reset" then
    ns.S.point = { "CENTER", "UIParent", "CENTER", 0, -170 }; ns.S.scale = 1; ns.Meter.ApplySettings()
  elseif cmd == "stats" then
    ns.Alerts.PrintStats()
  elseif cmd == "selftest" then
    ns.SelfTest()
  elseif cmd == "on" or cmd == "off" then
    ns.S.enabled = cmd == "on"; ns.Meter.ApplySettings()
  elseif cmd == "status" or cmd == "show" then
    local fr = _G.BullseyeMeter
    ns.Print(string.format("v%s, class %s, %s mode, enabled %s, locked %s",
      ns.VERSION, tostring(ns.class), (ns.Range and ns.Range.hunterMode) and "hunter" or "simple",
      tostring(ns.S.enabled), tostring(ns.S.locked)))
    ns.Print("meter: " .. (fr and ((fr:IsShown() and "showing" or "hidden") .. string.format(" at %d, %d, scale %.2f", ns.S.point[4], ns.S.point[5], ns.S.scale)) or "NOT CREATED"))
    if ns.lastError then ns.Print("last error: " .. ns.lastError) end
    if fr and not ns.S.enabled then ns.S.enabled = true; ns.Meter.ApplySettings(); ns.Print("it was turned off; turned it back on.") end
  elseif cmd == "debug" then
    ns.S.debug = not ns.S.debug; ns.Print("debug " .. (ns.S.debug and "on" or "off"))
  else
    for _, line in ipairs(HELP) do ns.Print(line) end
  end
end
