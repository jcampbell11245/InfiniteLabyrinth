extends "res://tools/tests/test_case.gd"

# An enemy a necromancer raises (Room.raise_fallen) drops no coins or arrows when it dies
# again: it paid out the first time, and a living necromancer mustn't be endless loot.
# Plays a one-room design with a single goblin, enemies frozen, arrows certain to drop.

const GOBLIN_AT := Vector2i(6, 6)
const Coin := preload("res://src/effects/CoinPickup.gd")
const ArrowPickup := preload("res://src/effects/ArrowPickup.gd")

func boot_goblin_room() -> Room:
	autoload("Tuning").freeze_enemies = true
	autoload("Tuning").arrow_drop_chance = 1.0
	var design := RoomDesign.new()
	design.set_object(GOBLIN_AT, "goblin")
	design.clear_by = "none"
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func goblin_in(room: Room) -> Enemy:
	for child in room.get_children():
		if child is Enemy && !(child as Enemy).is_queued_for_deletion():
			return child
	return null

# Coins and arrow pickups lying in the room.
func loot_in(room: Room) -> int:
	var count := 0
	for child in room.get_children():
		if (child is Coin || child is ArrowPickup) && !child.is_queued_for_deletion():
			count += 1
	return count

func test_first_death_drops_loot() -> void:
	var room := await boot_goblin_room()
	var before := loot_in(room)
	goblin_in(room).die()
	expect(loot_in(room) > before, "a goblin killed the first time drops coins and arrows")

func test_raised_enemy_drops_nothing() -> void:
	var room := await boot_goblin_room()
	goblin_in(room).die()
	var raised := room.raise_fallen(room.fallen.size() - 1)
	expect(raised != null && raised.raised, "the goblin comes back marked as raised")
	var before := loot_in(room)
	raised.die()
	expect_equal(loot_in(room), before, "killed again, it drops nothing")
	expect(!room.fallen.is_empty(), "it can still be raised again")
