-- The stone plate in the Thais depot where everyone lands after an event or a raid
-- (Emil 2026-12-29: "make it clear that this is where they leave arenas").
-- Same square as ArenaEvents.config.exit and Raids.EXIT. Set out at every start, so
-- the map is not touched. The picture (50308) is in every client already.
local PLATE = 50308
local CARPET = 17396

local function setPlate(pos)
	local tile = Tile(pos)
	if not tile or tile:getItemById(PLATE) then
		return
	end
	-- A new flat item is put under the ones already there: lift the carpet, lay it back under the plate.
	local carpet = tile:getItemById(CARPET)
	if carpet then
		carpet:remove()
	end
	local plate = Game.createItem(PLATE, 1, pos)
	if carpet then
		Game.createItem(CARPET, 1, pos)
	end
	if not plate then
		print("[ArenaEvents] the landing plate could not be placed")
		return
	end
	plate:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "a")
	plate:setAttribute(ITEM_ATTRIBUTE_NAME, "landing stone")
	plate:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "This is where you arrive when you leave an arena or a raid.")
end

local boot = GlobalEvent("ArenaLandingPlate")
function boot.onStartup()
	setPlate(ArenaEvents.config.exit)
	return true
end
boot:type("startup")
boot:register()
