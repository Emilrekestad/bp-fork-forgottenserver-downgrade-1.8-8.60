-- Eruaran (data/npc/Eruaran.xml): the umbral upgrades and the Dream Warden addons.
-- Rewritten 2026-11-22 (owner: "Keep the risk!", "Talking to him"). Old file:
-- BackpackOT-backups/eruaran-xml-retired-20261122/Eruaran.lua.
-- This classic script is the one the server runs (npcSystem "tfs" never loads data/npc/crystalserver).
--  * One table (LINES) drives every umbral line. Crude, umbral and master are always
--    base, base + 1 and base + 2 (checked against items.xml). "claw" is the Knight Claws katars.
--  * Risks are the old ones: create works 70 in 100 (on a fail the dream matter is lost);
--    improve 55 in 100 (on a fail, half the time the weapon breaks, half the time the
--    clusters are lost); transform 45 in 100 (on a fail, half the time the weapon breaks,
--    half the time it turns back into the crude weapon and half the clusters are lost).
--  * Nothing is taken before every check passed, and the new weapon must fit (capacity).
local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local DREAM_MATTER = 20063
local CLUSTER = 20062 -- cluster of solace

local STEPS = {
	create = { clusters = 20, dreamMatter = 1, chance = 70, from = nil, to = 0 },
	improve = { clusters = 75, chance = 55, from = 0, to = 1 },
	transform = { clusters = 150, chance = 45, from = 1, to = 2 },
}

-- type keyword -> choices { keyword, crude item id, hands }
local LINES = {
	sword = { { "blade", 20064, "one hand" }, { "slayer", 20067, "two hands" } },
	axe = { { "axe", 20070, "one hand" }, { "chopper", 20073, "two hands" } },
	club = { { "mace", 20076, "one hand" }, { "hammer", 20079, "two hands" } },
	claw = { { "katar", 50163, "one hand" } },
	bow = { { "bow", 20082 } },
	crossbow = { { "crossbow", 20085 } },
	spellbook = { { "spellbook", 20088 } },
}
local TYPE_ALIASES = { fist = "claw", claws = "claw", katar = "claw" }
local TYPE_LIST = "{sword}, {axe}, {club}, {claw}, {bow}, {crossbow} or {spellbook}"

local ADDONS = {
	["dream warden mask"] = { itemId = 20276, addon = 1 },
	["dream warden claw"] = { itemId = 20275, addon = 2 },
}

local state = {} -- cid -> { step, line, base } or { addon }

local function itemName(id) return ItemType(id):getName() end
local function clean(msg) return (msg:lower():gsub("^%s+", ""):gsub("%s+$", "")) end
local function setTopic(cid, t) npcHandler.topic[cid] = t end

local function offer(cid)
	local s = state[cid]
	local step = STEPS[s.step]
	local target = s.base + step.to
	if s.step == "create" then
		selfSay(string.format("For a %s I need 1 dream matter and %d clusters of solace. It works 70 times in 100. If it fails, the dream matter is gone and you keep the clusters. Shall I try? {yes} or {no}",
			itemName(target), step.clusters), cid)
	elseif s.step == "improve" then
		selfSay(string.format("Give me your %s and %d clusters of solace, and I make a %s. It works 55 times in 100. If it fails, either the weapon breaks or the clusters are gone. Shall I try? {yes} or {no}",
			itemName(s.base), step.clusters, itemName(target)), cid)
	else
		selfSay(string.format("Give me your %s and %d clusters of solace, and I make a %s. It works 45 times in 100. If it fails, either the weapon breaks, or it turns back into a %s and half the clusters are gone. Shall I try? {yes} or {no}",
			itemName(s.base + 1), step.clusters, itemName(target), itemName(s.base)), cid)
	end
	setTopic(cid, 3)
end

local function doStep(cid, player)
	local s = state[cid]
	local step = STEPS[s.step]
	local fromId = step.from and (s.base + step.from) or nil
	local toId = s.base + step.to

	if fromId and player:getItemCount(fromId) < 1 then
		return selfSay(string.format("You do not have a %s with you.", itemName(fromId)), cid)
	end
	if player:getItemCount(CLUSTER) < step.clusters then
		return selfSay(string.format("You need %d clusters of solace. You have %d.", step.clusters, player:getItemCount(CLUSTER)), cid)
	end
	if step.dreamMatter and player:getItemCount(DREAM_MATTER) < step.dreamMatter then
		return selfSay("You need 1 dream matter.", cid)
	end
	if player:getFreeCapacity() < ItemType(toId):getWeight() then
		return selfSay("You cannot carry the new weapon. Make some room first.", cid)
	end

	local pos = player:getPosition()
	if math.random(100) <= step.chance then
		if fromId and not player:removeItem(fromId, 1) then return end
		if step.dreamMatter and not player:removeItem(DREAM_MATTER, step.dreamMatter) then return end
		player:removeItem(CLUSTER, step.clusters)
		player:addItem(toId, 1)
		pos:sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return selfSay(string.format("Your dream is strong. It worked! Here is your %s.", itemName(toId)), cid)
	end

	pos:sendMagicEffect(CONST_ME_POFF)
	if s.step == "create" then
		player:removeItem(DREAM_MATTER, step.dreamMatter)
		return selfSay("It failed. The dream matter is gone. You keep your clusters.", cid)
	end
	local broke = math.random(100) <= 50
	if s.step == "improve" then
		if broke then
			player:removeItem(fromId, 1)
			return selfSay(string.format("It failed. Your %s broke. You keep your clusters.", itemName(fromId)), cid)
		end
		player:removeItem(CLUSTER, step.clusters)
		return selfSay(string.format("It failed. The clusters are gone. You keep your %s.", itemName(fromId)), cid)
	end
	-- transform
	player:removeItem(fromId, 1)
	if broke then
		return selfSay(string.format("It failed. Your %s broke. You keep your clusters.", itemName(fromId)), cid)
	end
	local half = math.floor(step.clusters / 2)
	player:removeItem(CLUSTER, half)
	player:addItem(s.base, 1)
	return selfSay(string.format("It failed. Your %s turned back into a %s, and %d clusters are gone.", itemName(fromId), itemName(s.base), half), cid)
