-- Daily Reward: one claim per account per UTC day, a 7-day cycle, a streak
-- with shields, and milestone prizes.
--
-- Spec: docs/daily-reward/DESIGN.md (approved 2026-10-11). Owner answers to the
-- open questions, 2026-10-11 ("go with your recommendations"):
--   1. The client's Daily Reward button claims anywhere out of a fight. Reward
--      shrines also claim, and a shrine works in a fight too.
--   2. `!reward exercise` stays, one claim per account per day
--      (talkactions/player/misc/reward_exercise.lua).
--   3. The day-60 addon and the day-100 mount are not chosen yet. Each pays a
--      Rune of Mystery until the owner picks: one line each in
--      DAILY_REWARD_CONFIG.MILESTONES below.
--   4. Store offer 14303 (the plain shrine) is retired; 14311 is reworded.
--   5. Premium holds 3 shields, free accounts 2.
--
-- Two ways in, one claim function (DailyRewardSystem.claim):
--   * The client module game_dailyreward (release 1348+) speaks raw opcodes:
--     client -> server 0x41, server -> client 0x44. The full byte layout is in
--     the "Wire" section below. Nothing is sent on 0x44 before that session's
--     HELLO.
--   * Any reward shrine (actions/systems/daily_reward_shrine.lua calls
--     useShrine). A client that never sent HELLO gets ModalWindow 9030
--     instead of the packet.
--
-- The claim order fails closed (DESIGN.md section 6.2):
--   1. account cooldown, off switch, level, fight (button only)
--   2. read the claim row for today: there is one = already claimed
--   3. advance() decides slot, note, shields and milestones; plan the parts
--   4. deliver the items into the Store inbox, with an undo list
--   5. INSERT IGNORE the claim row keyed (account_id, day). Not inserted (a
--      second character, a race) = undo step 4 and send ERROR 4
--   6. the grants that cannot be undone: XP boost, stamina, addon, mount
--   7. write the state row
--   8. player:save(), so the inbox items are on disk now
--   9. log text first, then the packet (or the ModalWindow), then the effect
-- A crash between 5 and 8 loses that day's reward but can never pay twice.
--
-- Items are never store-flagged: the flag traps an item in the inbox
-- (container.cpp:466, game.cpp:3035, player.cpp:3991, tile.cpp:761), so a
-- flagged potion could never be drunk. The anti-farm controls are the
-- per-account claim and the level gate.

-- ── Owner tuning ───────────────────────────────────────────────────────────
--
-- Part kinds:
--   { "potions", n }                    n potions picked for the claiming
--                                       character (vocation + level)
--   { "item", itemId, n }               n of an item
--   { "xpboost", minutes }              +XP_PERCENT% XP, added to a running
--                                       boost, at most XP_CAP_S banked
--   { "stamina", minutes, potions }     stamina; if stamina is already at
--                                       STAMINA_FULL or more, `potions`
--                                       potions instead
--   { "lootseller", charges }           tops up a Loot Seller lying in the
--                                       Store inbox, or delivers a new one
-- The first part of each day is its headline (the client shows its item).
DAILY_REWARD_CONFIG = {
	ENABLED = true,
	MIN_LEVEL = 20,
	SHIELD_MAX = { free = 2, premium = 3 },
	XP_PERCENT = 50,
	XP_CAP_S = 3 * 60 * 60,      -- 3 hours banked at most
	STAMINA_MAX = 2520,          -- 42 hours, in minutes
	STAMINA_FULL = 2460,         -- 41 hours: from here on a stamina day pays potions
	LOOT_SELLER_ID = 27446,
	CYCLE = {
		{ headline = "Potions",
			free = { { "potions", 10 } },
			premium = { { "potions", 15 } } },
		{ headline = "Shaping Stone",
			free = { { "item", 51259, 1 }, { "potions", 5 } },
			premium = { { "item", 51259, 2 }, { "potions", 10 } } },
		{ headline = "XP boost",
			free = { { "xpboost", 15 }, { "potions", 5 } },
			premium = { { "xpboost", 20 }, { "potions", 10 } } },
		{ headline = "Loot Seller",
			free = { { "lootseller", 50 }, { "potions", 10 } },
			premium = { { "lootseller", 100 }, { "potions", 15 } } },
		{ headline = "Stamina",
			free = { { "stamina", 30, 10 } },
			premium = { { "stamina", 60, 15 } } },
		{ headline = "Rarity stones",
			free = { { "item", 51259, 1 }, { "item", 40599, 1 }, { "potions", 5 } },
			premium = { { "item", 51259, 2 }, { "item", 40599, 1 }, { "potions", 10 } } },
		{ headline = "Weekly Chest",
			free = { { "potions", 15 }, { "xpboost", 20 }, { "item", 51259, 1 }, { "item", 40599, 1 } },
			premium = { { "potions", 25 }, { "xpboost", 30 }, { "item", 51259, 2 }, { "item", 40599, 2 } } },
	},
	-- Once per account, ever, keyed on the best streak. `bit` is the bit in
	-- daily_reward_state.milestones: never renumber one that has paid.
	-- Prize kinds: { "item", itemId, n }, { "addon", maleLookType,
	-- femaleLookType, addons } (applied at once, cannot be traded),
	-- { "mount", mountId }.
	MILESTONES = {
		{ at = 14, bit = 1, prizes = { { "item", 24960, 1 } } },
		{ at = 30, bit = 2, prizes = { { "item", 24960, 1 }, { "item", 40599, 2 } } },
		-- OWNER PICKS: an outfit addon sold nowhere, e.g. { "addon", 128, 136, 1 }.
		{ at = 60, bit = 4, prizes = { { "item", 24960, 1 } } },
		-- OWNER PICKS: a mount sold nowhere, e.g. { "mount", 12 }.
		{ at = 100, bit = 8, prizes = { { "item", 24960, 1 } } },
	},
	-- Names for the reward text, where items.xml is lower case.
	NAMES = {
		[51259] = { "Shaping Stone", "Shaping Stones" },
		[40599] = { "Dormant Stone", "Dormant Stones" },
		[24960] = { "Rune of Mystery", "Runes of Mystery" },
	},
}

