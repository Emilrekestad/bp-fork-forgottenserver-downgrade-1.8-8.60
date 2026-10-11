local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local voices = {
	{text = 'Do not mind my brother. He is just tired.'},
	{text = 'Someone has to stay with Sandomo. That is me.'},
	{text = 'Out there? Pah. I have seen worse. Probably.'}
}
npcHandler:addModule(VoiceModule:new(voices))

-- Gederas is Sandomo's brother. He acts cool, but he is afraid to go out.
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = 'I look after my brother. It is a full-time job these days.'})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = 'Gederas. The sane brother. Well... the saner one.'})
keywordHandler:addKeyword({'sandomo'}, StdModule.say, {npcHandler = npcHandler, text = {'Ah. You met my brother. I am sorry about him. ...', 'He was the smartest man I knew. Now he talks to teeth. ...', 'Do not take him too seriously. He just needs rest.'}})
keywordHandler:addKeyword({'brother'}, StdModule.say, {npcHandler = npcHandler, text = {'Sandomo went out on every trip. Every cave, every ruin. ...', 'I... stayed here. Someone had to watch the camp. ...', 'That is all. Nothing more to it.'}})
keywordHandler:addKeyword({'exploration'}, StdModule.say, {npcHandler = npcHandler, text = {'No, I never went with him. Not once. ...', 'Not because I was afraid! I had... other work. ...', 'Very important work. Here. In the camp.'}})
keywordHandler:addKeyword({'explore'}, StdModule.say, {npcHandler = npcHandler, text = 'Explore? Me? Maybe one day. When things are calmer. Much calmer.'})
keywordHandler:addKeyword({'leave'}, StdModule.say, {npcHandler = npcHandler, text = {'Leave? No, no. Look at him. He needs me. ...', 'I should not leave his side. Not even for an hour. ...', 'That is the only reason I stay. Of course.'}})
keywordHandler:addKeyword({'afraid'}, StdModule.say, {npcHandler = npcHandler, text = 'Afraid? Ha! Me? Of what, some noise in the night? Ha. Ha.'})
keywordHandler:addKeyword({'fear'}, StdModule.say, {npcHandler = npcHandler, text = 'I do not fear anything. I am just careful. There is a difference.'})
keywordHandler:addKeyword({'mouth'}, StdModule.say, {npcHandler = npcHandler, text = {'The mouths? Just stories. My brother has a big fantasy. ...', 'I have never seen one. And I plan to keep it that way. ...', 'I mean... I have no time to go and look. That is all.'}})
keywordHandler:addKeyword({'click'}, StdModule.say, {npcHandler = npcHandler, text = 'Click and clack. He says it all night. Now I hear it too. In my head. Only in my head.'})
keywordHandler:addKeyword({'clack'}, StdModule.say, {npcHandler = npcHandler, text = 'Please do not start with that too. One of you is enough.'})
keywordHandler:addKeyword({'haragoth'}, StdModule.say, {npcHandler = npcHandler, text = {'Where did you hear that? From Sandomo? ...', 'It means nothing. Just a word he made up. ...', 'Do not say it again. Not near him. Not near me.'}})
keywordHandler:addKeyword({'sleep'}, StdModule.say, {npcHandler = npcHandler, text = 'I sleep fine. Like a baby. With a torch on. And my back to the wall.'})
keywordHandler:addKeyword({'wall'}, StdModule.say, {npcHandler = npcHandler, text = 'That big wall out there? I have looked at it. From here. It is a good view.'})
keywordHandler:addKeyword({'bridge'}, StdModule.say, {npcHandler = npcHandler, text = 'I would cross it any day. But who would watch my brother then?'})
keywordHandler:addKeyword({'mission'}, StdModule.say, {npcHandler = npcHandler, text = 'I have no work for you. If you want to go out there, go. I will stay. For Sandomo.'})
keywordHandler:addKeyword({'quest'}, StdModule.say, {npcHandler = npcHandler, text = 'No quest here. Just a tired man and his very brave brother. That is me.'})
keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'If you go out there and see something... do not tell me. I mean, tell Sandomo. No, do not tell him either.'})
keywordHandler:addKeyword({'roshamuul'}, StdModule.say, {npcHandler = npcHandler, text = 'A nice island. From the camp. I hear the rest is nice too.'})
keywordHandler:addKeyword({'inquisition'}, StdModule.say, {npcHandler = npcHandler, text = 'The Inquisition sent us both. Sandomo went out. I kept the camp safe. We all have our part.'})

npcHandler:setMessage(MESSAGE_GREET, 'Oh, hello |PLAYERNAME|. If my brother scared you, I am sorry. He is not well.')
npcHandler:setMessage(MESSAGE_FAREWELL, 'Good bye. Going out there? Good. Rather you than... I mean, good luck.')
npcHandler:setMessage(MESSAGE_WALKAWAY, 'Fine. Go. I am staying right here. For my brother.')

npcHandler:addModule(FocusModule:new())