end

-- Dream Warden addons (577 male, 578 female). Checked by the outfit itself: the old
-- storage only said "this character got it here".
local function giveAddon(cid, player, a)
	if player:hasOutfit(577, a.addon) or player:hasOutfit(578, a.addon) then
		return selfSay("You already have this addon.", cid)
	end
	if not player:isPremium() then
		return selfSay("Only premium players can get this addon.", cid)
	end
	if not player:removeItem(a.itemId, 1) then
		return selfSay(string.format("You do not have a %s with you.", itemName(a.itemId)), cid)
	end
	player:addOutfitAddon(577, a.addon)
	player:addOutfitAddon(578, a.addon)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	return selfSay("Here you are. Enjoy your new addon!", cid)
end

local function greetCallback(cid)
	npcHandler:setMessage(MESSAGE_GREET, "Ashari, |PLAYERNAME|. I make umbral weapons from dreams. I can {create}, {improve} or {transform} them. Ask me about {umbral} weapons or the Dream Warden {outfit}.")
	state[cid] = nil
	return true
end

local function creatureSayCallback(cid, type, message)
	if not npcHandler:isFocused(cid) then
		return false
	end
	local player = Player(cid)
	if not player then
		return false
	end
	local msg = clean(message)
	local topic = npcHandler.topic[cid] or 0
	local s = state[cid]

	if msg == "umbral" or msg == "information" or msg == "ingredients" then
		selfSay("There are three steps. {Create}: 1 dream matter and 20 clusters of solace make a crude umbral weapon. {Improve}: a crude one and 75 clusters make an umbral weapon. {Transform}: an umbral one and 150 clusters make a master weapon. Each step can fail.", cid)
		return true
	end

	if STEPS[msg] then
		state[cid] = { step = msg }
		selfSay("Which weapon? " .. TYPE_LIST .. "?", cid)
		setTopic(cid, 1)
		return true
	end

	if topic == 1 and s and s.step then
		local line = LINES[TYPE_ALIASES[msg] or msg]
		if not line then
			selfSay("I can work on " .. TYPE_LIST .. ".", cid)
			return true
		end
		s.line = line
		if #line == 1 then
			s.base = line[1][2]
			offer(cid)
		else
			local label = s.step == "transform" and "umbral" or "crude umbral"
			local start = s.step == "create" and "A" or "Your"
			selfSay(string.format("%s %s {%s} (%s) or %s {%s} (%s)?", start, label, line[1][1], line[1][3], label, line[2][1], line[2][3]), cid)
			setTopic(cid, 2)
		end
		return true
	end

	if topic == 2 and s and s.line then
		for _, choice in ipairs(s.line) do
			if msg == choice[1] then
				s.base = choice[2]
				offer(cid)
				return true
			end
		end
		selfSay(string.format("Say {%s} or {%s}.", s.line[1][1], s.line[2][1]), cid)
		return true
	end

	if topic == 3 and s and s.base then
		if msg == "yes" then
			doStep(cid, player)
		else
			selfSay("Come back when your dream is strong.", cid)
		end
		state[cid] = nil
		setTopic(cid, 0)
		return true
	end

	if msg == "outfit" or msg == "addon" or msg == "addons" then
		selfSay("For the first Dream Warden addon, bring me a {dream warden mask}. For the second, a {dream warden claw}.", cid)
		return true
	end
	if ADDONS[msg] then
		state[cid] = { addon = ADDONS[msg] }
		selfSay(string.format("Do you want to give me your %s for the addon? {yes} or {no}", msg), cid)
		setTopic(cid, 4)
		return true
	end
	if topic == 4 and s and s.addon then
		if msg == "yes" then
			giveAddon(cid, player, s.addon)
		else
			selfSay("Come back when you have it.", cid)
		end
		state[cid] = nil
		setTopic(cid, 0)
		return true
	end
	return true
end

npcHandler:setMessage(MESSAGE_FAREWELL, "Goodbye, |PLAYERNAME|.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Goodbye.")
npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)

local focusModule = FocusModule:new()
focusModule:addGreetMessage({ "hi", "hello", "ashari" })
focusModule:addFarewellMessage({ "bye", "farewell", "asgha thrazi" })
npcHandler:addModule(focusModule)