local CONFIG = DAILY_REWARD_CONFIG

local MODAL_WINDOW_ID = 9030
local MODAL_BUTTON_OK = 1

local OPCODE_DAILY_REQUEST = 0x41 -- client -> server
local OPCODE_DAILY_SEND = 0x44    -- server -> client
local PROTOCOL_VERSION = 1

local ACTION_HELLO = 0x01
local ACTION_OPEN = 0x02
local ACTION_CLAIM = 0x03
local ACTION_REFRESH = 0x04

local RESP_STATE = 0x01
local RESP_RESULT = 0x02
local RESP_ERROR = 0x03

local STATUS_READY = 0
local STATUS_CLAIMED = 1
local STATUS_LEVEL = 2
local STATUS_OFF = 3

local ERR_INBOX = 1
local ERR_LEVEL = 2
local ERR_FIGHT = 3
local ERR_ACCOUNT = 4
local ERR_BUSY = 5
local ERR_OFF = 6

local LINE_ITEM = 1
local LINE_XP = 2
local LINE_STAMINA = 3
local LINE_LOOTSELLER = 4
local LINE_COSMETIC = 5

local NOTE_NONE = 0
local NOTE_SHIELD = 1
local NOTE_RESET = 2

local READ_COOLDOWN_MS = 400
local CLAIM_COOLDOWN_MS = 1500
local LOGIN_LINE_DELAY_MS = 3000

local WHERE_TEXT = "Look in your Store inbox."

local function errorText(code)
	if code == ERR_INBOX then
		return "Your Store inbox is full. Make some room and try again."
	elseif code == ERR_LEVEL then
		return "You must be level " .. CONFIG.MIN_LEVEL .. " to get daily rewards."
	elseif code == ERR_FIGHT then
		return "You cannot do this in a fight."
	elseif code == ERR_ACCOUNT then
		return "You already got today's reward on this account."
	elseif code == ERR_OFF then
		return "Daily rewards are off right now."
	end
	return "Please wait a moment and try again."
end

-- clientVersion[creatureId] = protocol version from HELLO. The ONLY gate for
-- sending on 0x44: isUsingOtClient() is not enough, the Local dev client has
-- no BPOT marker. Cleared on logout (DailyRewardHelloLogout).
local clientVersion = {}
-- accountId -> os.mtime() of the last claim attempt (button and shrine share it).
local claimAttemptAt = {}

-- ── Small helpers ──────────────────────────────────────────────────────────

local function nowMs()
	return os.mtime and os.mtime() or (os.time() * 1000)
end

local function currentDay()
	return math.floor(os.time() / 86400)
end

local function secondsToReset()
	return math.max(0, (currentDay() + 1) * 86400 - os.time())
end

local function isPremiumPlayer(player)
	return player.isPremium and player:isPremium() and true or false
end

local function clampInt(value, low, high)
	value = math.floor(tonumber(value) or 0)
	if value < low then
		return low
	elseif value > high then
		return high
	end
	return value
end

local function logProblem(text)
	if logWarning then
		logWarning("[DailyReward] " .. text)
	else
		print("[DailyReward] " .. text)
	end
end

local function itemExists(itemId)
	local itemType = ItemType(itemId)
	return itemType and itemType:getId() ~= 0
end

local function clientIdOf(itemId)
	if not itemId or itemId == 0 then
		return 0
	end
	local itemType = ItemType(itemId)
	if not itemType or itemType:getId() == 0 or not itemType.getClientId then
		return 0
	end
	return tonumber(itemType:getClientId()) or 0
end

local function itemCountText(itemId, count)
	local custom = CONFIG.NAMES[itemId]
	if custom then
		return count .. " " .. (count == 1 and custom[1] or custom[2])
	end
	local itemType = ItemType(itemId)
	local name = itemType:getName()
	if count ~= 1 then
		local plural = itemType.getPluralName and itemType:getPluralName() or ""
		if plural == "" then
			plural = name .. "s"
		end
		name = plural
	end
	return count .. " " .. name
end

local function joinParts(parts)
	if #parts <= 1 then
		return parts[1] or ""
	end
	return table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
end

local function minutesText(minutes)
	if minutes >= 60 and minutes % 60 == 0 then
		local hours = math.floor(minutes / 60)
		return hours .. (hours == 1 and " hour" or " hours")
	end
	return minutes .. (minutes == 1 and " minute" or " minutes")
end

local function formatWait(seconds)
	local minutes = math.max(1, math.ceil(math.max(0, seconds) / 60))
	local hours = math.floor(minutes / 60)
	minutes = minutes % 60
	if hours > 0 and minutes > 0 then
		return string.format("%d h %d min", hours, minutes)
	elseif hours > 0 then
		return string.format("%d h", hours)
	end
	return string.format("%d min", minutes)
end

local function hasBit(mask, bit)
	return math.floor((mask or 0) / bit) % 2 == 1
end

