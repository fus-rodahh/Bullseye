-- Bullseye: turns the game's range checks into a distance, a zone and a color.
--
-- Where the numbers come from:
--  * LibRangeCheck-3.0 brackets the distance ("between 20 and 25 yards") from
--    every spell, item and interact check the client still answers.
--  * Hunter spells are asked directly with C_Spell.IsSpellInRange: Auto Shot
--    says "you can shoot", Raptor Strike / Wing Clip say "melee". Spell checks
--    keep working in combat, so the meter never goes blind mid-fight.
--  * Auto Shot's own min and max range come from C_Spell.GetSpellInfo, so
--    talents that add range move the zones with you.
-- Anything the client returns as a secret value counts as unknown.
local _, ns = ...
local R = {}
ns.Range = R

local rc = LibStub("LibRangeCheck-3.0")
R.lib = rc

local plain = ns.plain

R.SPELL = {
  AUTO_SHOT = 75,
  RAPTOR_STRIKE = 2973,
  WING_CLIP = 2974,
  MEND_PET = 136,
  HUNTERS_MARK = 1130,
  SCATTER_SHOT = 19503,
}

R.MELEE = 5            -- yards
R.SCALE_MAX = 45       -- the ruler shows 0..45 yards
R.edges = { min = 8, max = 35, fromGame = false }
R.known = {}
R.itemsBlocked = false -- set if the client blocks item checks in combat

-- Spell helpers -----------------------------------------------------------
local function knows(id)
  local ok, v
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    ok, v = pcall(C_SpellBook.IsSpellKnown, id)
    if ok and plain(v) ~= nil then return v and true or false end
  end
  if IsPlayerSpell then
    ok, v = pcall(IsPlayerSpell, id)
    if ok and plain(v) ~= nil then return v and true or false end
  end
  if IsSpellKnown then
    ok, v = pcall(IsSpellKnown, id)
    if ok and plain(v) ~= nil then return v and true or false end
  end
  return false
end
R.Knows = knows

-- true / false / nil (nil = the game would not say)
function R.SpellInRange(id, unit)
  if C_Spell and C_Spell.IsSpellInRange then
    local ok, v = pcall(C_Spell.IsSpellInRange, id, unit)
    if ok then
      v = plain(v)
      if v == true or v == 1 then return true end
      if v == false or v == 0 then return false end
      return nil
    end
  end
  if IsSpellInRange and GetSpellInfo then
    local okName, name = pcall(GetSpellInfo, id)
    if okName and name then
      local ok, v = pcall(IsSpellInRange, name, unit)
      v = ok and plain(v) or nil
      if v == 1 then return true elseif v == 0 then return false end
    end
  end
  return nil
end

local function spellRanges(id)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and type(info) == "table" then
      return plain(info.minRange), plain(info.maxRange)
    end
  end
  if GetSpellInfo then
    local ok, _, _, _, _, minR, maxR = pcall(GetSpellInfo, id)
    if ok then return plain(minR), plain(maxR) end
  end
end

function R.Refresh()
  for k, id in pairs(R.SPELL) do R.known[k] = knows(id) end
  local s = ns.S or {}
  local minR, maxR = spellRanges(R.SPELL.AUTO_SHOT)
  R.edges.fromGame = false
  if type(minR) == "number" and type(maxR) == "number" and maxR > 0 then
    R.edges.min, R.edges.max, R.edges.fromGame = minR, maxR, true
  else
    R.edges.min, R.edges.max = 8, 35 -- Classic-style hunter: 8 yard dead zone, 35 yard shots
  end
  if s.autoShotMin then R.edges.min = s.autoShotMin end
  if s.autoShotMax then R.edges.max = s.autoShotMax end
  R.SCALE_MAX = math.max(45, R.edges.max + 10)
  R.hunterMode = ns.isHunter and true or false
end

