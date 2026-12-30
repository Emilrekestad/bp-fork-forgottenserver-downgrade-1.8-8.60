-- Preludia, the helper of the test world (Emil, 29 Dec 2026): ask her for a level, for money
-- or for a skill, and you get it. "Maximum level 500 and skill level 110."
-- "All spells" teaches every spell of your vocation (Emil, 30 Dec 2026).
--
-- She stands in the temples. Who puts her there, and how to take her away again before the
-- real opening: data/scripts/globalevents/preludia.lua.
--
-- Text at A2 English (docs/plain-english.md).
local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()		npcHandler:onThink()		end

local MAX_LEVEL = 500
local MAX_SKILL = 110
local MIN_LEVEL = 8 -- somebody with a vocation is never lower
local MAX_ROOK_LEVEL = 31 -- the Oracle lets nobody leave Rookgaard above this
local MAX_GOLD = 100 * 1000 * 1000 -- for one question
local MAX_BANK = 1000 * 1000 * 1000 -- she gives nothing above this

local SKILLS = {
	{ id = SKILL_MAGLEVEL, name = "magic level", words = { "magic", "mlvl", "ml" } },
	{ id = SKILL_SWORD, name = "sword", words = { "sword", "swords" } },
	{ id = SKILL_AXE, name = "axe", words = { "axe", "axes" } },
	{ id = SKILL_CLUB, name = "club", words = { "club", "clubs" } },
	{ id = SKILL_FIST, name = "fist", words = { "fist", "fists" } },
	{ id = SKILL_DISTANCE, name = "distance", words = { "distance", "dist" } },
	{ id = SKILL_SHIELD, name = "shielding", words = { "shielding", "shield" } },
	{ id = SKILL_FISHING, name = "fishing", words = { "fishing" } },
}
local LEVEL = { "level", "levels", "lvl" }
local MONEY = { "money", "cash", "gold", "coins", "gp" }
local SPELLS = { "spell", "spells" }
local SKILL_LIST = "{magic}, {sword}, {axe}, {club}, {fist}, {distance}, {shielding} or {fishing}"

local asked = {} -- [cid] = what the next number is for: "level", "money" or a line of SKILLS

-- ------------------------------------------------------------------ reading

local function has(message, words)
	for _, word in ipairs(words) do
		if message:find("%f[%a]" .. word .. "%f[%A]") then
			return true
		end
	end
	return false
end

-- "300", "1,000,000", "1 000 000", "500k", "1.5kk", "2 million". Nil without a number.
local function numberIn(message)
	local digits, rest = message:gsub("(%d)[ ,](%d%d%d)%f[%D]", "%1%2"):gsub("(%d)[ ,](%d%d%d)%f[%D]", "%1%2"):match("(%d+%.?%d*)%s*(%a*)")
	local number = tonumber(digits)
	if not number then
		return nil
	end
	if rest == "k" then
		number = number * 1000
	elseif rest == "kk" or rest == "m" or rest:sub(1, 4) == "mill" then
		number = number * 1000 * 1000
	end
	return math.floor(math.min(number, 1e15))
end

local function pretty(number)
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

-- ------------------------------------------------------------------- giving

-- A level or skill from her is asked for and not earned. So while it is given, these do nothing:
-- the line in the world's feed, the clip for the character page, and the achievements with their
-- "first in the world". (At the next login the achievements come by themselves, in silence.)
-- The game calls every onAdvance script by itself, so it cannot be done with unregisterEvent.
local function quietly(change)
	local emit, clip, achievement = GameEvents.emitForPlayer, Chapters.onAdvance, Player.addAchievement
	local function nothing()
		return false
	end
	GameEvents.emitForPlayer, Chapters.onAdvance, Player.addAchievement = nothing, nothing, nothing
	local ok, problem = pcall(change)
	GameEvents.emitForPlayer, Chapters.onAdvance, Player.addAchievement = emit, clip, achievement
	if not ok then
		print("[Preludia] " .. tostring(problem))
	end
end

-- A character that grew up on Rookgaard has less health there than its vocation gives. So on the
-- way down it could end below what every character of that level has, even at 0.
local function keepAlive(player, level)
	local health, mana = 150 + 5 * (level - 1), 55 + 5 * (level - 1)
	if player:getBaseMaxHealth() < health then
		player:setMaxHealth(health)
	end
	if player:getBaseMaxMana() < mana then
		player:setMaxMana(mana)
	end
	local capacity = (400 + 10 * (level - 1)) * 100
	if player:getCapacity() < capacity then
		player:setCapacity(capacity)
	end
	player:addHealth(player:getMaxHealth())
	player:addMana(player:getMaxMana())
