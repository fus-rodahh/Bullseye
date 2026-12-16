-- Bullseye: settings panel (Game Menu > Options > AddOns > Bullseye)
local _, ns = ...
local category

local OPTIONS = {
  { key = "enabled", label = "Show the range meter" },
  { key = "locked", label = "Lock the meter (clicks pass through)" },
  { key = "coach", label = "Shot coach: Auto Shot timer with MOVE / STAND STILL" },
  { key = "idleAlert", label = "Warn me when I'm in range but Auto Shot has stopped" },
  { key = "plates", label = "Show yardage over enemy nameplates" },
  { key = "platesAll", label = "  ...on every enemy, not only my target" },
  { key = "portrait", label = "Show yardage on the target portrait" },
  { key = "compact", label = "Slim bar style (one line instead of the big meter)" },
  { key = "showBar", label = "Show the yardage ruler" },
  { key = "showLabel", label = "Show zone names (SWEET SPOT, DEAD ZONE...)" },
  { key = "showPet", label = "Show distance to my pet" },
  { key = "showFriendly", label = "Also show range to friendly targets" },
  { key = "showMouseover", label = "Show range next to the cursor on mouseover" },
  { key = "hideOutOfCombat", label = "Only show the meter in combat" },
  { key = "deadZoneAlarm", label = "Flash the screen edges red in the dead zone" },
  { key = "sounds", label = "Play sounds" },
  { key = "fightReport", label = "Report my time in shooting range after each fight" },
}

local function build()
  local panel = CreateFrame("Frame")
  panel.name = "Bullseye"
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Bullseye " .. ns.VERSION)
  local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  desc:SetText("Live range meter. /bullseye test shows a demo, /bullseye help lists commands.")
  local prev = desc
  for _, opt in ipairs(OPTIONS) do
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -6)
    local label = (type(cb.Text) == "table" and cb.Text) or (type(cb.text) == "table" and cb.text) or nil
    if not label then
      label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end
    label:SetText(opt.label)
    cb:SetScript("OnShow", function(self) self:SetChecked(ns.S[opt.key] and true or false) end)
    cb:SetScript("OnClick", function(self)
      ns.S[opt.key] = self:GetChecked() and true or false
      ns.Meter.ApplySettings()
    end)
    prev = cb
  end
  local demo = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  demo:SetSize(140, 24)
  demo:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 4, -12)
  demo:SetText("Demo sweep")
  demo:SetScript("OnClick", function() ns.Meter.ToggleTest() end)
  local credit = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  credit:SetPoint("TOPLEFT", demo, "BOTTOMLEFT", -4, -16)
  credit:SetWidth(560)
  credit:SetJustifyH("LEFT")
  credit:SetText("Based on RangeDisplay by mitch0 (public domain). Range data from LibRangeCheck-3.0 by the WoWUIDev Community (MIT).")
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, "Bullseye")
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    category = panel
  end
end

ns:On("PLAYER_LOGIN", function() pcall(build) end)

function ns.OpenOptions()
  if not category then return ns.Print("options are not available. Try /bullseye help.") end
  if Settings and Settings.OpenToCategory and category.GetID then
    Settings.OpenToCategory(category:GetID())
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(category)
  end
end