for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP", "UNIT_INVENTORY_CHANGED" }) do
  ns:On(ev, function(_, unit)
    if ev == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
    R.Refresh()
  end)
end

-- If the client ever blames us for a blocked action (item range checks on
-- some clients), stop using items in combat for the rest of the session.
local function blocked(_, who)
  if who == ns.NAME and not R.itemsBlocked then
    R.itemsBlocked = true
    if ns.S and ns.S.debug then ns.Print("the game blocked an item range check; using spells only in combat.") end
  end
end
ns:On("ADDON_ACTION_BLOCKED", blocked)
ns:On("ADDON_ACTION_FORBIDDEN", blocked)

-- Raw bracket from the library ---------------------------------------------
function R.Bracket(unit)
  local noItems = R.itemsBlocked and InCombatLockdown and InCombatLockdown() or false
  local ok, minR, maxR = pcall(rc.GetRange, rc, unit, true, noItems)
  if not ok then return nil, nil end
  return plain(minR), plain(maxR)
end

-- Zones -------------------------------------------------------------------
R.ZONES = {
  NONE   = { label = "",              q = nil },
  MELEE  = { label = "MELEE",         q = 0 },
  DEAD   = { label = "DEAD ZONE",     q = 0 },
  CLOSE  = { label = "TOO CLOSE",     q = 0.55 },
  SWEET  = { label = "SWEET SPOT",    q = 1 },
  EDGE   = { label = "MAX RANGE",     q = 0.55 },
  FAR    = { label = "OUT OF RANGE",  q = 0 },
  NEAR   = { label = "IN RANGE",      q = 1 },  -- other classes
  UNSURE = { label = "",              q = 0.5 },
}

local RED, YELLOW, GREEN = { 1, 0.16, 0.12 }, { 1, 0.82, 0.08 }, { 0.32, 1, 0.3 }
R.RED, R.YELLOW, R.GREEN = RED, YELLOW, GREEN

R.BLUE = { 0.28, 0.62, 1 }

-- Color for a measurement: melee is its own blue (Raptor Strike range is a
-- real option for a hunter, an idea from Forever Deadzone by Thunderz96),
-- everything else rides the red-yellow-green scale.
function R.ZoneColor(m)
  if m and m.zone == "MELEE" and R.hunterMode and m.hostile then return R.BLUE[1], R.BLUE[2], R.BLUE[3] end
  return R.Color(m and m.q)
end

-- 0 = red, 0.5 = yellow, 1 = green
function R.Color(q)
  if not q then return 0.75, 0.75, 0.75 end
  if q < 0 then q = 0 elseif q > 1 then q = 1 end
  local a, b, t
  if q < 0.5 then a, b, t = RED, YELLOW, q / 0.5 else a, b, t = YELLOW, GREEN, (q - 0.5) / 0.5 end
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

local function clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end

-- Quality of a distance for a hunter, smooth so the color glides.
function R.HunterQuality(d)
  local lo, hi = R.edges.min, R.edges.max
  if d <= lo then return 0 end
  if d >= hi then return 0 end
  local inner = lo + 3
  local outer = hi - 5
  if d < inner then return 0.5 + 0.5 * (d - lo) / (inner - lo) end
  if d > outer then return 0.5 + 0.5 * (hi - d) / (hi - outer) end
  return 1
end

function R.HunterZone(d, shoot, melee)
  local lo, hi = R.edges.min, R.edges.max
  if melee == true or (melee == nil and d <= R.MELEE) then return "MELEE" end
  if shoot == true then
    if d < lo + 3 then return "CLOSE" end
    if d > hi - 5 then return "EDGE" end
    return "SWEET"
  end
  if d < lo then return "DEAD" end
  if d >= hi then return "FAR" end
  if shoot == false then
    -- the game says no shot, but the bracket says we're between the edges:
    -- the bracket is coarse, trust the game and lean towards the near edge
    return (d - lo) < (hi - d) and "DEAD" or "FAR"
  end
  if d < lo + 3 then return "CLOSE" end
  if d > hi - 5 then return "EDGE" end
  return "SWEET"
