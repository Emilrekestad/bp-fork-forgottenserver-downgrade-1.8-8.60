-- Old Man Bao's Shop — what Marks actually buy.
--
-- The old shop sold only consumables, on the reasoning that gear must stay
-- exclusive to the hunt rare-roll. That instinct was right and the conclusion
-- was wrong: it left the deepest grind in the game paying out in potions, with
-- nothing to save toward.
--
-- This sells ACCESS, CAPACITY and PERMANENCE instead — things that change how
-- you play rather than what you are holding. Not one entry here is a weapon or
-- a piece of armour, so the rare-roll economy is untouched.
--
-- Entry shape:
--   category     which section of the Rewards tab it appears under
--   minRank      Bao's trust gate, same ladder the hunts use
--   cost         Marks
--   oneTime      tracked per player; the card shows "Owned" afterwards
--   description  one line saying what it actually does, shown on the card
--   displayItemId  the sprite on the row when it is not the item itself. The
--                  row shows what the purchase DOES, not what it is made of:
--                  all four contracts are odd sprites nobody could tell apart.
--   art            a client image path, for what no item sprite can show
--   look, lookFemale  an outfit drawn on the row instead of a picture
--   tag            short text over the picture ("7th")
--   needsHireling  cannot be bought until the player owns a hireling
--   AND EITHER
--     itemId + count   a plain item grant, or
--     grant(player)    a function returning ok, reason -- for anything that
--                      is not an item (storage unlocks, blessings, slots)
--
-- (!) A `grant` runs AFTER the Marks have already been taken. It must return
-- false only for conditions it checked itself; bao_protocol refunds on false.

-- Storage keys owned by other systems. Bao writes the same key those systems
-- read, so a Marks purchase and a Bp Coins purchase are indistinguishable
-- afterwards -- there is no second source of truth to drift.
-- Bao's own gate keys. 990600-990799 was verified free before use.
BaoConfig.StorageKeys = {
	weaponProficiency = 990600,
	-- 990601 was the Talent Compass unlock (removed 2026-10-23); keep it free.
	gemsAccess = 990602,
}

-- A one-time unlock can come from somewhere other than Bao: the Bp Coins
-- store sells Weapon Proficiency too (gamestore.lua, UNLOCK_OFFERS).
-- Those write the unlock's storage key but not Bao's purchase record, so an
-- entry with a `storageKey` counts as owned when that key is set. Without
-- this his card keeps offering it and takes Marks for something already open.
function BaoConfig.ownsShopItem(player, itemKey)
	if BaoState.hasPurchased(player, itemKey) then
		return true
	end
	local item = BaoConfig.ShopItems and BaoConfig.ShopItems[itemKey]
	return item ~= nil and item.storageKey ~= nil and player:getStorageValue(item.storageKey) == 1
end

-- Extra hunt slots live in kv rather than storage: nothing outside Bao reads
-- them, and BaoState already owns slot shape.
BaoConfig.MaxPurchasableSlots = 2

local BLESSING_COUNT = 8

-- Rank at which Bao starts buying creature parts (the 14 Grizzly Adams buys),
-- and the rank at which he adds Grizzly's hunting trophies. He buys nothing
-- Grizzly does not (owner 2026-10-25). Read by his NPC script AND by the Profile's
-- milestone list, so the two can never advertise different numbers.
BaoConfig.TradeMinRank = 2
BaoConfig.ProductsMinRank = 4

-- The headline unlocks, in the order a player would reach them. This is what
-- the Profile advertises: a new player has no way to know Bao is worth
-- focusing on early unless something tells them what is behind him.
--
-- `key` points at a BaoConfig.ShopItems entry (cost and rank come from there,
-- so they cannot drift). `rank` entries are gates that are not purchases --
-- his trade lists open on rank alone.
-- (!) The Profile column holds at most 11 rows (BaoChapterLine in
-- game_bao/bao.otui: 20px + 1px each, 244px of room). A 12th row is cut off
-- the bottom without any error.
BaoConfig.MilestoneOrder = {
	{ key = "weapon_proficiency" },
	{ key = "gems_access" },
	{ rank = "TradeMinRank", label = "Bao buys creature parts",
	  note = "The 14 parts Grizzly Adams buys, without the walk" },
	{ key = "charm_slot_7" },
	{ key = "hunt_slot_4" },
	{ rank = "ProductsMinRank", label = "Bao buys trophies and rare loot",
	  note = "Trophies, and what the specialist traders buy, at their prices" },
	{ key = "hunt_slot_5" },
	{ key = "charm_slot_8" },
}

