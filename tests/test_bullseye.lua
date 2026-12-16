-- Usage: lua5.1 tests/test_bullseye.lua <path to Bullseye folder>
package.path = "tests/?.lua;" .. package.path
local dir = arg[1] or "Bullseye"
local W = dofile("tests/mock.lua")
-- reproduce Thomas's client: THICKOUTLINE and the Friz font path rejected
W.rejectFlags = os.getenv("REJECT") or "THICK"
W.missingFonts = { ["Fonts\\FRIZQT__.TTF"] = os.getenv("NOFRIZ") and true or nil }

local pass, fail = 0, 0
local function check(name, cond, extra)
  if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. name .. (extra and ("  [" .. tostring(extra) .. "]") or "")) end
end

local ns = {}
-- the real libraries first
local okLib, errLib = pcall(W.load, dir, { "libs/LibStub/LibStub.lua", "libs/LibRangeCheck-3.0/LibRangeCheck-3.0.lua" }, "Bullseye", ns)
check("LibRangeCheck loads on a Forever client", okLib, errLib)
W.load(dir, { "Core.lua", "Range.lua", "Meter.lua", "Plates.lua", "Coach.lua", "Alerts.lua", "Options.lua", "SelfTest.lua" }, "Bullseye", ns)

W.fire("ADDON_LOADED", "Bullseye")
check("settings created", BullseyeDB and BullseyeDB.settings and ns.S.enabled == true)
check("hunter detected", ns.isHunter)

local allChat = {}
local origAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) table.insert(allChat, m); origAdd(self, m) end
-- swap the library's bracket for the fake world's (spells stay real mocks)
local function distOf(u) if W.plates[u] then return W.plates[u].dist end if u == "pet" then return W.petDist end if u == "mouseover" then return W.moDist or 12 end return W.dist end
ns.Range.lib.GetRange = function(_, unit) if not UnitExists(unit) then return nil end return W.bracket(distOf(unit)) end

