-- Runs the real Bullseye code in the mock client and writes scene.json with
-- the meter's text, colors and ruler layout at chosen distances.
-- Usage (from the Bullseye project root): lua5.1 mockups/src/dump.lua Bullseye > mockups/src/scene.json
local dir = arg[1] or "Bullseye"
local W = dofile("tests/mock.lua")
local ns = {}
W.load(dir, { "libs/LibStub/LibStub.lua", "libs/LibRangeCheck-3.0/LibRangeCheck-3.0.lua",
  "Core.lua", "Range.lua", "Meter.lua", "Plates.lua", "Alerts.lua", "Options.lua", "SelfTest.lua" }, "Bullseye", ns)
W.fire("ADDON_LOADED", "Bullseye")
local function distOf(u) if u == "pet" then return W.petDist end return W.dist end
ns.Range.lib.GetRange = function(_, unit) return W.bracket(distOf(unit)) end
W.fire("PLAYER_LOGIN")
ns.S.locked = true
local f = BullseyeMeter
local R = ns.Range

local function q(s) return '"' .. tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"') .. '"' end
local function rgb(c) return string.format("[%.3f,%.3f,%.3f]", c[1], c[2], c[3]) end

local out = {}
local function snap(key, d, petD, combat)
  W.dist, W.petDist, W.combat = d, petD or 12, combat or false
  W.run(2)
  local segs = {}
  for _, s in ipairs({ "MELEE", "DEAD", "CLOSE", "SWEET", "EDGE", "FAR" }) do end
  out[#out + 1] = string.format('%s:{"num":%s,"label":%s,"pet":%s,"color":%s,"petColor":%s,"est":%.2f,"min":%s,"max":%s,"edge":%s}',
    q(key), q(f.num.text), q(f.label.text), q(f.pet.text), rgb(f.num.color), rgb(f.pet.color or { 1, 1, 1 }),
    M_est or ns.Meter.state.shown or 0, tostring(R.Measure("target").min or "null"), tostring(R.Measure("target").max or "null"),
    tostring(BullseyeEdge and BullseyeEdge.shown or false))
end
W.fire("PLAYER_REGEN_DISABLED")
snap("sweet", 22, 12, true)
snap("close", 9, 12, true)
snap("edge", 32, 12, true)
snap("dead", 6, 12, true)
W.fire("PLAYER_SWING", 2.0, 0); snap("inmelee", 3, 12, true); W.run(4)
snap("far", 38, 30, true)
-- past 35 with your own position known: walk back from 30 to 41 yards
W.geo = true; W.tx, W.ty = 0, 0; W.px, W.py = 30, 0; W.faceTarget(); W.fire("PLAYER_TARGET_CHANGED"); W.run(0.5)
for i = 1, 44 do W.px = 30 + i * 0.25; W.faceTarget(); W.run(0.05) end
W.dist = 41
snap("far2", 41, 12, true)
W.geo = false
W.chat = {}
snap("sweet", 22, 12, true)
W.run(20)
W.combat = false
W.fire("PLAYER_REGEN_ENABLED")
local report = (W.chat[#W.chat] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
io.write("{" .. table.concat(out, ",") .. string.format(',"edges":[%d,%d],"scaleMax":%d,"melee":%d,"report":%s}',
  R.edges.min, R.edges.max, R.SCALE_MAX, R.MELEE, q(report)) .. "\n")
