local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()		npcHandler:onThink()		end

local voices = {
	{ text = 'Evil little beasts... I hope someone helps me fight them.' },
	{ text = 'Nasty cockroaches!' },
	{ text = 'Hey! You there! Can you help me with a small quest? Say \'hi\' to talk to me!' },
	{ text = 'Do not be shy! Just say \'hi\' to me!' }
}
npcHandler:addModule(VoiceModule:new(voices))

local storeTalkCid = {}
local function greetCallback(cid)
	local player = Player(cid)
	if player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) < 1 then
		player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 1)
		player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 1)
		npcHandler:setMessage(MESSAGE_GREET, "Hello |PLAYERNAME|, welcome to Rookgaard! I saw you walk by. Can you help me? Please say {yes}!")
		storeTalkCid[cid] = 0
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 1 then
		npcHandler:setMessage(MESSAGE_GREET, "Oh, |PLAYERNAME|, it is you again! I know you are busy. But I really need your help. Please say {yes}!")
		storeTalkCid[cid] = 0
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 2 then
		npcHandler:say("Oh, what is wrong? My house is just south of here. Go inside and go upstairs. Then come back, and we will talk again.", cid)
		Position(32033, 32277, 6):sendMagicEffect(CONST_ME_TUTORIALARROW)
		return false
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 3 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back, |PLAYERNAME|! Ahh, you found my chest. Let me look at you. Are you wearing the coat, {yes}?")
		storeTalkCid[cid] = 2
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 4 then
		npcHandler:setMessage(MESSAGE_GREET, "Hey, I want to give you a free weapon! Do not say no to that. Say {yes}!")
		storeTalkCid[cid] = 2
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 5 then
		npcHandler:say("I forgot to tell you something. I need proof that you killed cockroaches. Please bring me 3 of their legs. Good luck!", cid)
		return false
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 6 then
		if player:removeItem(7882, 3) then
			npcHandler:setMessage(MESSAGE_GREET, "Good job! Here are 100 experience points for you! Oh, what was that? I think you reached a new level, {right}?")
			player:addExperience(100, true)
			player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 5)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 7)
			storeTalkCid[cid] = 4
		else
			npcHandler:say("I forgot to tell you something. I need proof that you killed cockroaches. Please bring me 3 of their legs. Good luck!", cid)
			return false
		end
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 7 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. You reached a new level, {right}?")
		storeTalkCid[cid] = 4
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 8 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. Did those nasty cockroaches hurt you, {yes}?")
		storeTalkCid[cid] = 5
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 9 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. I want to show you what damage looks like. Ready, {yes}?")
		storeTalkCid[cid] = 6
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 10 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. I was going to show you how to heal, {right}?")
		storeTalkCid[cid] = 7
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 11 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. I gave you a fish to eat, {right}?")
		storeTalkCid[cid] = 8
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 12 then
		npcHandler:setMessage(MESSAGE_GREET, "Welcome back! Where were we? Ah, yes. Have you seen Zirella, {yes}?")
		storeTalkCid[cid] = 9
	elseif player:getStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage) == 13 then
		npcHandler:setMessage(MESSAGE_GREET, "Hello again, |PLAYERNAME|! It is great to see you. Thank you again for your help!")
	end
	return true
