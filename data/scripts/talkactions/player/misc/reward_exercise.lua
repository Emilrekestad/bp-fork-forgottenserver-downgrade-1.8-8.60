-- !reward exercise: one training weapon with 3,000 charges a day, ONE PER
-- ACCOUNT per UTC day.
--
-- Retired earlier on 2026-10-11 (docs/superseded-scripts/retired-commands-
-- 20261011/), then brought back the same day: the owner answered the Daily
-- Reward design's open question 2 with "keep it, but one per account per day"
-- (docs/daily-reward/DESIGN.md section 9). Exercise left the daily reward
-- cycle, so this command is the training supply again.
--
-- Before, the 24-hour cooldown was a per-CHARACTER storage (90705), so alts
-- could farm it. Now the gate is the database row (account_id, day) in
-- `daily_reward_exercise_claims` (migration 97), written BEFORE the weapon is
-- made. A second character on the same account, a double send or a restart
-- can never pay twice. Storage 90705 is not read any more; it stays reserved
-- in lib/core/storages.lua.
--
-- The weapons are the TRAINING weapons (28540-28545, 50292), as before. They
-- work on exercise dummies (lib/functions/exercise_training.lua).

local CHARGES = 3000

local WEAPONS = {
	[1] = 28545, -- Sorcerer: training wand
	[2] = 28544, -- Druid: training rod
	[3] = 28543, -- Paladin: training bow
	[4] = 28540, -- Knight: training sword
	[5] = 28545, -- Master Sorcerer
	[6] = 28544, -- Elder Druid
	[7] = 28543, -- Royal Paladin
	[8] = 28540, -- Elite Knight
	[9] = 50292, -- Monk: training wraps
	[10] = 50292, -- Exalted Monk
}

local function currentDay()
	return math.floor(os.time() / 86400)
end

local function waitText()
	local seconds = math.max(0, (currentDay() + 1) * 86400 - os.time())
	local minutes = math.max(1, math.ceil(seconds / 60))
	local hours = math.floor(minutes / 60)
	minutes = minutes % 60
	if hours > 0 then
		return string.format("%d h %d min", hours, minutes)
	end
	return string.format("%d min", minutes)
end

-- "ok", "duplicate" or "failed".
local function insertClaim(accountId, day, player)
	local ok = db.query(string.format(
		"INSERT IGNORE INTO `daily_reward_exercise_claims` (`account_id`, `day`, `player_id`, `claimed_at`) " ..
		"VALUES (%d, %d, %d, %d)", accountId, day, player:getGuid(), os.time()))
	if not ok then
		return "failed"
	end
	if (tonumber(db.affectedRows()) or 0) < 1 then
		return "duplicate"
	end
	return "ok"
end

local function removeClaim(accountId, day, player)
	db.query(string.format(
		"DELETE FROM `daily_reward_exercise_claims` WHERE `account_id` = %d AND `day` = %d AND `player_id` = %d",
		accountId, day, player:getGuid()))
end

local rewardAction = TalkAction("!reward")

function rewardAction.onSay(player, words, param)
	if param == "" or param:lower() ~= "exercise" then
		player:sendCancelMessage("Write: !reward exercise")
		return false
	end

	local vocation = player:getVocation()
	local weaponId = WEAPONS[vocation and vocation:getId() or 0]
	if not weaponId then
		player:sendCancelMessage("You need a vocation to get a training weapon.")
		return false
	end

	local inbox = player:getStoreInbox()
	if not inbox then
		player:sendCancelMessage("Please wait a moment and try again.")
		return false
	end

	local accountId = player:getAccountId()
	local day = currentDay()
	local inserted = insertClaim(accountId, day, player)
	if inserted == "duplicate" then
		player:sendCancelMessage("You already got a training weapon today on this account. Try again in " .. waitText() .. ".")
		return false
	elseif inserted ~= "ok" then
		player:sendCancelMessage("Please wait a moment and try again.")
		return false
	end

	-- The row is written. If the weapon cannot be delivered, take the row back
	-- so the player can try again.
	local item = Game.createItem(weaponId, 1)
	if not item then
		removeClaim(accountId, day, player)
		player:sendCancelMessage("Please wait a moment and try again.")
		return false
	end
	item:setAttribute(ITEM_ATTRIBUTE_CHARGES, CHARGES)
	if inbox:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= RETURNVALUE_NOERROR then
		item:remove()
		removeClaim(accountId, day, player)
		player:sendCancelMessage("Your Store inbox is full. Make some room and try again.")
		return false
	end

	player:save()
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("You got a %s with %d charges. Look in your Store inbox.",
		ItemType(weaponId):getName(), CHARGES))
	return false
end

rewardAction:separator(" ")
rewardAction:register()
