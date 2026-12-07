extends "res://tools/tests/test_case.gd"

# The necromancer's raise cooldown comes from Tuning so it can be adjusted live.
# This keeps the debuffed cooldown from being accidentally tightened back.

func test_raise_cooldown_is_debuffed() -> void:
	var t := autoload("Tuning")
	expect_near(float(t.necromancer_raise_cooldown_min), 10.0, 0.001, "necromancer raise cooldown min")
	expect_near(float(t.necromancer_raise_cooldown_max), 14.0, 0.001, "necromancer raise cooldown max")
	expect(t.necromancer_raise_cooldown_min <= t.necromancer_raise_cooldown_max, "min should not exceed max")
