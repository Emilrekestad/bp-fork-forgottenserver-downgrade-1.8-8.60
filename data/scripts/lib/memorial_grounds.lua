-- Memorial Grounds, the place by the sea east of Northport (Emil 2026-12-25: one
-- place where "vi minns våra slagna hjältar", instead of a memorial in every town).
--
-- * Twelve stones carry the names of the twelve players who fell last, from level
--   50. A new name takes the oldest stone. Nobody has two stones.
-- * Anyone may lay one flower a day, at any stone but their own. It lies there for
--   a day, and the one who fell is told who laid it.
-- * The golden memorial opens the Book of the Fallen: the deaths of today, and the
--   highest fall of every month, kept for ever.
--
-- player_deaths keeps five rows per player, so the falls have a table of their own.
-- The map carries the action ids of the memorial and the stones.

MemorialGrounds = MemorialGrounds or {}
local MG = MemorialGrounds

MG.MEMORIAL_AID = 61770
MG.STONE_AID = 61771
MG.MIN_LEVEL = 50
MG.DAY = 24 * 60 * 60 -- how long a flower lies and a candle burns
MG.BOOK_MONTHS = 24

local SHOW_AID = 61603 -- only for show: nobody can take it (lib/arena_events.lua)
local STONE_ID, FOOT_ID, FLOWER_ID, CANDLE_ID, BOOK_ID = 22162, 1984, 3661, 27605, 2819
local MEMORIAL = { { 32511, 31518 }, { 32512, 31519 }, { 32513, 31520 } }
local MEMORIAL_Y, Z = 31617, 7

