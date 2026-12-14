-- Potions — the convenience heal.
--
-- ── Ground Level pass, 2026-09-09 (docs/ground-level/00-handoff.md §A4) ──
--
-- Potions used to be the strongest healing in the game by a wide margin and
-- had NO exhaust of any kind -- only the 1,000 ms `timeBetweenExActions`
-- action delay stood between a player and 500 HP a second. A level-100 knight
-- healed 430-575 from a great health potion against 120-209 from an Ultimate
-- Healing rune: potions out-healed runes roughly six to one, so the rune
-- economy (and the hireling workshop built on top of it) was decoration.
--
-- Three changes, together:
--
--   1. **Healing is a share of the target's MAX HEALTH**, not a flat roll.
--      A flat number is either irrelevant at level 300 or overwhelming at
--      level 20, and it forced a new potion tier every time the level cap
--      moved. Percentages hold at every level and make the tiers mean
--      something permanent.
--   2. **A real 2-second exhaust** (CONDITION_EXHAUST_HEAL, which the engine
--      registers and nothing else uses -- deliberately NOT
--      CONDITION_EXHAUST_WEAPON, which actions.cpp already owns for the
--      action delay). Runes are unaffected: they are on the spell cooldown
--      system, so a player can drink and immediately drag.
--   3. **No equipment scaling.** Potions call doTargetCombat with attacker
--      id 0, so rarity_combat.lua's healChange returns before Healing Power
--      is read. Gear improves the heal you aim; it does not improve the heal
--      you hold down a key for. Bao's Field Medicine ledger track moved off
--      potions to rune charge-saving in the same pass.
--
-- ── Ceiling, 2026-09-12 ────────────────────────────────────────────────
--
-- A share of max health has no top. A level-3000 knight has ~45,000 HP, so a
-- supreme health potion healed him 8,000+ per sip -- while monster damage
-- stays where the bestiary puts it. The percent now reads the pool through
-- RuneHand.healPool, which stops counting at HEAL_POOL_CAP (5,500 HP): a
-- supreme potion tops out at 990-1,045, its classic 900-1,050, and every
-- level below the cap heals exactly as before. The healing runes read the
-- same ceiling, so the rune-over-potion ratio holds at every level.
--
-- Net effect at level 100 on a 1,585 HP knight: a great health potion heals
-- ~200 at ~100 HP/s, against ~475 HP/s from perfect Ultimate Healing rune
-- dragging. The potion is still worth carrying, for the moment your hand
-- slips, and nothing more.
--
-- ── Merge note ─────────────────────────────────────────────────────────
--
-- This file used to have a twin at data/scripts/actions/others/potions.lua
-- registering the same item ids. Actions::registerLuaEvent keeps the FIRST
-- registration and logs "Duplicate registered item with id", and script.cpp
-- sorts discovered paths, so `other/` (this file) always won and the newer
-- `others/` copy never ran. Its two genuine improvements -- instance-aware
-- magic effects and the supply-tracker calls -- are folded in below, and the
-- twin is deleted.

local berserk = Condition(CONDITION_ATTRIBUTES)
berserk:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
berserk:setParameter(CONDITION_PARAM_SKILL_MELEE, 5)
berserk:setParameter(CONDITION_PARAM_SKILL_SHIELD, -10)
berserk:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local mastermind = Condition(CONDITION_ATTRIBUTES)
mastermind:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
mastermind:setParameter(CONDITION_PARAM_STAT_MAGICPOINTS, 3)
mastermind:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local bullseye = Condition(CONDITION_ATTRIBUTES)
bullseye:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
bullseye:setParameter(CONDITION_PARAM_SKILL_DISTANCE, 5)
bullseye:setParameter(CONDITION_PARAM_SKILL_SHIELD, -10)
bullseye:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

-- The drinking exhaust. Two seconds, shared by every potion that restores
-- health or mana; buff and transform potions are not gated by it because they
-- carry their own ten-minute durations.
local POTION_EXHAUST_MS = 2000
local potionExhaust = Condition(CONDITION_EXHAUST_HEAL)
potionExhaust:setParameter(CONDITION_PARAM_TICKS, POTION_EXHAUST_MS)

