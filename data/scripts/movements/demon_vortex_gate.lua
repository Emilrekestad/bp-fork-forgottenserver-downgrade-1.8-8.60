-- Demon vortex at 33313,31848,8 -- gated by level and Demon kills.
-- Level 100 or higher and 10 Demons killed in total (Bestiary kill count)
-- steps through; anyone else is sent back to where they came from.
-- Bound by position. The vortex on the map has no destination of its own:
-- a teleport item moves the player before any stepin script runs, so the
-- destination lives here.
-- The archway at 33290,31785,13 is the way back, open to everyone.

local REQUIRED_LEVEL = 100
local REQUIRED_DEMON_KILLS = 10
local DEMON_RACE_ID = 35 -- data/monsters/demons/demon.lua

local VORTEX = Position(33313, 31848, 8)
local DESTINATION = Position(33290, 31788, 13)

local function getDemonKills(player)
	if Game.getBestiaryKillCount then
		return Game.getBestiaryKillCount(player:getGuid(), DEMON_RACE_ID)
	end
	if CustomBestiary and CustomBestiary.getKillCount then
		return CustomBestiary.getKillCount(player:getGuid(), DEMON_RACE_ID)
	end
	return 0
end

local function sendBack(player, position, fromPosition, text)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, text)
	if fromPosition and fromPosition ~= position then
		player:teleportTo(fromPosition, true)
	end
	position:sendMagicEffect(CONST_ME_TELEPORT)
end

local vortex = MoveEvent()

function vortex.onStepIn(creature, item, position, fromPosition)
	local player = creature and creature:getPlayer()
	if not player then
		return true
	end

	if player:getLevel() < REQUIRED_LEVEL then
		sendBack(player, position, fromPosition, "You need level " .. REQUIRED_LEVEL .. " to use this vortex.")
		return true
	end

	local kills = getDemonKills(player)
	if kills < REQUIRED_DEMON_KILLS then
		sendBack(player, position, fromPosition, "Kill " .. REQUIRED_DEMON_KILLS ..
			" demons first. You have killed " .. kills .. ".")
		return true
	end

	position:sendMagicEffect(CONST_ME_TELEPORT)
	player:teleportTo(DESTINATION)
	DESTINATION:sendMagicEffect(CONST_ME_TELEPORT)
	return true
end

vortex:position(VORTEX)
vortex:type("stepin")
vortex:register()

local EXIT = Position(33290, 31785, 13)
local EXIT_DESTINATION = Position(33313, 31845, 8)

local exit = MoveEvent()

function exit.onStepIn(creature, item, position, fromPosition)
	local player = creature and creature:getPlayer()
	if not player then
		return true
	end

	position:sendMagicEffect(CONST_ME_TELEPORT)
	player:teleportTo(EXIT_DESTINATION)
	EXIT_DESTINATION:sendMagicEffect(CONST_ME_TELEPORT)
	return true
end

exit:position(EXIT)
exit:type("stepin")
exit:register()