-- The stones nearest to the flame are filled first. A coffin is two
-- squares: the head carries the name, flowers lie on the foot, one square south.
MG.STONES = {}
for _, y in ipairs({ 31624, 31627, 31630 }) do
	for _, x in ipairs({ 32509, 32515, 32507, 32517 }) do
		MG.STONES[#MG.STONES + 1] = Position(x, y, Z)
	end
end

local stones = {} -- [slot] = { playerId, name, level, vocation, killer, words, at, flowers, lastFrom, lastFlowerAt }
local months = {} -- ["2026-12"] = the highest fall of that month
local today = { day = "", deaths = 0 }

local function midnight(now)
	local date = os.date("*t", now)
	return os.time({ year = date.year, month = date.month, day = date.day, hour = 0 })
end

local function countDeath(now)
	local day = os.date("%Y-%m-%d", now)
	if today.day ~= day then
		today.day, today.deaths = day, 0
	end
	return today
end

local function readFall(id)
	return {
		playerId = result.getNumber(id, "player_id"), name = result.getString(id, "name"),
		level = result.getNumber(id, "level"), vocation = result.getString(id, "vocation"),
		killer = result.getString(id, "killer"), words = result.getString(id, "words"),
		at = result.getNumber(id, "fallen_at"), flowers = 0, lastFlowerAt = 0,
	}
end

local function eachRow(sql, callback)
	local id = db.storeQuery(sql)
	if not id then
		return
	end
	repeat
		callback(id)
	until not result.next(id)
	result.free(id)
end

--- "level 143 elite knight", or "level 143" for somebody without a vocation.
local function rank(fall)
	return "level " .. fall.level .. (fall.vocation ~= "" and " " .. fall.vocation or "")
end

local function stoneText(fall)
	if not fall then
		return "There is no name on it yet."
	end
	local lines = { string.format("Here rests %s, %s.", fall.name, rank(fall)) }
	local date = tonumber(os.date("%d", fall.at)) .. os.date(" %B", fall.at)
	if fall.killer ~= "" then
		lines[#lines + 1] = string.format("Slain by %s on %s.", fall.killer, date)
	else
		lines[#lines + 1] = string.format("Fell on %s. Nobody saw what happened.", date)
	end
	if fall.words ~= "" then
		lines[#lines + 1] = '"' .. fall.words .. '"'
	end
	if fall.flowers > 0 then
		lines[#lines + 1] = fall.flowers == 1 and string.format("One flower, from %s.", fall.lastFrom)
			or string.format("%d flowers, the last one from %s.", fall.flowers, fall.lastFrom)
	end
	return table.concat(lines, "\n")
end

local function showOnly(tile, itemId, wanted)
	local item = tile:getItemById(itemId)
	if wanted and not item then
		item = Game.createItem(itemId, 1, tile:getPosition())
		if item then
			item:setActionId(SHOW_AID)
		end
	elseif item and not wanted then
		item:remove()
	end
end

--- Writes the name on the stone and puts the flower or the candle on the coffin.
function MG.draw(slot)
	local position = MG.STONES[slot]
	local tile = Tile(position)
	local stone = tile and tile:getItemById(STONE_ID)
	if not stone then
		return false
	end
	local fall, now = stones[slot], os.time()
	if fall and fall.flowers > 0 and now - fall.lastFlowerAt >= MG.DAY then
		fall.flowers = 0
	end
	local front = Tile(Position(position.x, position.y + 1, position.z))
	local text = stoneText(fall)
	for _, part in ipairs({ stone, front and front:getItemById(FOOT_ID) or nil }) do
		part:setAttribute(ITEM_ATTRIBUTE_NAME, "stone coffin")
		part:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, text)
	end

	if front then
		local flower = fall ~= nil and fall.flowers > 0
		showOnly(front, FLOWER_ID, flower)
		showOnly(front, CANDLE_ID, fall ~= nil and not flower and now - fall.at < MG.DAY)
	end
	return true
end

function MG.drawAll()
	local found = 0
	for slot = 1, #MG.STONES do
		if MG.draw(slot) then
			found = found + 1
		end
	end
	return found
end

local function keepMonth(fall)
	local month = os.date("%Y-%m", fall.at)
	local best = months[month]
	if not best or fall.level > best.level then
		months[month] = fall
	end
end

function MG.load()
	db.query([[CREATE TABLE IF NOT EXISTS `memorial_falls` (
		`id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
		`player_id` INT UNSIGNED NOT NULL,
		`name` VARCHAR(40) NOT NULL,
		`level` INT UNSIGNED NOT NULL,
		`vocation` VARCHAR(40) NOT NULL DEFAULT '',
		`killer` VARCHAR(100) NOT NULL DEFAULT '',
		`words` VARCHAR(255) NOT NULL DEFAULT '',
		`month` CHAR(7) NOT NULL,
		`fallen_at` INT UNSIGNED NOT NULL,
		`slot` TINYINT UNSIGNED NULL DEFAULT NULL,
		PRIMARY KEY (`id`),
		KEY `idx_memorial_month` (`month`, `level`),
		KEY `idx_memorial_time` (`fallen_at`),
		KEY `idx_memorial_slot` (`slot`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	db.query([[CREATE TABLE IF NOT EXISTS `memorial_flowers` (
		`id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
		`to_player` INT UNSIGNED NOT NULL,
		`fallen_at` INT UNSIGNED NOT NULL,
		`from_player` INT UNSIGNED NOT NULL,
		`from_name` VARCHAR(40) NOT NULL,
		`laid_at` INT UNSIGNED NOT NULL,
		`seen` TINYINT UNSIGNED NOT NULL DEFAULT 0,
		PRIMARY KEY (`id`),
		KEY `idx_memorial_flowers_to` (`to_player`, `seen`),
		KEY `idx_memorial_flowers_from` (`from_player`, `laid_at`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])

	local now = os.time()
	-- Falls below the level limit are only there to count the deaths of today.
	db.query(string.format("DELETE FROM `memorial_falls` WHERE `level` < %d AND `fallen_at` < %d", MG.MIN_LEVEL, now - 2 * MG.DAY))

	stones, months = {}, {}
	eachRow("SELECT * FROM `memorial_falls` WHERE `slot` IS NOT NULL ORDER BY `id`", function(id)
		local slot = result.getNumber(id, "slot")
		if MG.STONES[slot] then
			stones[slot] = readFall(id)
		end
	end)
	eachRow(string.format([[SELECT f.* FROM `memorial_falls` f
		JOIN (SELECT `month`, MAX(`level`) AS `top` FROM `memorial_falls` WHERE `level` >= %d GROUP BY `month`) m
		ON m.`month` = f.`month` AND m.`top` = f.`level` ORDER BY f.`id`]], MG.MIN_LEVEL), function(id)
		keepMonth(readFall(id))
	end)
	for _, fall in pairs(stones) do
		eachRow(string.format("SELECT `from_name`, `laid_at` FROM `memorial_flowers` WHERE `to_player` = %d AND `fallen_at` = %d AND `laid_at` > %d ORDER BY `id`",
			fall.playerId, fall.at, now - MG.DAY), function(id)
			fall.flowers = fall.flowers + 1
			fall.lastFrom, fall.lastFlowerAt = result.getString(id, "from_name"), result.getNumber(id, "laid_at")
		end)
	end
	countDeath(now)
	eachRow("SELECT COUNT(*) AS `deaths` FROM `memorial_falls` WHERE `fallen_at` >= " .. midnight(now), function(id)
		today.deaths = result.getNumber(id, "deaths")
	end)

	for _, part in ipairs(MEMORIAL) do
		local tile = Tile(Position(part[1], MEMORIAL_Y, Z))
		local item = tile and tile:getItemById(part[2])
		if item then
			item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "It holds the Book of the Fallen. Use it to read.")
		end
	end
	return MG.drawAll()
end

-- "a demon", but "Morgaroth". A summon or a pet kills in its master's name.
local function killerName(killer)
	if not killer then
		return ""
	end
	if killer:isPlayer() then
		return killer:getName()
	end
	local master = killer:getMaster()
	if master and master:isPlayer() then
		return master:getName()
	end
	local mType = killer:isMonster() and killer:getType()
	if not mType or mType:isBoss() or mType:isRewardBoss() then
		return killer:getName()
	end
	local description = mType:nameDescription()
	return description ~= "" and description or killer:getName()
end

-- The stone this player has, else an empty one, else the oldest.
local function chooseSlot(playerId)
	local empty, oldest
	for slot = 1, #MG.STONES do
		local fall = stones[slot]
		if fall and fall.playerId == playerId then
			return slot
		end
		if not fall then
			empty = empty or slot
		elseif not oldest or fall.at < stones[oldest].at then
			oldest = slot
		end
	end
	return empty or oldest
end

function MG.onDeath(player, killer, mostDamageKiller)
	if player:getGroup():getAccess() then
		return
	end
	local now = os.time()
	countDeath(now).deaths = today.deaths + 1

	local level = player:getLevel()
	local vocation = player:getVocation()
	local fall = {
		playerId = player:getGuid(), name = player:getName(), level = level,
		vocation = vocation and vocation:getId() > 0 and vocation:getName():lower() or "",
		killer = killerName(killer or mostDamageKiller), words = "", at = now, flowers = 0, lastFlowerAt = 0,
	}
	if LastWords and LastWords.owns(player) then
		-- Cleaned again, so a line saved before the filter changed is not shown.
		fall.words = CoinCards.cleanText(LastWords.get(player), LastWords.MAX) or ""
	end

	local slot
	if level >= MG.MIN_LEVEL then
		slot = chooseSlot(fall.playerId)
		db.query("UPDATE `memorial_falls` SET `slot` = NULL WHERE `slot` = " .. slot)
	end
	db.query(string.format("INSERT INTO `memorial_falls` (`player_id`, `name`, `level`, `vocation`, `killer`, `words`, `month`, `fallen_at`, `slot`) VALUES (%d, %s, %d, %s, %s, %s, %s, %d, %s)",
		fall.playerId, db.escapeString(fall.name), level, db.escapeString(fall.vocation), db.escapeString(fall.killer),
		db.escapeString(fall.words), db.escapeString(os.date("%Y-%m", now)), now, slot or "NULL"))
	if slot then
		stones[slot] = fall
		keepMonth(fall)
		MG.draw(slot)
	end
end

--- The coffin at this position, head or foot.
function MG.slotAt(position)
	for slot, stone in ipairs(MG.STONES) do
		if stone.x == position.x and stone.z == position.z and (stone.y == position.y or stone.y + 1 == position.y) then
			return slot
		end
	end
end

--- Lays a flower. Returns the answer for the player.
function MG.layFlower(player, slot)
	local fall = stones[slot]
	if not fall then
		return "There is no name on this grave yet."
	end
	local guid, now = player:getGuid(), os.time()
	if fall.playerId == guid then
		return "This is your own grave. Let somebody else bring the flowers."
	end
	local laid = false
	eachRow(string.format("SELECT `id` FROM `memorial_flowers` WHERE `from_player` = %d AND `laid_at` >= %d LIMIT 1", guid, midnight(now)), function()
		laid = true
	end)
	if laid then
		return "You have laid your flower today. Come back tomorrow."
	end

	local fallen = Player(fall.name)
	if fallen and fallen:getGuid() ~= fall.playerId then
		fallen = nil
	end
	db.query(string.format("INSERT INTO `memorial_flowers` (`to_player`, `fallen_at`, `from_player`, `from_name`, `laid_at`, `seen`) VALUES (%d, %d, %d, %s, %d, %d)",
		fall.playerId, fall.at, guid, db.escapeString(player:getName()), now, fallen and 1 or 0))
	fall.flowers, fall.lastFrom, fall.lastFlowerAt = fall.flowers + 1, player:getName(), now
	MG.draw(slot)
	if fallen then
		fallen:sendTextMessage(MESSAGE_EVENT_ADVANCE, player:getName() .. " laid a flower at your grave outside Northport.")
	end
	return string.format("You lay a flower at the grave of %s.", fall.name)
end

--- Tells a player who logs in about the flowers they have not heard of.
function MG.tellFlowers(player)
	local names, seen, count = {}, {}, 0
	eachRow("SELECT `from_name` FROM `memorial_flowers` WHERE `seen` = 0 AND `to_player` = " .. player:getGuid() .. " ORDER BY `id`", function(id)
		local name = result.getString(id, "from_name")
		count = count + 1
		if not seen[name] and #names < 5 then
			seen[name] = true
			names[#names + 1] = name
		end
	end)
	if count == 0 then
		return
	end
	db.query("UPDATE `memorial_flowers` SET `seen` = 1 WHERE `seen` = 0 AND `to_player` = " .. player:getGuid())
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s at your grave outside Northport. From: %s.",
		count == 1 and "A flower was laid" or count .. " flowers were laid", table.concat(names, ", ")))
end

function MG.bookText()
	local deaths = countDeath(os.time()).deaths
	local lines = { "Book of the Fallen", "", string.format("Fallen today: %d", deaths), "", "The highest fall of each month", "" }
	local order = {}
	for month in pairs(months) do
		order[#order + 1] = month
	end
	table.sort(order, function(a, b) return a > b end)
	for index = 1, math.min(#order, MG.BOOK_MONTHS) do
		local fall = months[order[index]]
		lines[#lines + 1] = os.date("%B %Y", fall.at)
		lines[#lines + 1] = string.format("%s, %s%s", fall.name, rank(fall), fall.killer ~= "" and ", slain by " .. fall.killer or "")
		lines[#lines + 1] = ""
	end
	if #order == 0 then
		lines[#lines + 1] = "No name yet."
	end
	return table.concat(lines, "\n")
end

function MG.openBook(player)
	player:showTextDialog(BOOK_ID, MG.bookText())
end
