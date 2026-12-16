-- Bullseye: /bullseye selftest reports which range checks this client answers.
-- Run it once out of combat and once in combat with a hostile target.
local _, ns = ...
local R = ns.Range

local function show(v)
  if v == true then return "|cff7cff4dyes|r" end
  if v == false then return "|cffff4040no|r" end
  return "|cff999999unknown|r"
end

function ns.SelfTest()
  local out = {}
  local function add(label, v, note)
    out[#out + 1] = { label = label, value = tostring(v), note = note }
    ns.Print(label .. ": " .. show(v) .. (note and (" (" .. tostring(note) .. ")") or ""))
  end
  R.Refresh()
  local build = select(4, GetBuildInfo())
  local inCombat = InCombatLockdown and InCombatLockdown() or false
  ns.Print("self-test " .. ns.VERSION .. ", interface " .. tostring(build) .. (inCombat and ", IN COMBAT" or ", out of combat"))
  add("Hunter mode", R.hunterMode)
  add("Auto Shot range read from the game", R.edges.fromGame, R.edges.min .. " to " .. R.edges.max .. " yd")
  add("Knows Auto Shot", R.known.AUTO_SHOT)
  add("Knows Mend Pet", R.known.MEND_PET)
  if UnitExists("target") then
    local lo, hi = R.HostileBracket("target")
    add("Enemy bracket (items + interact)", lo ~= nil, R.Text(lo, hi) .. " yd")
    add("Auto Shot in range", R.SpellInRange(R.SPELL.AUTO_SHOT, "target"))
    add("Interact 8 yd", R.Ask(CheckInteractDistance, "target", 3))
    add("Interact 28 yd", R.Ask(CheckInteractDistance, "target", 4))
    local parts = {}
    local ys = {}
    for y in pairs(R.ITEMS) do ys[#ys + 1] = y end
    table.sort(ys)
    for _, y in ipairs(ys) do
      local v = R.Within(y, "target")
      parts[#parts + 1] = y .. "=" .. (v == true and "in" or v == false and "out" or "-")
    end
    ns.Print("item checks: " .. table.concat(parts, " "))
    out[#out + 1] = { label = "items", value = table.concat(parts, " ") }
    add("Melee swing landing", R.SwingRecent())
    local m = R.Measure("target", {})
    ns.Print("meter says: " .. tostring(m.text) .. " yd, " .. tostring(m.zone))
  else
    ns.Print("pick an enemy target for the range part of the test.")
  end
  if ns.Coach then
    local C = ns.Coach
    add("Ranged swing seen (shot coach)", C.shotAt ~= nil, C.shotDur and string.format("%.2fs swing", C.shotDur) or "fire an Auto Shot first")
    add("Auto Shot toggle events", C.autoOn ~= nil, C.autoOn == nil and "not seen yet" or (C.autoOn and "on" or "off"))
    add("Movement check", IsPlayerMoving ~= nil or GetUnitSpeed ~= nil)
  end
  add("Item checks blocked this session", R.itemsBlocked)
  BullseyeDB.selftest = { at = time(), build = build, inCombat = inCombat, results = out }
  ns.Print("saved to BullseyeDB.selftest.")
end
