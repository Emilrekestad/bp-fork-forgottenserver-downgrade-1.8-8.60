-- Guild bank balance, read and written the one safe way.
--
-- While any member is online the server holds the guild in memory
-- (src/guild.h `bankBalance`), and every deposit, donation or withdrawal
-- writes that in-memory number back to `guilds`.`balance`
-- (Guild::setBankBalance, src/guild.cpp). A script that changes only the
-- database row is therefore overwritten by the next bank action: that is how
-- `!buygh` handed out free guildhalls (docs/two-owner-audit-2026-10-11.md F14).
--
-- So: when the guild is loaded, go through the Guild object (its setter also
-- writes the row); when it is not, nothing in memory can overwrite the row and
-- the database is the only copy.
--
-- The same pair lives as local functions in the banker NPC scripts
-- (data/npc/scripts/Ebenizer.lua and the other bankers); they can switch to
-- this table later.

GuildBank = GuildBank or {}

-- Returns the balance as a number, or nil when the guild does not exist.
function GuildBank.getBalance(guildId)
	local guild = Guild(guildId)
	if guild then
		return guild:getBankBalance()
	end

	local balance
	local resultId = db.storeQuery("SELECT `balance` FROM `guilds` WHERE `id` = " .. guildId)
	if resultId then
		balance = result.getNumber(resultId, "balance")
		result.free(resultId)
	end
	return balance
end

-- Sets an absolute balance. Refuses negative values (the engine stores it
-- unsigned). Returns true when written.
function GuildBank.setBalance(guildId, balance)
	balance = math.floor(tonumber(balance) or -1)
	if balance < 0 then
		return false
	end

	local guild = Guild(guildId)
	if guild then
		guild:setBankBalance(balance)
	else
		db.query("UPDATE `guilds` SET `balance` = " .. balance .. " WHERE `id` = " .. guildId)
	end
	return true
end
