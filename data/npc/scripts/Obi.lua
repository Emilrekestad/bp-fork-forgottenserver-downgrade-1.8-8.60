local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local voices = {
	{ text = 'Only good steel and wood in my weapons!' },
	{ text = 'Buy your weapons here!' },
	{ text = 'I buy and sell all kinds of weapons. Come and look!' },
	{ text = 'Give those monsters a good beating with my weapons!' }
}
npcHandler:addModule(VoiceModule:new(voices))

-- Basic keywords
keywordHandler:addKeyword({'hint'}, StdModule.rookgaardHints, {npcHandler = npcHandler})
keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, how can I help you? Do you need some {hints}? Or do you want a {trade}? Just ask.'})
keywordHandler:addKeyword({'information'}, StdModule.say, {npcHandler = npcHandler, text = 'What do you want to know? I can tell you about {equipment}, {monsters} or {Rookgaard}.'})
keywordHandler:addKeyword({'torch'}, StdModule.say, {npcHandler = npcHandler, text = '{Al Dee} sells torches.'})
keywordHandler:addKeyword({'dungeon'}, StdModule.say, {npcHandler = npcHandler, text = 'Be careful down there! Take enough {torches} and a {rope}, or you might get lost.'})
keywordHandler:addKeyword({'king'}, StdModule.say, {npcHandler = npcHandler, text = 'The king asked merchants to come here. Only I was brave enough, and it was a big risk!'})
keywordHandler:addKeyword({'time'}, StdModule.say, {npcHandler = npcHandler, text = 'It is about |TIME|. Yes, |TIME|. I am so sorry, I have no watches for sale.'})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = 'My name is Obi, just Obi, the honest merchant. If you want to {trade}, just ask.'})
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = 'I am a merchant and the local {weapon} smith. Want to see my fine weapons, or sell me yours? Ask me for a {trade}.'})
keywordHandler:addKeyword({'equipment'}, StdModule.say, {npcHandler = npcHandler, text = 'An adventurer always needs a {backpack}, a {rope} and a {shovel}. And of course a {weapon}, an {armor} and a {shield}!'})
keywordHandler:addKeyword({'bank'}, StdModule.say, {npcHandler = npcHandler, text = 'If I were you, I would spend my money on good steel. Not put it in a "safe" bank!'})
keywordHandler:addKeyword({'mainland'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, the mainland has several continents. You can go there at level 8. Talk to the {oracle}.'})
keywordHandler:addKeyword({'rookgaard'}, StdModule.say, {npcHandler = npcHandler, text = 'Ah, Rookgaard. It became my sweet home. But I will always miss {Thais} and {Sam}.'})
keywordHandler:addKeyword({'thais'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, Thais, I will be back. One day, I will be back.'})
keywordHandler:addKeyword({'sam'}, StdModule.say, {npcHandler = npcHandler, text = 'My good old cousin Sam. Oh, how I miss him.'})
keywordHandler:addKeyword({'academy'}, StdModule.say, {npcHandler = npcHandler, text = 'Fighting teaches more than a boring book. But of course, you need good {equipment} to fight!'})
keywordHandler:addKeyword({'food'}, StdModule.say, {npcHandler = npcHandler, text = 'I asked them to let me sell food, but no! Sorry, ask {Willie} or {Billy} on the farms west of here.'})
keywordHandler:addKeyword({'monster'}, StdModule.say, {npcHandler = npcHandler, text = 'Good monsters to start with are rats. They live in the {sewers} under the village of {Rookgaard}.'})
keywordHandler:addKeyword({'sewer'}, StdModule.say, {npcHandler = npcHandler, text = 'There are many sewer entrances in Rookgaard. One is just outside this shop, to the left. For more about monsters and dungeons, ask the {guards}.'})
keywordHandler:addKeyword({'guard'}, StdModule.say, {npcHandler = npcHandler, text = 'The bridge guard {Dallheim} is north of here. Just follow the street. You cannot miss him.'})
keywordHandler:addKeyword({'merchant'}, StdModule.say, {npcHandler = npcHandler, text = 'Sadly, not many merchants are as honest as I am.'})
keywordHandler:addKeyword({'potion'}, StdModule.say, {npcHandler = npcHandler, text = 'I wish I could help you, but no. I must sell only weapons. Go see {Lily}.'})
keywordHandler:addKeyword({'blueberr'}, StdModule.say, {npcHandler = npcHandler, text = 'There are many blueberry bushes in and around this village. Nature is free.'})
keywordHandler:addKeyword({'how', 'are', 'you'}, StdModule.say, {npcHandler = npcHandler, text = 'I am fine. It is a little hot near the forge. But I love the sound of making {weapons}.'})
keywordHandler:addKeyword({'sell'}, StdModule.say, {npcHandler = npcHandler, text = 'Ask me for a {trade} to see what I buy.'})

keywordHandler:addKeyword({'armor'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, just upstairs. My granddaughter {Dixi} sells armors, shields and helmets.'})
keywordHandler:addAliasKeyword({'shield'})
keywordHandler:addAliasKeyword({'helmet'})

keywordHandler:addKeyword({'weapon'}, StdModule.say, {npcHandler = npcHandler, text = 'Yes, I sell weapons. Ask me for a {trade} to see what I sell and buy.'})

keywordHandler:addKeyword({'gold'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, no gold, no deal. Fight {monsters} and take the things they carry. Sell them to {merchants} for gold!'})
keywordHandler:addAliasKeyword({'money'})

keywordHandler:addKeyword({'rope'}, StdModule.say, {npcHandler = npcHandler, text = 'I wish I could help you, but no. I must sell only weapons. Go see {Al Dee} or {Lee\'Delle}.'})
keywordHandler:addAliasKeyword({'shovel'})
keywordHandler:addAliasKeyword({'backpack'})
keywordHandler:addAliasKeyword({'fishing'})

keywordHandler:addKeyword({'buy'}, StdModule.say, {npcHandler = npcHandler, text = 'I sell all kinds of {weapons}. Ask me for a {trade} to see them.'})
keywordHandler:addAliasKeyword({'stuff'})
keywordHandler:addAliasKeyword({'wares'})
keywordHandler:addAliasKeyword({'offer'})

-- Names
keywordHandler:addKeyword({'norma'}, StdModule.say, {npcHandler = npcHandler, text = 'I do not understand how she gave up such a good business. She should have listened to me! Someone could have run it for her.'})
keywordHandler:addKeyword({'loui'}, StdModule.say, {npcHandler = npcHandler, text = 'I told him there was no danger. But he did not listen. Nobody listens to me.'})
keywordHandler:addKeyword({'santiago'}, StdModule.say, {npcHandler = npcHandler, text = 'I wanted to open a tourist guide business with him. "Obi and Santiago\'s"! But he said no. I really do not understand why.'})
keywordHandler:addKeyword({'zirella'}, StdModule.say, {npcHandler = npcHandler, text = 'Nobody should treat an old woman like that. No way. That is bad.'})
keywordHandler:addKeyword({'al', 'dee'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, this man is so greedy, so greedy. He cheats poor adventurers like you!'})
keywordHandler:addKeyword({'amber'}, StdModule.say, {npcHandler = npcHandler, text = 'She is beautiful, very, very beautiful. I hope I can impress her somehow.'})
keywordHandler:addKeyword({'billy'}, StdModule.say, {npcHandler = npcHandler, text = 'He is just like his cousin {Willie}.'})
keywordHandler:addKeyword({'willie'}, StdModule.say, {npcHandler = npcHandler, text = 'This man should let me sell his food, too. He really should! Then he would have time for his farm.'})
keywordHandler:addKeyword({'cipfried'}, StdModule.say, {npcHandler = npcHandler, text = 'He should not heal people for free, no, he should not. The village could earn good money from it. And spend it on my smithy!'})
keywordHandler:addKeyword({'dixi'}, StdModule.say, {npcHandler = npcHandler, text = 'Oh, what a lovely little girl. She works so hard, and I do not even pay her! Such a sweet little girl!'})
keywordHandler:addKeyword({'hyacinth'}, StdModule.say, {npcHandler = npcHandler, text = 'I do not like him. In fact, I really dislike him. He is so greedy! He will not share his health potion money.'})
keywordHandler:addKeyword({'lee\'delle'}, StdModule.say, {npcHandler = npcHandler, text = 'She ruins the market with her low prices! This is bad for us honest merchants, really bad.'})
keywordHandler:addKeyword({'lily'}, StdModule.say, {npcHandler = npcHandler, text = 'I knew it! I knew she wanted to be the only potion seller here! But nobody listened to me!'})
keywordHandler:addKeyword({'oracle'}, StdModule.say, {npcHandler = npcHandler, text = 'The oracle, ah, such a strange being! At level 8, it takes you off this island. Yes, it will. Mark my words.'})
keywordHandler:addKeyword({'paulie'}, StdModule.say, {npcHandler = npcHandler, text = 'I told everyone he means trouble. He gets people to give him their money for the {bank}! They should leave it with us honest merchants!'})
keywordHandler:addKeyword({'seymour'}, StdModule.say, {npcHandler = npcHandler, text = 'He is the head of the local academy. I asked him to pay for your training. But nobody listens to Obi. Nobody listens to me, as usual.'})
keywordHandler:addKeyword({'tom'}, StdModule.say, {npcHandler = npcHandler, text = 'Well, he just buys what nobody else wants. Things that are long dead. I can live with that. Yes, I can live with that.'})
keywordHandler:addKeyword({'dallheim'}, StdModule.say, {npcHandler = npcHandler, text = 'What a hero, what a hero.'})
keywordHandler:addAliasKeyword({'zerbrus'})

npcHandler:setMessage(MESSAGE_WALKAWAY, 'Um yeah, good day.')
npcHandler:setMessage(MESSAGE_FAREWELL, 'Farewell, I hope you were satisfied with our service.')
npcHandler:setMessage(MESSAGE_SENDTRADE, 'Of course, just have a look at my weapons.')
npcHandler:setMessage(MESSAGE_GREET, 'Hello, hello, |PLAYERNAME|! Please come in, look, and buy! Want to see my offers? Ask me for a {trade}!')

npcHandler:addModule(FocusModule:new())