-- ── Potions ────────────────────────────────────────────────────────────────
-- Who may drink what. This MIRRORS potionData in
-- data/scripts/actions/other/potions.lua (potionData is local to that file).
-- If a level or vocation list changes there, change it here.
-- No `vocations` = anybody may drink it (vocation 0 included).
local POTION_RULES = {
	[266] = { kind = "health" },
	[236] = { kind = "health", level = 50, vocations = { 3, 4, 7, 8, 9, 10 } },
	[239] = { kind = "health", level = 80, vocations = { 4, 8, 9, 10 } },
	[7643] = { kind = "health", level = 130, vocations = { 4, 8, 9, 10 } },
	[23375] = { kind = "health", level = 200, vocations = { 4, 8, 9, 10 } },
	[268] = { kind = "mana" },
	[237] = { kind = "mana", level = 50, vocations = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 } },
	[238] = { kind = "mana", level = 80, vocations = { 1, 2, 3, 5, 6, 7, 9, 10 } },
	[23373] = { kind = "mana", level = 130, vocations = { 1, 2, 5, 6 } },
	[7642] = { kind = "spirit", level = 80, vocations = { 3, 7, 9, 10 } },
	[23374] = { kind = "spirit", level = 130, vocations = { 3, 7, 9, 10 } },
}

-- Best first. The last entry of health and mana has no gate, so a pick in
-- those two lists always finds something.
local POTION_ORDER = {
	health = { 23375, 7643, 239, 236, 266 },
	mana = { 23373, 238, 237, 268 },
	spirit = { 23374, 7642 },
}

-- Promoted vocation -> base vocation (data/XML/vocations.xml fromvoc).
local BASE_VOCATION = { [5] = 1, [6] = 2, [7] = 3, [8] = 4, [10] = 9 }

local function vocationOf(player)
	local vocation = player:getVocation()
	local id = vocation and vocation:getId() or 0
	return id, BASE_VOCATION[id] or id
end

local function canDrink(player, itemId)
	local rule = POTION_RULES[itemId]
	if not rule or not itemExists(itemId) then
		return false
	end
	if rule.level and player:getLevel() < rule.level then
		return false
	end
	if rule.vocations then
		local vocationId = vocationOf(player)
		for _, id in ipairs(rule.vocations) do
			if id == vocationId then
				return true
			end
		end
		return false
	end
	return true
end

local function bestPotion(player, kind)
	for _, itemId in ipairs(POTION_ORDER[kind]) do
		if canDrink(player, itemId) then
			return itemId
		end
	end
	return nil
end

-- Mages get mana, knights (and no vocation) get health. Paladins and monks
-- use both, so they get a spirit potion when they can drink one, and half
-- health / half mana before that.
local function pickPotions(player, amount)
	local _, base = vocationOf(player)
	if base == 1 or base == 2 then
		return { { itemId = bestPotion(player, "mana"), count = amount } }
	end
	if base == 3 or base == 9 then
		local spirit = bestPotion(player, "spirit")
		if spirit then
			return { { itemId = spirit, count = amount } }
		end
		local healthCount = math.ceil(amount / 2)
		local parcels = { { itemId = bestPotion(player, "health"), count = healthCount } }
		if amount - healthCount > 0 then
			parcels[2] = { itemId = bestPotion(player, "mana"), count = amount - healthCount }
		end
		return parcels
	end
	return { { itemId = bestPotion(player, "health"), count = amount } }
end

-- ── Streak (pure: no engine calls, tested offline) ─────────────────────────
--
-- state = { lastDay, slot, streak, best, shields, milestones }, or nil for an
-- account that never claimed. Returns nil, "same" when today is already
-- claimed (or the clock went back). Otherwise:
--   newState, note (0 none, 1 shield saved, 2 reset), shieldsSpent, newBits
-- newBits = milestone bits earned by this claim (already added to newState).
local function advance(state, today, premium)
	local s = state or {}
	local lastDay = tonumber(s.lastDay) or 0
	if lastDay >= today then
		return nil, "same"
	end

	local streak = tonumber(s.streak) or 0
	local slot = tonumber(s.slot) or 0
	local shields = tonumber(s.shields) or 0
	local best = tonumber(s.best) or 0
	local milestones = tonumber(s.milestones) or 0
	local note, spent = NOTE_NONE, 0

	if lastDay <= 0 or streak <= 0 then
		streak, slot = 1, 0
	elseif lastDay == today - 1 then
		streak, slot = streak + 1, (slot + 1) % 7
	else
		local gap = today - lastDay - 1
		if gap <= shields then
			-- The missed days pay nothing; the streak and the cycle go on.
			shields = shields - gap
			spent = gap
			note = NOTE_SHIELD
			streak, slot = streak + 1, (slot + 1) % 7
		else
			-- Shields are kept for next time.
			streak, slot = 1, 0
			note = NOTE_RESET
		end
	end
	streak = math.min(streak, 65535)

	local cap = premium and CONFIG.SHIELD_MAX.premium or CONFIG.SHIELD_MAX.free
	if streak % 7 == 0 and shields < cap then
		shields = shields + 1
	end

	best = math.max(best, streak)
	local newBits = 0
	for _, milestone in ipairs(CONFIG.MILESTONES) do
		if best >= milestone.at and not hasBit(milestones, milestone.bit) then
			milestones = milestones + milestone.bit
			newBits = newBits + milestone.bit
		end
	end

	return {
		lastDay = today,
		slot = slot,
		streak = streak,
		best = best,
		shields = shields,
		milestones = milestones,
	}, note, spent, newBits
end

local function nextMilestone(state)
	local mask = state and state.milestones or 0
	for _, milestone in ipairs(CONFIG.MILESTONES) do
		if not hasBit(mask, milestone.bit) then
			return milestone
		end
	end
	return nil
end

-- ── Planning: what a day gives this character ──────────────────────────────
--
-- plan = {
--   lines   = { { kind, itemId, amount, text } },  what the player is told
--   parcels = { { itemId, count, charges? } },      Store inbox deliveries
--   lootSeller = charges or nil,                     top-up or new one
--   xpSeconds, staminaMinutes,                       irreversible grants
--   cosmetics = { { "addon", ... } / { "mount", id } },
-- }

local function newPlan()
	return { lines = {}, parcels = {}, xpSeconds = 0, staminaMinutes = 0, cosmetics = {} }
end

