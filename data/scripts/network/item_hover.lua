-- Item hover card: the server half of "Show item info on hover" (owner,
-- 2026-10-13). The client module game_itemhover asks about the item under
-- the mouse; we answer with one JSON object it draws as a card in the
-- bottom-right corner of the game screen.
--
-- Protocol 8.60 clients know no item names or stats, so every word on the
-- card comes from here.
--
-- Wire (frozen; the client side is otclient-src/modules/game_itemhover):
--   client -> server 0x34, 13 bytes:
--     u8 0x34, u8 version, u32 seq, u16 x (always 0xFFFF), u16 y, u8 z,
--     u16 clientId
--     y = inventory slot 1..10, or 0x40 + containerId (0x40..0x4F).
--     z = 0 for inventory, else the slot index RELATIVE to the container
--     page; we add player:getContainerIndex() (the depot page offset).
--   server -> client 0x35:
--     u8 0x35, u16-length string = one JSON object, <= 4096 bytes, ASCII
--     32..126 only. Nothing after the string.
--   Success: {v, seq, ok=true, id, name, tier, tierWord, kind, lines, weight}
--     lines = [{g=group, s=style, t=text}], groups in the order stat, bonus,
--     req, note. At most 30 lines, each t at most 120 chars.
--   Failure: {v, seq, ok=false, why="busy"|"gone"|"not_allowed"}
--   A short or broken packet gets no reply at all.
--
-- Only the player's own inventory and open containers are read. Map tiles
-- are refused (x ~= 0xFFFF), and Game.getThingFromClientPos is not used on
-- purpose: its y = 0 sprite search and its map branch must stay out of reach.
-- Nothing here touches the DB or saves anything.
--
-- Offline test: cd tfs-source && wsl -e lua ../tools/test_item_hover.lua

local REQUEST, REPLY, VERSION = 0x34, 0x35, 1
local COOLDOWN_KEY, COOLDOWN_MS = "item_hover:read", 100
local MAX_JSON, MAX_LINES, MAX_TEXT = 4096, 30, 120
local CONTAINER_BASE, CONTAINER_LAST = 0x40, 0x4F
-- The spec asked for notes cut at 160, but the frozen wire contract caps
-- every line at 120 chars, so the note is cut at 120 like the rest.
local NOTE_MAX = MAX_TEXT

local fmt = string.format

-- Rarity words by tier NUMBER. rarity_stats.lua warns that the words moved
-- between tiers ("Superior" was 3, is now 2), so never go from word to tier.
local TIER_WORDS = { "Rare", "Superior", "Exalted", "Prime", "Unrevealed" }
local UNREVEALED_TIER = 5
local UNREVEALED_LINE = "Not revealed yet. Use a Revealer Torch."

local SMALL_WORDS = {
	["of"] = true, ["the"] = true, ["a"] = true, ["an"] = true, ["and"] = true,
	["in"] = true, ["on"] = true, ["to"] = true, ["with"] = true, ["for"] = true,
}

local ELEMENT_WORDS = {
	[COMBAT_PHYSICALDAMAGE] = "physical",
	[COMBAT_FIREDAMAGE] = "fire",
	[COMBAT_ICEDAMAGE] = "ice",
	[COMBAT_ENERGYDAMAGE] = "energy",
	[COMBAT_EARTHDAMAGE] = "earth",
	[COMBAT_HOLYDAMAGE] = "holy",
	[COMBAT_DEATHDAMAGE] = "death",
}

local SKILL_NAMES = {
	{ SKILL_FIST, "Fist Fighting" },
	{ SKILL_CLUB, "Club Fighting" },
	{ SKILL_SWORD, "Sword Fighting" },
	{ SKILL_AXE, "Axe Fighting" },
	{ SKILL_DISTANCE, "Distance Fighting" },
	{ SKILL_SHIELD, "Shielding" },
	{ SKILL_FISHING, "Fishing" },
}

