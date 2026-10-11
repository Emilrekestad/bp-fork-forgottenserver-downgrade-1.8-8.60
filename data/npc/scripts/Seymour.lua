local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
npcHandler.rats = {}
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local voices = {
	{ text = 'New here? Visit me! I will answer your questions!' },
	{ text = 'Get some training in the academy!' },
	{ text = 'Feeling lost? Ask me for help!' },
	{ text = 'Come and learn in the academy!' }
}
npcHandler:addModule(VoiceModule:new(voices))

-- Greeting and Farewell
local hiKeyword = keywordHandler:addGreetKeyword({'hi'}, {npcHandler = npcHandler, text = 'Hello, |PLAYERNAME|. Welcome to the Academy of Rookgaard. Do you want to be my {student}?'})
	hiKeyword:addChildKeyword({'student'}, StdModule.say, {npcHandler = npcHandler, text = 'Brilliant! We need fine adventurers like you! When you are ready, ask me for a {lesson}. See how {lesson} has a different colour? Say a coloured word to learn more.', reset = true})
	hiKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'Brilliant! We need fine adventurers like you! When you are ready, ask me for a {lesson}. See how {lesson} has a different colour? Say a coloured word to learn more.', reset = true})
	hiKeyword:addChildKeyword({''}, StdModule.say, {npcHandler = npcHandler, text = 'Only nonsense on your mind, eh?', reset = true})
keywordHandler:addAliasKeyword({'hello'})

keywordHandler:addFarewellKeyword({'bye'}, {npcHandler = npcHandler, text = 'Goodbye, |PLAYERNAME|! And remember: no running in the academy!'})
keywordHandler:addAliasKeyword({'farewell'})

-- Rats
local ratsKeyword = keywordHandler:addKeyword({'%d+', 'dead', 'rat'}, StdModule.say, {npcHandler = npcHandler},
	function(player, data) npcHandler.rats[player.uid] = data[1] return data[1] and data[1] > 0 and data[1] < 0xFFFFFFFF end,
	function(player)
		npcHandler:say(string.format('Did you bring me %d dead rats for your reward?', npcHandler.rats[player.uid]), player.uid)
	end)
	ratsKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'Thank you! Here is your reward.', reset = true},
		function(player) return player:getItemCount(3994) >= npcHandler.rats[player.uid] end,
		function(player) player:removeItem(3994, npcHandler.rats[player.uid]) player:addMoney(2 * npcHandler.rats[player.uid]) end
	)
	ratsKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'HEY! You do not have that many!', reset = true})
	ratsKeyword:addChildKeyword({''}, StdModule.say, {npcHandler = npcHandler, text = 'Go and find some rats to kill!', reset = true})

local ratKeyword = keywordHandler:addKeyword({'dead', 'rat'}, StdModule.say, {npcHandler = npcHandler, text = 'Did you bring me a dead rat for your reward?'})
	ratKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'Thank you! Here is your reward.', reset = true},
		function(player) return player:getItemCount(3994) > 0 end,
		function(player) player:removeItem(3994, 1) player:addMoney(2) end
	)
	ratKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'HEY! You do not have one! Stop playing tricks on me, or I will give you extra work!', reset = true})
	ratKeyword:addChildKeyword({''}, StdModule.say, {npcHandler = npcHandler, text = 'Go and find some rats to kill!', reset = true})

-- Quest
local boxKeyword = keywordHandler:addKeyword({'box'}, StdModule.say, {npcHandler = npcHandler, text = 'Do you have a nice present box for me?'})
	boxKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, text = 'THANK YOU! Here is a helmet that will serve you well.', reset = true},
		function(player) return player:getItemCount(2856) > 0 end,
		function(player) player:removeItem(2856, 1) player:addItem(3374, 1) end
	)
	boxKeyword:addChildKeyword({''}, StdModule.say, {npcHandler = npcHandler, text = 'HEY! You do not have one! Stop playing tricks on me, or I will give you extra work!', reset = true})

