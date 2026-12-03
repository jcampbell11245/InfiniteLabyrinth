extends "res://tools/tests/test_case.gd"

# Poison tiles (SpecialTiles, Frame.POISON): standing on one drains the player's level
# countdown at Tuning.poison_drain seconds a second, rolling or not, with no hurt flinch or
# invincibility; off it the clock only ticks as usual. Enemies aren't touched, so they don't
# avoid it, and the player isn't put back on it after a fall.
#
# The countdown also ticks down by itself (a second a second) while these run, so the drain
# is set well above that and the checks allow for it.

const POISON_CELL := Vector2i(3, 6)
const PLAIN_CELL := Vector2i(6, 6)
const TEST_DRAIN := 20.0 # Seconds a second: far above the clock's own tick
const WAIT := 1.0 # Real seconds each measurement runs for

# Plays `design` as a one-room floor, as the room creator's Play button does.
func boot_design(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func player() -> Player:
	return autoload("Game").player

# Stands the player with their feet in the middle of floor cell `index`.
func stand_on(room: Room, index: Vector2i) -> void:
	player().global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET

func layer(room: Room) -> SpecialTiles:
	return room.get_node(SpecialTiles.NODE_NAME)

func poison_room() -> Room:
	var design := RoomDesign.new()
	design.set_cell(POISON_CELL, RoomDesign.Cell.POISON)
	return await boot_design(design)

# Seconds the countdown loses over WAIT real seconds with the player kept on `index`, less
# the real time that passed (the clock's own tick).
func drained_on(room: Room, index: Vector2i) -> float:
	stand_on(room, index)
	await tree.physics_frame
	var before := player().level_countdown.time_left
	var start := Time.get_ticks_msec()
	await wait_real(WAIT)
	var elapsed := (Time.get_ticks_msec() - start) / 1000.0
	return before - player().level_countdown.time_left - elapsed

func test_poison_drains_time_while_stood_on() -> void:
	var room: Room = await poison_room()
	autoload("Tuning").poison_drain = TEST_DRAIN
	var drained: float = await drained_on(room, POISON_CELL)
	expect_near(drained, TEST_DRAIN * WAIT, TEST_DRAIN * WAIT * 0.25, "poison drains at Tuning.poison_drain")
	expect(player().invincibility_cooldown.time_left == 0.0, "with no hurt invincibility")
	expect_equal(player().knockback, Vector2.ZERO, "or knockback")
	expect(layer(room).is_poisoning_at(RoomDesign.tile_cell(POISON_CELL)), "the tile knows it's poisoning")

func test_no_drain_off_poison() -> void:
	var room: Room = await poison_room()
	autoload("Tuning").poison_drain = TEST_DRAIN
	var drained: float = await drained_on(room, PLAIN_CELL)
	expect_near(drained, 0.0, 0.5, "plain floor next to it only ticks as usual")
	expect(!layer(room).is_poisoning_at(RoomDesign.tile_cell(POISON_CELL)), "nor is the tile poisoning")

# It's the floor under them, so a roll across it still drains.
func test_rolling_on_poison_still_drains() -> void:
	var room: Room = await poison_room()
	autoload("Tuning").poison_drain = TEST_DRAIN
	stand_on(room, POISON_CELL)
	player().rolling.start(WAIT + 1.0) # As a roll does, held for the whole measurement
	var drained: float = await drained_on(room, POISON_CELL)
	player().rolling.stop()
	expect(drained >= TEST_DRAIN * WAIT * 0.6, "a roll on poison drains too (drained %.1f)" % drained)

func test_poison_is_not_safe_and_not_avoided() -> void:
	var room: Room = await poison_room()
	var cell := RoomDesign.tile_cell(POISON_CELL)
	expect(!layer(room).is_safe(cell), "the player isn't respawned on poison after a fall")
	expect(!layer(room).avoided_cells().has(cell), "enemies don't walk round it")

func test_poison_exports_as_p_and_reads_back() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.POISON)
	design.set_cell(Vector2i(4, 4), RoomDesign.Cell.POISON)
	design.set_object(Vector2i(4, 4), "goblin") # Enemies may stand on it
	expect_equal(design.get_cell(Vector2i(4, 4)), RoomDesign.Cell.POISON, "a goblin can stand on poison")
	var text := design.to_text()
	var grid_row := text.split("grid:\n")[1].split("\n")[0]
	expect(grid_row.begins_with("p"), "poison exports as p: " + grid_row)
	expect(text.contains("4,4 poison"), "the goblin's ground is listed as poison")
	var imported := RoomDesign.new()
	expect_equal(imported.read_text(text), "", "the export reads back")
	expect_equal(imported.get_cell(Vector2i(0, 0)), RoomDesign.Cell.POISON, "p reads back as poison")
	expect_equal(imported.get_cell(Vector2i(4, 4)), RoomDesign.Cell.POISON, "and so does the ground under the goblin")
