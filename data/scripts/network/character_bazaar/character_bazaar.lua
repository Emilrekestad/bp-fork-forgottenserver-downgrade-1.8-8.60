-- Character Bazaar network layer (client <-> server).
--
-- This file is PRESENTATION ONLY, exactly like its sibling
-- network/item_bazaar/item_bazaar.lua. It parses client requests, runs read
-- queries, and serialises responses. Every mutation -- listing, bidding,
-- withdrawing -- goes through the Game.characterBazaar* bindings into
-- src/character_bazaar.cpp, which is the single authority for eligibility,
-- escrow, coin movement, fees, anti-sniping and settlement. The website's
-- `bazaar_commands` queue reaches those same functions.
--
-- Protocol: one inbound opcode (0x5E) and one outbound opcode (0x2E), each with
-- a sub-type byte for routing. 0x5E used to be parsed in C++
-- (ProtocolGame::parseCharacterBazaar); that case was removed on 2026-09-08 so
-- the opcode falls through to the PacketHandler registry like every other
-- custom system, and the C++ only ever sees the bindings below.
--
-- The buyer's dossier is read LIVE from the character's own rows. That is
-- correct rather than lazy: a listed character is locked out of the game for
-- the whole auction (ProtocolGame::login refuses it), so nothing about it can
-- change while bidders are looking.

local OPCODE_REQUEST = 0x5E -- client -> server
local OPCODE_SEND = 0x2E    -- server -> client

-- client -> server actions
local ACTION_RULES = 0x01
local ACTION_CREATE = 0x02
local ACTION_BROWSE = 0x03
local ACTION_DETAIL = 0x04
local ACTION_BID = 0x05
local ACTION_MINE = 0x06
local ACTION_CANCEL = 0x07
local ACTION_BUYNOW = 0x08
-- Create with a Buy Now price. A NEW action rather than a changed 0x02: a
-- player keeps the old client until the updater reaches them, and an old
-- 0x02 (price, duration, description) read with a buyout field inserted
-- would take the duration as the buyout. 0x02 keeps its old meaning and lists
-- with no Buy Now.
local ACTION_CREATE_V2 = 0x09

-- server -> client responses
local RESP_RULES = 0x01
local RESP_RESULT = 0x02
local RESP_BROWSE = 0x03
local RESP_DETAIL = 0x04
local RESP_MINE = 0x05

-- character_auctions.status (src/character_bazaar.h)
local STATUS_ACTIVE = 1
local STATUS_FINISHED = 2
local STATUS_EXPIRED_NO_BIDS = 3
local STATUS_WITHDRAWN = 4

-- How the viewer relates to a row; the client paints a label from it and
-- nothing else, so it never learns another account's identity.
local RELATION_NONE = 0
local RELATION_SELLER = 1
local RELATION_LEADING = 2
local RELATION_OUTBID = 3
local RELATION_WON = 4

local VIEW_ACTIVE = 0
local VIEW_HISTORY = 1

local PAGE_SIZE = 24
local ACTION_COOLDOWN_MS = 400
local MAX_DESCRIPTION_LENGTH = 512

-- Cooldown keys are per action for read-only requests (see packet_handler.lua).
-- Anything not listed here (create, bid, buy now, cancel) shares one key.
local READ_ACTION_KEYS = {
	[ACTION_RULES] = "character_bazaar:rules",
	[ACTION_BROWSE] = "character_bazaar:browse",
	[ACTION_DETAIL] = "character_bazaar:detail",
	[ACTION_MINE] = "character_bazaar:mine",
}

local SORT_CLAUSES = {
	[0] = "`a`.`end_at` ASC",                                          -- ending soon
	[1] = "`a`.`created_at` DESC",                                     -- newest
	[2] = "GREATEST(`a`.`current_bid`, `a`.`start_price`) ASC",        -- price low -> high
	[3] = "GREATEST(`a`.`current_bid`, `a`.`start_price`) DESC",       -- price high -> low
	[4] = "`a`.`level` DESC",                                          -- highest level
	[5] = "`a`.`level` ASC",                                           -- lowest level
}
local HISTORY_SORT_CLAUSES = {
	[0] = "`a`.`finished_at` DESC",
	[1] = "`a`.`created_at` DESC",
	[2] = "COALESCE(`a`.`final_price`, `a`.`start_price`) ASC",
	[3] = "COALESCE(`a`.`final_price`, `a`.`start_price`) DESC",
	[4] = "`a`.`level` DESC",
	[5] = "`a`.`level` ASC",
}

local function supportsCustomNetwork(player)
	if not player then
		return false
	end
	if player.isUsingOtClient and player:isUsingOtClient() then
		return true
	end
	return player.isUsingAstraClient and player:isUsingAstraClient()
end

local function send(player, build)
	if not supportsCustomNetwork(player) then
		return
	end
	local msg <close> = NetworkMessage()
	msg:addByte(OPCODE_SEND)
	build(msg)
	msg:sendToPlayer(player)
