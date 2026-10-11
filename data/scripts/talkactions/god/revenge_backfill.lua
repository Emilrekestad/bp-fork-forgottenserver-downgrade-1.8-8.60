-- /revengebackfill <ISO week>, e.g. /revengebackfill 2026-W40
--
-- Pays the Revenge ranks a past week is still owed (decision D6 of the
-- two-owner audit, 2026-10-11). Before the fix every rank shared one ledger
-- reference, so ranks 2 and 3 were announced but rolled back. Find the weeks
-- with the read-only query Q1 in docs/two-owner-audit-2026-10-11.md.
--
-- Safe to run twice: a rank that was already paid fails on
-- revenge_weekly_rewards' PRIMARY KEY (week, rank) and its coin transaction
-- rolls back. Nothing is posted to the world feed again.
-- Returns false so the words are not also said aloud (true = CONTINUE).
local talk = TalkAction("/revengebackfill")

function talk.onSay(player, words, param)
	local week = param:gsub("^%s+", ""):gsub("%s+$", ""):upper()
	if week == "" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Usage: /revengebackfill <ISO week>, for example /revengebackfill 2026-W40")
		return false
	end

	local ok, message = Revenge.backfillWeek(week)
	if ok then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
	else
		player:sendCancelMessage(message)
	end
	return false
end

talk:separator(" ")
talk:accountType(ACCOUNT_TYPE_GOD)
talk:access(true)
talk:register()
