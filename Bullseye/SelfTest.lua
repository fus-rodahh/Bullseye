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
  add("Knows Raptor Strike", R.known.RAPTOR_STRIKE)
  add("Knows Mend Pet", R.known.MEND_PET)
  if UnitExists("target") then
    local minR, maxR = R.Bracket("target")
    add("Target bracket", minR ~= nil, R.Text(minR, maxR) .. " yd")
    add("Auto Shot in range", R.SpellInRange(R.SPELL.AUTO_SHOT, "target"))
    add("Raptor Strike in range", R.SpellInRange(R.SPELL.RAPTOR_STRIKE, "target"))
    if not inCombat then -- in combat some clients block this on enemies
      local okI, vI = pcall(CheckInteractDistance, "target", 4)
      local v = nil
      if okI and ns.plain(vI) ~= nil then v = vI and true or false end
      add("Interact check (28 yd)", v, okI and nil or "blocked")
    end
  else
    ns.Print("pick a target for the range part of the test.")
  end
  add("Item checks blocked this session", R.itemsBlocked)
  BullseyeDB.selftest = { at = time(), build = build, inCombat = inCombat, results = out }
  ns.Print("saved to BullseyeDB.selftest.")
end