local STAT_NAMES = {
	{ STAT_MAXHITPOINTS, "Max Health" },
	{ STAT_MAXMANAPOINTS, "Max Mana" },
	{ STAT_SOULPOINTS, "Soul" },
	{ STAT_MAGICPOINTS, "Magic Level" },
}

-- absorbPercent is indexed by combat index + 1 (luaitemtype.cpp): 1 physical,
-- 2 energy, 3 earth, 4 fire, 5 undefined, 6 life drain, 7 mana drain,
-- 8 healing, 9 drowning, 10 ice, 11 holy, 12 death, 13 agony. Undefined and
-- agony are never shown.
local PROTECTION_NAMES = {
	{ 1, "Physical" }, { 2, "Energy" }, { 3, "Earth" }, { 4, "Fire" },
	{ 6, "Life Drain" }, { 7, "Mana Drain" }, { 8, "Healing" }, { 9, "Drowning" },
	{ 10, "Ice" }, { 11, "Holy" }, { 12, "Death" },
}

-- C++ bools may reach Lua as 0/1, and 0 is truthy.
local function isTrue(value)
	return value == true or value == 1
end

local function num(value)
	return tonumber(value) or 0
end

local function sanitise(text)
	return (tostring(text or ""):gsub("[^\32-\126]", " "))
end

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function cut(text, limit)
	if #text > limit then
		return text:sub(1, limit - 3) .. "..."
	end
	return text
end

local function signed(value)
	return fmt("%+d", math.floor(value))
end

local function titleCase(text)
	local index = 0
	return (tostring(text or ""):gsub("%S+", function(word)
		index = index + 1
		if index > 1 and SMALL_WORDS[word:lower()] then
			return word
		end
		return word:sub(1, 1):upper() .. word:sub(2)
	end))
end

-- "Crit Chance: +5%" -> "+5% Crit Chance". Anything else is kept as it is.
local function bonusLine(inner)
	local name, value = inner:match("^(.-):%s*([%+%-][%d%.]+%%?)$")
	if name and name ~= "" then
		return value .. " " .. name
	end
	return inner
end

-- ── Where the item is ──────────────────────────────────────────────────────

local function resolve(player, pos)
	if not pos or pos.x ~= 0xFFFF then
		return nil, "not_allowed"
	end

	local y, z = num(pos.y), num(pos.z)
	local item
	if y >= CONTAINER_BASE and y <= CONTAINER_LAST then
		local cid = y - CONTAINER_BASE
		local container = player:getContainerById(cid)
		if not container then
			return nil, "gone"
		end
		-- 0-based; adds the depot page offset.
		local index = num(player:getContainerIndex(cid)) + z
		item = container:getItem(index)
	elseif y >= CONST_SLOT_HEAD and y <= CONST_SLOT_AMMO then
		item = player:getSlotItem(y)
	else
		return nil, "not_allowed"
	end

	if not (item and item.isItem and item:isItem()) then
		return nil, "gone"
	end
	return item
end

-- ── What the item is ───────────────────────────────────────────────────────

local function kindOf(it, name)
	local lowerName = name:lower()
	local weaponType = it:getWeaponType()
	local melee = {
		[WEAPON_SWORD] = "Sword", [WEAPON_CLUB] = "Club", [WEAPON_AXE] = "Axe", [WEAPON_FIST] = "Fist weapon",
	}
	if melee[weaponType] then
		if it:isTwoHanded() then
			return "Two-handed " .. melee[weaponType]:lower()
		end
		return melee[weaponType]
	end
	if it:isBow() then
		return lowerName:find("crossbow", 1, true) and "Crossbow" or "Bow"
	end
	if weaponType == WEAPON_DISTANCE then
		return "Throwing weapon"
	end
	if weaponType == WEAPON_WAND then
		return lowerName:find("rod", 1, true) and "Rod" or "Wand"
	end
	if weaponType == WEAPON_AMMO or it:isAmmo() then
		return "Ammunition"
	end
	if weaponType == WEAPON_SHIELD or it:isShield() then
		return lowerName:find("spellbook", 1, true) and "Spellbook" or "Shield"
	end
	if it:isHelmet() then return "Helmet" end
	if it:isArmor() then return "Armor" end
	if it:isLegs() then return "Legs" end
	if it:isBoots() then return "Boots" end
	if it:isNecklace() then return "Amulet" end
	if it:isRing() then return "Ring" end
	if isTrue(it:isRune()) then return "Rune" end
	if isTrue(it:isContainer()) then return "Container" end
	if isTrue(it:isFluidContainer()) then return "Vial" end
	return ""
