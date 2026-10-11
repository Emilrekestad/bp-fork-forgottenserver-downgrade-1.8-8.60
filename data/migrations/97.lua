-- Daily Reward tables (db_version 97 -> 98).
-- docs/daily-reward/DESIGN.md sections 3 and 6, approved by the owner 2026-10-11.
--
-- The daily reward belongs to the ACCOUNT, not the character: one claim per
-- account per UTC day (floor(os.time() / 86400)).
--
--   daily_reward_state            one row per account: the streak, the slot in
--                                 the 7-day cycle, shields, the best streak and
--                                 the milestone bitmask (bit 1 = 14 days,
--                                 2 = 30, 4 = 60, 8 = 100). Milestones key on
--                                 best_streak, which never goes down, so a
--                                 reset never pays a milestone twice.
--   daily_reward_claims           one row per account per day. The PRIMARY KEY
--                                 (account_id, day) is the real gate: the claim
--                                 code inserts this row BEFORE it applies any
--                                 grant that cannot be undone, so a second
--                                 character, a double click or a crash can
--                                 never pay twice (it fails closed).
--   daily_reward_exercise_claims  the same gate for `!reward exercise`
--                                 (owner, 2026-10-11: keep it, one per account
--                                 per day).
--   daily_reward_history          the old per-character log. Kept, read-only;
--                                 nothing writes it any more. The lazy CREATE
--                                 that used to live in daily_reward.lua is gone,
--                                 so it is created here for databases that never
--                                 ran a claim.
--
-- account_id is INT like `accounts`.`id` (InnoDB needs the same type for a
-- foreign key). Deleting an account deletes its rows.
--
-- Old data: the player storages 90720-90722 (the shrine version of the same
-- morning) are not read any more. Pre-launch, everybody starts fresh.

local function run(label, query)
	if db.query(query) then
		return true
	end
	logMigration("[97] Failed to apply " .. label)
	return false
end

function onUpdateDatabase()
	logMigration("Updating database to version 98 (daily reward: account streaks and claims)")

	if not run("daily_reward_state", [[
		CREATE TABLE IF NOT EXISTS `daily_reward_state` (
			`account_id` INT NOT NULL,
			`last_day` INT NOT NULL DEFAULT 0,
			`slot` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`streak` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`best_streak` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`shields` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`milestones` INT UNSIGNED NOT NULL DEFAULT 0,
			`updated_at` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`account_id`),
			CONSTRAINT `fk_daily_reward_state_account` FOREIGN KEY (`account_id`)
				REFERENCES `accounts` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
	]]) then return false end

	if not run("daily_reward_claims", [[
		CREATE TABLE IF NOT EXISTS `daily_reward_claims` (
			`account_id` INT NOT NULL,
			`day` INT NOT NULL,
			`player_id` INT NOT NULL,
			`slot` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`streak` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`reward_text` VARCHAR(255) NOT NULL DEFAULT '',
			`claimed_at` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`account_id`, `day`),
			KEY `daily_reward_claims_player` (`player_id`),
			CONSTRAINT `fk_daily_reward_claims_account` FOREIGN KEY (`account_id`)
				REFERENCES `accounts` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
	]]) then return false end

	if not run("daily_reward_exercise_claims", [[
		CREATE TABLE IF NOT EXISTS `daily_reward_exercise_claims` (
			`account_id` INT NOT NULL,
			`day` INT NOT NULL,
			`player_id` INT NOT NULL,
			`claimed_at` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`account_id`, `day`),
			CONSTRAINT `fk_daily_reward_exercise_account` FOREIGN KEY (`account_id`)
				REFERENCES `accounts` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
	]]) then return false end

	if not run("daily_reward_history", [[
		CREATE TABLE IF NOT EXISTS `daily_reward_history` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
			`player_id` INT NOT NULL,
			`daystreak` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`timestamp` INT UNSIGNED NOT NULL DEFAULT 0,
			`description` TEXT NOT NULL,
			PRIMARY KEY (`id`),
			KEY `idx_daily_reward_history_player` (`player_id`, `timestamp`)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8
	]]) then return false end

	return true
end
