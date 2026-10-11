-- Community rewards: the Revenge ledger with its weekly honour, and delivery
-- of weekly giveaway prizes. Plan: docs/discord-community-plan-2026-09-15.md.
--
-- REVENGE. A player who dies at level 100 or higher to a monster has seven
-- days to kill a monster of that name. One death opens one revenge, and dying
-- again to the same monster within ten minutes opens no second one (the
-- owner's diminishing return: five deaths to one Dragon Lord in a row are one
-- revenge, not five). Deaths below level 100 are not tracked at all.
--
-- The kill side runs on EVERY monster death on the server, so it is gated on
-- an in-memory table of "this player has an open revenge on this monster",
-- loaded at login and kept current on death and on revenge. For everyone
-- else a monster death costs one table lookup.
--
-- GIVEAWAYS are drawn by the console (services/console/src/workers/community.ts)
-- into the `giveaways` table; this file only PAYS them, because the console
-- has no write access to `accounts` by design. Both payments go through
-- Coins.move with an applyChange that writes the receipt in the SAME
-- transaction, so a prize or a rank is paid exactly once.
--
-- Tables: player_revenges, revenge_weekly_rewards, revenge_weeks
-- (migrations/93.lua); giveaways (the console's install-community.mjs).

Revenge = Revenge or {}
Revenge.MIN_LEVEL = 100
Revenge.WINDOW = 7 * 24 * 3600
Revenge.DEDUPE = 10 * 60
Revenge.WEEKLY_COINS = 25
Revenge.open = Revenge.open or {} -- guid -> { [lower-case monster name] = open count }

local function lower(name)
	return tostring(name):lower()
end

-- "a Dragon Lord", "an Orc": the monster as a sentence says it.
local function withArticle(name)
	return (tostring(name):match("^[AEIOUaeiou]") and "an " or "a ") .. tostring(name)
end

function Revenge.load(player)
	local guid = player:getGuid()
	local open = {}
	local resultId = db.storeQuery(string.format(
		"SELECT `monster`, COUNT(*) AS `n` FROM `player_revenges` WHERE `player_id` = %d AND `avenged_at` IS NULL AND `died_at` > %d GROUP BY `monster`",
		guid, os.time() - Revenge.WINDOW))
	if resultId then
		repeat
			open[lower(result.getString(resultId, "monster"))] = result.getNumber(resultId, "n")
		until not result.next(resultId)
		result.free(resultId)
	end
	Revenge.open[guid] = open
end

function Revenge.forget(player)
	Revenge.open[player:getGuid()] = nil
end

--- A player died. Opens a revenge when it counts.
function Revenge.onDeath(player, killerName, byPlayer)
	if byPlayer or not killerName or killerName == "" then
		return
	end
	if player:getLevel() < Revenge.MIN_LEVEL then
		return
	end
	-- A field, a trap, the environment: nothing to take revenge on.
	if not MonsterType(killerName) then
		return
	end
	local guid = player:getGuid()
	local now = os.time()
	local recent = db.storeQuery(string.format(
		"SELECT 1 FROM `player_revenges` WHERE `player_id` = %d AND `monster` = %s AND `avenged_at` IS NULL AND `died_at` > %d LIMIT 1",
		guid, db.escapeString(killerName), now - Revenge.DEDUPE))
	if recent then
		result.free(recent)
		return
	end
	if db.query(string.format(
		"INSERT INTO `player_revenges` (`player_id`, `monster`, `died_at`, `death_level`) VALUES (%d, %s, %d, %d)",
		guid, db.escapeString(killerName), now, player:getLevel())) then
		local open = Revenge.open[guid] or {}
		open[lower(killerName)] = (open[lower(killerName)] or 0) + 1
		Revenge.open[guid] = open
	end
end

--- A player killed a monster (a summon's kill is its master's).
function Revenge.onKill(player, monsterName)
	local open = Revenge.open[player:getGuid()]
	if not open then
		return
	end
	local key = lower(monsterName)
	if (open[key] or 0) <= 0 then
		return
	end
	local now = os.time()
	if not db.query(string.format(
		"UPDATE `player_revenges` SET `avenged_at` = %d WHERE `player_id` = %d AND `monster` = %s AND `avenged_at` IS NULL AND `died_at` > %d ORDER BY `died_at` LIMIT 1",
		now, player:getGuid(), db.escapeString(monsterName), now - Revenge.WINDOW)) then
		return
	end
	if db.affectedRows() ~= 1 then
		-- Every open one ran out while the player was online.
		open[key] = 0
		return
	end
	open[key] = open[key] - 1
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Revenge! You avenged your death to " .. withArticle(monsterName) .. ".")
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_RED or CONST_ME_MAGIC_RED)
end

