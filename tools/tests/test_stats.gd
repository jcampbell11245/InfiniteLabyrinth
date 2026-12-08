extends "res://tools/tests/test_case.gd"

# Lifetime and per-run records (Stats): only a real run counts, a new run starts from zero,
# and a death banks the run's totals in SaveData while keeping its numbers for the summary.

func test_a_run_counts_what_happens_and_banks_it_when_it_ends() -> void:
	await boot_floor()
	var stats := autoload("Stats")
	var save_data := autoload("SaveData")
	var game := autoload("Game")
	stats.run_active = false # A run an earlier method left open would hide the fresh start
	var runs_before: int = save_data.runs_started
	var kills_before: int = save_data.enemies_killed
	var coins_before: int = save_data.coins_collected
	var rooms_before: int = save_data.rooms_entered
	var floors_before: int = save_data.floors_cleared
	var deaths_before: int = save_data.deaths

	stats.begin_run()
	expect_equal(stats.run_active, true, "the run is being tracked")
	expect_equal(save_data.runs_started, runs_before + 1, "starting a run counts it")
	expect_equal(stats.run_kills, 0, "a new run starts with no kills")

	game.enemy_killed.emit()
	game.collect_coins(4)
	game.room_entered.emit(Constants.END_ROOM)
	game.finish_floor()
	expect_equal(stats.run_kills, 1, "the run counts the kill")
	expect_equal(stats.run_coins, 4, "the run counts the coins picked up")
	expect_equal(stats.run_rooms, 1, "the run counts the room entered")
	expect_equal(stats.run_floors, 1, "the run counts the floor cleared")
	expect_equal(save_data.enemies_killed, kills_before + 1, "the lifetime kills count it too")
	expect_equal(save_data.coins_collected, coins_before + 4, "the lifetime coins count it too")
	expect_equal(save_data.rooms_entered, rooms_before + 1, "the lifetime rooms count it too")
	expect_equal(save_data.floors_cleared, floors_before + 1, "the lifetime floors count it too")

	# finish_floor hands these to the next floor; don't leak them into another test.
	game.carried_keys = 0
	game.carried_items.clear()

	stats.record_death()
	expect_equal(stats.run_active, false, "dying ends the run")
	expect_equal(save_data.deaths, deaths_before + 1, "the death is counted")
	expect_equal(stats.run_kills, 1, "the run's numbers stay for the death screen")
	stats.record_death()
	expect_equal(save_data.deaths, deaths_before + 1, "a run can only end once")
	game.coins = save_data.coins

func test_nothing_counts_before_a_run_starts() -> void:
	await boot_floor()
	var stats := autoload("Stats")
	var save_data := autoload("SaveData")
	var game := autoload("Game")
	stats.run_active = false
	# An earlier test may have left a finished run's numbers for the death screen.
	stats.run_kills = 0
	stats.run_coins = 0
	stats.run_rooms = 0
	stats.run_floors = 0
	var kills_before: int = save_data.enemies_killed
	var coins_before: int = save_data.coins_collected
	var rooms_before: int = save_data.rooms_entered
	var floors_before: int = save_data.floors_cleared

	game.enemy_killed.emit()
	game.collect_coins(3)
	game.room_entered.emit(Constants.END_ROOM)
	game.finish_floor()
	expect_equal(stats.run_kills, 0, "no run, no kills")
	expect_equal(stats.run_coins, 0, "no run, no coins")
	expect_equal(stats.run_rooms, 0, "no run, no rooms")
	expect_equal(save_data.enemies_killed, kills_before, "the lifetime kills stay put")
	expect_equal(save_data.coins_collected, coins_before, "the lifetime coins stay put")
	expect_equal(save_data.rooms_entered, rooms_before, "the lifetime rooms stay put")
	expect_equal(save_data.floors_cleared, floors_before, "the lifetime floors stay put")

	# Undo finish_floor's hand-over and the debug coins.
	game.carried_keys = 0
	game.carried_items.clear()
	game.coins = save_data.coins

func test_the_room_a_floor_starts_in_does_not_count() -> void:
	await boot_floor()
	var stats := autoload("Stats")
	var save_data := autoload("SaveData")
	var game := autoload("Game")
	stats.begin_run()
	var rooms_before: int = save_data.rooms_entered

	game.room_entered.emit(Constants.START_ROOM)
	expect_equal(stats.run_rooms, 0, "the room the floor starts in is not entered")
	expect_equal(save_data.rooms_entered, rooms_before, "and the lifetime count ignores it")

	game.room_entered.emit(Constants.END_ROOM)
	expect_equal(stats.run_rooms, 1, "another room does count")
	expect_equal(save_data.rooms_entered, rooms_before + 1, "the lifetime count has it")
	stats.run_active = false

func test_resetting_clears_the_lifetime_records_but_not_progress() -> void:
	var stats := autoload("Stats")
	var save_data := autoload("SaveData")
	save_data.runs_started = 12
	save_data.enemies_killed = 34
	save_data.deaths = 5
	save_data.coins_collected = 678
	save_data.rooms_entered = 90
	save_data.floors_cleared = 11
	save_data.bosses_defeated = 2
	save_data.best_floor = 13
	save_data.seconds_played = 3600
	save_data.coins = 77
	save_data.floor_number = 9

	stats.reset_global()

	for field: StringName in [&"runs_started", &"enemies_killed", &"deaths",
			&"coins_collected", &"rooms_entered", &"floors_cleared", &"bosses_defeated",
			&"best_floor", &"seconds_played"]:
		expect_equal(save_data.get(field), 0, "%s is cleared" % field)
	expect_equal(save_data.coins, 77, "coins are kept")
	expect_equal(save_data.floor_number, 9, "progress is kept")

func test_numbers_and_times_read_well() -> void:
	var stats := autoload("Stats")
	expect_equal(stats.format_number(0), "0", "zero")
	expect_equal(stats.format_number(999), "999", "no separator below a thousand")
	expect_equal(stats.format_number(1234), "1,234", "one separator")
	expect_equal(stats.format_number(1234567), "1,234,567", "a separator every three digits")
	expect_equal(stats.format_time(5), "0:05", "seconds are padded")
	expect_equal(stats.format_time(65), "1:05", "minutes and seconds")
	expect_equal(stats.format_time(3661), "1:01:01", "hours appear once there are any")
