-- A few map props must be stepped on although their item type blocks walking
-- (drawers and chests that players have to cross, some of them quest props
-- with action or unique ids). A type-level change would free every drawer and
-- chest in the world, so these exact items get the custom attribute
-- "Walkable"; Tile::hasSolidBlocker() (tile.cpp) ignores items that carry it.
-- Idempotent: runs on every boot, like startup_quest_map_repair.lua.

local ev = GlobalEvent("walkableProps")

local WALKABLE = {
	{ pos = Position(32389, 32218, 7), itemid = 2434 }, -- drawers, Thais
	{ pos = Position(32388, 32221, 6), itemid = 2472 }, -- chest, Thais
}

function ev.onStartup()
	local tagged = 0
	for _, entry in ipairs(WALKABLE) do
		local tile = Tile(entry.pos)
		local item = tile and tile:getItemById(entry.itemid)
		if item then
			item:setCustomAttribute("Walkable", 1)
			tagged = tagged + 1
		else
			print(">> [walkableProps] WARNING: item " .. entry.itemid .. " not found at "
				.. entry.pos.x .. "," .. entry.pos.y .. "," .. entry.pos.z)
		end
	end
	print(">> [walkableProps] " .. tagged .. "/" .. #WALKABLE .. " props walkable")
	return true
end

ev:type("startup")
ev:register()
