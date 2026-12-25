-- Memorial Grounds outside Northport: when the stones get their names, and what
-- happens when somebody uses them. The rules are in lib/memorial_grounds.lua.

local start = GlobalEvent("MemorialGroundsStart")
function start.onStartup()
	print(string.format(">> Memorial Grounds: %d of %d stones found", MemorialGrounds.load(), #MemorialGrounds.STONES))
	return true
end
start:register()

-- Flowers and candles are taken away after a day, and come back after a map clean.
local clock = GlobalEvent("MemorialGroundsClock")
function clock.onThink()
	MemorialGrounds.drawAll()
	return true
end
clock:interval(60 * 1000)
clock:register()

local login = CreatureEvent("MemorialGroundsLogin")
function login.onLogin(player)
	player:registerEvent("MemorialGroundsDeath")
	MemorialGrounds.tellFlowers(player)
	return true
end
login:register()

local death = CreatureEvent("MemorialGroundsDeath")
function death.onDeath(player, corpse, killer, mostDamageKiller)
	MemorialGrounds.onDeath(player, killer, mostDamageKiller)
	return true
end
death:register()

local stone = Action()
function stone.onUse(player, item)
	local slot = MemorialGrounds.slotAt(item:getPosition())
	if not slot then
		return false
	end
	player:sendTextMessage(MESSAGE_INFO_DESCR, MemorialGrounds.layFlower(player, slot))
	return true
end
stone:aid(MemorialGrounds.STONE_AID)
stone:register()

local memorial = Action()
function memorial.onUse(player)
	MemorialGrounds.openBook(player)
	return true
end
memorial:aid(MemorialGrounds.MEMORIAL_AID)
memorial:register()
