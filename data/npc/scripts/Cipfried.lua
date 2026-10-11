local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local voices = {
	{ text = 'Feeling lost, my child? Ask me for hints or help!' },
	{ text = 'Come to me if you need healing!' },
	{ text = 'Welcome to the temple of Rookgaard!' },
	{ text = 'Do not be afraid! Help is near!' }
}
npcHandler:addModule(VoiceModule:new(voices))

-- Greeting and Farewell
keywordHandler:addGreetKeyword({'hi'}, {npcHandler = npcHandler, text = 'Hello, |PLAYERNAME|! You look hurt. Let me heal your wounds. It is my job, after all.'},
	function(player) return player:getHealth() < 65 or player:getCondition(CONDITION_POISON) ~= nil end,
	function(player)
		local health = player:getHealth()
		if health < 65 then player:addHealth(65 - health) end
		player:removeCondition(CONDITION_POISON)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	end
)
keywordHandler:addAliasKeyword({'hello'})

keywordHandler:addGreetKeyword({'hi'}, {npcHandler = npcHandler, text = 'Hello, |PLAYERNAME|! I will {heal} you if you are hurt or poisoned. You can ask me for {help} or {hints}.'})
keywordHandler:addAliasKeyword({'hello'})

keywordHandler:addFarewellKeyword({'bye'}, {npcHandler = npcHandler, text = 'Farewell, |PLAYERNAME|!'})
keywordHandler:addAliasKeyword({'farewell'})

