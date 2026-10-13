-- Premium bridge at 32063,32192,7 and 32063,32193,7.
-- Only players with a premium account may step on these two tiles.
-- Bound by action id 50241, which both tiles carry on their ground.
-- Everyone else is moved back to the tile they came from.

local PREMIUM_BRIDGE_AID = 50241

local moveevent = MoveEvent()

function moveevent.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	if player:isPremium() then
		return true
	end

	if position == fromPosition then
		player:teleportTo(player:getTown():getTemplePosition(), false)
	else
		player:teleportTo(fromPosition, true)
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You may only pass here with a premium account.")
	return true
end

moveevent:type("stepin")
moveevent:aid(PREMIUM_BRIDGE_AID)
moveevent:register()
