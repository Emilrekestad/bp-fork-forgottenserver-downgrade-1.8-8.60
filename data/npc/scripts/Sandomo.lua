local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local voices = {
	{text = 'Click... clack... click... clack...'},
	{text = 'Stop it! Stop the teeth!'},
	{text = 'Hara... no. I must not say it.'},
	{text = 'The mouths are open again. I hear them.'}
}
npcHandler:addModule(VoiceModule:new(voices))

-- Sandomo has no quest. He is a broken man who talks in circles.
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = 'My job? I kept the archives. Books, scrolls, secrets. Now I only keep my eyes open.'})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = 'Sandomo. I think. They call me in my dreams. They use another name.'})
keywordHandler:addKeyword({'mission'}, StdModule.say, {npcHandler = npcHandler, text = 'Mission? No, no, no. There is nothing to do here. Only to listen. Do you hear it?'})
keywordHandler:addKeyword({'quest'}, StdModule.say, {npcHandler = npcHandler, text = 'I have nothing for you. Nothing! Go before they hear you too.'})
keywordHandler:addKeyword({'haragoth'}, StdModule.say, {npcHandler = npcHandler, text = {'Who said that? Who said that name?! ...', 'Not here. Not out loud. It listens through the mouths. ...', 'Forget it. Forget I ever... I said nothing.'}})
keywordHandler:addKeyword({'hara'}, StdModule.say, {npcHandler = npcHandler, text = 'Hara... Hara... no. My tongue stops. It will not let me finish.'})
keywordHandler:addKeyword({'mouth'}, StdModule.say, {npcHandler = npcHandler, text = {'The gaping mouths. Big and wet and open. ...', 'They do not eat. They only click. Click and clack, all night long.'}})
keywordHandler:addKeyword({'click'}, StdModule.say, {npcHandler = npcHandler, text = {'Click... clack... You hear it too, yes? ...', 'Every night I close my eyes, and there they are. ...', 'The teeth. Click. Clack. They count something. I do not know what.'}})
keywordHandler:addKeyword({'clack'}, StdModule.say, {npcHandler = npcHandler, text = 'Clack! Ha! Clack! Do not say it! It makes them come closer.'})
keywordHandler:addKeyword({'sleep'}, StdModule.say, {npcHandler = npcHandler, text = {'Sleep? I have not slept in many days. ...', 'When I sleep, the mouths open. When I wake, I still hear them.'}})
keywordHandler:addKeyword({'dream'}, StdModule.say, {npcHandler = npcHandler, text = {'In my dreams there is a wall. Behind the wall, something big. ...', 'It has a name. It starts with... no. No. I will not.'}})
keywordHandler:addKeyword({'nightmare'}, StdModule.say, {npcHandler = npcHandler, text = 'This island IS a nightmare. We only walk inside it.'})
keywordHandler:addKeyword({'wall'}, StdModule.say, {npcHandler = npcHandler, text = 'Do not look at the wall too long. It looks back. I know it does.'})
keywordHandler:addKeyword({'bridge'}, StdModule.say, {npcHandler = npcHandler, text = 'The bridge, the bridge... Who cares about the bridge? They are already on our side!'})
keywordHandler:addKeyword({'archive'}, StdModule.say, {npcHandler = npcHandler, text = 'I read one book too many. One page. One word. That was enough.'})
keywordHandler:addKeyword({'book'}, StdModule.say, {npcHandler = npcHandler, text = 'I burned it. Then I wrote it again from memory. Then I burned it again.'})
keywordHandler:addKeyword({'inquisition'}, StdModule.say, {npcHandler = npcHandler, text = 'The Inquisition sent me here to study. Now I am what they should study.'})
keywordHandler:addKeyword({'gederas'}, StdModule.say, {npcHandler = npcHandler, text = 'My brother. He never came with me. Lucky Gederas. He never saw the mouths.'})
keywordHandler:addKeyword({'brother'}, StdModule.say, {npcHandler = npcHandler, text = 'Gederas watches me. Day and night. Who watches him, I wonder?'})
keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'Help me? Then make them stop. You cannot. Nobody can.'})
keywordHandler:addKeyword({'roshamuul'}, StdModule.say, {npcHandler = npcHandler, text = 'Rosha... muul. Even the name of this place has teeth.'})

npcHandler:setMessage(MESSAGE_GREET, 'Shh! Quiet! Do you hear it? Click... clack... Oh. It is only you, |PLAYERNAME|.')
npcHandler:setMessage(MESSAGE_FAREWELL, 'Go. Go! And do not sleep tonight.')
npcHandler:setMessage(MESSAGE_WALKAWAY, 'Yes, run! Run before the mouths open!')

npcHandler:addModule(FocusModule:new())
