extends "res://tools/tests/test_case.gd"

# Tuning's debug-menu table (FIELDS) has to match its variables: every row names a real
# value, once, with a sane range, and resetting restores the shipped value.

func test_fields_name_real_values() -> void:
	var tuning := autoload("Tuning")
	var seen := {}
	for field: Array in tuning.FIELDS:
		var key: String = field[1]
		expect(key in tuning, "FIELDS row %s is a Tuning variable" % key)
		expect(!seen.has(key), "FIELDS row %s appears once" % key)
		seen[key] = true
		if key in tuning && typeof(tuning.get(key)) != TYPE_BOOL:
			expect(float(field[3]) <= float(field[4]), "%s: min <= max" % key)

# Most values aren't in the menu, but tests still change them and count on reset_all.
func test_reset_all_covers_values_outside_the_menu() -> void:
	var tuning := autoload("Tuning")
	var shipped: float = tuning.spike_interval
	tuning.spike_interval = shipped + 1.0
	tuning.reset_all()
	expect_equal(tuning.spike_interval, shipped, "spike_interval after reset_all")

func test_the_parry_window_narrows_until_floor_5() -> void:
	await boot_floor()
	var tuning := autoload("Tuning")
	var overworld: Overworld = autoload("Game").overworld
	var wanted := {1: 0.3, 2: 0.275, 3: 0.25, 4: 0.225, 5: 0.2, 6: 0.2, 12: 0.2}
	for floor_number: int in wanted:
		overworld.floor_number = floor_number
		expect_near(tuning.floor_parry_window(), wanted[floor_number], 0.0001, "floor %d" % floor_number)
		expect_near(ItemEffects.parry_window(), wanted[floor_number], 0.0001, "enemies' on floor %d" % floor_number)
		expect_near(ItemEffects.parry_window(0.15), 0.15, 0.0001, "a window of its own stays put")

func test_reset_restores_the_default() -> void:
	var tuning := autoload("Tuning")
	var shipped: float = tuning.default_of("player_speed")
	tuning.set_value("player_speed", shipped + 50.0)
	expect(!tuning.is_default("player_speed"), "changed value is marked as changed")
	tuning.reset("player_speed")
	expect_equal(tuning.player_speed, shipped, "player_speed after reset")