-- Basic keywords
keywordHandler:addKeyword({'hint'}, StdModule.rookgaardHints, {npcHandler = npcHandler})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = 'My name is Cipfried.'})
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = 'Me? Oh, I am just a humble {monk}. Ask me if you need {help} or {healing}.'})
keywordHandler:addKeyword({'time'}, StdModule.say, {npcHandler = npcHandler, text = 'Now it is |TIME|, my child.'})
keywordHandler:addKeyword({'monk'}, StdModule.say, {npcHandler = npcHandler, text = 'I gave my life to serve the good gods of {Tibia}. And to help new adventurers in this world.'})
keywordHandler:addKeyword({'bank'}, StdModule.say, {npcHandler = npcHandler, text = 'Put your money in the bank. Then you do not lose it if you get {killed}. The bank is under the academy, on the right.'})
keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'At level 8, your destiny is to choose a {vocation}. Will you be a {knight}, {sorcerer}, {paladin} or {druid}? It is a big decision!'})
keywordHandler:addKeyword({'tibia'}, StdModule.say, {npcHandler = npcHandler, text = 'That is where we are: the world of Tibia. We are in a village called {Rookgaard}. There are many {monsters}, {quests} and {citizens} here.'})
keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'How can I help you? Say the name of one of our {citizens}. I will tell you about them. I can also give you {hints} about {Tibia}.'})
keywordHandler:addKeyword({'citizen'}, StdModule.say, {npcHandler = npcHandler, text = 'Only a few people live in our village. Most of them are {merchants}. Ask them for a {trade}. You can also ask about other citizens, their {job} or Tibia.'})
keywordHandler:addKeyword({'trade'}, StdModule.say, {npcHandler = npcHandler, text = 'I have nothing to trade. But ask one of the {merchants}. They will gladly show you what you can buy or sell.'})
keywordHandler:addKeyword({'rat'}, StdModule.say, {npcHandler = npcHandler, text = 'One rat is not very dangerous. But do not let many rats trap you. They could still {kill} you.'})
keywordHandler:addKeyword({'spider'}, StdModule.say, {npcHandler = npcHandler, text = 'If you fight spiders, watch out for the {poisonous} ones. Poison makes you lose health all the time. Come to me, and I will heal the poison.'})
keywordHandler:addKeyword({'kill'}, StdModule.say, {npcHandler = npcHandler, text = 'If you die, you come back to life in this temple. But you lose experience and some equipment. That can really hurt. Take good care of yourself!'})
keywordHandler:addKeyword({'poison'}, StdModule.say, {npcHandler = npcHandler, text = 'Poison is very dangerous! Never drink green liquids. They are poison and make you lose health!'})
keywordHandler:addKeyword({'vocation'}, StdModule.say, {npcHandler = npcHandler, text = 'There are 4 vocations in Tibia: {knight}, {sorcerer}, {paladin} and {druid}. Each has its own special powers.'})
keywordHandler:addKeyword({'knight'}, StdModule.say, {npcHandler = npcHandler, text = 'Knights fight up close. They use melee weapons like swords, axes or clubs.'})
keywordHandler:addKeyword({'druid'}, StdModule.say, {npcHandler = npcHandler, text = 'Druids are nature magicians. They use ice and earth magic, and they heal others.'})
keywordHandler:addKeyword({'paladin'}, StdModule.say, {npcHandler = npcHandler, text = 'Paladins are trained distance fighters, and they use holy magic. You often see them with bows or crossbows.'})
keywordHandler:addKeyword({'sorcerer'}, StdModule.say, {npcHandler = npcHandler, text = 'Sorcerers are elemental magicians. They are masters of fire, energy and death magic.'})
keywordHandler:addKeyword({'shop'}, StdModule.say, {npcHandler = npcHandler, text = 'You can buy and sell things with merchants. Just talk to them and ask for a {trade}. They will gladly show you what they sell and buy.'})
keywordHandler:addKeyword({'equip'}, StdModule.say, {npcHandler = npcHandler, text = 'When you have some {gold}, buy equipment from the {merchants} here. Some {monsters} also carry equipment.'})
keywordHandler:addKeyword({'shovel'}, StdModule.say, {npcHandler = npcHandler, text = 'Shovels are very useful. A loose pile of stones can hide an entrance. Without a shovel, how would you know?'})
keywordHandler:addKeyword({'rope'}, StdModule.say, {npcHandler = npcHandler, text = 'Never go adventuring without a rope! If you fall into a hole, a rope gets you out.'})
keywordHandler:addKeyword({'weapon'}, StdModule.say, {npcHandler = npcHandler, text = 'To fight enemies, you need a weapon. You can buy weapons at {Obi}\'s shop.'})
keywordHandler:addKeyword({'food'}, StdModule.say, {npcHandler = npcHandler, text = 'Food is very important for your health. Hurt after a fight with a {monster}? Select \'Use\' on food, like cheese, ham or meat. This slowly gives you back health.'})
keywordHandler:addKeyword({'premium'}, StdModule.say, {npcHandler = npcHandler, text = 'Premium adventurers pay taxes, so they get special rights. For example, they can travel by {ship}. They also get better deals from {merchants}.'})
keywordHandler:addKeyword({'ship'}, StdModule.say, {npcHandler = npcHandler, text = {'Ships are an easy way to travel to far cities. In any harbour, ask the captain where his ship sails.', 'Travel by ship costs some gold, so bring money with you.'}})
keywordHandler:addKeyword({'potion'}, StdModule.say, {npcHandler = npcHandler, text = 'Potions help a lot in a fight deep in a dungeon. If you are not in danger, just eat {food} to heal.'})
keywordHandler:addKeyword({'academy'}, StdModule.say, {npcHandler = npcHandler, text = 'The academy is just north of here. {Seymour} teaches useful things there!'})
keywordHandler:addKeyword({'king'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, King Tibianus of course. The island of {Rookgaard} belongs to his kingdom.'})
keywordHandler:addKeyword({'rookgaard'}, StdModule.say, {npcHandler = npcHandler, text = 'The {gods} chose this island as the place where new souls arrive. The {citizens} will help you if you ask them.'})
keywordHandler:addKeyword({'god'}, StdModule.say, {npcHandler = npcHandler, text = 'They created {Tibia} and all life on it. Visit our {academy} and learn about them.'})
keywordHandler:addKeyword({'monster'}, StdModule.say, {npcHandler = npcHandler, text = 'Monsters are always a danger to this village. Please help us fight them! Start with {rats} in the {sewers}. Then try {spiders} or {wolves}.'})
keywordHandler:addKeyword({'merchant'}, StdModule.say, {npcHandler = npcHandler, text = 'You can buy and sell things with merchants. Just talk to them and ask for a {trade}. They will gladly show you what they sell and buy.'})
keywordHandler:addKeyword({'sewer'}, StdModule.say, {npcHandler = npcHandler, text = 'The sewers are right below this village. North of this temple, a sewer grate leads down. Many small huts in the village also lead to the sewers.'})

keywordHandler:addKeyword({'buy'}, StdModule.say, {npcHandler = npcHandler, text = 'I am sorry, but I do not care for worldly things. To buy or sell, ask a merchant here for a trade.'})
keywordHandler:addAliasKeyword({'sell'})

keywordHandler:addKeyword({'shield'}, StdModule.say, {npcHandler = npcHandler, text = 'To protect yourself from enemies, you need armor and shields. You can buy both at {Dixi}\'s shop.'})
keywordHandler:addAliasKeyword({'armor'})

keywordHandler:addKeyword({'money'}, StdModule.say, {npcHandler = npcHandler, text = 'Fight {monsters} and take the things they carry. That earns you good gold. Many {citizens} buy that loot. Just ask around.'})
keywordHandler:addAliasKeyword({'gold'})

keywordHandler:addKeyword({'quest'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, I can do my own work, thank you. Looking for something to do? Ask the {citizens} here for {quests}. You could also help us fight {monsters}.'})
keywordHandler:addAliasKeyword({'mission'})

keywordHandler:addKeyword({'wolf'}, StdModule.say, {npcHandler = npcHandler, text = 'Wolves live only outside the village. To find their homes, talk to {Dallheim} or {Zerbrus} at the bridges.'})
keywordHandler:addAliasKeyword({'wolves'})

keywordHandler:addKeyword({'adventure'}, StdModule.say, {npcHandler = npcHandler, text = 'I can see a bright future for you... Soon you start a very big adventure. You will explore the world of {Tibia}. Maybe you will even change history!'})
keywordHandler:addAliasKeyword({'explore'})

keywordHandler:addKeyword({'heal'}, StdModule.say, {npcHandler = npcHandler, text = 'You are poisoned. I will help you.'},
	function(player) return player:getCondition(CONDITION_POISON) ~= nil end,
	function(player)
		local health = player:getHealth()
		if health < 65 then player:addHealth(65 - health) end
		player:removeCondition(CONDITION_POISON)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	end
)
keywordHandler:addKeyword({'heal'}, StdModule.say, {npcHandler = npcHandler, text = 'Let me heal your wounds.'},
	function(player) return player:getHealth() < 185 end,
	function(player)
		local health = player:getHealth()
		if health < 185 then player:addHealth(185 - health) end
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	end
)
keywordHandler:addKeyword({'heal'}, StdModule.say, {npcHandler = npcHandler, text = 'You do not look badly hurt, |PLAYERNAME|. I can only help in a real emergency. Just eat food to heal.'})

-- Names
keywordHandler:addKeyword({'obi'}, StdModule.say, {npcHandler = npcHandler, text = 'Obi\'s {shop} is north-east of this humble temple. He sells {weapons}. His granddaughter {Dixi} sells {armor} and {shields} upstairs.'})
keywordHandler:addKeyword({'norma'}, StdModule.say, {npcHandler = npcHandler, text = 'She recently opened a little bar north of this village.'})
keywordHandler:addKeyword({'loui'}, StdModule.say, {npcHandler = npcHandler, text = 'That is a sad story. He helped me guard this temple. But for some reason, he went mad.'})
keywordHandler:addKeyword({'santiago'}, StdModule.say, {npcHandler = npcHandler, text = 'I really like what he does. He welcomes new people to this island. That helps me a lot.'})
keywordHandler:addKeyword({'zirella'}, StdModule.say, {npcHandler = npcHandler, text = 'That old lady has not had an easy life. Her son {Tom} left her alone. I do not know why.'})
keywordHandler:addKeyword({'al', 'dee'}, StdModule.say, {npcHandler = npcHandler, text = 'Al Dee\'s shop has important equipment like {ropes}, {shovels} and torches.'})
keywordHandler:addKeyword({'amber'}, StdModule.say, {npcHandler = npcHandler, text = 'Amber is such a lovely girl. She is also a very experienced {explorer} and {adventurer}. It is always nice to talk with her.'})
keywordHandler:addKeyword({'billy'}, StdModule.say, {npcHandler = npcHandler, text = 'He is a farmer, just like his cousin {Willie}. But he does not talk to everybody.'})
keywordHandler:addKeyword({'willie'}, StdModule.say, {npcHandler = npcHandler, text = 'Willie is a farmer, just like his cousin {Billy}. His farm is left of the temple. You can buy and sell {food} there.'})
keywordHandler:addKeyword({'cipfried'}, StdModule.say, {npcHandler = npcHandler, text = 'Yes? How can I {help} you?'})
keywordHandler:addKeyword({'dixi'}, StdModule.say, {npcHandler = npcHandler, text = 'That is {Obi\'s} granddaughter. Her counter is just upstairs in Obi\'s shop. She helps him and sells {armor} and {shields}.'})
keywordHandler:addKeyword({'hyacinth'}, StdModule.say, {npcHandler = npcHandler, text = 'Hyacinth is a close friend of mine. Many years ago, he left the village to live alone. I think the busy village was too much for him.'})
keywordHandler:addKeyword({'lee\'delle'}, StdModule.say, {npcHandler = npcHandler, text = 'Lee\'Delle\'s shop is on the {premium} side of the village. You should visit her!'})
keywordHandler:addKeyword({'lily'}, StdModule.say, {npcHandler = npcHandler, text = 'You must have passed Lily\'s house on your way here. She sells {potions}. She also buys blueberries and cookies from you.'})
keywordHandler:addKeyword({'oracle'}, StdModule.say, {npcHandler = npcHandler, text = 'The oracle lives on the top floor of the {academy}, above {Seymour}. Go there at level 8 to find your {destiny}.'})
keywordHandler:addKeyword({'paulie'}, StdModule.say, {npcHandler = npcHandler, text = 'He works at the {bank}. He keeps your {money} safe.'})
keywordHandler:addKeyword({'seymour'}, StdModule.say, {npcHandler = npcHandler, text = 'Seymour is a loyal servant of the {king}. He teaches in the {academy}.'})
keywordHandler:addKeyword({'tom'}, StdModule.say, {npcHandler = npcHandler, text = 'Tom makes most of the leather armor in this village. You can sell him fresh corpses, or even minotaur leather.'})
keywordHandler:addKeyword({'dallheim'}, StdModule.say, {npcHandler = npcHandler, text = 'May the gods bless our loyal guards! Day and night they watch our bridges. They keep dangerous {monsters} out!'})
keywordHandler:addAliasKeyword({'zerbrus'})

npcHandler:setMessage(MESSAGE_WALKAWAY, 'Well, bye then.')
npcHandler:addModule(FocusModule:new())