W.fire("PLAYER_LOGIN")
check("welcome printed", #W.chat >= 1)
check("auto shot edges read from game", ns.Range.edges.fromGame and ns.Range.edges.min == 8 and ns.Range.edges.max == 35)
local f = BullseyeMeter
check("meter frame exists", f ~= nil)

local R = ns.Range
local function at(d, combat)
  W.dist = d; W.combat = combat or false
  W.run(0.3)
  return R.Measure("target")
end

-- zones across the whole range
-- realistic Forever answers: interact 8 and 28, items 20/30/35, Auto Shot 8-35,
-- and melee spells that say "in range" at any distance (must be ignored)
local cases = {
  { 2, "DEAD", "0-8" }, { 6, "DEAD", "0-8" }, { 9, "SWEET", "8-20" }, { 17, "SWEET", "8-20" }, { 22, "SWEET", "20-28" },
  { 32, "EDGE", "30-35" }, { 38, "FAR", "35+" }, { 60, "FAR", "35+" },
}
for _, c in ipairs(cases) do
  local m = at(c[1])
  check("zone at " .. c[1] .. " yd is " .. c[2] .. " " .. c[3], m.zone == c[2] and m.text == c[3], m.zone .. " text=" .. tostring(m.text))
  check("not stuck on melee at " .. c[1] .. " yd", m.zone ~= "MELEE")
end

-- colors: red in the dead zone, green in the sweet spot, yellow at the edge
local m = at(6); local r, g = R.Color(m.q)
check("dead zone is red", r > 0.9 and g < 0.3, string.format("%.2f %.2f", r, g))
m = at(22); r, g = R.Color(m.q)
check("sweet spot is green", g > 0.9 and r < 0.5, string.format("%.2f %.2f", r, g))
m = at(32); r, g = R.Color(m.q)
check("max range is yellow-ish", r > 0.6 and g > 0.7, string.format("%.2f %.2f", r, g))

-- the number shows the bracket, and the color glides there
at(22); W.run(1)
check("meter shows bracket text", f.num.text == "20-28", f.num.text)
check("label says sweet spot", f.label.text == "SWEET SPOT", f.label.text)
check("number color is green after glide", f.num.color[2] > 0.9 and f.num.color[1] < 0.5)
check("marker drawn", f.marker.shown)
check("pop played on entering the sweet spot", (W.pops or 0) >= 1)
check("flash texture hidden when not playing", not f.flash.shown)
check("Range module fully loaded despite removed events", type(R.Measure) == "function" and type(R.Color) == "function")

at(60); W.run(0.5)
check("out of range text", f.num.text == "35+", f.num.text)
check("out of range label", f.label.text == "OUT OF RANGE", f.label.text)

-- dead zone in combat: screen edge alarm + sound, once
W.sounds = {}
W.fire("PLAYER_REGEN_DISABLED")
at(20, true); W.run(3)
W.sounds = {}
at(6, true); W.run(1)
check("edge alarm shown in the dead zone in combat", BullseyeEdge and BullseyeEdge.shown)
local warn = 0; for _, s in ipairs(W.sounds) do if s == 8959 then warn = warn + 1 end end
check("raid warning sound once", warn == 1, warn)
at(20, true); W.run(6)
check("edge alarm hidden again", not BullseyeEdge.shown)
local back = 0; for _, s in ipairs(W.sounds) do if s == 856 then back = back + 1 end end
check("back-in-range chime", back == 1, back)
W.chat = {}
W.combat = false
W.fire("PLAYER_REGEN_ENABLED")
local report = W.chat[#W.chat] or ""
check("fight report printed", report:find("of the fight in shooting range"), report)
check("one dead zone slip counted", report:find("1 dead zone slip,"), report)
check("stats saved", ns.stats.fights == 1 and ns.stats.best > 50, ns.stats.best)

-- no alarm out of combat
at(6, false); W.run(1)
check("no alarm out of combat", not BullseyeEdge.shown)

-- secret values: spells hidden, meter keeps working from the bracket
W.secretSpells = true
m = at(22, true)
check("secret spell answers count as unknown", m.shoot == nil)
check("still a zone from the bracket", m.zone == "SWEET", m.zone)
W.secretSpells = false
W.combat = false

-- secret bracket: unknown, no error
local old = R.lib.GetRange
R.lib.GetRange = function() return W.SECRET, W.SECRET end
local ok, res = pcall(R.Measure, "target")
check("secret bracket does not error", ok, res)
W.secretAll = true
ok, res = pcall(R.Measure, "target")
check("secret bracket: Auto Shot alone still says sweet spot", ok and res.zone == "SWEET" and res.text == "8-35", ok and res.text)
W.secretSpells = true
ok, res = pcall(R.Measure, "target")
check("everything secret is unsure", ok and res.zone == "UNSURE" and res.text == "??", ok and res.zone)
W.secretSpells = false; W.secretAll = false
R.lib.GetRange = old

-- pet tether
W.petDist = 12; at(20); W.run(0.2)
check("pet distance shown", f.pet.text == "Pet 10-15", f.pet.text)
W.petDist = 30; W.run(0.2)
check("pet out of mend range warned", f.pet.text == "Pet OUT OF MEND RANGE", f.pet.text)
W.petDist = 10

-- no target: hidden when locked, placeholder when unlocked
W.hasTarget = false; ns.S.locked = true; W.run(0.2)
check("hidden with no target when locked", not f.shown)
ns.S.locked = false; W.run(0.2)
check("placeholder when unlocked", f.shown and f.num.text == "--")
ns.S.locked = true
W.hasTarget = true

-- talents that add range move the zones
W.SPELLS[75] = { 8, 41 }
W.fire("SPELLS_CHANGED")
check("hawk eye style range bump picked up", R.edges.max == 41)
m = at(37)
check("37 yd is now max range, not out", m.zone == "EDGE" or m.zone == "SWEET", m.zone)
W.SPELLS[75] = { 8, 35 }; W.fire("SPELLS_CHANGED")

-- blocked item checks switch to spells only
W.fire("ADDON_ACTION_BLOCKED", "Bullseye", "IsItemInRange")
check("blocked action flips to spells-only", R.itemsBlocked)

-- demo sweep visits every zone
SlashCmdList.BULLSEYE("test")
local seen = {}
for _ = 1, 400 do W.run(0.05); seen[f.label.text] = true end
SlashCmdList.BULLSEYE("test")
check("demo shows dead zone", seen["DEAD ZONE  step back!"])
check("demo shows sweet spot", seen["SWEET SPOT"])
check("demo shows out of range", seen["OUT OF RANGE"])

-- other classes get a simple near/far meter
W.class = "MAGE"; ns.isHunter = false; R.Refresh()
m = at(20)
check("mage gets IN RANGE", m.zone == "NEAR", m.zone)
W.class = "HUNTER"; ns.isHunter = true; R.Refresh()

-- slash commands
SlashCmdList.BULLSEYE("scale 1.4"); check("scale set", ns.S.scale == 1.4)
SlashCmdList.BULLSEYE("unlock"); check("unlock", ns.S.locked == false)
SlashCmdList.BULLSEYE("lock"); check("lock", ns.S.locked == true)
W.chat = {}
SlashCmdList.BULLSEYE("selftest")
check("selftest saved", BullseyeDB.selftest and #BullseyeDB.selftest.results >= 5)
SlashCmdList.BULLSEYE("help")
check("help lists commands", #W.chat > 5)

-- melee is blue (Raptor Strike range), not red
W.dist = 2; W.fire("PLAYER_SWING", 2.0, 0)
m = R.Measure("target"); W.run(0.3)
local mr, mg, mb = R.ZoneColor(m)
check("melee is blue", mb > 0.9 and mr < 0.4, string.format("%.2f %.2f %.2f", mr, mg, mb))
check("meter number turns blue in melee", f.num.color[3] > 0.9 and f.num.color[1] < 0.4)
check("melee label", f.label.text == "MELEE  Raptor Strike range", f.label.text)

-- in the dead zone and not swinging: not melee, even though Raptor Strike says yes
W.run(3); m = at(4)
check("0-8 without a landing swing is dead zone", m.zone == "DEAD", m.zone)

-- slim bar style
SlashCmdList.BULLSEYE("compact")
at(6); W.run(0.5)
check("compact: big number hidden", not f.num.shown and not f.icon.shown and f.fill.shown)
check("compact: one line of text", f.compactText.text == "DEAD ZONE   0-8 yd", f.compactText.text)
at(22); W.run(0.5)
check("compact: sweet spot line", f.compactText.text == "SWEET SPOT   20-28 yd", f.compactText.text)
check("compact: fill is green", f.fill.color[2] > f.fill.color[1])
SlashCmdList.BULLSEYE("full")
W.run(0.2)
check("full: big number back", f.num.shown and not f.fill.shown)

-- yardage on the enemy: nameplates and the target portrait
W.plates.nameplate1 = { dist = 22, hostile = true }
W.plates.nameplate2 = { dist = 6, hostile = true }
W.plates.nameplate3 = { dist = 12, hostile = false }
W.plates.nameplate4 = { dist = 12, hostile = true, forbidden = true }
W.targetPlate = "nameplate1"; W.dist = 22
for i = 1, 4 do W.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
W.run(0.5)
local P = ns.Plates
local h1 = P and ns.Plates and (function() for u, h in pairs({}) do end end)
local function holder(u) return W.plateFrames[u] and (function() for _, fr in ipairs(W.frames) do if fr.parent == W.plateFrames[u] then return fr end end end)() end
local t1, t2, t3, t4 = holder("nameplate1"), holder("nameplate2"), holder("nameplate3"), holder("nameplate4")
check("target nameplate shows yardage", t1 and t1.shown and t1.text.text == "20-28 yd", t1 and t1.text.text)
check("target nameplate is green", t1 and t1.text.color[2] > 0.9)
check("other enemy plate shows yardage", t2 and t2.shown and t2.text.text == "0-8", t2 and t2.text.text)
check("dead zone plate is red", t2 and t2.text.color[1] > 0.9 and t2.text.color[2] < 0.3)
check("friendly plate left alone", not t3 or not t3.shown)
check("forbidden plate untouched", t4 == nil)
W.plates.nameplate2.dist = 22; W.run(0.5)
check("plate updates live", t2.text.text == "20-28", t2.text.text)
ns.S.platesAll = false; ns.Meter.ApplySettings(); W.run(0.5)
check("target-only mode hides other plates", t1.shown and not t2.shown)
ns.S.platesAll = true; ns.Meter.ApplySettings(); W.run(0.5)
check("rescan restores plates", t2.shown)
W.fire("NAME_PLATE_UNIT_REMOVED", "nameplate2"); W.run(0.3)
check("removed plate hidden", not t2.shown)
check("portrait shows yardage", BullseyePortrait and BullseyePortrait.shown and BullseyePortrait.text.text == "20-28", BullseyePortrait and BullseyePortrait.text.text)
ns.S.portrait = false; W.run(0.3)
check("portrait can be turned off", not BullseyePortrait.shown)
ns.S.portrait = true
W.plates = {}; W.targetPlate = nil

-- shot coach: Auto Shot timer, move / stand still, not-shooting alert
local CB = function() return BullseyeCoach end
W.plates = {}; W.hasTarget = true; W.hostile = true; ns.S.locked = true
m = at(22, true)
W.fire("PLAYER_REGEN_DISABLED")
W.fire("PLAYER_SWING", 3.0, 2)
W.run(1.0)
check("coach bar shows after a shot", CB() and CB().shown and CB().phase == "MOVE", CB() and CB().phase)
check("coach says MOVE early in the swing", CB().text.text == "MOVE", CB().text.text)
W.run(1.7)
check("coach says STAND STILL at the end", CB().phase == "STILL", CB().phase)
W.moving = true; W.run(0.1)
check("coach says STOP when moving during the aim", CB().phase == "STOP", CB().phase)
W.moving = false
W.fire("PLAYER_SWING", 3.0, 2); W.run(0.5)
check("next shot restarts the bar", CB().phase == "MOVE")
W.sounds = {}
W.run(5) -- no more shots: Auto Shot stopped while the target is in range
check("NOT SHOOTING alert when in range and idle", CB().phase == "IDLE" and CB().text.text:find("NOT SHOOTING"), CB().phase)
local rw = 0; for _, x in ipairs(W.sounds) do if x == 8959 then rw = rw + 1 end end
check("idle alert sounds once", rw == 1, rw)
W.fire("PLAYER_SWING", 3.0, 2); W.run(0.2)
check("a shot clears the alert", CB().phase == "MOVE", CB().phase)
W.run(5); W.casting = true; W.run(1.5)
check("no idle alert while casting Aimed Shot", CB().phase ~= "IDLE", CB().phase)
W.casting = false; W.run(1.5)
check("idle again after the cast", CB().phase == "IDLE", CB().phase)
at(60, true); W.run(1)
check("no idle alert when out of range", CB().phase ~= "IDLE", tostring(CB().phase))
W.fire("STOP_AUTOREPEAT_SPELL"); C_ = nil
at(22, true); W.run(1.5)
W.chat = {}
W.combat = false
W.fire("PLAYER_REGEN_ENABLED")
local rep2 = W.chat[#W.chat] or ""
check("fight report counts idle seconds", rep2:find("in range but not shooting"), rep2)
ns.S.coach = false; W.run(0.2)
check("coach can be turned off", not CB().shown)
ns.S.coach = true

-- a paladin on a fresh install sees the placeholder at once, then a meter
W.class = "PALADIN"; ns.isHunter = false; R.Refresh(); ns.S.locked = false
W.hasTarget = false; W.run(0.2)
check("paladin: placeholder visible with no target", f.shown and f.num.text == "--")
W.hasTarget = true; W.hostile = true; m = at(22)
check("paladin: meter shows on a hostile target", f.shown and f.num.text == "20-28" and f.label.text == "IN RANGE", f.num.text .. "/" .. f.label.text)
W.hostile = false; W.run(0.3)
check("paladin: meter shows on a friendly target", f.shown)
W.hostile = true
SlashCmdList.BULLSEYE("status")
check("status command reports", allChat[#allChat]:find("meter: showing") or allChat[#allChat - 1]:find("meter: showing"))

local errs = 0
for _, line in ipairs(allChat) do if line:find("error in") then errs = errs + 1; print("  chat error: " .. line) end end
check("no errors reported in chat", errs == 0, errs)

print(string.format("%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