end

local function coinBalance(player)
	return math.min(player:getTibiaCoins(), 4294967295)
end

local function sendResult(player, success, text)
	send(player, function(msg)
		msg:addByte(RESP_RESULT)
		msg:addByte(success and 1 or 0)
		msg:addString(text or "")
		-- Echo the authoritative balance so the client never tracks it locally.
		msg:addU32(coinBalance(player))
	end)
end

local function sendRules(player)
	local rules = Game.characterBazaarGetRules(player)
	send(player, function(msg)
		msg:addByte(RESP_RULES)
		msg:addByte(rules.enabled)
		msg:addByte(rules.eligible)
		msg:addString(rules.reason or "")
		msg:addU32(rules.minLevel)
		msg:addU32(rules.minPrice)
		msg:addU32(rules.minDurationSeconds)
		msg:addU32(rules.maxDurationSeconds)
		msg:addU32(rules.fee)
		msg:addByte(rules.commissionPercent)
		msg:addU32(rules.antiSnipeSeconds)
		msg:addU32(rules.balance)
	end)
end

local function vocationName(vocationId)
	local vocation = Vocation(vocationId)
	return vocation and vocation:getName() or "None"
end

local function townName(townId)
	local town = Town(townId)
	return town and town:getName() or ""
end

-- Mirrors CharacterBazaar::getMinimumNextBid for DISPLAY; placeBid decides.
local function minimumNextBid(startPrice, currentBid)
	if currentBid == 0 then
		return startPrice
	end
	return math.min(currentBid + 1, 4294967295)
end

local function relationFor(row, accountId)
	if row.sellerAccountId == accountId then
		return RELATION_SELLER
	end
	if row.status == STATUS_FINISHED and row.winnerAccountId == accountId then
		return RELATION_WON
	end
	if row.currentBidderAccountId == accountId then
		return RELATION_LEADING
	end
	if row.hasBidFromViewer then
		return RELATION_OUTBID
	end
	return RELATION_NONE
end

-- The columns every listing row carries, plus one EXISTS so "did the viewer
-- ever bid here" costs no second query. The viewer's id is interpolated as a
-- number, never a string.
local function auctionColumns(accountId)
	return string.format([[
		`a`.`id`, `a`.`player_id`, `a`.`player_name`, `a`.`seller_account_id`,
		COALESCE(`a`.`current_bidder_account_id`, 0) AS `bidder_account_id`,
		COALESCE(`a`.`winner_account_id`, 0) AS `winner_account_id`,
		`a`.`start_price`, `a`.`current_bid`, COALESCE(`a`.`final_price`, 0) AS `final_price`,
		COALESCE(`a`.`buyout_price`, 0) AS `buyout_price`,
		`a`.`status`, `a`.`created_at`, `a`.`end_at`, COALESCE(`a`.`finished_at`, 0) AS `finished_at`,
		`a`.`level`, `a`.`vocation`, `a`.`looktype`, `a`.`lookaddons`, `a`.`lookhead`, `a`.`lookbody`,
		`a`.`looklegs`, `a`.`lookfeet`, COALESCE(`p`.`sex`, 0) AS `sex`,
		(SELECT COUNT(*) FROM `character_auction_bids` `b` WHERE `b`.`auction_id` = `a`.`id`) AS `bid_count`,
		EXISTS(SELECT 1 FROM `character_auction_bids` `v` WHERE `v`.`auction_id` = `a`.`id`
			AND `v`.`bidder_account_id` = %d) AS `viewer_bid`
	]], accountId)
end

local function readAuctionRow(rows, accountId)
	local row = {
		id = result.getNumber(rows, "id"),
		playerId = result.getNumber(rows, "player_id"),
		name = result.getString(rows, "player_name"),
		sellerAccountId = result.getNumber(rows, "seller_account_id"),
		currentBidderAccountId = result.getNumber(rows, "bidder_account_id"),
		winnerAccountId = result.getNumber(rows, "winner_account_id"),
		startPrice = result.getNumber(rows, "start_price"),
		currentBid = result.getNumber(rows, "current_bid"),
		buyoutPrice = result.getNumber(rows, "buyout_price"),
		finalPrice = result.getNumber(rows, "final_price"),
		status = result.getNumber(rows, "status"),
		createdAt = result.getNumber(rows, "created_at"),
		endAt = result.getNumber(rows, "end_at"),
		finishedAt = result.getNumber(rows, "finished_at"),
		level = result.getNumber(rows, "level"),
		vocation = result.getNumber(rows, "vocation"),
		sex = result.getNumber(rows, "sex"),
		outfit = {
			type = result.getNumber(rows, "looktype"),
			addons = result.getNumber(rows, "lookaddons"),
			head = result.getNumber(rows, "lookhead"),
			body = result.getNumber(rows, "lookbody"),
			legs = result.getNumber(rows, "looklegs"),
			feet = result.getNumber(rows, "lookfeet"),
		},
		bidCount = result.getNumber(rows, "bid_count"),
		hasBidFromViewer = result.getNumber(rows, "viewer_bid") ~= 0,
	}
	row.relation = relationFor(row, accountId)
	return row