local function addLine(plan, kind, itemId, amount, text)
	plan.lines[#plan.lines + 1] = { kind = kind, itemId = itemId or 0, amount = amount or 0, text = text }
end

local function planPotions(plan, player, amount, suffix)
	for _, parcel in ipairs(pickPotions(player, amount)) do
		plan.parcels[#plan.parcels + 1] = { itemId = parcel.itemId, count = parcel.count }
		addLine(plan, LINE_ITEM, parcel.itemId, parcel.count, itemCountText(parcel.itemId, parcel.count) .. (suffix or ""))
	end
end

local function planPart(plan, player, part)
	local kind = part[1]
	if kind == "potions" then
		planPotions(plan, player, part[2])
	elseif kind == "item" then
		plan.parcels[#plan.parcels + 1] = { itemId = part[2], count = part[3] }
		addLine(plan, LINE_ITEM, part[2], part[3], itemCountText(part[2], part[3]))
	elseif kind == "xpboost" then
		plan.xpSeconds = plan.xpSeconds + part[2] * 60
		addLine(plan, LINE_XP, 0, part[2], "+" .. CONFIG.XP_PERCENT .. "% XP for " .. minutesText(part[2]))
	elseif kind == "stamina" then
		local stamina = player.getStamina and player:getStamina() or 0
		if stamina >= CONFIG.STAMINA_FULL then
			planPotions(plan, player, part[3], " (your stamina is full)")
			plan.staminaFull = true
		else
			plan.staminaMinutes = plan.staminaMinutes + part[2]
			-- The client shows the fallback potion's sprite on a stamina day.
			local fallback = pickPotions(player, part[3])[1]
			addLine(plan, LINE_STAMINA, fallback and fallback.itemId or 0, part[2], "+" .. minutesText(part[2]) .. " of stamina")
		end
	elseif kind == "lootseller" then
		plan.lootSeller = (plan.lootSeller or 0) + part[2]
		addLine(plan, LINE_LOOTSELLER, CONFIG.LOOT_SELLER_ID, part[2], "Loot Seller, " .. part[2] .. " charges")
	elseif kind == "addon" or kind == "mount" then
		plan.cosmetics[#plan.cosmetics + 1] = part
		addLine(plan, LINE_COSMETIC, 0, 1, kind == "addon" and "An outfit addon" or "A mount")
	end
end

local function planDay(player, slot, premium)
	local day = CONFIG.CYCLE[slot + 1]
	local plan = newPlan()
	for _, part in ipairs(premium and day.premium or day.free) do
		planPart(plan, player, part)
	end
	return plan
end

local function planText(plan)
	local parts = {}
	for _, line in ipairs(plan.lines) do
		parts[#parts + 1] = line.text
	end
	return joinParts(parts)
end

-- The prizes of the milestone bits in `bits`, added to `plan` (so they are
-- delivered and undone with the day's parcels). Returns the prize text.
local function planMilestones(plan, player, bits)
	if bits == 0 then
		return ""
	end
	local before = #plan.lines
	for _, milestone in ipairs(CONFIG.MILESTONES) do
		if hasBit(bits, milestone.bit) then
			for _, prize in ipairs(milestone.prizes) do
				planPart(plan, player, prize)
			end
		end
	end
	local parts = {}
	for i = before + 1, #plan.lines do
		parts[#parts + 1] = plan.lines[i].text
	end
	return joinParts(parts)
end

local function milestonePreview(player, milestone)
	if not milestone then
		return 0, 0, 0, ""
	end
	local plan = newPlan()
	for _, prize in ipairs(milestone.prizes) do
		planPart(plan, player, prize)
	end
	local first = plan.lines[1]
	return milestone.at, first and clientIdOf(first.itemId) or 0, first and first.kind or 0, planText(plan)
end

-- ── Delivery (step 4, undoable) ────────────────────────────────────────────

local function findInboxLootSeller(inbox)
	if not inbox.getItems then
		return nil
	end
	-- Top level of the Store inbox only. Never the backpack or the depot.
	for _, item in ipairs(inbox:getItems(false) or {}) do
		if item:getId() == CONFIG.LOOT_SELLER_ID then
			return item
		end
	end
	return nil
end

-- Returns true, undo; or false, errorCode.
local function deliver(player, plan)
	local needsInbox = #plan.parcels > 0 or plan.lootSeller
	if not needsInbox then
		return true, function() end
	end

	local inbox = player:getStoreInbox()
	if not inbox then
		return false, ERR_BUSY
	end

	local added = {}
	local toppedUp
	local function undo()
		for i = #added, 1, -1 do
			added[i]:remove()
		end
		added = {}
		if toppedUp then
			toppedUp.item:setAttribute(ITEM_ATTRIBUTE_CHARGES, toppedUp.old)
			toppedUp = nil
		end
	end

	local parcels = {}
	for _, parcel in ipairs(plan.parcels) do
		parcels[#parcels + 1] = parcel
	end
	if plan.lootSeller then
		local existing = findInboxLootSeller(inbox)
		local old = existing and (tonumber(existing:getAttribute(ITEM_ATTRIBUTE_CHARGES)) or 0) or 0
		if existing and old + plan.lootSeller <= 65535 then
			existing:setAttribute(ITEM_ATTRIBUTE_CHARGES, old + plan.lootSeller)
			toppedUp = { item = existing, old = old }
		else
			parcels[#parcels + 1] = { itemId = CONFIG.LOOT_SELLER_ID, count = 1, charges = plan.lootSeller }
		end
	end

	for _, parcel in ipairs(parcels) do
		local itemType = ItemType(parcel.itemId)
		local stackable = itemType:isStackable()
		local deliveries = stackable and 1 or parcel.count
		local each = stackable and parcel.count or 1
		local typeCharges = tonumber(itemType:getCharges()) or 0
		for _ = 1, deliveries do
			local item = Game.createItem(parcel.itemId, each)
			if not item then
				undo()
				return false, ERR_BUSY
			end
			-- Game.createItem reads `count` as the charges of a charged item,
			-- so a charged item would arrive with 1 charge. A stackable charged
			-- item (the Rune of Mystery) keeps its charges equal to its count
			-- (lib/rarity/rarity_identify.lua, Surge.dropLoot).
			if parcel.charges then
				item:setAttribute(ITEM_ATTRIBUTE_CHARGES, parcel.charges)
			elseif typeCharges > 0 then
				item:setAttribute(ITEM_ATTRIBUTE_CHARGES, stackable and each or typeCharges)
			end
			if inbox:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= RETURNVALUE_NOERROR then
				item:remove()
				undo()
				return false, ERR_INBOX
			end
			added[#added + 1] = item
		end
	end
	return true, undo
end

-- ── Grants that cannot be undone (step 6) ──────────────────────────────────
-- Returns the lines as really granted (the XP boost may hit the cap).

local function applyIrreversible(player, plan)
	if plan.xpSeconds > 0 then
		local current = tonumber(player:getXpBoostTime()) or 0
		local newTime = math.min(current + plan.xpSeconds, CONFIG.XP_CAP_S)
		local addedSeconds = math.max(0, newTime - current)
		if newTime > current then
			local percent = CONFIG.XP_PERCENT
			if current > 0 and player.getXpBoostPercent then
				percent = math.max(percent, tonumber(player:getXpBoostPercent()) or 0)
			end
			player:setXpBoostPercent(percent)
			player:setXpBoostTime(newTime)
		end
		if addedSeconds < plan.xpSeconds then
			-- Rewrite the XP lines to what really landed.
			local remaining = math.floor(addedSeconds / 60)
			for _, line in ipairs(plan.lines) do
				if line.kind == LINE_XP then
					local minutes = math.min(line.amount, remaining)
					remaining = remaining - minutes
					line.amount = minutes
					if minutes > 0 then
						line.text = "+" .. CONFIG.XP_PERCENT .. "% XP for " .. minutesText(minutes) .. " (3 hours is the most)"
					else
						line.text = "Your XP boost is full (3 hours)"
					end
				end
			end
		end
	end

	if plan.staminaMinutes > 0 then
		local current = tonumber(player:getStamina()) or 0
		player:setStamina(math.min(CONFIG.STAMINA_MAX, current + plan.staminaMinutes))
	end

	for _, cosmetic in ipairs(plan.cosmetics) do
		if cosmetic[1] == "addon" then
			player:addOutfitAddon(cosmetic[2], cosmetic[4] or 3)
			player:addOutfitAddon(cosmetic[3], cosmetic[4] or 3)
		elseif cosmetic[1] == "mount" then
			player:addMount(cosmetic[2])
		end
	end
end

-- ── Database ───────────────────────────────────────────────────────────────

local function loadState(accountId)
	local resultId = db.storeQuery(string.format(
		"SELECT `last_day`, `slot`, `streak`, `best_streak`, `shields`, `milestones` " ..
		"FROM `daily_reward_state` WHERE `account_id` = %d", accountId))
	if not resultId then
		return nil
	end
	local state = {
		lastDay = result.getNumber(resultId, "last_day"),
		slot = result.getNumber(resultId, "slot"),
		streak = result.getNumber(resultId, "streak"),
		best = result.getNumber(resultId, "best_streak"),
		shields = result.getNumber(resultId, "shields"),
		milestones = result.getNumber(resultId, "milestones"),
	}
	result.free(resultId)
	return state
end

local function loadClaim(accountId, day)
	local resultId = db.storeQuery(string.format(
		"SELECT `player_id`, `slot`, `streak`, `reward_text` " ..
		"FROM `daily_reward_claims` WHERE `account_id` = %d AND `day` = %d", accountId, day))
	if not resultId then
		return nil
	end
	local claim = {
		playerId = result.getNumber(resultId, "player_id"),
		slot = result.getNumber(resultId, "slot"),
		streak = result.getNumber(resultId, "streak"),
		text = result.getString(resultId, "reward_text"),
	}
	result.free(resultId)
	return claim
end

-- "ok" = this call wrote the row; "duplicate" = the row was already there;
-- "failed" = the query itself failed.
local function insertClaim(accountId, day, player, newState, text)
	local ok = db.query(string.format(
		"INSERT IGNORE INTO `daily_reward_claims` " ..
		"(`account_id`, `day`, `player_id`, `slot`, `streak`, `reward_text`, `claimed_at`) " ..
		"VALUES (%d, %d, %d, %d, %d, %s, %d)",
		accountId, day, player:getGuid(), newState.slot, newState.streak,
		db.escapeString(text:sub(1, 255)), os.time()))
	if not ok then
		return "failed"
	end
	if (tonumber(db.affectedRows()) or 0) < 1 then
		return "duplicate"
	end
	return "ok"
end

local function saveState(accountId, s)
	return db.query(string.format(
		"INSERT INTO `daily_reward_state` " ..
		"(`account_id`, `last_day`, `slot`, `streak`, `best_streak`, `shields`, `milestones`, `updated_at`) " ..
		"VALUES (%d, %d, %d, %d, %d, %d, %d, %d) ON DUPLICATE KEY UPDATE " ..
		"`last_day` = VALUES(`last_day`), `slot` = VALUES(`slot`), `streak` = VALUES(`streak`), " ..
		"`best_streak` = VALUES(`best_streak`), `shields` = VALUES(`shields`), " ..
		"`milestones` = VALUES(`milestones`), `updated_at` = VALUES(`updated_at`)",
		accountId, s.lastDay, s.slot, s.streak, s.best, s.shields, s.milestones, os.time()))
end

-- ── What the player sees: a snapshot ───────────────────────────────────────

local function inFight(player)
	return (player.isPzLocked and player:isPzLocked())
		or (player.hasCondition and CONDITION_INFIGHT and player:hasCondition(CONDITION_INFIGHT))
		or false
end

-- Everything STATE needs, from one read of the two rows.
local function snapshot(player)
	local accountId = player:getAccountId()
	local today = currentDay()
	local premium = isPremiumPlayer(player)
	local state = loadState(accountId)
	local claim = loadClaim(accountId, today)

	local snap = {
		premium = premium,
		state = state,
		claim = claim,
		shields = state and state.shields or 0,
		best = state and state.best or 0,
		shieldMax = premium and CONFIG.SHIELD_MAX.premium or CONFIG.SHIELD_MAX.free,
	}

	if claim then
		snap.status = STATUS_CLAIMED
		snap.todayIndex = clampInt(claim.slot, 0, 6)
		snap.streak = state and state.lastDay == today and state.streak or claim.streak
		snap.claimedText = claim.text or ""
	else
		local preview = advance(state, today, premium)
		snap.todayIndex = preview and preview.slot or (state and state.slot or 0)
		-- The streak as it stands before today's claim: 0 if it already broke.
		if preview and preview.streak > 1 then
			snap.streak = preview.streak - 1
		else
			snap.streak = 0
		end
		snap.claimedText = ""
		snap.status = STATUS_READY
	end

	if not CONFIG.ENABLED then
		snap.status = STATUS_OFF
	elseif snap.status ~= STATUS_CLAIMED and player:getLevel() < CONFIG.MIN_LEVEL then
		snap.status = STATUS_LEVEL
	end
	return snap
end

-- ── Wire (protocol version 1) ──────────────────────────────────────────────
--
-- Little-endian; strings are u16 length + Latin-1 bytes (all text here is
-- plain ASCII). Item ids are CLIENT ids (ItemType:getClientId()).
--
-- client -> server 0x41: u8 action
--   0x01 HELLO    u8 protocolVersion (1)   -> STATE show=0
--   0x02 OPEN                               -> STATE show=1
--   0x03 CLAIM                              -> RESULT or ERROR
--   0x04 REFRESH                            -> STATE show=0
--   HELLO/OPEN/REFRESH share the per-character key "daily_reward:read"
--   (400 ms); CLAIM uses a per-ACCOUNT 1500 ms key shared with the shrine. A
--   request blocked by a cooldown gets ERROR 5.
--   A request other than HELLO before HELLO gets a text message, never 0x44.
--
-- server -> client 0x44: u8 resp
--   0x01 STATE   = STATE body
--   0x02 RESULT  = u8 claimedNow, u16 oldStreak, u8 note, u8 shieldsSpent,
--                  u8 effectPeak, u8 lineCount, lines, string where,
--                  u8 milestonePaid, string milestoneText, then STATE body
--   0x03 ERROR   = u8 code, string text, then STATE body
--
-- STATE body: u8 version, u8 show, u8 status, u8 premium, u16 streak,
--   u16 bestStreak, u8 shields, u8 shieldMax, u32 secondsToReset,
--   u16 xpBoostSecondsLeft, u16 levelRequired, u8 todayIndex, u8 dayCount (7),
--   dayCount x (u8 lineCount, lines), string claimedText, u16 milestoneAt,
--   u16 milestoneClientItemId, u8 milestoneKind, string milestoneText
-- line: u8 kind, u16 clientItemId, u16 amount, string text

local function addLines(out, lines)
	local count = math.min(#lines, 255)
	out:addByte(count)
	for i = 1, count do
		local line = lines[i]
		out:addByte(line.kind)
		out:addU16(clampInt(clientIdOf(line.itemId), 0, 65535))
		out:addU16(clampInt(line.amount, 0, 65535))
		out:addString(line.text or "")
	end
end

local function addStateBody(out, player, snap, show)
	out:addByte(PROTOCOL_VERSION)
	out:addByte(show and 1 or 0)
	out:addByte(snap.status)
	out:addByte(snap.premium and 1 or 0)
	out:addU16(clampInt(snap.streak, 0, 65535))
	out:addU16(clampInt(snap.best, 0, 65535))
	out:addByte(clampInt(snap.shields, 0, 255))
	out:addByte(clampInt(snap.shieldMax, 0, 255))
	out:addU32(secondsToReset())
	out:addU16(clampInt(player.getXpBoostTime and player:getXpBoostTime() or 0, 0, 65535))
	out:addU16(clampInt(CONFIG.MIN_LEVEL, 0, 65535))
	out:addByte(clampInt(snap.todayIndex, 0, 6))
	out:addByte(#CONFIG.CYCLE)
	for slot = 0, #CONFIG.CYCLE - 1 do
		addLines(out, planDay(player, slot, snap.premium).lines)
	end
	out:addString(snap.claimedText or "")
	local at, clientItemId, kind, text = milestonePreview(player, nextMilestone(snap.state))
	out:addU16(at)
	out:addU16(clientItemId)
	out:addByte(kind)
	out:addString(text)
end

local function hasHello(player)
	return clientVersion[player:getId()] ~= nil
end

local function sendState(player, show, snap)
	if not hasHello(player) then
		return false
	end
	local out = NetworkMessage(player)
	out:addByte(OPCODE_DAILY_SEND)
	out:addByte(RESP_STATE)
	addStateBody(out, player, snap or snapshot(player), show)
	return out:sendToPlayer(player)
end

local function sendError(player, code, show, snap)
	if not hasHello(player) then
		return false
	end
	local out = NetworkMessage(player)
	out:addByte(OPCODE_DAILY_SEND)
	out:addByte(RESP_ERROR)
	out:addByte(code)
	out:addString(errorText(code))
	addStateBody(out, player, snap or snapshot(player), show ~= false)
	return out:sendToPlayer(player)
end

-- r = { claimedNow, oldStreak, note, shieldsSpent, effectPeak, lines, where,
--       milestoneText }
local function sendResult(player, r, snap)
	if not hasHello(player) then
		return false
	end
	local out = NetworkMessage(player)
	out:addByte(OPCODE_DAILY_SEND)
	out:addByte(RESP_RESULT)
	out:addByte(r.claimedNow and 1 or 0)
	out:addU16(clampInt(r.oldStreak, 0, 65535))
	out:addByte(r.note or NOTE_NONE)
	out:addByte(clampInt(r.shieldsSpent, 0, 255))
	out:addByte(r.effectPeak and 1 or 0)
	addLines(out, r.lines or {})
	out:addString(r.where or "")
	out:addByte((r.milestoneText or "") ~= "" and 1 or 0)
	out:addString(r.milestoneText or "")
	addStateBody(out, player, snap or snapshot(player), true)
	return out:sendToPlayer(player)
end

-- ── Fallback: ModalWindow 9030 (no HELLO this session) ─────────────────────

local function showDialog(player, lines)
	local window = ModalWindow(MODAL_WINDOW_ID, "Daily Reward", table.concat(lines, "\n"))
	window:addButton(MODAL_BUTTON_OK, "Ok")
	window:setDefaultEnterButton(MODAL_BUTTON_OK)
	window:setDefaultEscapeButton(MODAL_BUTTON_OK)
	window:sendToPlayer(player)
end

local function streakLine(streak)
	if streak <= 0 then
		return "You have no streak yet."
	end
	return "Your streak: " .. streak .. (streak == 1 and " day." or " days in a row.")
end

local function noteLine(note)
	if note == NOTE_SHIELD then
		return "Your shield saved your streak."
	elseif note == NOTE_RESET then
		return "You missed a day. Your streak started again."
	end
	return nil
end

local function tomorrowLine(player, snap)
	local nextSlot = (clampInt(snap.todayIndex, 0, 6) + 1) % 7
	return "Tomorrow: " .. planText(planDay(player, nextSlot, snap.premium)) .. "."
end

local function nextPrizeLine(player, snap)
	local at, _, _, text = milestonePreview(player, nextMilestone(snap.state))
	if at == 0 then
		return nil
	end
	return "Next prize at " .. at .. " days: " .. text .. "."
end

local function appendIf(list, line)
	if line then
		list[#list + 1] = line
	end
end

-- ── The claim ──────────────────────────────────────────────────────────────

DailyRewardSystem = DailyRewardSystem or {}

-- source: "button" (0x41 CLAIM) or "shrine". The reply goes out as a 0x44
-- packet when this session sent HELLO, otherwise as ModalWindow 9030.
function DailyRewardSystem.claim(player, source)
	if not player then
		return false
	end
	local viaPacket = hasHello(player)
	local accountId = player:getAccountId()

	local function refuse(code, snap)
		local text = errorText(code)
		player:sendCancelMessage(text)
		if viaPacket then
			sendError(player, code, true, snap)
		else
			showDialog(player, { "You did not get your reward yet.", text })
		end
		return true
	end

	-- 1. Cooldown (per account, shared with the shrine), off, level, fight.
	local now = nowMs()
	local last = claimAttemptAt[accountId]
	if last and now - last < CLAIM_COOLDOWN_MS then
		if source == "shrine" then
			-- A double click on a shrine: the first use already answered.
			return true
		end
		return refuse(ERR_BUSY)
	end
	claimAttemptAt[accountId] = now

	if not CONFIG.ENABLED then
		return refuse(ERR_OFF)
	end

	-- 2. Already claimed today on this account?
	local today = currentDay()
	local premium = isPremiumPlayer(player)
	local claim = loadClaim(accountId, today)
	if claim then
		if claim.playerId ~= player:getGuid() then
			return refuse(ERR_ACCOUNT)
		end
		local snap = snapshot(player)
		local wait = formatWait(secondsToReset())
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Daily reward: you got this today. Next reward in " .. wait .. ".")
		if viaPacket then
			sendResult(player, { claimedNow = false, oldStreak = snap.streak, lines = {}, where = "" }, snap)
		else
			local lines = { "You got this today.", "", streakLine(snap.streak), "Next reward in " .. wait .. ".",
				tomorrowLine(player, snap) }
			appendIf(lines, nextPrizeLine(player, snap))
			showDialog(player, lines)
		end
		return true
	end

	if player:getLevel() < CONFIG.MIN_LEVEL then
		return refuse(ERR_LEVEL)
	end
	if source ~= "shrine" and inFight(player) then
		return refuse(ERR_FIGHT)
	end

	-- 3. Decide the day and plan it.
	local state = loadState(accountId)
	local newState, note, shieldsSpent, newBits = advance(state, today, premium)
	if not newState then
		-- The state says today but there is no claim row: a half-written
		-- claim from a crash. Fail closed.
		return refuse(ERR_ACCOUNT)
	end
	local oldStreak = state and state.streak or 0
	if note == NOTE_RESET then
		oldStreak = 0
	end
	local plan = planDay(player, newState.slot, premium)
	local dayLines = #plan.lines
	local milestoneText = planMilestones(plan, player, newBits)
	local dayParts = {}
	for i = 1, dayLines do
		dayParts[#dayParts + 1] = plan.lines[i].text
	end

	-- 4. Deliver the items (undoable).
	local delivered, undoOrCode = deliver(player, plan)
	if not delivered then
		return refuse(undoOrCode)
	end
	local undo = undoOrCode

	-- 5. The claim row is the gate.
	local claimText = joinParts(dayParts)
	if milestoneText ~= "" then
		claimText = claimText .. ". Prize: " .. milestoneText
	end
	local inserted = insertClaim(accountId, today, player, newState, claimText)
	if inserted ~= "ok" then
		undo()
		return refuse(inserted == "duplicate" and ERR_ACCOUNT or ERR_BUSY)
	end

	-- 6. Grants that cannot be undone.
	applyIrreversible(player, plan)

	-- 7. State. 8. Save.
	if not saveState(accountId, newState) then
		logProblem(string.format("state row not written for account %d (claim row for day %d is there)", accountId, today))
	end
	if player.save and not player:save() then
		logProblem(string.format("player:save() failed after a claim (account %d, player %d)", accountId, player:getGuid()))
	end

	-- 9. Log text, then the window, then the effect.
	local dayText, grantedLines = {}, {}
	for i = 1, dayLines do
		dayText[#dayText + 1] = plan.lines[i].text
		grantedLines[i] = plan.lines[i]
	end
	local gotText = joinParts(dayText)
	local hasParcels = #plan.parcels > 0 or plan.lootSeller ~= nil
	local where = hasParcels and WHERE_TEXT or ""
	local snap = snapshot(player)
	local peak = newState.slot == 6 or newBits > 0

	local log = "Daily reward: " .. gotText .. "."
	if where ~= "" then
		log = log .. " " .. where
	end
	log = log .. " Streak: " .. newState.streak .. "."
	if milestoneText ~= "" then
		log = log .. " Prize: " .. milestoneText .. "!"
	end
	player:sendTextMessage(MESSAGE_INFO_DESCR, log)

	if viaPacket then
		sendResult(player, {
			claimedNow = true,
			oldStreak = oldStreak,
			note = note,
			shieldsSpent = shieldsSpent,
			effectPeak = peak,
			lines = grantedLines,
			where = where,
			milestoneText = milestoneText,
		}, snap)
	else
		local lines = { "You got " .. gotText .. "." }
		appendIf(lines, where ~= "" and where or nil)
		lines[#lines + 1] = ""
		lines[#lines + 1] = streakLine(newState.streak)
		appendIf(lines, noteLine(note))
		appendIf(lines, milestoneText ~= "" and ("Prize: " .. milestoneText .. "!") or nil)
		lines[#lines + 1] = tomorrowLine(player, snap)
		appendIf(lines, nextPrizeLine(player, snap))
		showDialog(player, lines)
	end

	player:getPosition():sendMagicEffect(peak and CONST_ME_FIREWORK_YELLOW or CONST_ME_MAGIC_BLUE)
	return true
end

-- The shrine action (actions/systems/daily_reward_shrine.lua) calls only this.
function DailyRewardSystem.useShrine(player)
	return DailyRewardSystem.claim(player, "shrine")
end

-- Is a reward waiting for this character right now?
function DailyRewardSystem.isReady(player)
	if not CONFIG.ENABLED or player:getLevel() < CONFIG.MIN_LEVEL then
		return false
	end
	return loadClaim(player:getAccountId(), currentDay()) == nil
end

-- Exposed for tools/test_daily_reward.lua.
DailyRewardSystem.MODAL_WINDOW_ID = MODAL_WINDOW_ID
DailyRewardSystem.OPCODE_REQUEST = OPCODE_DAILY_REQUEST
DailyRewardSystem.OPCODE_SEND = OPCODE_DAILY_SEND
DailyRewardSystem.CONFIG = CONFIG
DailyRewardSystem.advance = advance
DailyRewardSystem.planDay = planDay
DailyRewardSystem.snapshot = snapshot
DailyRewardSystem.hasHello = hasHello
DailyRewardSystem.sendState = sendState

-- ── 0x41 handler ───────────────────────────────────────────────────────────

local requestHandler = PacketHandler(OPCODE_DAILY_REQUEST)

function requestHandler.onReceive(player, msg)
	local action = NetworkGuard.readByte(msg)
	if not action then
		return
	end

	if action == ACTION_HELLO then
		local version = NetworkGuard.readByte(msg)
		if not version or version < 1 then
			return
		end
		-- We speak version 1. A newer client reads the version byte first.
		clientVersion[player:getId()] = math.min(version, PROTOCOL_VERSION)
		if not NetworkGuard.cooldown(player, "daily_reward:read", READ_COOLDOWN_MS) then
			sendError(player, ERR_BUSY, false)
			return
		end
		sendState(player, false)
		return
	end

	if not hasHello(player) then
		-- Never send 0x44 bytes to a session that did not say HELLO.
		player:sendCancelMessage(errorText(ERR_BUSY))
		return
	end

	if action == ACTION_OPEN or action == ACTION_REFRESH then
		local show = action == ACTION_OPEN
		if not NetworkGuard.cooldown(player, "daily_reward:read", READ_COOLDOWN_MS) then
			sendError(player, ERR_BUSY, show)
			return
		end
		sendState(player, show)
	elseif action == ACTION_CLAIM then
		DailyRewardSystem.claim(player, "button")
	else
		-- Unknown action: answer with the state so the client is never left waiting.
		sendError(player, ERR_BUSY, false)
	end
end

requestHandler:register()

-- ── Login line and HELLO cleanup ───────────────────────────────────────────

local loginEvent = CreatureEvent("DailyRewardReadyLogin")

function loginEvent.onLogin(player)
	local playerId = player:getId()
	addEvent(function()
		local p = Player(playerId)
		if not p or not DailyRewardSystem.isReady(p) then
			return
		end
		if hasHello(p) then
			p:sendTextMessage(MESSAGE_INFO_DESCR, "Your daily reward is ready. Click the Daily Reward button.")
		else
			p:sendTextMessage(MESSAGE_INFO_DESCR, "Your daily reward is ready. Use a reward shrine.")
		end
	end, LOGIN_LINE_DELAY_MS)
	return true
end

loginEvent:type("login")
loginEvent:register()

local logoutEvent = CreatureEvent("DailyRewardHelloLogout")

function logoutEvent.onLogout(player)
	clientVersion[player:getId()] = nil
	return true
end

logoutEvent:type("logout")
logoutEvent:register()