BaoConfig.ShopCategories = {
	-- Owner 2026-10-25: Supplies split into Hirelings and Potions; rope, shovel,
	-- backpack, Bao's Blessing and the Trophies (outfits, mounts) removed.
	-- Owner 2026-11-02: what is worth saving for comes first; ten potion rows
	-- on top pushed all of it below the fold.
	{ key = "access", title = "Unlocks", note = "Yours for good" },
	{ key = "capacity", title = "More Hunts", note = "Carry more at once" },
	{ key = "hirelings", title = "Hirelings", note = "Teach your hireling a job" },
	{ key = "potions", title = "Potions", note = "Pick how many" },
}

BaoConfig.ShopItems = {
	-- ── Hirelings ──────────────────────────────────────────────────────
	-- Hireling job contracts (owner, 2026-10-04): open to everyone from the start. The rune
	-- crafter is the cheap one; use the contract on one of your hirelings. The Bp Coins store
	-- sells the same four (gamestore.lua, HIRELING_JOBS).
	["contract_rune_crafter"] = {
		displayName = "Rune Crafter's Contract", category = "hirelings", minRank = 0, cost = 200,
		description = "Teaches one of your hirelings to make runes. Use it on the hireling.",
		itemId = 3236, count = 1, oneTime = false,
		look = 1118, lookFemale = 1117, -- Servant Dress: there is no rune crafter dress
		needsHireling = true,
	},
	["contract_trader"] = {
		displayName = "Trader's Contract", category = "hirelings", minRank = 0, cost = 400,
		description = "Teaches one of your hirelings to trade. Use it on the hireling.",
		itemId = 128, count = 1, oneTime = false,
		look = 1112, lookFemale = 1111, -- Trader Dress
		needsHireling = true,
	},
	["contract_banker"] = {
		displayName = "Banker's Contract", category = "hirelings", minRank = 0, cost = 400,
		description = "Teaches one of your hirelings to bank your gold. Use it on the hireling.",
		itemId = 22706, count = 1, oneTime = false,
		look = 1110, lookFemale = 1109, -- Banker Dress
		needsHireling = true,
	},
	["contract_cook"] = {
		displayName = "Cook's Contract", category = "hirelings", minRank = 0, cost = 400,
		description = "Teaches one of your hirelings to cook. Use it on the hireling.",
		itemId = 23547, count = 1, oneTime = false,
		look = 1114, lookFemale = 1113, -- Cook Dress
		needsHireling = true,
	},

	-- ── Access ────────────────────────────────────────────────────────
	-- The "I finally got it" purchases. Each writes the same flag the owning
	-- system already reads, so nothing here is a parallel implementation.
	["weapon_proficiency"] = {
		displayName = "Weapon Proficiency", category = "access", minRank = 0, cost = 600,
		art = "/modules/game_bao/images/proficiency", -- the same icon as its side button
		description = "Opens the Weapon Proficiency window.",
		oneTime = true,
		storageKey = BaoConfig.StorageKeys.weaponProficiency, -- also sold in the store (5171)
		grant = function(player)
			player:setStorageValue(BaoConfig.StorageKeys.weaponProficiency, 1)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				"Old Man Bao turns your blade over twice. \"Now you will see what it is telling you.\"")
			return true
		end,
	},
	["gems_access"] = {
		displayName = "Gems", category = "access", minRank = 0, cost = 600,
		displayItemId = 44604, -- a large knight gem (the small one is a speck at 32px)
		description = "Opens the Gems window.",
		oneTime = true,
		grant = function(player)
			player:setStorageValue(BaoConfig.StorageKeys.gemsAccess, 1)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				'Old Man Bao holds a stone up to the light. "Now you can see inside." The Gems window is open to you.')
			return true
		end,
	},
	["charm_slot_7"] = {
		displayName = "Seventh Charm Slot", category = "access", minRank = 3, cost = 6000,
		art = "/images/game/charms/21", tag = "7th", -- the brightest Cyclopedia charm
		description = "Keep a charm on one more creature, for good.",
		oneTime = true,
		grant = function(player)
			return player:addCharmExpansion(1)
		end,
	},
	["charm_slot_8"] = {
		displayName = "Eighth Charm Slot", category = "access", minRank = 5, cost = 18000,
		art = "/images/game/charms/21", tag = "8th",
		description = "Keep a charm on one more creature, for good. This is the last one.",
		oneTime = true,
		requires = "charm_slot_7",
		grant = function(player)
			return player:addCharmExpansion(1)
		end,
	},

	-- (The five Talent Compass promotion scrolls, category "wheel", lived here
	-- until the Compass was removed on 2026-10-23.)

	-- ── Capacity ──────────────────────────────────────────────────────
	-- The most on-theme purchases in the shop: Bao deepening Bao.
	["hunt_slot_4"] = {
		displayName = "Fourth Hunt Slot", category = "capacity", minRank = 3, cost = 5000,
		displayItemId = 12260, tag = "4th", -- a hunting horn
		description = "Carry 4 hunts at once instead of 3.",
		oneTime = true,
		grant = function(player)
			return BaoState.grantExtraSlot(player, 1)
		end,
	},
	["hunt_slot_5"] = {
		displayName = "Fifth Hunt Slot", category = "capacity", minRank = 5, cost = 15000,
		displayItemId = 12260, tag = "5th",
		description = "Carry 5 hunts at once instead of 4.",
		oneTime = true,
		requires = "hunt_slot_4",
		grant = function(player)
			return BaoState.grantExtraSlot(player, 2)
		end,
	},

	-- (The Rune of Mystery left this shop on 2026-10-03: it is now a rare drop from
	-- Surged monsters, see data/scripts/lib/surge.lua. BaoConfig.DORMANCY_RUNE_ID
	-- and BaoConfig.spendRuneCharge below are still the rune's own code.)
}