end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:isFocused(cid) then
		return false
	end

	local player = Player(cid)
	if isInArray({"yes", "right", "ok"}, msg:lower()) then
		if storeTalkCid[cid] == 0 then
			npcHandler:say("Great! Please go to my house. It is just south of here. Go upstairs to my room and open the chest. You can keep what is inside! Then come back and say hi to me again. Is that clear, {yes}?", cid)
			Position(32033, 32277, 6):sendMagicEffect(CONST_ME_TUTORIALARROW)
			storeTalkCid[cid] = 1
		elseif storeTalkCid[cid] == 1 then
			npcHandler:say("Alright! Do you see the 'Quest Log' button? It shows your quests, like this one. {Bye} for now!", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 2)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 2)
			player:sendTutorial(3)
			npcHandler:releaseFocus(cid)
			npcHandler:resetNpc(cid)
		elseif storeTalkCid[cid] == 2 then
			if player:getItemCount(3562) > 0 then
				local coatSlot = player:getSlotItem(CONST_SLOT_ARMOR)
				if coatSlot then
					npcHandler:say("Ah, I can see it. It looks perfect on you! Now the fun part: let us get you a weapon! Are you ready for some {action}?", cid)
					player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 4)
					storeTalkCid[cid] = 3
				else
					npcHandler:say("Oh, you are not wearing it yet. Drag it from your bag to your armor slot. Look, I will show you again. Is it clear now, {yes}?", cid)
					player:sendTutorial(5)
					storeTalkCid[cid] = 2
				end
			else
				player:addItem(3562, 1)
				npcHandler:say("Oh no, did you lose my coat? Lucky you, I have another one here. Do not lose it again! Now the fun part: let us get you a weapon! Are you ready for some {action}?", cid)
				storeTalkCid[cid] = 3
			end
		elseif storeTalkCid[cid] == 3 then
			npcHandler:say("I knew I could count on you. Here, take this strong weapon. Now go back to my house and climb down the ladder. Good luck, and {bye} for now!", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 4)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 5)
			Position(32036, 32277, 6):sendMagicEffect(CONST_ME_TUTORIALARROW)
			player:addItem(3270, 1)
			npcHandler:releaseFocus(cid)
			npcHandler:resetNpc(cid)
		elseif storeTalkCid[cid] == 4 then
			npcHandler:say("That is great! Now you have more health. You can carry more and walk faster. Speaking of health: did those cockroaches hurt you, {yes}?", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 8)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 6)
			storeTalkCid[cid] = 5
		elseif storeTalkCid[cid] == 5 then
			npcHandler:say("Really? You look fine to me. It was only a small cut. But there are much worse monsters than cockroaches out there. Look at your status bar. You have 155 health right now. Let me show you something, {yes}?", cid)
			player:sendTutorial(19)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 9)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 7)
			storeTalkCid[cid] = 6
		elseif storeTalkCid[cid] == 6 then
			npcHandler:say("This is an important lesson from a veteran fighter. Take this! Look at your status bar again. You lost some health. Now I will show you how to heal, {yes}?", cid)
			player:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			Npc():getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			player:addHealth(-20)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 10)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 8)
			player:sendTutorial(19)
			storeTalkCid[cid] = 7
		elseif storeTalkCid[cid] == 7 then
			npcHandler:say({
				"Here, take this fish. I caught it myself. Find it in your bag, then 'Use' it to eat it. It slowly gives you back health. ...",
				"By the way: if you are badly hurt, visit Cipfried in the temple. He heals you for free. {Easy}, yes?"
			}, cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 9)
			player:addItem(3578, 1)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 11)
			storeTalkCid[cid] = 8
		elseif storeTalkCid[cid] == 8 then
			npcHandler:say("I knew you would understand. You can loot food from deer and rabbits. You find them in the forest near here. By the way... have you seen Zirella, {yes}?", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 12)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 10)
			storeTalkCid[cid] = 9
		elseif storeTalkCid[cid] == 9 then
			npcHandler:say("Really? She is looking for someone to help her. Maybe you can go and see her. She lives east of here, down the mountain. Thank you again, and {bye} for now!", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 13)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 11)
			player:addMapMark(Position(32045, 32270, 6), MAPMARK_GREENSOUTH, "To Zirella")
			npcHandler:releaseFocus(cid)
			npcHandler:resetNpc(cid)
		end
	elseif msgcontains(msg, "hurt") then
		if storeTalkCid[cid] == 6 then
			npcHandler:say("This is an important lesson from a veteran fighter. Take this! Look at your status bar again. You lost some health. Now I will show you how to heal, {yes}?", cid)
			player:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			Npc():getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			player:addHealth(-20)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 10)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 8)
			player:sendTutorial(19)
			storeTalkCid[cid] = 7
		end
	elseif msgcontains(msg, "action") then
		if storeTalkCid[cid] == 3 then
			npcHandler:say("I knew I could count on you. Here, take this strong weapon. Now go back to my house and climb down the ladder. Good luck, and {bye} for now!", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 4)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 5)
			Position(32036, 32277, 6):sendMagicEffect(CONST_ME_TUTORIALARROW)
			player:addItem(3270, 1)
			npcHandler:releaseFocus(cid)
			npcHandler:resetNpc(cid)
		end
	elseif msgcontains(msg, "easy") then
		if storeTalkCid[cid] == 8 then
			npcHandler:say("I knew you would understand. You can loot food from deer and rabbits. You find them in the forest near here. By the way... have you seen Zirella, {yes}?", cid)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoNpcGreetStorage, 12)
			player:setStorageValue(Storage.RookgaardTutorialIsland.SantiagoQuestLog, 10)
			storeTalkCid[cid] = 9
		end
	end
	return true
end

local function onReleaseFocus(cid)
	storeTalkCid[cid] = nil
end

npcHandler:setCallback(CALLBACK_ONRELEASEFOCUS, onReleaseFocus)

npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setMessage(MESSAGE_FAREWELL, "Take care, |PLAYERNAME|!")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Goodbye, traveller. Enjoy your time on Rookgaard.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
