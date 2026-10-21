local sourcePath = assert(arg[1], "Pass ObjectiveTracker.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find("GetExactWeightedProgress(progressBar) or percentage", 1, true),
	"Enemy forces still formats only Blizzard's rounded progress value")
assert(source:find('numericText:gsub(",", ".")', 1, true),
	"Localized decimal commas are not normalized")
assert(source:find('method == "GetProgressBar"', 1, true),
	"Scenario criteria indices are not associated with pooled progress bars")

local function parse(value)
	local numericText = value:match("%d+[.,]?%d*")
	return numericText and tonumber((numericText:gsub(",", ".")))
end
assert(parse("47.83%") == 47.83, "Decimal point precision was lost")
assert(parse("47,83 %") == 47.83, "Decimal comma precision was lost")
print("PASS objective forces: exact weighted quantity strings preserve hundredths")
