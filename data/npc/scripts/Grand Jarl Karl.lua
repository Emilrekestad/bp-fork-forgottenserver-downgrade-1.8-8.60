-- Grand Jarl Karl -- fierce Nordic-Italian warrior, obsessive grinder,
-- rare-item collector, shortcut hunter and mechanics optimizer. Completely
-- separate from Old Man Bao -- they don't know each other and should never
-- reference each other in dialogue.
--
-- Foundation only, per owner's instruction: greeting/farewell/walkaway/job/
-- trade + randomized idle speech. Deliberately NOT built yet (a separate
-- design pass still to come): the "Bag You Want/Desire/Covet" trading
-- system, any real item IDs, currencies, or the rare-item/exploration
-- questline. Future work should extend this same keywordHandler/npcHandler,
-- same pattern as Old Man Bao and Bender Shun.

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

npcHandler:setMessage(MESSAGE_GREET, "Welcome, welcome! Sit down, stand up, whatever, we have loot to discuss!")
npcHandler:setMessage(MESSAGE_FAREWELL, "Go with fortune, amico, and if fortune fails then grind until statistics surrender!")
npcHandler:setMessage(MESSAGE_WALKAWAY, "He left before I finished... clever, I had forgotten the ending anyway!")

keywordHandler:addKeyword({ "job" }, StdModule.say, { npcHandler = npcHandler, text = "My job? Fight, hunt, find shortcuts, collect rarities and occasionally make catastrophic statistical decisions!" })
keywordHandler:addKeyword({ "trade" }, StdModule.say, { npcHandler = npcHandler, text = "Gold is everywhere, but THESE things, mamma mia, these things have stories!" })

-- Randomized idle speech -- same VoiceModule Old Man Bao and Bender Shun
-- already use, fires periodically and unprompted. Exactly the two canonical
-- idle lines given -- not padded out with invented ones.
local voices = {
	{ text = "Djagons... DJAGONS... Dragons." },
	{ text = "Wait, where have I been?" },
}

npcHandler:addModule(VoiceModule:new(voices))
-- The Pits of Inferno set. Karl never takes the items, he only wants to SEE them: one
-- from each of the seven rare bosses. Seen all seven, he hands over the Winged Druid
-- outfit, once per character. (Deliberately not described on the website.)
local REWARD_STORAGE = 51491
local OUTFITS = { 1831, 1832 } -- Winged Druid, male and female
local PITS_SET = {
	{ id = 6534, name = "the Imperor's trident" },
	{ id = 6537, name = "Mr. Punish's handcuffs" },
	{ id = 6535, name = "the Plasmother's remains" },
	{ id = 6540, name = "a piece of Massacre's shell" },
	{ id = 6539, name = "the Handmaiden's protector" },
	{ id = 6546, name = "Dracola's eye" },
	{ id = 6536, name = "Countess Sorrow's frozen tear" },
}

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:isFocused(cid) then
		return false
	end

	local player = Player(cid)
	if msgcontains(msg, "pits") or msgcontains(msg, "inferno") or msgcontains(msg, "collection")
		or msgcontains(msg, "rarities") or msgcontains(msg, "show") or msgcontains(msg, "set") then
		if player:getStorageValue(REWARD_STORAGE) > 0 then
			npcHandler:say("Those again! Beautiful, yes, but I have already seen them on you, amico. Go find me something new!", cid)
			return false
		end

		local missing = {}
		for _, piece in ipairs(PITS_SET) do
			if player:getItemCount(piece.id) < 1 then
				missing[#missing + 1] = piece.name
			end
		end

		if #missing == 0 then
			for _, lookType in ipairs(OUTFITS) do
				player:addOutfit(lookType)
			end
			player:setStorageValue(REWARD_STORAGE, 1)
			player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
			npcHandler:say({
				"Mamma mia... the trident, the handcuffs, the remains, the shell, the protector, the eye AND the tear! All seven! Shiny, shiny, shiny!",
				"You carry the Pits of Inferno in your backpack and you did not even blink. For this I have a surprise: the Winged Druid outfit! Wear it proudly, amico."
			}, cid)
			return false
		end

		npcHandler:say("Show me one rarity from each of the seven rare bosses of the Pits of Inferno, and I have a surprise for you! I still do not see: " .. table.concat(missing, ", ") .. ".", cid)
		return false
	end
	return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