end

-- One listing row on the wire. Carries no account identity: the viewer's own
-- relationship to the row is the only thing it learns.
local function writeAuctionRow(msg, row)
	msg:addU32(row.id)
	msg:addString(row.name)
	msg:addU32(row.level)
	msg:addByte(math.min(row.vocation, 255))
	msg:addString(vocationName(row.vocation))
	msg:addByte(row.sex)
	msg:addU16(row.outfit.type)
	msg:addByte(row.outfit.head)
	msg:addByte(row.outfit.body)
	msg:addByte(row.outfit.legs)
	msg:addByte(row.outfit.feet)
	msg:addByte(row.outfit.addons)
	msg:addU32(row.startPrice)
	-- (!) Do not add fields here. Rows are read back to back in lists, so a
	-- field inserted mid-row shifts every row after it for a player whose
	-- client the updater has not reached yet. buyoutPrice is sent at the END
	-- of the detail packet instead, where an old client stops reading first.
	msg:addU32(row.currentBid)
	msg:addU32(row.finalPrice)
	msg:addU16(math.min(row.bidCount, 65535))
	msg:addU32(math.max(0, row.endAt - os.time()))
	msg:addU32(row.status == STATUS_ACTIVE and 0 or math.max(0, os.time() - row.finishedAt))
	msg:addByte(row.status)
	msg:addByte(row.relation)
end