-- Mana-only potions (owner, 2026-09-12): one second. Mana potions are
-- dragged, and they fuel every spell a mage casts, so two seconds made the
-- mage's whole supply loop sluggish. One second is also the floor anyway:
-- config.lua's timeBetweenExActions = 1000 already spaces every use-with.
-- Same condition as the health exhaust, so drinking either still blocks the
-- other; only the length differs. Spirit potions heal health too, so they
-- keep the full two seconds.
local MANA_POTION_EXHAUST_MS = 1000
local manaPotionExhaust = Condition(CONDITION_EXHAUST_HEAL)
manaPotionExhaust:setParameter(CONDITION_PARAM_TICKS, MANA_POTION_EXHAUST_MS)

-- `healthPercent` is a percent of the TARGET's maximum health, rolled as a
-- range so the number still varies. Mana stays on flat values on purpose:
-- mana is the mage's supply decision and its economy is unchanged by this
-- pass, so re-scaling it would have moved a dial nobody asked to move.
local potionData = {
	[6558] = {
		transform = {236, 237},
		effect = CONST_ME_DRAWBLOOD
	},
	[7439] = {
		condition = berserk,
		vocations = {4, 8},
		effect = CONST_ME_MAGIC_RED,
		description = "Only knights may drink this potion.",
		text = "You feel stronger."
	},
	[7440] = {
		condition = mastermind,
		vocations = {1, 2, 5, 6},
		effect = CONST_ME_MAGIC_BLUE,
		description = "Only sorcerers and druids may drink this potion.",
		text = "You feel smarter."
	},
	[7443] = {
		condition = bullseye,
		vocations = {3, 7},
		effect = CONST_ME_MAGIC_GREEN,
		description = "Only paladins may drink this potion.",
		text = "You feel more accurate."
	},
	-- strong health potion (was 250-350 flat)
	[236] = {
		healthPercent = {9, 10},
		vocations = {3, 4, 7, 8, 9, 10},
		level = 50,
		flask = 283,
		description = "Only knights and paladins of level 50 or above may drink this fluid."
	},
	[237] = {
		mana = {115, 185},
		vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10},
		level = 50,
		flask = 283,
		description = "Only sorcerers, druids, knights and paladins of level 50 or above may drink this fluid."
	},
	[238] = {
		mana = {150, 250},
		vocations = {1, 2, 3, 5, 6, 7, 9, 10},
		level = 80,
		flask = 284,
		description = "Only druids, sorcerers and paladins of level 80 or above may drink this fluid."
	},
	[23373] = {
		mana = {450, 550},
		vocations = {1, 2, 5, 6},
		level = 130,
		flask = 284,
		description = "Only druids and sorcerers of level 130 or above may drink this fluid."
	},
	-- great health potion (was 430-575 flat)
	[239] = {
		healthPercent = {12, 13},
		vocations = {4, 8, 9, 10},
		level = 80,
		flask = 284,
		description = "Only knights of level 80 or above may drink this fluid."
	},
	-- health potion (was 125-175 flat)
	[266] = {
		healthPercent = {7, 8},
		flask = 285
	},
	[268] = {
		mana = {75, 125},
		flask = 285
	},
	-- great spirit potion (was 250-350 health flat; mana unchanged)
	[7642] = {
		healthPercent = {9, 10},
		mana = {100, 200},
		vocations = {3, 7, 9, 10},
		level = 80,
		flask = 284,
		description = "Only paladins of level 80 or above may drink this fluid."
	},
	-- ultimate spirit potion (was 450-550 health flat; mana unchanged)
	[23374] = {
		healthPercent = {12, 13},
		mana = {200, 250},
		vocations = {3, 7, 9, 10},
		level = 130,
		flask = 284,
		description = "Only paladins of level 130 or above may drink this fluid."
	},
	-- ultimate health potion (was 650-850 flat)
	[7643] = {
		healthPercent = {15, 16},
		vocations = {4, 8, 9, 10},
		level = 130,
		flask = 284,
		description = "Only knights of level 130 or above may drink this fluid."
	},
	-- supreme health potion (was 900-1050 flat)
	[23375] = {
		healthPercent = {18, 19},
		vocations = {4, 8, 9, 10},
		level = 200,
		flask = 284,
		description = "Only knights of level 200 or above may drink this fluid."
	},
	[7644] = {
		antidote = true,
		flask = 285
	},
	-- small health potion (was 60-90 flat)
	[7876] = {
		healthPercent = {5, 6},
		flask = 285
	}
}