end

local function giveLevel(player, level)
	quietly(function()
		local difference = Game.getExperienceForLevel(level) - player:getExperience()
		if difference > 0 then
			player:addExperience(difference)
		elseif difference < 0 then
			player:removeExperience(-difference)
			keepAlive(player, level)
		end
	end)
	return player:getLevel()
end

local function skillOf(player, skill)
	if skill.id == SKILL_MAGLEVEL then
		return player:getBaseMagicLevel()
	end
	return player:getSkillLevel(skill.id)
end

-- The work for one level of a skill, as the vocation counts it.
local function workFor(player, skill, level)
	local vocation = player:getVocation()
	if skill.id == SKILL_MAGLEVEL then
		return vocation:getRequiredManaSpent(level)
	end
	return vocation:getRequiredSkillTries(skill.id, level)
end

-- One step up. False when the vocation has no next step: the work for it is too big a number.
local function stepUp(player, skill)
	local now = skillOf(player, skill)
	local work = workFor(player, skill, now + 1)
	if work <= 0 or work >= 2 ^ 62 or work <= workFor(player, skill, now) then
		return false
	end
	if skill.id == SKILL_MAGLEVEL then
		player:addManaSpent(work - player:getManaSpent())
	else
		player:addSkillTries(skill.id, work - player:getSkillTries(skill.id))
	end
	return skillOf(player, skill) > now
end

-- One step down, to the start of the level below. Only the last step writes a line.
local function stepDown(player, skill, isLast)
	local now = skillOf(player, skill)
	local work = workFor(player, skill, now)
	if skill.id == SKILL_MAGLEVEL then
		player:removeManaSpent(work + player:getManaSpent(), isLast)
	else
		player:removeSkillTries(skill.id, work + player:getSkillTries(skill.id), isLast)
	end
	return skillOf(player, skill) < now
end

local function giveSkill(player, skill, level)
	if level < skillOf(player, skill) then
		while skillOf(player, skill) > level and stepDown(player, skill, skillOf(player, skill) == level + 1) do
		end
		if SkillProficiency then
			SkillProficiency.refreshEquippedPerks(player)
		end
	else
		quietly(function()
			while skillOf(player, skill) < level and stepUp(player, skill) do
			end
		end)
	end
	return skillOf(player, skill)
end

-- Every spell the player's own vocation can learn, also those above the level: the game asks for
-- the level at each cast. A learned spell skips the vocation check (src/spells.cpp), so it is made
-- here. Monster spells have no vocation, and spells that are switched off are not in the list.
-- The statues are not touched: the name of the first reader is still free.
local function giveSpells(player)
	local mine = player:getVocation():getName():lower()
	local learned, later, premium = 0, 0, false
	for _, spell in ipairs(Game.getInstantSpells()) do
		local name = spell:name()
		if name and name ~= "" and spell:needLearn() and not player:hasLearnedSpell(name) then
			for _, vocation in ipairs(spell:vocation() or {}) do
				if tostring(vocation):lower() == mine then
					player:learnSpell(name)
					learned = learned + 1
					if spell:level() > player:getLevel() then
						later = later + 1
					end
					premium = premium or spell:isPremium()
					break
				end
			end
		end
	end
	if learned > 0 and KnownSpells then
		KnownSpells.send(player) -- they show in the Spell List at once
	end
	return learned, later, premium and FreeLimits.isFree(player)
end

-- ------------------------------------------------------------------ talking

local function levelLimits(player)
	if player:getVocation():getId() == VOCATION_NONE then
		return 1, MAX_ROOK_LEVEL
	end
	return MIN_LEVEL, MAX_LEVEL
end

local function skillLimits(skill)
	return skill.id == SKILL_MAGLEVEL and 0 or 10, MAX_SKILL
end

local function ask(cid, player, what)
	asked[cid] = what
	if what == "level" then
		local low, high = levelLimits(player)
		npcHandler:say(string.format("Which level do you want? Say a number from %d to %d.%s", low, high,
			high == MAX_ROOK_LEVEL and " You need a vocation to go higher, and the Oracle lets nobody leave above level " .. MAX_ROOK_LEVEL .. "." or ""), cid)
	elseif what == "money" then
		npcHandler:say("How much gold do you want? Say a number, up to " .. pretty(MAX_GOLD) .. ". You can also say 500k or 10kk.", cid)
	else
		local low, high = skillLimits(what)
		npcHandler:say(string.format("Which %s do you want? Say a number from %d to %d.", what.id == SKILL_MAGLEVEL and "magic level" or what.name .. " skill", low, high), cid)
	end