keywordHandler:addKeyword({'mission'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, I want to send our king a small present. But I have no nice box for it. If you find a nice {box}, please bring it to me.'},
	function(player) return player:getLevel() >= 4 end)
keywordHandler:addAliasKeyword({'quest'})
keywordHandler:addKeyword({'mission'}, StdModule.say, {npcHandler = npcHandler, text = 'You are still new. Killing rats is a good job for you. For each fresh {dead rat}, I give you 2 shiny gold coins.'})
keywordHandler:addAliasKeyword({'quest'})

keywordHandler:addKeyword({'fuck'}, StdModule.say, {npcHandler = npcHandler, text = 'For that word, I will wash your mouth with soap, young lady!'},
	function(player) return player:getSex() == PLAYERSEX_FEMALE end,
	function(player) player:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS) end)
keywordHandler:addKeyword({'fuck'}, StdModule.say, {npcHandler = npcHandler, text = 'For that word, I will wash your mouth with soap, young man!'}, nil,
	function(player) player:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS) end)

-- Basic keywords
keywordHandler:addKeyword({'hint'}, StdModule.rookgaardHints, {npcHandler = npcHandler})
keywordHandler:addKeyword({'island', 'of', 'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Some say it is an island with {vocation} teachers. Here, the {oracle} upstairs gives you your vocation at level 8.'})
keywordHandler:addKeyword({'time'}, StdModule.say, {npcHandler = npcHandler, text = 'It is |TIME|, so you are late. Hurry!'})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = 'My name is Seymour, but for you I am \'Sir\' Seymour.'})
keywordHandler:addKeyword({'sir'}, StdModule.say, {npcHandler = npcHandler, text = 'At least you know how to speak to an important man.'})
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = 'I am the master of this fine {academy}. I give {lessons} to my students.'})
keywordHandler:addKeyword({'lesson'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, which lesson did you want again? {Rookgaard}, {fighting}, {equipment}, {citizens}, the {academy} or the {oracle}?'})
keywordHandler:addKeyword({'bank'}, StdModule.say, {npcHandler = npcHandler, text = 'Gold in the bank is safe. Go downstairs to {Paulie} and ask him to {deposit} your money.'})
keywordHandler:addKeyword({'deposit'}, StdModule.say, {npcHandler = npcHandler, text = 'Yes, money in the bank stays safe. It is a good idea. And you can always get it back later.'})
keywordHandler:addKeyword({'how', 'are', 'you'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, the {king} sends no more soldiers. The {academy} has almost no money. And the end of the world is near. Apart from that, I am fine, I suppose.'})
keywordHandler:addKeyword({'citizen'}, StdModule.say, {npcHandler = npcHandler, text = 'Most citizens here are {merchants}. Say the name of any citizen. I will tell you about them.'})
keywordHandler:addKeyword({'merchant'}, StdModule.say, {npcHandler = npcHandler, text = 'Merchants buy and sell things. Ask them for a {trade} to see their offers.'})
keywordHandler:addKeyword({'troll'}, StdModule.say, {npcHandler = npcHandler, text = 'Trolls are nasty monsters. Do not fight them before level 3 or 4. It also depends on your {equipment}. Ask the bridge {guards} where they live!'})
keywordHandler:addKeyword({'guard'}, StdModule.say, {npcHandler = npcHandler, text = 'The guards {Dallheim} and {Zerbrus} keep {monsters} out of our village. They can also mark {dungeon} places on your map.'})
keywordHandler:addKeyword({'vocation'}, StdModule.say, {npcHandler = npcHandler, text = 'There are 4 vocations: {knights}, {paladins}, {sorcerers} and {druids}. At level 8, you choose one with the {oracle}.'})
keywordHandler:addKeyword({'sorcerer'}, StdModule.say, {npcHandler = npcHandler, text = 'Sorcerers are masters of fire, energy and death magic. At level 8, the {oracle} can make you one. Ask me about your {destiny}!'})
keywordHandler:addKeyword({'knight'}, StdModule.say, {npcHandler = npcHandler, text = 'Knights are strong melee fighters. At level 8, the {oracle} can make you one. Ask me about your {destiny}!'})
keywordHandler:addKeyword({'druid'}, StdModule.say, {npcHandler = npcHandler, text = 'Druids use nature magic and are great healers. At level 8, the {oracle} can make you one. Ask me about your {destiny}!'})
keywordHandler:addKeyword({'paladin'}, StdModule.say, {npcHandler = npcHandler, text = 'Paladins are fast distance fighters. At level 8, the {oracle} can make you one. Ask me about your {destiny}!'})
keywordHandler:addKeyword({'shop'}, StdModule.say, {npcHandler = npcHandler, text = 'There is a {weapon} and {armor} shop south of the academy. {Equipment} like {ropes} is sold in the north-west. {Potions} are sold in the south. And then there are the {farms}.'})
keywordHandler:addKeyword({'tibia'}, StdModule.say, {npcHandler = npcHandler, text = 'The world of Tibia is very big. There are so many places to explore! Deserts, islands, jungles, green fields and high mountains are waiting for you!'})
keywordHandler:addKeyword({'temple'}, StdModule.say, {npcHandler = npcHandler, text = 'Go to the temple when your {health} is very low. Go there when you are poisoned, too. Ask {Cipfried} to heal you. He often notices it himself.'})
keywordHandler:addKeyword({'health'}, StdModule.say, {npcHandler = npcHandler, text = 'The red bar on the right shows your health. If it goes down to 0, {death} is waiting for you.'})
keywordHandler:addKeyword({'death'}, StdModule.say, {npcHandler = npcHandler, text = 'Dying in Tibia hurts, so try to avoid it. You lose some {experience} points and some equipment. Keep your {health} high!'})
keywordHandler:addKeyword({'experience'}, StdModule.say, {npcHandler = npcHandler, text = 'You get experience when you fight {monsters}. Look at your skills window to see your progress.'})
keywordHandler:addKeyword({'monster'}, StdModule.say, {npcHandler = npcHandler, text = 'Good monsters to start hunting are {rats}. They live in the {sewers} below the village.'})
keywordHandler:addKeyword({'sewer'}, StdModule.say, {npcHandler = npcHandler, text = 'One way into the sewers is south of this {academy}. Find a sewer grate, then use it to climb down.'})
keywordHandler:addKeyword({'academy'}, StdModule.say, {npcHandler = npcHandler, text = 'The academy is the building you are standing in. We have a {library}, a {bank} and the room of the {oracle}.'})
keywordHandler:addKeyword({'library'}, StdModule.say, {npcHandler = npcHandler, text = 'There are many books on the shelves around you. Unless some naughty kids stole them again! Read them to learn more.'})
keywordHandler:addKeyword({'equip'}, StdModule.say, {npcHandler = npcHandler, text = 'Do not go hunting without good equipment. You need a {weapon}, {armor}, {shield}, {rope} and {shovel}. A {torch}, {legs}, a {helmet} and {shoes} are also good.'})
keywordHandler:addKeyword({'money'}, StdModule.say, {npcHandler = npcHandler, text = 'Kill {monsters} and take their {loot}. You can sell many of the things they carry.'})
keywordHandler:addKeyword({'loot'}, StdModule.say, {npcHandler = npcHandler, text = 'When a monster dies, select \'Open\' on its {corpse} to see inside. Sometimes it has {money}, or items you can sell to {merchants}.'})
keywordHandler:addKeyword({'corpse'}, StdModule.say, {npcHandler = npcHandler, text = 'You can even sell some corpses! Sell fresh dead rats to {Tom} the tanner, or to me. Tom also buys other dead animals. Ask him for a {trade}.'})
keywordHandler:addKeyword({'rope'}, StdModule.say, {npcHandler = npcHandler, text = 'You really need a rope in dungeons, or you might get stuck. Buy one from {Al Dee} or {Lee\'Delle}.'})
keywordHandler:addKeyword({'shovel'}, StdModule.say, {npcHandler = npcHandler, text = 'Some {dungeon} entrances must be dug open with a shovel. \'Use\' it on a loose stone pile to make a hole.'})
keywordHandler:addKeyword({'dungeon'}, StdModule.say, {npcHandler = npcHandler, text = 'Do not go down into dungeons without good {equipment}. When you are ready, ask the bridge {guards} about {monsters}.'})
keywordHandler:addKeyword({'torch'}, StdModule.say, {npcHandler = npcHandler, text = 'A torch gives you light in dark {dungeons}. \'Use\' it to light it. You can buy torches from {Al Dee} or {Lee\'Delle}.'})
keywordHandler:addKeyword({'student'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, I can give you useful {lessons}. Or some {hints} about the game. Or a small {quest}.'})
keywordHandler:addKeyword({'armor'}, StdModule.say, {npcHandler = npcHandler, text = 'Your first armor, a coat, does not protect you well. Earn some money first. Then buy a strong leather armor from {Dixi} or {Lee\'Delle}. Just ask them for a {trade}.'})
keywordHandler:addKeyword({'weapon'}, StdModule.say, {npcHandler = npcHandler, text = 'Your first weapon, a club, is not very good. Earn some {money} and buy a better one, like a sabre. {Obi} and {Lee\'Delle} sell them. Just ask for a {trade}.'})
keywordHandler:addKeyword({'helmet'}, StdModule.say, {npcHandler = npcHandler, text = 'A leather helmet is a good choice for a beginner. Buy one from {Dixi} or {Lee\'Delle}. Or, when you are strong enough, {loot} one from {trolls}.'})
keywordHandler:addKeyword({'shield'}, StdModule.say, {npcHandler = npcHandler, text = 'I am afraid you must buy your first shield yourself. A wooden shield from {Dixi} or {Lee\'Delle} is a good choice.'})
keywordHandler:addKeyword({'shoe'}, StdModule.say, {npcHandler = npcHandler, text = 'Leather boots are simple shoes, and they protect you well. Buy them from {Dixi} or {Lee\'Delle}. Or, when you are strong enough, {loot} them from {trolls}.'})
keywordHandler:addKeyword({'leg'}, StdModule.say, {npcHandler = npcHandler, text = 'Leather legs are good basic protection. You can buy them from {Dixi} or {Lee\'Delle}. Or, when you are strong enough, hunt {trolls}. Their {loot} sometimes has them.'})
keywordHandler:addKeyword({'food'}, StdModule.say, {npcHandler = npcHandler, text = 'Many animals, like rabbits or deer, drop good food. You can also buy food from {Willie} or {Billy}, the farmers.'})
keywordHandler:addKeyword({'premium'}, StdModule.say, {npcHandler = npcHandler, text = 'A premium account gives you more areas and more features.'})
keywordHandler:addKeyword({'king'}, StdModule.say, {npcHandler = npcHandler, text = 'Hail to King Tibianus! Long live our king! Not that he cares about an old soldier on this forgotten island...'})
keywordHandler:addKeyword({'potion'}, StdModule.say, {npcHandler = npcHandler, text = 'In an emergency, use a small health potion. It heals you fast. You can buy them at {Lily}\'s shop. She also has {antidote} potions.'})
keywordHandler:addKeyword({'antidote'}, StdModule.say, {npcHandler = npcHandler, text = 'Some monsters poison you. To stop the poison, use an antidote potion on yourself. Buy them at {Lily}\'s shop.'})
keywordHandler:addKeyword({'rookgaard'}, StdModule.say, {npcHandler = npcHandler, text = 'Rookgaard is the name of this {village} and of the whole {island}. It belongs to the kingdom of {Thais}, in the world of {Tibia}.'})
keywordHandler:addKeyword({'island'}, StdModule.say, {npcHandler = npcHandler, text = 'The island has a {premium} side and a free side. Both sides have {dungeons}. The premium side usually has fewer players.'})
keywordHandler:addKeyword({'thais'}, StdModule.say, {npcHandler = npcHandler, text = 'King Tibianus rules the city of Thais. There are many other cities, but you will learn about them later.'})
keywordHandler:addKeyword({'village'}, StdModule.say, {npcHandler = npcHandler, text = 'Important places here: the {temple}, the {shops}, the {academy} and the {bridges}.'})
keywordHandler:addKeyword({'bridge'}, StdModule.say, {npcHandler = npcHandler, text = 'Two bridges lead out of the village: one north, one west. Leave only when you are well {equipped} and at least level 2.'})
keywordHandler:addKeyword({'main'}, StdModule.say, {npcHandler = npcHandler, text = 'At level 8, you can go to the mainland. Talk to the {oracle} for that.'})
keywordHandler:addKeyword({'fighting'}, StdModule.say, {npcHandler = npcHandler, text = 'You have to fight {monsters} to train your {skills} and {level}. If you lose {health}, eat {food} or use a {potion} to heal.'})
keywordHandler:addKeyword({'skill'}, StdModule.say, {npcHandler = npcHandler, text = 'The more you use a weapon, the better your skill with it. Do not worry about that now. It becomes important when you have a {vocation}.'})
keywordHandler:addKeyword({'level'}, StdModule.say, {npcHandler = npcHandler, text = 'With enough experience, you reach the next level. You get more {health}, walk faster and can carry more.'})
keywordHandler:addKeyword({'farm'}, StdModule.say, {npcHandler = npcHandler, text = 'The farms are west of here. You can buy and sell {food} there. Food gives you back {health}.'})
keywordHandler:addKeyword({'rat'}, StdModule.say, {npcHandler = npcHandler, text = 'To attack a rat, click on it in your battle list. But make sure you have good {equipment}! Also, I give you 2 gold coins for each {dead rat}.'})
keywordHandler:addKeyword({'trade'}, StdModule.say, {npcHandler = npcHandler, text = 'I have nothing to trade myself. But you can ask {merchants} for a trade. A window opens with what they sell and buy.'})

keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, I can give you useful {lessons}. Or some {hints} about the game. Or a small {quest}.'})
keywordHandler:addAliasKeyword({'information'})

local destinyKeyword = keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Shall I try to guess your destiny?'}, function(player) return player:getStorageValue(Storage.RookgaardDestiny) == -1 end)
destinyKeyword:addChildKeyword({'yes'}, StdModule.say, {npcHandler = npcHandler, reset = true}, nil,
	function(player)
		local destiny = math.random(1, 4)
		if destiny == 1 then
			npcHandler:say('Hmmm, let me look at you. I see a clever light in your eyes. You want great power. You must be a future sorcerer!', player.uid)
		elseif destiny == 2 then
			npcHandler:say('Hmmm, let me look at you. You seem wise, with healing hands. You feel the power of nature. I think you are a born druid!', player.uid)
		elseif destiny == 3 then
			npcHandler:say('Hmmm, let me look at you. You have sharp eyes and quick hands. You would be great with a bow. I think you are a future paladin!', player.uid)
		elseif destiny == 4 then
			npcHandler:say('Hmmm, let me look at you. Strong, and not afraid of anything. You are clearly made to be a knight!', player.uid)
		end
		player:setStorageValue(Storage.RookgaardDestiny, destiny)
	end
)

keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, like I told you before: I see a sorcerer in you. But of course, the choice is yours!'}, function(player) return player:getStorageValue(Storage.RookgaardDestiny) == 1 end)
keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, like I told you before: I see a druid in you. But of course, the choice is yours!'}, function(player) return player:getStorageValue(Storage.RookgaardDestiny) == 2 end)
keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, like I told you before: I see a paladin in you. But of course, the choice is yours!'}, function(player) return player:getStorageValue(Storage.RookgaardDestiny) == 3 end)
keywordHandler:addKeyword({'destiny'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, like I told you before: I see a knight in you. But of course, the choice is yours!'}, function(player) return player:getStorageValue(Storage.RookgaardDestiny) == 4 end)

-- Names
keywordHandler:addKeyword({'obi'}, StdModule.say, {npcHandler = npcHandler, text = 'Obi sells and buys {weapons}. You can find his shop south of the academy.'})
keywordHandler:addKeyword({'norma'}, StdModule.say, {npcHandler = npcHandler, text = 'Norma opened a bar here not long ago. She sells drinks and snacks. Nothing important for you, young student.'})
keywordHandler:addKeyword({'loui'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, let us not talk about Loui.'})
keywordHandler:addKeyword({'santiago'}, StdModule.say, {npcHandler = npcHandler, text = 'A fine and helpful man. Without him, many new adventurers would be quite lost.'})
keywordHandler:addKeyword({'zirella'}, StdModule.say, {npcHandler = npcHandler, text = 'She is the mother of Tom the tanner. Apart from that, she is not important.'})
keywordHandler:addKeyword({'al', 'dee'}, StdModule.say, {npcHandler = npcHandler, text = 'Al Dee has an {equipment} shop in the north-west of the village. He sells useful things like {ropes}.'})
keywordHandler:addKeyword({'amber'}, StdModule.say, {npcHandler = npcHandler, text = 'A traveller from the {main} continent. I wonder why she came here. Nobody comes here because they want to.'})
keywordHandler:addKeyword({'billy'}, StdModule.say, {npcHandler = npcHandler, text = 'Billy is the cousin of {Willie}. His farm is on the {premium} side of the village.'})
keywordHandler:addKeyword({'willie'}, StdModule.say, {npcHandler = npcHandler, text = 'Willie is a good farmer, but he gets angry fast. He sells and buys {food}.'})
keywordHandler:addKeyword({'cipfried'}, StdModule.say, {npcHandler = npcHandler, text = 'A humble monk in the {temple} south of here. He heals you when you are hurt or poisoned.'})
keywordHandler:addKeyword({'dixi'}, StdModule.say, {npcHandler = npcHandler, text = 'Dixi sells and buys {armors}, {shields}, {helmets} and {legs}. Her shop is upstairs in {Obi}\'s shop, south of the academy.'})
keywordHandler:addKeyword({'hyacinth'}, StdModule.say, {npcHandler = npcHandler, text = 'A mysterious druid who lives somewhere in the wild. He sells small health {potions}, just like {Lily}.'})
keywordHandler:addKeyword({'lee\'delle'}, StdModule.say, {npcHandler = npcHandler, text = 'Lee\'Delle\'s shop is in the west of town, on the {premium} side. She sells everything cheaper.'})
keywordHandler:addKeyword({'lily'}, StdModule.say, {npcHandler = npcHandler, text = 'Lily sells {potions} in the south of town. They help a lot deep in a dungeon, when you need {health}.'})
keywordHandler:addKeyword({'oracle'}, StdModule.say, {npcHandler = npcHandler, text = 'The oracle is a mysterious being just upstairs. At level 8, you choose your {vocation} and home town there.'})
keywordHandler:addKeyword({'paulie'}, StdModule.say, {npcHandler = npcHandler, text = 'Yes, Paulie is very important. He works at the local {bank}.'})
keywordHandler:addKeyword({'seymour'}, StdModule.say, {npcHandler = npcHandler, text = 'Sir Seymour, yes, that is me.'})
keywordHandler:addKeyword({'tom'}, StdModule.say, {npcHandler = npcHandler, text = 'Tom the tanner buys fresh {corpses}, minotaur leather and paws. Carry the corpses to him fast, and make some {money}!'})
keywordHandler:addKeyword({'dallheim'}, StdModule.say, {npcHandler = npcHandler, text = 'He is the guard on the north {bridge}, and a great fighter. He knows where every {monster} lives. Just ask him about monsters!'})
keywordHandler:addKeyword({'zerbrus'}, StdModule.say, {npcHandler = npcHandler, text = 'He is the guard on the west {bridge}, and a great fighter. He knows where every {monster} lives. Just ask him about monsters!'})

npcHandler:setMessage(MESSAGE_WALKAWAY, 'Goodbye! And remember: no running in the academy!')

npcHandler:addModule(FocusModule:new())