end

local imbuementNames
local function imbuementName(imbuement)
	if imbuement.getName then
		local name = imbuement:getName()
		if name and name ~= "" then
			return name
		end
	end
	-- Imbuement userdata has no getName here: look it up by type and tier.
	if not imbuementNames then
		imbuementNames = {}
		for _, def in ipairs(Game.getImbuementDefinitions and Game.getImbuementDefinitions() or {}) do
			local full = (def.baseName and def.baseName ~= "") and (def.baseName .. " " .. def.name) or def.name
			imbuementNames[num(def.imbuementType) .. ":" .. num(def.baseId)] = full
		end
	end
	return imbuementNames[num(imbuement:getType()) .. ":" .. num(imbuement:getBaseId())]
end

local function statLines(item, it, add)
	local ab = it:getAbilities() or {}
	local weaponType = it:getWeaponType()

	-- Attack (the Item wrapper already holds the rarity bonus).
	local attack = num(item:getAttack())
	local elementType, elementDamage = num(ab.elementType), num(ab.elementDamage)
	if elementType ~= COMBAT_NONE and elementDamage > 0 then
		add(fmt("Attack: %d + %d %s", attack, elementDamage, ELEMENT_WORDS[elementType] or "magic"))
	elseif attack ~= 0 then
		add(fmt("Attack: %d", attack))
	end

	local defense, extraDefense = num(item:getDefense()), num(item:getExtraDefense())
	if extraDefense ~= 0 then
		add(fmt("Defense: %d %s", defense, signed(extraDefense)))
	elseif defense ~= 0 then
		add(fmt("Defense: %d", defense))
	end

	local armor = num(item:getArmor())
	if armor ~= 0 then
		add(fmt("Armor: %d", armor))
	end

	local hitChance = num(item:getHitChance())
	if hitChance > 0 then
		add(fmt("Hit chance: +%d%%", hitChance))
	end
	if weaponType == WEAPON_DISTANCE or weaponType == WEAPON_WAND then
		local range = num(item:getShootRange())
		if range ~= 0 then
			add(fmt("Range: %d", range))
		end
	end

	local skills = ab.skills or {}
	for _, entry in ipairs(SKILL_NAMES) do
		local value = num(skills[entry[1] + 1])
		if value ~= 0 then
			add(signed(value) .. " " .. entry[2])
		end
	end

	local stats, statsPercent = ab.stats or {}, ab.statsPercent or {}
	for _, entry in ipairs(STAT_NAMES) do
		local value = num(stats[entry[1] + 1])
		if value ~= 0 then
			add(signed(value) .. " " .. entry[2])
		end
	end
	for _, entry in ipairs(STAT_NAMES) do
		local value = num(statsPercent[entry[1] + 1])
		if value ~= 0 and value ~= 100 then
			add(signed(value - 100) .. "% " .. entry[2])
		end
	end

	-- Protections: one "All" line when every element is the same.
	local absorb = ab.absorbPercent or {}
	local first = num(absorb[PROTECTION_NAMES[1][1]])
	local allSame = true
	for _, entry in ipairs(PROTECTION_NAMES) do
		if num(absorb[entry[1]]) ~= first then
			allSame = false
			break
		end
	end
	if allSame then
		if first ~= 0 then
			add(signed(first) .. "% All Protection")
		end
	else
		for _, entry in ipairs(PROTECTION_NAMES) do
			local value = num(absorb[entry[1]])
			if value ~= 0 then
				add(signed(value) .. "% " .. entry[2] .. " Protection")
			end
		end
	end

	local speed = num(ab.speed)
	if speed ~= 0 then
		add(signed(speed / 2) .. " Speed")
	end

	if ab.regeneration == true then add("Faster regeneration") end
	if ab.manaShield == true then add("Magic shield") end
	if ab.invisible == true then add("Makes you invisible") end

	-- Charges: shown when the type says so, and on weapons
	-- (eventcallbacks/player/weapon_charges_onLook.lua).
	local weaponShowsCharges = weaponType == WEAPON_SWORD or weaponType == WEAPON_CLUB
		or weaponType == WEAPON_AXE or weaponType == WEAPON_DISTANCE
	if isTrue(it:hasShowCharges()) or weaponShowsCharges then
		local charges = num(item:getCharges())
		if charges > 0 then
			add(charges == 1 and "1 charge left" or fmt("%d charges left", charges))
		end
	end

	if isTrue(it:hasShowDuration()) then
		local ms = num(item:getDuration())
		if ms > 0 then
			if ms <= 60000 then
				local n = math.ceil(ms / 1000)
				add(fmt("Time left: %d %s", n, n == 1 and "second" or "seconds"))
			else
				local n = math.ceil(ms / 60000)
				add(fmt("Time left: %d %s", n, n == 1 and "minute" or "minutes"))
			end
		end
	end

	if isTrue(it:isContainer()) then
		local capacity = num(it:getCapacity())
		if capacity > 0 then
			add(capacity == 1 and "Holds 1 item" or fmt("Holds %d items", capacity))
		end
	end

	if item.getImbuements then
		local ok, list = pcall(item.getImbuements, item)
		if ok and type(list) == "table" then
			for _, imbuement in ipairs(list) do
				local named, name = pcall(imbuementName, imbuement)
				if named and name and name ~= "" then
					add("Imbued: " .. name)
				end
			end
		end
	end
