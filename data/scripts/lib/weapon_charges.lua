-- Charged weapons (glooth club / axe / blade: 2 charges, ice rapier: 1) and spells.
--
-- The engine spends a charge on every AUTO-attack (Weapon::onUsedWeapon,
-- removecharge), and when the last one goes the item is removed. Spells never
-- did: knight spells set COMBAT_PARAM_USECHARGES, but nothing in the engine
-- reads it, so a glooth club could be used for exori forever as long as the
-- knight never auto-attacked. Owner call 2026-10-03: a spell uses a charge too,
-- ONE per cast no matter how many monsters it hits.
--
-- Done as a wrapper around Combat:execute, so no spell script has to change:
-- any combat flagged COMBAT_PARAM_USECHARGES, cast by a player holding a charged
-- melee or distance weapon, spends one charge when the cast went off. Executioner's
-- Throw runs several combats in one cast, so a per-cast flag (cleared by a
-- 1 ms timer) keeps it to one charge.

WeaponCharges = WeaponCharges or {}

local spentThisCast = {}

local CHARGED_TYPES = {
	[WEAPON_SWORD] = true,
	[WEAPON_CLUB] = true,
	[WEAPON_AXE] = true,
	[WEAPON_FIST] = true,
	[WEAPON_DISTANCE] = true,
}

-- The charged weapon the player is holding, or nil.
function WeaponCharges.heldWeapon(player)
	for _, slot in ipairs({ CONST_SLOT_LEFT, CONST_SLOT_RIGHT }) do
		local item = player:getSlotItem(slot)
		if item and item:getCharges() > 0 and CHARGED_TYPES[ItemType(item:getId()):getWeaponType()] then
			return item
		end
	end
	return nil
end

function WeaponCharges.spend(player)
	local playerId = player:getId()
	if spentThisCast[playerId] then
		return
	end
	if not configManager.getBoolean(configKeys.REMOVE_WEAPON_CHARGES) then
		return
	end
	local item = WeaponCharges.heldWeapon(player)
	if not item then
		return
	end

	spentThisCast[playerId] = true
	addEvent(function() spentThisCast[playerId] = nil end, 1)

	-- Read everything before transform: at 0 charges the engine removes the item.
	local name = item:getName()
	local left = item:getCharges() - 1
	item:transform(item:getId(), left)
	if left <= 0 then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, "Your " .. name .. " breaks.")
	end
end

local baseExecute = Combat.execute

function Combat.execute(self, creature, variant)
	local result = baseExecute(self, creature, variant)
	if result then
		local flag = self:getParameter(COMBAT_PARAM_USECHARGES)
		if (flag == 1 or flag == true) and creature and creature:isPlayer() then
			WeaponCharges.spend(creature)
		end
	end
	return result
end