-- ─── Potions, priced per unit ───────────────────────────────────────────
--
-- These used to be fixed bundles at flat prices -- 20 Ultimate Health Potions
-- for 1,600 Marks, which is an entire Chapter VI hunt for something any NPC
-- sells for gold. Dead air, and it made the whole shop look like a junk stall.
--
-- Now the player names the quantity and the price follows it, so the decision
-- is theirs: a stack of potions now, or keep saving for the Wheel. Per-unit
-- costs are deliberately low -- Marks should buy CONVENIENCE here, because
-- anything gold can already buy has no business being expensive in Marks. What
-- the shop charges real Marks for is the things gold cannot touch.
--
-- (!) The numbers in `desc` are copied from potionData in
-- data/scripts/actions/other/potions.lua. Change one, change the other.
local POTIONS = {
	{ key = "potion_health",      id = 266,   name = "Health Potions",          rank = 0, unit = 2,
	  desc = "Heals 7-8% of your health. Anyone can drink it." },
	{ key = "potion_mana",        id = 268,   name = "Mana Potions",            rank = 0, unit = 2,
	  desc = "Gives 75-125 mana. Anyone can drink it." },
	{ key = "potion_strong_health", id = 236, name = "Strong Health Potions",   rank = 1, unit = 4,
	  desc = "Heals 9-10% of your health. Level 50. Knights, paladins." },
	{ key = "potion_strong_mana", id = 237,  name = "Strong Mana Potions",      rank = 1, unit = 4,
	  desc = "Gives 115-185 mana. Level 50. Anyone can drink it." },
	{ key = "potion_great_health", id = 239, name = "Great Health Potions",     rank = 2, unit = 7,
	  desc = "Heals 12-13% of your health. Level 80. Knights." },
	{ key = "potion_great_mana",  id = 238,  name = "Great Mana Potions",       rank = 2, unit = 7,
	  desc = "Gives 150-250 mana. Level 80. Sorcerers, druids, paladins." },
	{ key = "potion_great_spirit", id = 7642, name = "Great Spirit Potions",    rank = 3, unit = 9,
	  desc = "Heals 9-10% of your health, gives 100-200 mana. Level 80. Paladins." },
	{ key = "potion_ultimate_health", id = 7643, name = "Ultimate Health Potions", rank = 4, unit = 12,
	  desc = "Heals 15-16% of your health. Level 130. Knights." },
	{ key = "potion_ultimate_mana", id = 23373, name = "Ultimate Mana Potions", rank = 4, unit = 12,
	  desc = "Gives 450-550 mana. Level 130. Sorcerers, druids." },
	{ key = "potion_ultimate_spirit", id = 23374, name = "Ultimate Spirit Potions", rank = 5, unit = 16,
	  desc = "Heals 12-13% of your health, gives 200-250 mana. Level 130. Paladins." },
}