end

-- Rarity lines from the DESCRIPTION attribute. Returns the flavour text.
local function bonusLines(item, tier, add)
	local openSlot = RarityStats and RarityStats.OPEN_SLOT_TEXT or "( Open slot )"
	local unrevealedNote = RarityStats and RarityStats.UNREVEALED_NOTE
	local description = tostring(item:getSpecialDescription() or "")
	local flavour = {}

	for raw in (description .. "\n"):gmatch("([^\n]*)\n") do
		local line = trim(raw)
		if line == "" or line == unrevealedNote then
			-- skipped
		elseif line == openSlot then
			add("empty", "Empty slot")
		elseif line:match("^%[(.+)%]$") then
			add("fixed", bonusLine(line:match("^%[(.+)%]$")))
		elseif line:match("^%((.+)%)$") then
			add("open", bonusLine(line:match("^%((.+)%)$")))
		else
			flavour[#flavour + 1] = line
		end
	end

	if tier == UNREVEALED_TIER then
		add("unrevealed", UNREVEALED_LINE)
	end
	return description ~= "", table.concat(flavour, " ")
end

local function build(player, item, seq, cid)
	local it = item:getType()
	local count = num(item:getCount())
	local tier = math.floor(num(item:getTier()))
	if tier < 0 or tier > 5 then
		tier = 0
	end

	local base = tostring(item:getName() or "")
	local name
	if count > 1 and isTrue(it:isStackable()) then
		local plural = tostring(item:getPluralName() or "")
		if plural == "" then
			plural = base .. "s"
		end
		name = count .. " " .. titleCase(plural)
	else
		name = titleCase(base)
	end

	local lines = {}
	local function addLine(group, style, text)
		lines[#lines + 1] = { g = group, s = style, t = text }
	end

	statLines(item, it, function(text) addLine("stat", "stat", text) end)
	local hasSpecial, flavour = bonusLines(item, tier, function(style, text) addLine("bonus", style, text) end)

	local wieldInfo = num(it:getWieldInfo())
	if (wieldInfo & WIELDINFO_LEVEL) ~= 0 then
		local level = num(it:getMinReqLevel())
		if level > 0 then
			addLine("req", num(player:getLevel()) >= level and "req" or "req_no", fmt("Requires level %d", level))
		end
	end
	if (wieldInfo & WIELDINFO_MAGLV) ~= 0 then
		local magicLevel = num(it:getMinReqMagicLevel())
		addLine("req", num(player:getMagicLevel()) >= magicLevel and "req" or "req_no",
			fmt("Requires magic level %d", magicLevel))
	end
	if (wieldInfo & WIELDINFO_VOCREQ) ~= 0 then
		local vocations = tostring(it:getVocationString() or "")
		if vocations ~= "" then
			addLine("req", "req", "For " .. vocations)
		end
	end
	if (wieldInfo & WIELDINFO_PREMIUM) ~= 0 then
		addLine("req", "req", "Premium only")
	end

	local note = flavour
	if not hasSpecial then
		note = tostring(it:getDescription() or "")
	end
	note = trim(sanitise(note))
	if note ~= "" then
		addLine("note", "note", cut(note, NOTE_MAX))
	end

	local out = {}
	for i = 1, math.min(#lines, MAX_LINES) do
		local line = lines[i]
		out[i] = { g = line.g, s = line.s, t = cut(sanitise(line.t), MAX_TEXT) }
	end

	local weight = ""
	if isTrue(it:isPickupable()) then
		weight = fmt("Weight: %.2f oz", num(item:getWeight()) / 100)
	end

	return {
		v = VERSION,
		seq = seq,
		ok = true,
		id = cid,
		name = cut(sanitise(name), MAX_TEXT),
		tier = tier,
		tierWord = TIER_WORDS[tier] or "",
		kind = kindOf(it, base),
		lines = out,
		weight = sanitise(weight),
	}
end

local function fail(seq, why)
	return { v = VERSION, seq = seq, ok = false, why = why }
end

-- One JSON text that fits the 4096-byte cap: drop lines from the end until
-- it does.
local function encode(data)
	local text = json.encode(data)
	while #text > MAX_JSON and data.lines and #data.lines > 0 do
		data.lines[#data.lines] = nil
		text = json.encode(data)
	end
	if #text > MAX_JSON then
		text = json.encode(fail(data.seq, "gone"))
	end
	return text
end

local function send(player, text)
	local out = NetworkMessage(player)
	out:addByte(REPLY)
	out:addString(text)
	out:sendToPlayer(player)
end

-- Print a build error once per item id, never once per hover.
local reported = {}
local function report(itemId, err)
	itemId = itemId or 0
	if reported[itemId] then
		return
	end
	reported[itemId] = true
	print(fmt("[Warning - item_hover] item %s: %s", tostring(itemId), tostring(err)))
end

ItemHover = {
	resolve = resolve,
	build = build,
	bonusLine = bonusLine,
	titleCase = titleCase,
	encode = encode,
}

local handler = PacketHandler(REQUEST)

function handler.onReceive(player, msg)
	local ver = NetworkGuard.readByte(msg)
	local seq = NetworkGuard.readU32(msg)
	local pos = NetworkGuard.readPosition(msg) -- u16 x, u16 y, u8 z
	local cid = NetworkGuard.readU16(msg)
	if not (ver and seq and pos and cid) then
		return -- malformed: no reply
	end

	if not NetworkGuard.cooldown(player, COOLDOWN_KEY, COOLDOWN_MS) then
		return send(player, encode(fail(seq, "busy")))
	end

	local itemId
	local ok, result = pcall(function()
		local item, why = resolve(player, pos)
		if not item then
			return encode(fail(seq, why))
		end
		itemId = item:getId()
		if item:getType():getClientId() ~= cid then
			return encode(fail(seq, "gone"))
		end
		return encode(build(player, item, seq, cid))
	end)
	if not ok then
		report(itemId, result)
		result = encode(fail(seq, "gone"))
	end
	send(player, result)
end

handler:register()