end

-- Final color position for a hunter zone: green in the sweet spot, clear
-- yellow at both edges, red where you cannot shoot.
function R.ZoneQuality(zone, est)
  if zone == "SWEET" then return math.max(R.HunterQuality(est), 0.92) end
  if zone == "CLOSE" or zone == "EDGE" then return clamp(R.HunterQuality(est) - 0.15, 0.45, 0.6) end
  return 0
end

-- Measure a unit. Returns a table that the meter draws.
local result = {}
-- Hostile targets: our own bracket ------------------------------------------
-- Measured on the Forever client (see forever-addon-kit by Thunderz, MIT):
--  * C_Spell.IsSpellInRange and CheckInteractDistance answer plain values on
--    hostile targets, in combat too. Interact 3 flips at 8 yards, 4 at 28.
--  * Melee abilities (range 0-0) answer "in range" at ANY distance, so they
--    must never be used to find melee. Only a 5 yard item check (when the
--    client answers it) or a recent main-hand swing can say "melee".
--  * Only some item checks answer (20, 30, 35 yards seen); the rest return
--    nil and are skipped, never treated as "out of range".
-- LibRangeCheck mixes nil answers into a binary search, which goes wrong
-- when items don't answer, so hostile targets use this instead.
R.ITEMS = {
  [3] = { 42732 }, [5] = { 37727 }, [8] = { 34368, 33278 }, [10] = { 32321 }, [15] = { 33069 },
  [20] = { 10645 }, [25] = { 24268, 41509, 31463 }, [30] = { 835, 7734, 34191 },
  [35] = { 24269, 18904 }, [40] = { 28767 }, [45] = { 23836 },
}
R.INTERACT = { [3] = 8, [4] = 28 }