local potionsAction = Action()
function potionsAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if type(target) == "userdata" and not target:isPlayer() then
		return false
	end

	local potion = potionData[item:getId()]
	if not potion then
		return false
	end

	if (potion.level and player:getLevel() < potion.level) or
		(potion.vocations and not table.contains(potion.vocations, player:getVocation():getId())) then
		player:say(potion.description, TALKTYPE_MONSTER_SAY)
		return true
	end

	-- Only the restorative potions are exhausted; a buff or a transform is
	-- rate-limited by its own duration. Checked after the level/vocation gates
	-- so a refusal never costs the player their two seconds.
	local restores = potion.healthPercent or potion.mana or potion.antidote
	if restores then
		if player:hasCondition(CONDITION_EXHAUST_HEAL) then
			player:sendCancelMessage("You are still catching your breath.")
			player:getPosition():sendMagicEffect(CONST_ME_POFF, player:getInstanceId())
			return true
		end
		local manaOnly = potion.mana and not potion.healthPercent
		player:addCondition(manaOnly and manaPotionExhaust or potionExhaust)
	end

	if potion.condition then
		player:addCondition(potion.condition)
		player:say(potion.text, TALKTYPE_MONSTER_SAY)
		player:getPosition():sendMagicEffect(potion.effect, player:getInstanceId())

	elseif potion.transform then
		local reward = potion.transform[math.random(#potion.transform)]
		if fromPosition.x == CONTAINER_POSITION then
			local parent = item:getParent()
			if parent and parent:isContainer() then
				parent:addItem(reward, 1)
			else
				Game.createItem(reward, 1, player:getPosition())
			end
		else
			Game.createItem(reward, 1, fromPosition)
		end
		item:getPosition():sendMagicEffect(potion.effect, player:getInstanceId())
		-- Tracker BEFORE the remove: it reads the item, and reading a userdata
		-- the engine has just destroyed is how you get an intermittent crash
		-- that only shows up under load.
		if sendSupplyTracker then sendSupplyTracker(player, item) end
		item:remove(1)
		return true

	else
		-- The engine passes nil for `target` when an item is used without one.
		-- The old flat-value code never dereferenced target in Lua so it got
		-- away with assuming a creature was always there; reading
		-- getMaxHealth() off nil would be a script error, so fall back to the
		-- drinker, which is what a targetless potion means anyway.
		local healTarget = (type(target) == "userdata" and target:isPlayer()) and target or player

		if potion.healthPercent then
			-- Percent of the TARGET's max health, not the drinker's: a potion
			-- handed to a wounded friend should be worth the same share of
			-- their bar as of yours. Floored at 1 so a tiny pool still heals.
			-- Capped by HEAL_POOL_CAP (see the Ceiling note at the top).
			local maxHp = RuneHand.healPool(healTarget)
			local lo = math.max(1, math.floor(maxHp * potion.healthPercent[1] / 100))
			local hi = math.max(lo, math.floor(maxHp * potion.healthPercent[2] / 100))
			doTargetCombat(0, healTarget, COMBAT_HEALING, lo, hi)
			if HealStats then
				HealStats.record("potion", math.floor((lo + hi) / 2))
			end
		end

		if potion.mana then
			local manaAmount = math.random(potion.mana[1], potion.mana[2])
			healTarget:addMana(manaAmount)
		end

		if potion.antidote then
			healTarget:removeCondition(CONDITION_POISON)
		end

		player:addAchievementProgress("Potion Addict", 100000)
		healTarget:say("Aaaah...", TALKTYPE_MONSTER_SAY)
		healTarget:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE, healTarget:getInstanceId())
	end

	if not configManager.getBoolean(configKeys.REMOVE_POTION_CHARGES) then
		return true
	end

	if sendSupplyTracker then sendSupplyTracker(player, item) end
	item:remove(1)
	return true
end

for id, _ in pairs(potionData) do
	potionsAction:id(id)
end
potionsAction:register()
