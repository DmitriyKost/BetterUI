local sourcePath = assert(arg[1], "Pass UnitFrames.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find("unitFramesHidePlayerPartyFrame", 1, true), "Party-player visibility setting is not used")
assert(source:find("IsInRaid() or not IsInGroup()", 1, true), "Raid and solo states are not excluded")
assert(source:find('name:find("^CompactPartyFrameMember")', 1, true), "Visibility is not restricted to compact party members")
assert(source:find('unit == "player"', 1, true), "Visibility is not restricted to the player unit")
assert(source:find("frame:EnableMouse(false)", 1, true), "Invisible party frame remains mouse-interactive")
assert(source:find("local function LayoutCompactPartyMembers(skipPlayer)", 1, true), "Remaining party frames are not compacted")
assert(source:find('if not (skipPlayer and unit == "player") then', 1, true), "Compaction does not skip only the player")
assert(source:find("if InCombatLockdown() then Feature._pendingApply = true; return end", 1, true),
	"Protected party anchors are not deferred during combat")
assert(source:find('hooksecurefunc(party, "updateLayoutFunc", QueuePartyPlayerLayout)', 1, true),
	"Native party relayouts are not observed through their single shared exit point")
assert(not source:find("CompactUnitFrame_SetUnit%(", 1), "BetterUI rebinds protected compact unit frames")
assert(not source:find("CompactPartyFrame:UpdateLayout%(", 1), "BetterUI drives protected party layout")
print("PASS party player visibility: party-only hide, compact anchors, raid exclusion, no unit rebinding")