end

local function log(player, text)
	print(string.format("[Preludia] %s: %s", player:getName(), text))
end

local function giveWhat(cid, player, what, number)
	if what == "money" then
		local room = MAX_BANK - player:getBankBalance()
		if number < 1 or number > MAX_GOLD then
			return ask(cid, player, what)
		elseif number > room then
			npcHandler:say("You are rich already! I cannot give you more than " .. pretty(MAX_BANK) .. " gold in the bank.", cid)
		else
			player:setBankBalance(player:getBankBalance() + number)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			npcHandler:say(string.format("Here you are! I put %s gold in your bank. You have %s gold there now.", pretty(number), pretty(player:getBankBalance())), cid)
			log(player, number .. " gold")
		end
		asked[cid] = nil
		return
	end

	local low, high
	if what == "level" then
		low, high = levelLimits(player)
	else
		low, high = skillLimits(what)
	end
	if number < low or number > high then
		return ask(cid, player, what)
	end
	asked[cid] = nil

	if what == "level" then
		local before = player:getLevel()
		if before == number then
			npcHandler:say("You are level " .. number .. " already.", cid)
			return
		end
		local now = giveLevel(player, number)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		npcHandler:say("Done! You are level " .. now .. " now.", cid)
		log(player, "level " .. before .. " to " .. now)
		return
	end

	local before = skillOf(player, what)
	if before == number then
		npcHandler:say("Your " .. what.name .. " is " .. number .. " already.", cid)
		return
	end
	local now = giveSkill(player, what, number)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	if now < number then
		npcHandler:say(string.format("Your %s is %d now. Your vocation cannot go higher.", what.name, now), cid)
	else
		npcHandler:say(string.format("Done! Your %s is %d now.", what.name, now), cid)
	end
	log(player, what.name .. " " .. before .. " to " .. now)
end

local function teach(cid, player)
	asked[cid] = nil
	local noVocation = player:getVocation():getId() == VOCATION_NONE
	local learned, later, needsPremium = giveSpells(player)
	local text
	if learned == 0 then
		text = "You know all spells of your vocation already."
		if noVocation then
			text = "You know all spells for a character without a vocation already."
		end
	else
		text = string.format("Done! You learned %d new %s. Look in your Spell List.", learned, learned == 1 and "spell" or "spells")
		if later > 0 then
			text = text .. " Some of them need a higher level."
		end
		if needsPremium then
			text = text .. " Some of them need Premium."
		end
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		log(player, learned .. " spells")
	end
	if noVocation then
		text = text .. " Come back when you have a vocation, then I can teach you more."
	end
	npcHandler:say(text, cid)
end

local function onTalk(cid, type, msg)
	local player = Player(cid)
	if not player or not npcHandler:isFocused(cid) then
		return false
	end
	local message = msg:lower()
	local number = numberIn(message)

	if has(message, SPELLS) then
		teach(cid, player)
		return true
	end

	local what
	for _, skill in ipairs(SKILLS) do -- first: "magic level 80" is not a level
		if has(message, skill.words) then
			what = skill
			break
		end
	end
	if not what then
		if has(message, { "skill", "skills" }) then
			asked[cid] = nil
			npcHandler:say("Which skill? I can change " .. SKILL_LIST .. ".", cid)
			return true
		elseif has(message, LEVEL) then
			what = "level"
		elseif has(message, MONEY) then
			what = "money"
		elseif number then
			what = asked[cid]
		end
	end

	if what and number then
		giveWhat(cid, player, what, number)
	elseif what then
		ask(cid, player, what)
	elseif number or has(message, { "help", "job", "name" }) then
		npcHandler:say("I am Preludia. This is a test world, so ask me for a {level}, for {money}, for {skills} or for {all spells}. You can also say it at once, like \"level 100\" or \"sword 90\".", cid)
	else
		return false -- maybe the player talks to the healer beside her
	end
	return true
end

local function forget(cid)
	asked[cid] = nil
end

npcHandler:setCallback(CALLBACK_ONADDFOCUS, forget)
npcHandler:setCallback(CALLBACK_ONRELEASEFOCUS, forget)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, onTalk)
npcHandler:setMessage(MESSAGE_GREET, "Welcome, |PLAYERNAME|! This is a test world, so I can help you. Do you want a {level}, {money}, {skills} or {all spells}?")
npcHandler:setMessage(MESSAGE_FAREWELL, "Have fun, |PLAYERNAME|!")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Have fun!")
npcHandler:addModule(FocusModule:new())