local function ask(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if not ok then return nil end
  v = plain(v)
  if v == 1 or v == true then return true end
  if v == 0 or v == false then return false end
  return nil
end
R.Ask = ask

local itemInRange = (C_Item and C_Item.IsItemInRange) or IsItemInRange
-- Items the client never answers for are skipped after a while (rechecked
-- every 30 seconds), so dozens of nameplates stay cheap.
local silent, silentSince = {}, {}
function R.Within(yards, unit)
  local list = R.ITEMS[yards]
  if not list then return nil end
  local now = GetTime()
  for i = 1, #list do
    local id = list[i]
    local n = silent[id] or 0
    if n < 20 or now - (silentSince[id] or 0) > 30 then
      local v = ask(itemInRange, id, unit)
      if v ~= nil then
        silent[id] = 0
        return v
      end
      silent[id] = n + 1
      if silent[id] >= 20 then silentSince[id] = now end
    end
  end
  return nil
end

-- melee landing: a main-hand auto attack in the last swing and a bit
R.lastSwing, R.swingLength = -100, 0
ns:On("PLAYER_SWING", function(_, length, kind)
  length, kind = plain(length), plain(kind)
  if (kind == 0 or kind == nil) and type(length) == "number" then
    R.lastSwing, R.swingLength = GetTime(), length
  end
end)
function R.SwingRecent()
  return GetTime() - R.lastSwing < (R.swingLength or 0) + 0.5
end

-- lowest and highest the distance can be, from every check that answers
function R.HostileBracket(unit)
  local lo, hi = 0, nil
  local answered = false
  local function know(yards, inside)
    if inside == nil then return end
    answered = true
    if inside then
      if not hi or yards < hi then hi = yards end
    elseif yards > lo then
      lo = yards
    end
  end
  for yards in pairs(R.ITEMS) do know(yards, R.Within(yards, unit)) end
  for index, yards in pairs(R.INTERACT) do know(yards, ask(CheckInteractDistance, unit, index)) end
  if not answered then return nil, nil end
  if hi and lo > hi then return nil, nil end -- checks disagree: better unknown than wrong
  return lo, hi
end

function R.Measure(unit, out)
  out = out or result
  wipe(out)
  out.unit = unit
  if not UnitExists(unit) then out.zone = "NONE"; return out end
  local dead = UnitIsDeadOrGhost(unit)
  out.dead = plain(dead) and true or false
  out.hostile = plain(UnitCanAttack("player", unit)) and true or false

  local minR, maxR
  local shoot, melee
  if out.hostile then
    minR, maxR = R.HostileBracket(unit)
    if R.hunterMode and R.known.AUTO_SHOT ~= false then
      shoot = R.SpellInRange(R.SPELL.AUTO_SHOT, unit)
    end
    local lo, hi = R.edges.min, R.edges.max
    if shoot == true then
      if not minR or minR < lo then minR = lo end
      if not maxR or maxR > hi then maxR = hi end
      if minR > maxR then minR, maxR = lo, hi end -- a check disagreed: trust Auto Shot
    elseif shoot == false then
      local near = ask(CheckInteractDistance, unit, 4) -- 28 yards
      if near == true or (maxR and maxR <= lo) then
        -- inside 28 but no shot: closer than the minimum
        if not maxR or maxR > lo then maxR = lo end
        if minR and minR > maxR then minR = 0 end
        minR = minR or 0
      elseif near == false or (minR and minR >= hi) then
        -- outside 28 and no shot: past the maximum
        if not minR or minR < hi then minR = hi end
        if maxR and maxR <= minR then maxR = nil end
      end
    end
    if maxR and maxR <= lo then
      local five = R.Within(5, unit)
      if five == true then melee = true
      elseif five == false then melee = false
      else melee = R.SwingRecent() end
      if melee then minR, maxR = 0, math.min(maxR, R.MELEE)
      elseif minR and minR < R.MELEE and five == false then minR = R.MELEE end
    end
  else
    minR, maxR = R.Bracket(unit)
  end
  if minR and maxR and minR > maxR then minR, maxR = maxR, minR end
  out.min, out.max, out.shoot, out.melee = minR, maxR, shoot, melee

  if not minR then
    out.zone = "UNSURE"; out.est = nil
  else
    local est
    if maxR then est = (minR + maxR) / 2 else est = minR + 4 end
    out.est = clamp(est, 0, R.SCALE_MAX)
    if R.hunterMode and out.hostile then
      out.zone = R.HunterZone(out.est, shoot, melee)
      out.q = R.ZoneQuality(out.zone, out.est)
    else
      -- other classes, and friendly targets: green close, red far
      local reach = 40
      if not maxR or minR >= reach then out.zone = "FAR"; out.q = 0
      elseif est > 30 then out.zone = "EDGE"; out.q = 0.5 + 0.5 * (reach - est) / 10
      else out.zone = "NEAR"; out.q = 1 end
    end
  end
  out.text = R.Text(minR, maxR)
  return out
end

function R.Text(minR, maxR)
  if not minR then return "??" end
  if not maxR then return minR .. "+" end
  if minR == maxR then return tostring(minR) end
  return minR .. "-" .. maxR
end

-- Pet tether: distance to pet and whether Mend Pet reaches it.
local petOut = {}
function R.Pet()
  wipe(petOut)
  if not UnitExists("pet") then return nil end
  local minR, maxR = R.Bracket("pet")
  petOut.min, petOut.max = minR, maxR
  petOut.text = R.Text(minR, maxR)
  if R.known.MEND_PET then petOut.mend = R.SpellInRange(R.SPELL.MEND_PET, "pet") end
  local d = minR and (maxR and (minR + maxR) / 2 or minR + 5) or nil
  petOut.est = d
  if petOut.mend == false then petOut.q = 0
  elseif d then petOut.q = d <= 20 and 1 or (d <= 35 and 0.5 or 0)
  else petOut.q = nil end
  return petOut
end