for _, p in ipairs(POTIONS) do
	BaoConfig.ShopItems[p.key] = {
		displayName = p.name, category = "potions",
		minRank = p.rank, cost = p.unit, itemId = p.id,
		description = p.desc, oneTime = false,
		-- `scalable` tells the client to draw a quantity stepper and multiply
		-- the price by it. `maxUnits` is a hard server-side ceiling, checked on
		-- purchase -- the stepper is a convenience, never the authority.
		--
		-- (!) 100 because that is the stackable cap. Game.createItem with a
		-- count above it produces an invalid over-stack rather than failing
		-- cleanly, so the ceiling has to match the stack size.
		scalable = true, maxUnits = 100,
	}
end

-- ─── The Rune of Mystery ──────────────────────────────────────────────────
--
-- Item 24960, repurposed from the astral shaper rune. See the comment on that
-- entry in data/items/items.xml for what moved out of the way -- in short, the
-- Astral Shaper quest now grants the Stone Rhino mount directly instead of
-- handing over this rune to be used for taming, so nothing was lost.
--
-- The rune is used directly on the equipment ("Use with...", 2026-09-11):
-- data/scripts/actions/items/rune_of_mystery.lua spends a charge from the
-- rune the player actually used. Before that it was only a charge carrier and
-- a shrine or the Waker spent the charge from whichever rune it found.
BaoConfig.DORMANCY_RUNE_ID = 24960

-- Spends one charge from THIS rune, removing it when its last charge goes.
-- False if it had none to spend. The rune is stackable (2026-09-12) and its
-- charge count IS its stack count now. ITEM_ATTRIBUTE_CHARGES is kept
-- mirrored to the new count on every partial spend -- see the migration
-- comment in rarity_identify.lua for why it is not just dropped.
function BaoConfig.spendRuneCharge(rune)
	if not rune or rune:getCount() <= 0 then
		return false
	end
	local remaining = rune:getCount() - 1
	if remaining <= 0 then
		rune:remove(1)
		return true
	end
	rune:transform(rune:getId(), remaining)
	rune:setAttribute(ITEM_ATTRIBUTE_CHARGES, remaining)
	return true
end

-- ─── Validation ─────────────────────────────────────────────────────────

-- Every entry must be grantable one way or the other, sit in a real category,
-- and -- if it names a prerequisite -- name one that exists.
function BaoConfig.validateShop()
	local problems = 0
	local categories = {}
	for _, c in ipairs(BaoConfig.ShopCategories) do
		categories[c.key] = true
	end

	for key, item in pairs(BaoConfig.ShopItems) do
		if not item.itemId and not item.grant then
			problems = problems + 1
			print(string.format("[Bao] shop entry '%s' has neither itemId nor grant().", key))
		end
		if not categories[item.category] then
			problems = problems + 1
			print(string.format("[Bao] shop entry '%s' is in unknown category '%s'.",
				key, tostring(item.category)))
		end
		if item.requires and not BaoConfig.ShopItems[item.requires] then
			problems = problems + 1
			print(string.format("[Bao] shop entry '%s' requires '%s', which does not exist.",
				key, item.requires))
		end
		if item.itemId and ItemType(item.itemId):getName() == "" then
			problems = problems + 1
			print(string.format("[Bao] shop entry '%s' points at item %d, which has no name in items.xml.",
				key, item.itemId))
		end
	end
	return problems
end

-- A hidden system's card is dropped from ShopItems at load. Everything
-- downstream follows from the entry being absent: the shop list is built from
-- pairs(ShopItems), the Profile milestone loop skips a key with no item, the
-- unlock count drops by one, and a crafted purchase packet gets "That item is
-- not available." (Prey's prey_slot card and its config gate were removed with
-- the system on 2026-10-23.) The gate for gems_access lives at the end of
-- data/lib/gems/gems.lua (Gems.ENABLED): that file loads after this one, so
-- it does the dropping.

-- Runs at load, like the ladder and bounty checks. An unnamed item or a
-- dangling `requires` is invisible until a player opens the tab and finds a
-- blank row -- cheap to catch here instead.
BaoConfig.validateShop()