local function collectRows(query, accountId)
	local entries = {}
	local rows = db.storeQuery(query)
	if rows then
		repeat
			entries[#entries + 1] = readAuctionRow(rows, accountId)
		until not result.next(rows)
		result.free(rows)
	end
	return entries
end

local function sendBrowse(player, view, page, sortMode, vocationFilter, minLevel, maxLevel)
	local accountId = player:getAccountId()
	local clauses = {}
	if view == VIEW_HISTORY then
		clauses[#clauses + 1] = string.format("`a`.`status` IN (%d, %d, %d)", STATUS_FINISHED,
			STATUS_EXPIRED_NO_BIDS, STATUS_WITHDRAWN)
	else
		clauses[#clauses + 1] = string.format("`a`.`status` = %d AND `a`.`end_at` > %d", STATUS_ACTIVE, os.time())
	end
	if vocationFilter > 0 then
		-- A promoted vocation shares its base's filter (5 -> 1, 6 -> 2 ...), so
		-- "Knights" finds Elite Knights too. Monk (9/10) follows the same rule.
		local base = vocationFilter
		clauses[#clauses + 1] = string.format("`a`.`vocation` IN (%d, %d)", base,
			base == 9 and 10 or base + 4)
	end
	if minLevel > 0 then
		clauses[#clauses + 1] = string.format("`a`.`level` >= %d", minLevel)
	end
	if maxLevel > 0 then
		clauses[#clauses + 1] = string.format("`a`.`level` <= %d", maxLevel)
	end
	local where = table.concat(clauses, " AND ")
	local order = (view == VIEW_HISTORY and HISTORY_SORT_CLAUSES or SORT_CLAUSES)[sortMode] or SORT_CLAUSES[0]

	local total = 0
	local countRow = db.storeQuery(string.format("SELECT COUNT(*) AS `total` FROM `character_auctions` `a` WHERE %s", where))
	if countRow then
		total = result.getNumber(countRow, "total")
		result.free(countRow)
	end
	local pages = math.max(1, math.ceil(total / PAGE_SIZE))
	page = math.min(page, pages - 1)

	local entries = collectRows(string.format(
		"SELECT %s FROM `character_auctions` `a` LEFT JOIN `players` `p` ON `p`.`id` = `a`.`player_id` "
		.. "WHERE %s ORDER BY %s, `a`.`id` DESC LIMIT %d OFFSET %d",
		auctionColumns(accountId), where, order, PAGE_SIZE, page * PAGE_SIZE), accountId)

	send(player, function(msg)
		msg:addByte(RESP_BROWSE)
		msg:addByte(view)
		msg:addU16(page)
		msg:addU32(total)
		msg:addU16(#entries)
		for _, row in ipairs(entries) do
			writeAuctionRow(msg, row)
		end
		-- The Buy Now price of each row, AFTER the rows (2026-09-11). Rows stay
		-- byte-identical so a client from before Buy Now still reads this list;
		-- it stops before the tail. 0 = no Buy Now on that listing.
		msg:addU16(#entries)
		for _, row in ipairs(entries) do
			msg:addU32(row.buyoutPrice or 0)
		end
	end)
end

local function sendMine(player)
	local accountId = player:getAccountId()
	local entries = collectRows(string.format(
		"SELECT %s FROM `character_auctions` `a` LEFT JOIN `players` `p` ON `p`.`id` = `a`.`player_id` "
		.. "WHERE `a`.`seller_account_id` = %d OR `a`.`current_bidder_account_id` = %d OR `a`.`winner_account_id` = %d "
		.. "OR EXISTS(SELECT 1 FROM `character_auction_bids` `b` WHERE `b`.`auction_id` = `a`.`id` AND `b`.`bidder_account_id` = %d) "
		.. "ORDER BY (`a`.`status` = %d) DESC, `a`.`end_at` ASC, `a`.`id` DESC LIMIT 60",
		auctionColumns(accountId), accountId, accountId, accountId, accountId, STATUS_ACTIVE), accountId)

	send(player, function(msg)
		msg:addByte(RESP_MINE)
		msg:addU16(#entries)
		for _, row in ipairs(entries) do
			writeAuctionRow(msg, row)
		end
	end)
end

-- Reads one scalar with a safe default; every dossier query tolerates a
-- missing optional table (achievements, hirelings) by answering 0.
local function scalar(query, column, default)
	local row = db.storeQuery(query)
	if not row then
		return default or 0
	end
	local value = result.getNumber(row, column)
	result.free(row)
	return value or default or 0
end

-- Bao's Ledger is captured HERE, at listing, into plain columns, because the
-- WEBSITE cannot read it: per-track ranks live only in the kv store, and
-- `kv_store.value` is a serialised longblob no SQL query can parse.
-- `bao_ledger_summary` is no help -- it holds aggregates, never which track
-- sits at which rank. One snapshot then serves the site and the client alike.
--
-- (The server could read an offline character's kv --
-- kv.scoped("player"):scoped(tostring(guid)) is what player:kv() returns -- but
-- the site could not, and two sources would be two answers.)
--
-- The snapshot is therefore "as of listing", which is exact rather than stale:
-- a listed character is frozen and its Ledger cannot change while it is listed.
local function snapshotBaoLedger(player, auctionId)
	if not player or not auctionId or auctionId <= 0 then
		return
	end
	if not BaoLedger or not BaoLedger.orderedKeys or not BaoLedger.getRank then
		return -- Bao not loaded; the dossier reads this as "not recorded"
	end

	local rows = {}
	for _, key in ipairs(BaoLedger.orderedKeys(false)) do
		local rank = BaoLedger.getRank(player, key)
		if rank and rank > 0 then
			rows[#rows + 1] = string.format("(%d, %s, %d)", auctionId, db.escapeString(key), rank)
		end
	end
	if #rows > 0 then
		db.query("INSERT INTO `character_auction_bao` (`auction_id`, `track_key`, `rank`) VALUES "
			.. table.concat(rows, ",")
			.. " ON DUPLICATE KEY UPDATE `rank` = VALUES(`rank`)")
	end

	-- Headline standing comes from bao_player, which IS queryable, but it is
	-- copied onto the auction so the dossier is one row and cannot drift if the
	-- character is later wiped.
	local rank, reputation, marks, chapter = 0, 0, 0, 0
	local standing = db.storeQuery(string.format(
		"SELECT `rank_id`, `reputation`, `marks`, `story_chapter` FROM `bao_player` WHERE `player_id` = %d",
		player:getGuid()))
	if standing then
		rank = result.getNumber(standing, "rank_id")
		reputation = result.getNumber(standing, "reputation")
		marks = result.getNumber(standing, "marks")
		chapter = result.getNumber(standing, "story_chapter")
		result.free(standing)
	end

	-- bao_snapshot_at is the flag the dossier reads: 0 means no snapshot was
	-- ever taken (an auction created before this shipped), which must read as
	-- "not recorded" rather than as an empty Ledger. Those are very different
	-- claims to make in a sales listing.
	db.query(string.format(
		"UPDATE `character_auctions` SET `bao_rank_id` = %d, `bao_reputation` = %d, `bao_marks` = %d, "
		.. "`bao_story_chapter` = %d, `bao_snapshot_at` = %d WHERE `id` = %d",
		rank, reputation, marks, chapter, os.time(), auctionId))
end

-- Everything a buyer is entitled to know about the character. Read live from
-- the locked character's rows (see the header). Account-bound benefits are
-- deliberately absent: they do not transfer with a character and listing them
-- would be a promise the sale cannot keep.
local function readDossier(playerId)
	local dossier = { equipment = {} }
	local row = db.storeQuery(string.format(
		"SELECT `healthmax`, `manamax`, `cap`, `maglevel`, `experience`, `balance`, `town_id`, `onlinetime`, "
		.. "`charmpoints`, `skill_fist`, `skill_club`, `skill_sword`, `skill_axe`, `skill_dist`, `skill_shielding`, "
		.. "`skill_fishing`, `blessings`, `blessings1`, `blessings2`, `blessings3`, `blessings4`, `blessings5`, "
		.. "`blessings6`, `blessings7`, `blessings8`, `soul`, `bounty_points`, `soulseals_points`, `lastlogin` "
		.. "FROM `players` WHERE `id` = %d", playerId))
	if not row then
		return nil
	end
	dossier.healthMax = result.getNumber(row, "healthmax")
	dossier.manaMax = result.getNumber(row, "manamax")
	dossier.capacity = result.getNumber(row, "cap")
	dossier.magicLevel = result.getNumber(row, "maglevel")
	dossier.experience = result.getNumber(row, "experience")
	dossier.bank = result.getNumber(row, "balance")
	dossier.town = townName(result.getNumber(row, "town_id"))
	dossier.onlineHours = math.floor(result.getNumber(row, "onlinetime") / 3600)
	dossier.charmPoints = result.getNumber(row, "charmpoints")
	dossier.skills = {
		result.getNumber(row, "skill_fist"), result.getNumber(row, "skill_club"),
		result.getNumber(row, "skill_sword"), result.getNumber(row, "skill_axe"),
		result.getNumber(row, "skill_dist"), result.getNumber(row, "skill_shielding"),
		result.getNumber(row, "skill_fishing"),
	}
	local blessings = 0
	for i = 1, 8 do
		if result.getNumber(row, "blessings" .. i) > 0 then
			blessings = blessings + 1
		end
	end
	dossier.blessings = blessings
	dossier.soul = result.getNumber(row, "soul")
	dossier.bountyPoints = result.getNumber(row, "bounty_points")
	dossier.soulSeals = result.getNumber(row, "soulseals_points")
	dossier.lastLogin = result.getNumber(row, "lastlogin")
	result.free(row)

	-- Outfits and mounts, by name rather than as a bare count.
	--
	-- `player_outfits` holds only what was EARNED: an outfit marked
	-- unlocked="yes" in outfits.xml is free to every character and never
	-- written to the table (Player::hasOutfit answers true for it from the
	-- catalogue alone). Those are counted as a baseline instead of listed, or
	-- every dossier would open with two hundred identical rows.
	--
	-- An outfit exists once per sex and a character can hold BOTH looktypes, so
	-- the list is keyed by name and the character's own sex wins; otherwise the
	-- same outfit appears twice.
	local sex = scalar(string.format("SELECT `sex` FROM `players` WHERE `id` = %d", playerId), "sex")
	-- (!) Game.getOutfits pushes `unlocked` through setField, which treats
	-- bool as an integral type and hands Lua the NUMBER 0 or 1 -- and in Lua 0
	-- is truthy. Testing it bare counted every outfit as free (130 "basic"
	-- against the 12 the game actually grants). Compare it explicitly.
	local function isFree(outfit)
		return outfit.unlocked == true or outfit.unlocked == 1
	end
	local catalogue, baseline = {}, 0
	for _, outfit in ipairs(Game.getOutfits(PLAYERSEX_FEMALE) or {}) do
		catalogue[outfit.lookType] = { name = outfit.name, sex = PLAYERSEX_FEMALE, unlocked = isFree(outfit) }
	end
	for _, outfit in ipairs(Game.getOutfits(PLAYERSEX_MALE) or {}) do
		catalogue[outfit.lookType] = { name = outfit.name, sex = PLAYERSEX_MALE, unlocked = isFree(outfit) }
	end
	for _, entry in pairs(catalogue) do
		if entry.unlocked and entry.sex == sex then
			baseline = baseline + 1
		end
	end

	dossier.outfitBaseline = baseline
	dossier.outfitList = {}
	local best = {}
	local owned = db.storeQuery(string.format(
		"SELECT `outfit_id`, `addons` FROM `player_outfits` WHERE `player_id` = %d", playerId))
	if owned then
		repeat
			local lookType = result.getNumber(owned, "outfit_id")
			local addons = result.getNumber(owned, "addons")
			local entry = catalogue[lookType]
			if entry then
				local key = entry.name ~= "" and entry.name:lower() or ("look-" .. lookType)
				local prior = best[key]
				local matches = entry.sex == sex
				if not prior or (matches and not prior.matches)
					or (matches == prior.matches and addons > prior.addons) then
					best[key] = { name = entry.name, lookType = lookType, addons = addons, matches = matches }
				end
			end
		until not result.next(owned)
		result.free(owned)
	end
	for _, pick in pairs(best) do
		dossier.outfitList[#dossier.outfitList + 1] = pick
	end
	table.sort(dossier.outfitList, function(a, b) return a.name < b.name end)

	dossier.mountList = {}
	local mountNames = {}
	for _, mount in ipairs(Game.getMounts() or {}) do
		mountNames[mount.id] = { name = mount.name, clientId = mount.clientId }
	end
	local mounts = db.storeQuery(string.format(
		"SELECT `mount_id` FROM `player_mounts` WHERE `player_id` = %d", playerId))
	if mounts then
		repeat
			local mountId = result.getNumber(mounts, "mount_id")
			local entry = mountNames[mountId]
			if entry then
				dossier.mountList[#dossier.mountList + 1] =
					{ name = entry.name, id = mountId, clientId = entry.clientId }
			end
		until not result.next(mounts)
		result.free(mounts)
	end
	table.sort(dossier.mountList, function(a, b) return a.name < b.name end)

	-- Counts derive from the lists so the headline can never disagree with the
	-- gallery under it.
	dossier.outfits = #dossier.outfitList
	dossier.mounts = #dossier.mountList
	dossier.deaths = scalar(string.format("SELECT COUNT(*) AS `n` FROM `player_deaths` WHERE `player_id` = %d", playerId), "n")
	dossier.hirelings = scalar(string.format("SELECT COUNT(*) AS `n` FROM `player_hirelings` WHERE `player_id` = %d", playerId), "n")
	dossier.charms = scalar(string.format("SELECT COUNT(*) AS `n` FROM `player_bestiary_charms` WHERE `player_id` = %d AND `unlocked` = 1", playerId), "n")
	dossier.achievements = scalar(string.format("SELECT `unlocked` FROM `player_achievement_summary` WHERE `player_id` = %d", playerId), "unlocked")
	dossier.achievementPoints = scalar(string.format("SELECT `points` FROM `player_achievement_summary` WHERE `player_id` = %d", playerId), "points")
	dossier.depotItems = scalar(string.format("SELECT COUNT(*) AS `n` FROM `player_depotitems` WHERE `player_id` = %d", playerId), "n")

	-- Worn equipment: pid 1..10 are the inventory slots. Sent as CLIENT ids,
	-- because items.xml is custom-renumbered here and the client only knows
	-- its own sprite ids.
	local items = db.storeQuery(string.format(
		"SELECT `pid`, `itemtype`, `count` FROM `player_items` WHERE `player_id` = %d AND `pid` BETWEEN 1 AND 10", playerId))
	if items then
		repeat
			local itemType = ItemType(result.getNumber(items, "itemtype"))
			if itemType and itemType:getId() > 0 then
				dossier.equipment[#dossier.equipment + 1] = {
					slot = result.getNumber(items, "pid"),
					clientId = itemType:getClientId(),
					count = math.max(1, math.min(result.getNumber(items, "count"), 255)),
					name = itemType:getName(),
				}
			end
		until not result.next(items)
		result.free(items)
	end
	return dossier
end

-- The Ledger snapshot taken at listing, joined to the LIVE catalogue so names,
-- effect wording and max ranks always follow bao_ledger_tracks rather than a
-- frozen copy of it. `recorded` is false for auctions created before the
-- snapshot existed, and the client must say "not recorded" for those -- an
-- empty Ledger is a different and much stronger claim.
local function readBaoSnapshot(auctionId)
	local snapshot = { recorded = false, rankId = 0, rankName = "", reputation = 0, marks = 0, chapter = 0, tracks = {} }

	local row = db.storeQuery(string.format(
		"SELECT `bao_rank_id`, `bao_reputation`, `bao_marks`, `bao_story_chapter`, `bao_snapshot_at` "
		.. "FROM `character_auctions` WHERE `id` = %d", auctionId))
	if row then
		snapshot.recorded = result.getNumber(row, "bao_snapshot_at") > 0
		snapshot.rankId = result.getNumber(row, "bao_rank_id")
		snapshot.reputation = result.getNumber(row, "bao_reputation")
		snapshot.marks = result.getNumber(row, "bao_marks")
		snapshot.chapter = result.getNumber(row, "bao_story_chapter")
		result.free(row)
	end
	if not snapshot.recorded then
		return snapshot
	end

	if BaoConfig and BaoConfig.Ranks then
		for _, rank in ipairs(BaoConfig.Ranks) do
			if rank.id == snapshot.rankId then
				snapshot.rankName = rank.name or ""
				break
			end
		end
	end

	local tracks = db.storeQuery(string.format(
		"SELECT `s`.`track_key`, `s`.`rank`, COALESCE(`t`.`name`, `s`.`track_key`) AS `name`, "
		.. "COALESCE(`t`.`effect`, '') AS `effect`, COALESCE(`t`.`per_rank`, 0) AS `per_rank`, "
		.. "COALESCE(`t`.`max_rank`, 0) AS `max_rank` "
		.. "FROM `character_auction_bao` `s` "
		.. "LEFT JOIN `bao_ledger_tracks` `t` ON `t`.`track_key` = `s`.`track_key` "
		.. "WHERE `s`.`auction_id` = %d AND `s`.`rank` > 0 "
		.. "ORDER BY COALESCE(`t`.`book`, 9), COALESCE(`t`.`ordering`, 99), `s`.`track_key`", auctionId))
	if tracks then
		repeat
			-- `effect` is a printf template ("-%d%% required kills"); the number
			-- is per_rank * rank, filled here so every front end says the same.
			local perRank = result.getNumber(tracks, "per_rank")
			local rank = result.getNumber(tracks, "rank")
			local template = result.getString(tracks, "effect") or ""
			local effect = ""
			if template ~= "" then
				local ok, formatted = pcall(string.format, template, perRank * rank)
				effect = ok and formatted or template
			end
			snapshot.tracks[#snapshot.tracks + 1] = {
				name = result.getString(tracks, "name") or "",
				rank = rank,
				maxRank = result.getNumber(tracks, "max_rank"),
				effect = effect,
			}
		until not result.next(tracks)
		result.free(tracks)
	end
	return snapshot
end

local function sendDetail(player, auctionId)
	local accountId = player:getAccountId()
	local entries = collectRows(string.format(
		"SELECT %s FROM `character_auctions` `a` "
		.. "LEFT JOIN `players` `p` ON `p`.`id` = `a`.`player_id` WHERE `a`.`id` = %d",
		auctionColumns(accountId), auctionId), accountId)
	local row = entries[1]
	if not row then
		sendResult(player, false, "That auction no longer exists.")
		return
	end
	-- The description is the one column the shared reader does not carry.
	local extra = db.storeQuery(string.format(
		"SELECT COALESCE(`description`, '') AS `description` FROM `character_auctions` WHERE `id` = %d", auctionId))
	local description = ""
	if extra then
		description = result.getString(extra, "description") or ""
		result.free(extra)
	end

	local dossier = readDossier(row.playerId)
	if not dossier then
		sendResult(player, false, "That character no longer exists.")
		return
	end

	-- Public bid history: amounts and ages only, never bidder identity.
	local history = {}
	local bids = db.storeQuery(string.format(
		"SELECT `bid_amount`, `created_at` FROM `character_auction_bids` WHERE `auction_id` = %d ORDER BY `id` DESC LIMIT 12",
		auctionId))
	if bids then
		repeat
			history[#history + 1] = {
				amount = result.getNumber(bids, "bid_amount"),
				at = result.getNumber(bids, "created_at"),
			}
		until not result.next(bids)
		result.free(bids)
	end

	local bao = readBaoSnapshot(auctionId)
	local isSeller = row.relation == RELATION_SELLER
	send(player, function(msg)
		msg:addByte(RESP_DETAIL)
		writeAuctionRow(msg, row)
		msg:addString(description)
		msg:addU32(minimumNextBid(row.startPrice, row.currentBid))
		-- Button flags only; the server re-checks every one on the action.
		msg:addByte(isSeller and 1 or 0)
		msg:addByte(row.currentBidderAccountId == accountId and 1 or 0)
		msg:addByte((isSeller and row.status == STATUS_ACTIVE and row.currentBid == 0) and 1 or 0)
		-- Dossier
		msg:addString(dossier.town)
		msg:addU32(dossier.healthMax)
		msg:addU32(dossier.manaMax)
		msg:addU32(dossier.capacity)
		msg:addU32(dossier.magicLevel)
		msg:addU64(dossier.experience)
		msg:addU64(dossier.bank)
		for i = 1, 7 do
			msg:addU16(math.min(dossier.skills[i], 65535))
		end
		msg:addU32(dossier.charmPoints)
		msg:addU16(math.min(dossier.charms, 65535))
		msg:addU16(math.min(dossier.achievements, 65535))
		msg:addU16(math.min(dossier.achievementPoints, 65535))
		msg:addU16(math.min(dossier.outfits, 65535))
		msg:addU16(math.min(dossier.mounts, 65535))
		msg:addByte(dossier.blessings)
		msg:addU16(math.min(dossier.deaths, 65535))
		msg:addU16(math.min(dossier.hirelings, 65535))
		msg:addU32(dossier.onlineHours)
		msg:addU32(dossier.bountyPoints)
		msg:addU32(dossier.soulSeals)
		msg:addU32(math.min(dossier.depotItems, 4294967295))
		msg:addByte(#dossier.equipment)
		for _, item in ipairs(dossier.equipment) do
			msg:addByte(item.slot)
			msg:addU16(item.clientId)
			msg:addByte(item.count)
			msg:addString(item.name)
		end
		msg:addByte(#history)
		for _, entry in ipairs(history) do
			msg:addU32(entry.amount)
			msg:addU32(math.max(0, os.time() - entry.at))
		end

		-- Wardrobe. Capped at 255 each: the count is a byte, and a dossier that
		-- silently truncated would be worse than one that is plainly a sample.
		local outfitCount = math.min(#dossier.outfitList, 255)
		msg:addU16(math.min(dossier.outfitBaseline, 65535))
		msg:addByte(outfitCount)
		for i = 1, outfitCount do
			local outfit = dossier.outfitList[i]
			msg:addU16(outfit.lookType)
			msg:addByte(outfit.addons)
			msg:addString(outfit.name)
		end
		local mountCount = math.min(#dossier.mountList, 255)
		msg:addByte(mountCount)
		for i = 1, mountCount do
			local mount = dossier.mountList[i]
			msg:addU16(mount.clientId)
			msg:addString(mount.name)
		end

		-- Bao's Ledger, as of listing.
		msg:addByte(bao.recorded and 1 or 0)
		if bao.recorded then
			msg:addByte(bao.rankId)
			msg:addString(bao.rankName)
			msg:addU64(bao.reputation)
			msg:addU64(bao.marks)
			msg:addByte(bao.chapter)
			local trackCount = math.min(#bao.tracks, 255)
			msg:addByte(trackCount)
			for i = 1, trackCount do
				local track = bao.tracks[i]
				msg:addString(track.name)
				msg:addU16(track.rank)
				msg:addU16(track.maxRank)
				msg:addString(track.effect)
			end
		end

		-- LAST, on purpose. Everything from the wardrobe down is a tail an old
		-- client never reads, so a player the updater has not reached yet still
		-- parses this packet correctly and simply sees no Buy Now.
		-- 0 = no Buy Now on this listing.
		msg:addU32(row.buyoutPrice or 0)
	end)
end

local handler = PacketHandler(OPCODE_REQUEST)

function handler.onReceive(player, msg)
	if not supportsCustomNetwork(player) then
		return
	end

	local action = NetworkGuard.readByte(msg)
	if not action then
		return
	end

	-- Cheap per-player throttle. The domain is safe against duplicate
	-- submissions on its own (row locks + guarded updates); this blunts spam.
	-- Read-only actions each have their own key, so a browse and a detail sent
	-- in the same frame both arrive. Write actions share one key.
	if not NetworkGuard.cooldown(player, READ_ACTION_KEYS[action] or "character_bazaar", ACTION_COOLDOWN_MS) then
		return
	end

	if action == ACTION_RULES then
		sendRules(player)
		return
	end

	if action == ACTION_BROWSE then
		local view = NetworkGuard.readByte(msg)
		local page = NetworkGuard.readU16(msg)
		local sortMode = NetworkGuard.readByte(msg)
		local vocationFilter = NetworkGuard.readByte(msg)
		local minLevel = NetworkGuard.readU32(msg)
		local maxLevel = NetworkGuard.readU32(msg)
		if not view or not page or not sortMode or not vocationFilter or not minLevel or not maxLevel then
			return
		end
		sendBrowse(player, view == VIEW_HISTORY and VIEW_HISTORY or VIEW_ACTIVE, math.min(page, 1000),
			math.min(sortMode, 5), math.min(vocationFilter, 10), minLevel, maxLevel)
		return
	end

	if action == ACTION_DETAIL then
		local auctionId = NetworkGuard.readU32(msg)
		if auctionId then
			sendDetail(player, auctionId)
		end
		return
	end

	if action == ACTION_MINE then
		sendMine(player)
		return
	end

	if action == ACTION_CREATE or action == ACTION_CREATE_V2 then
		-- 0x02 is the pre-Buy-Now wire format and is still honoured, so a
		-- player whose client the updater has not reached can list as before
		-- (with no Buy Now). Only 0x09 carries a buyout field.
		local startPrice = NetworkGuard.readU32(msg)
		local buyoutPrice = 0
		if action == ACTION_CREATE_V2 then
			buyoutPrice = NetworkGuard.readU32(msg)
		end
		local duration = NetworkGuard.readU32(msg)
		local description = NetworkGuard.readString(msg, MAX_DESCRIPTION_LENGTH)
		if not startPrice or not buyoutPrice or not duration or description == nil then
			return
		end
		local success, message, auctionId =
			Game.characterBazaarCreateAuction(player, startPrice, buyoutPrice, duration, description)
		-- The Ledger snapshot must be taken here, before the deferred kick
		-- runs, because this is the last moment the seller's Player object --
		-- and therefore their kv store -- can be read at all.
		if success then
			snapshotBaoLedger(player, auctionId)
		end
		sendResult(player, success, message)
		return
	end

	if action == ACTION_BUYNOW then
		local auctionId = NetworkGuard.readU32(msg)
		if not auctionId then
			return
		end
		local success, reason = Game.characterBazaarBuyNow(player:getAccountId(), auctionId,
			string.format("client:%d:%d:%d", player:getAccountId(), auctionId, os.time()))
		sendResult(player, success, reason)
		sendDetail(player, auctionId)
		return
	end

	if action == ACTION_BID then
		local auctionId = NetworkGuard.readU32(msg)
		local amount = NetworkGuard.readU32(msg)
		if not auctionId or not amount then
			return
		end
		local success, reason = Game.characterBazaarPlaceBid(player:getAccountId(), auctionId, amount,
			string.format("client:%d:%d:%d", player:getAccountId(), auctionId, os.time()))
		sendResult(player, success, reason)
		sendDetail(player, auctionId)
		return
	end

	if action == ACTION_CANCEL then
		local auctionId = NetworkGuard.readU32(msg)
		if not auctionId then
			return
		end
		local success, reason = Game.characterBazaarCancelAuction(player:getAccountId(), auctionId)
		sendResult(player, success, reason)
		if success then
			sendMine(player)
		end
		return
	end
end

handler:register()
