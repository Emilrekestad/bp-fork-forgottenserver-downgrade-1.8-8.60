-- Reward shrines: one use = today's daily reward + a dialog with the streak
-- (owner's design 2026-10-11; the logic is in data/scripts/network/daily_reward.lua).
--
--   25802, 25803  the map shrines
--   25720, 25721  the Store's house "reward shrine" (both rotations)
--   25722, 25723  the Store's house "shiny reward shrine" (both rotations)
--
-- The house shrines had no use action before. Wrap and unwrap are their own
-- packet (Game::playerWrapableItem, from the context menu), not onUse, and
-- rotate is Game::playerRotateItem, so a use action here touches none of them.

local dailyRewardShrine = Action()

function dailyRewardShrine.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not DailyRewardSystem or not DailyRewardSystem.useShrine then
		return false
	end
	return DailyRewardSystem.useShrine(player)
end

dailyRewardShrine:id(25802, 25803, 25720, 25721, 25722, 25723)
dailyRewardShrine:register()
