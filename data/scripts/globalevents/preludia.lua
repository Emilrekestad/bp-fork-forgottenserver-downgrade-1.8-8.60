-- Puts Preludia, the helper of the test world, in the temples at every start (Emil, 29 Dec 2026).
-- She gives levels, money and skills to everybody who asks: data/npc/scripts/Preludia.lua.
-- The map and the spawn file are not touched.
--
-- She stands only in the world with her own name: `worldName = "Preludia"` in config.lua. So she
-- can never be in the real world by mistake. To take her away earlier: ACTIVE = false and a restart.
local ACTIVE = true
local NAME = "Preludia"
local WORLD = "Preludia"

-- Her square, counted from the temple's own, and where she looks. She never walks. Not in the way:
-- never on a square players land on, and not in a door or in front of stairs.
local TEMPLES = {
	{ "Rookgaard", 3, 0, DIRECTION_WEST },
	{ "Thais", 2, 2, DIRECTION_WEST },
	{ "Carlin", 2, 1, DIRECTION_WEST },
	{ "Venore", 2, -2, DIRECTION_SOUTH },
	{ "Ab'Dendriel", 2, 0, DIRECTION_WEST },
	{ "Kazordoon", -2, 2, DIRECTION_EAST },
	{ "Edron", 2, 3, DIRECTION_WEST },
	{ "Darashia", 2, 1, DIRECTION_WEST },
	{ "Ankrahmun", 3, 0, DIRECTION_WEST },
	{ "Port Hope", -2, 0, DIRECTION_EAST },
	{ "Liberty Bay", 3, -1, DIRECTION_WEST },
	{ "Svargrond", 3, 0, DIRECTION_WEST },
}

local function isTestWorld()
	local file = io.open("config.lua", "r")
	if not file then
		return false
	end
	local name
	for line in file:lines() do
		name = name or line:match('^%s*worldName%s*=%s*"([^"]+)"')
	end
	file:close()
	return name == WORLD
end

local start = GlobalEvent("PreludiaStart")
function start.onStartup()
	if not ACTIVE or not isTestWorld() then
		print(">> Preludia: off")
		return true
	end
	local placed, missing = 0, {}
	for _, temple in ipairs(TEMPLES) do
		local name, x, y, direction = unpack(temple)
		local town = Town(name)
		local at = town and town:getTemplePosition()
		local square = at and Position(at.x + x, at.y + y, at.z)
		local tile = square and Tile(square)
		local npc = tile and not tile:hasFlag(TILESTATE_BLOCKSOLID) and Game.createNpc(NAME, square, false, true)
		if npc then
			npc:setMasterPos(square, 0)
			npc:setDirection(direction)
			placed = placed + 1
		else
			missing[#missing + 1] = name
		end
	end
	print(">> Preludia: in " .. placed .. " temples" .. (#missing > 0 and ", NOT IN " .. table.concat(missing, ", ") or ""))
	return true
end
start:register()