-- Monday 00:00 UTC of the week `now` is in, and of the week before.
local function weekBounds(now)
	local t = os.date("!*t", now)
	local monday = now - ((t.wday + 5) % 7) * 86400 - t.hour * 3600 - t.min * 60 - t.sec
	return monday - 7 * 86400, monday
end

-- Days since 1970-01-01 for a calendar date (proleptic Gregorian). Pure
-- arithmetic, so the server's own time zone never matters.
local function daysFromCivil(y, m, d)
	y = m <= 2 and y - 1 or y
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

--- "2026-W40" -> Monday 00:00 UTC of that ISO week, or nil for a bad week.
function Revenge.isoWeekStart(week)
	local y, w = tostring(week or ""):match("^(%d%d%d%d)%-W(%d%d)$")
	y, w = tonumber(y), tonumber(w)
	if not y or w < 1 or w > 53 then
		return nil
	end
	-- 4 January is always in week 1.
	local jan4 = daysFromCivil(y, 1, 4)
	local jan4Weekday = (jan4 + 3) % 7 -- 0 = Monday (1970-01-01 was a Thursday)
	local from = (jan4 - jan4Weekday + (w - 1) * 7) * 86400
	-- Week 53 only exists in some years.
	if os.date("!%G-W%V", from) ~= week then
		return nil
	end
	return from
end

-- Pays the three who avenged the most in [from, to) for `week`. Each rank has
-- its own ledger reference ("2026-W40:2") and its own revenge_weekly_rewards
-- row (PRIMARY KEY (week, rank)), so a rank already paid fails inside its own
-- transaction and rolls back: running this twice pays nothing twice.
-- Returns the winners that were paid now, and every winner found.
local function payWeek(week, from, to, backfill)
	local now = os.time()
	-- Ties go to whoever reached their count first. Staff never rank (the
	-- highscores hide group_id >= 3).
	local winners = {}
	local resultId = db.storeQuery(string.format([[
		SELECT r.`player_id`, p.`name`, p.`account_id`, COUNT(*) AS `n`, MAX(r.`avenged_at`) AS `last`
		FROM `player_revenges` r JOIN `players` p ON p.`id` = r.`player_id` AND p.`deletion` = 0 AND p.`group_id` < 3
		WHERE r.`avenged_at` >= %d AND r.`avenged_at` < %d
		GROUP BY r.`player_id`, p.`name`, p.`account_id` ORDER BY `n` DESC, `last` ASC LIMIT 3]], from, to))
	if resultId then
		repeat
			winners[#winners + 1] = {
				playerId = result.getNumber(resultId, "player_id"),
				name = result.getString(resultId, "name"),
				accountId = result.getNumber(resultId, "account_id"),
				revenges = result.getNumber(resultId, "n"),
			}
		until not result.next(resultId)
		result.free(resultId)
	end

	local paid = {}
	for rank, w in ipairs(winners) do
		w.rank = rank
		-- One ledger reference per rank. The ledger's unique key is
		-- (ref_type, ref_id, kind), so a shared "week" id refused ranks 2 and 3.
		local ok, err = Coins.move(w.accountId, Revenge.WEEKLY_COINS, "reward.revenge", { type = "revenge_week", id = week .. ":" .. rank },
			{ rank = rank, revenges = w.revenges, backfill = backfill or nil }, w.playerId, function()
				if not db.query(string.format(
					"INSERT INTO `revenge_weekly_rewards` (`week`, `rank`, `player_id`, `account_id`, `revenges`, `coins`, `paid_at`) VALUES (%s, %d, %d, %d, %d, %d, %d)",
					db.escapeString(week), rank, w.playerId, w.accountId, w.revenges, Revenge.WEEKLY_COINS, now)) then
					error("rank already paid")
				end
			end)
		if ok then
			paid[#paid + 1] = w
			local online = Player(w.playerId)
			if online then
				if backfill then
					online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
						"You were number %d in Revenge in week %s. %d Bp Coins are on your account now.", rank, week, Revenge.WEEKLY_COINS))
				else
					online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
						"You were number %d in Revenge last week! %d Bp Coins are on your account.", rank, Revenge.WEEKLY_COINS))
				end
			end
		else
			print(string.format("[Revenge] %s rank %d (%s) was not paid: %s", week, rank, w.name, tostring(err)))
		end
	end
	return paid, winners
end

local settledWeek = nil

