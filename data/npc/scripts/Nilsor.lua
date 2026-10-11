local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()		npcHandler:onThink()		end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:isFocused(cid) then
		return false
	end
	local player = Player(cid)
	if msgcontains(msg, "svargrond") or msgcontains(msg, "passage") then
		npcHandler:say("Do you want to go back to Svargrond?", cid)
		npcHandler.topic[cid] = 10
	elseif msgcontains(msg, "mission") then
		npcHandler:say("I have no mission for you now.", cid)
		npcHandler.topic[cid] = 0
	elseif msgcontains(msg, "yes") then
		if npcHandler.topic[cid] == 10 then
			player:teleportTo(Position(32306, 31082, 7))
			player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
			npcHandler.topic[cid] = 0
		end
	end
	return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())