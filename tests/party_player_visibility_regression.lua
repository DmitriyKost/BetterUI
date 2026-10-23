local sourcePath = assert(arg[1], "Pass UnitFrames.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find("unitFramesHidePlayerPartyFrame", 1, true), "Party-player visibility setting is not used")
assert(source:find("IsInRaid() or not IsInGroup()", 1, true), "Raid and solo states are not excluded")
assert(source:find('name:find("^CompactPartyFrameMember")', 1, true), "Visibility is not restricted to compact party members")
assert(source:find('unit == "player"', 1, true), "Visibility is not restricted to the player unit")
assert(source:find("frame:EnableMouse(false)", 1, true), "Invisible party frame remains mouse-interactive")
assert(source:find("HideNativeRegion(party.title)", 1, true), "Party title is not hidden by the reskin")
assert(source:find("HideNativeRegion(frame.readyCheckIcon, true)", 1, true),
	"Ready check ignores the hidden player frame's alpha")
assert(source:find("RestoreNativeRegion(frame.readyCheckIcon)", 1, true),
	"Ready check is not restored with the player party frame")
assert(not source:find("CompactUnitFrame_UpdateAuras%(", 1), "BetterUI drives native compact-frame aura updates")
assert(not source:find("LayoutCompactPartyMembers", 1, true), "BetterUI still competes with Blizzard party layout")
assert(not source:find('hooksecurefunc(party, "updateLayoutFunc"', 1, true),
	"BetterUI still reacts to native party relayouts by changing layout")
assert(not source:find("member:ClearAllPoints()", 1, true), "BetterUI clears protected party anchors")
assert(not source:find("CompactUnitFrame_SetUnit%(", 1), "BetterUI rebinds protected compact unit frames")
assert(not source:find("CompactPartyFrame:UpdateLayout%(", 1), "BetterUI drives protected party layout")
print("PASS party player visibility: party-only alpha hide, native anchor/order ownership, raid exclusion, no unit rebinding")