--- Monday from 07:00 UTC: the three who avenged the most last week get
--- Revenge.WEEKLY_COINS each, and #world-feed says so. Idempotent: runs
--- every few minutes, does its work once per week.
function Revenge.payWeekly()
	local now = os.time()
	local from, to = weekBounds(now)
	if now < to + 7 * 3600 then
		return
	end
	local week = os.date("!%G-W%V", from)
	if settledWeek == week then
		return
	end
	local settled = db.storeQuery("SELECT 1 FROM `revenge_weeks` WHERE `week` = " .. db.escapeString(week))
	if settled then
		result.free(settled)
		settledWeek = week
		return
	end

	local paid, winners = payWeek(week, from, to, false)

	-- Announce only the ranks that were really paid.
	if #paid > 0 and IntegrationEvents then
		local list = {}
		for _, w in ipairs(paid) do
			list[#list + 1] = { rank = w.rank, playerId = w.playerId, name = w.name, revenges = w.revenges }
		end
		IntegrationEvents.publish("revenge.weekly", "revenge.weekly:" .. week, "public", {
			eventVersion = 1, week = week, coins = Revenge.WEEKLY_COINS, winners = list, at = now,
		})
	end

	-- `winners` is how many ranks were due, not how many were paid, so a rank
	-- that failed shows up as paid < winners and /revengebackfill can pay it.
	db.query(string.format("INSERT IGNORE INTO `revenge_weeks` (`week`, `settled_at`, `winners`) VALUES (%s, %d, %d)",
		db.escapeString(week), now, #winners))
	settledWeek = week
end

--- Pays the ranks a past week is still owed (decision D6, 2026-10-11): the
--- weeks before the per-rank ledger reference paid rank 1 only. Safe to run
--- again: a rank already paid fails on revenge_weekly_rewards' PRIMARY KEY
--- (week, rank) and its transaction rolls back. Nothing is announced again.
--- Returns ok, message.
function Revenge.backfillWeek(week)
	local from = Revenge.isoWeekStart(week)
	if not from then
		return false, "Write the week like this: 2026-W40."
	end
	local now = os.time()
	local lastFrom, lastTo = weekBounds(now)
	if from >= lastTo then
		return false, week .. " is not over yet."
	end
	local settled = db.storeQuery("SELECT 1 FROM `revenge_weeks` WHERE `week` = " .. db.escapeString(week))
	if settled then
		result.free(settled)
	elseif from == lastFrom then
		-- payWeekly owns last week until it has settled it (and announced it).
		return false, week .. " is not settled yet. The weekly job pays it on Monday from 07:00 UTC."
	end

	local paid, winners = payWeek(week, from, from + 7 * 86400, true)
	if not settled then
		db.query(string.format("INSERT IGNORE INTO `revenge_weeks` (`week`, `settled_at`, `winners`) VALUES (%s, %d, %d)",
			db.escapeString(week), now, #winners))
	end
	if #winners == 0 then
		return true, week .. ": nobody avenged a death that week. Nothing to pay."
	end
	local names = {}
	for _, w in ipairs(paid) do
		names[#names + 1] = string.format("#%d %s", w.rank, w.name)
	end
	print(string.format("[Revenge] Backfill %s: paid %d of %d rank(s)%s", week, #paid, #winners,
		#names > 0 and (": " .. table.concat(names, ", ")) or ""))
	return true, string.format("%s: paid %d of %d rank(s) now%s.%s", week, #paid, #winners,
		#names > 0 and (" (" .. table.concat(names, ", ") .. ")") or "",
		#paid < #winners and " The rest were paid before, or the server log says why not." or "")
end

Giveaways = Giveaways or {}

--- Pays drawn, unpaid giveaways. The receipt (delivered_at) is written in the
--- coin transaction, so a prize is paid once even across restarts.
function Giveaways.deliver()
	local resultId = db.storeQuery("SELECT `week`, `prize_coins`, `prize_label`, `winner_account_id`, `winner_player_id` FROM `giveaways` " ..
		"WHERE `drawn_at` IS NOT NULL AND `delivered_at` IS NULL AND `winner_account_id` IS NOT NULL LIMIT 5")
	if not resultId then
		return
	end
	local due = {}
	repeat
		due[#due + 1] = {
			week = result.getString(resultId, "week"),
			coins = result.getNumber(resultId, "prize_coins"),
			label = result.getString(resultId, "prize_label"),
			account = result.getNumber(resultId, "winner_account_id"),
			player = result.getNumber(resultId, "winner_player_id"),
		}
	until not result.next(resultId)
	result.free(resultId)

	for _, g in ipairs(due) do
		local ok, err = Coins.move(g.account, g.coins, "reward.giveaway", { type = "giveaway", id = g.week }, { label = g.label }, g.player, function()
			if not db.query(string.format("UPDATE `giveaways` SET `delivered_at` = %d WHERE `week` = %s AND `delivered_at` IS NULL",
				os.time(), db.escapeString(g.week))) or db.affectedRows() ~= 1 then
				error("already delivered")
			end
		end)
		if ok then
			local winner = Player(g.player)
			if winner then
				winner:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You won the giveaway: " .. g.label .. "! It is on your account now.")
			end
		else
			print("[Giveaways] Delivery for " .. g.week .. " will retry: " .. tostring(err))
		end
	end
end
