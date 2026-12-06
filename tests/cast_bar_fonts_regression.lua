local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/CastBars/PlayerCastBar.lua')); local source = file:read('*a'); file:close()
local start = assert(source:find('local castFontFamilies = {}', 1, true))
local stop = assert(source:find('local function ApplyRuntimeCosmetics(', start, true))
local mode, allocations = false, 0
local alphabets = { 'roman', 'russian', 'korean', 'simplifiedchinese', 'traditionalchinese' }
local base = {}
function base:GetFontObjectForAlphabet(alphabet)
	return { GetFont = function() return alphabet .. '.ttf', alphabet == 'russian' and 10 or 14, 'MONOCHROME' end,
		SetFont = function() error('Mutated a Blizzard font') end }
end
local db = { playerCastBarFontSize = 18, monkResourceCastBarFontSize = 11 }
local ns = { DB = db, IsMonkResourceCastBarEnabled = function() return mode end }
local env = setmetatable({ NS = ns, BetterUIDB = db, SystemFont_NamePlateCastBar = base,
	Clamp = function(value, low, high, fallback) return math.max(low, math.min(high, tonumber(value) or fallback)) end,
	CreateFontFamily = function(name, members)
		allocations = allocations + 1
		local result = { name = name, members = {} }
		for _, member in ipairs(members) do result.members[member.alphabet] = member end
		return result
	end,
}, { __index = _G }); env._G = env
local chunk = assert(loadstring(source:sub(start, stop - 1) .. '\nreturn ApplyTextLayout'))
setfenv(chunk, env); local Apply = chunk()
local function Text()
	local text = {}
	function text:ClearAllPoints() end
	function text:SetPoint() end
	function text:SetJustifyH(value) self.justify = value end
	function text:SetFontObject(font) self.font = font; self.justify = 'LEFT' end
	return text
end
local bar = { Text = Text(), CastTimeText = Text() }
local function Check(size)
	Apply(bar, 200)
	for _, text in ipairs({ bar.Text, bar.CastTimeText }) do
		for _, alphabet in ipairs(alphabets) do
			local member = assert(text.font.members[alphabet])
			assert(member.file == alphabet .. '.ttf' and member.height == size and member.flags == 'MONOCHROME,OUTLINE',
				'Font size/outline or localized face does not match across alphabets')
		end
	end
	assert(bar.Text.justify == 'CENTER' and bar.CastTimeText.justify == 'RIGHT', 'Font binding reset text alignment')
end
Check(18); mode = true; Check(11)
for _ = 1, 20 do Check(11) end
assert(allocations == 2, 'Active-cast refresh reallocates cached font families')
db.monkResourceCastBarFontSize = 13; Check(13)
assert(db.playerCastBarFontSize == 18)
mode = false; Check(18)
mode = true; db.monkResourceCastBarFontSize = nil; Check(12)
db.monkResourceCastBarFontSize = 100; Check(24)
db.monkResourceCastBarFontSize = 1; Check(8)
print('PASS cast fonts: independent normal/resource sizes, five alphabet faces at uniform heights, preserved outline flags, centered name/right timer and cached active-cast refresh')
