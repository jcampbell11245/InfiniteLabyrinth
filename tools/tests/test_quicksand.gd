extends "res://tools/tests/test_case.gd"

# Quicksand (SpecialTiles): it slows whoever's on it, draws the player under over
# Tuning.quicksand_sink_time and drops them as down a pitfall once they're all the way
# under; off it they climb back out. Enemies are only slowed. Each test builds a room from
# a RoomDesign, as the room creator's play-test does.

const SAND := Vector2i(5, 6) # The quicksand cell most tests use
const FLOOR := Vector2i(2, 6) # Plain floor to the left of it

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

func feet_index(room: Room) -> Vector2i:
	var feet := room.to_local(player().global_position + Player.FEET)
	return RoomDesign.floor_index(Vector2i((feet / Room.CELL_SIZE).floor()))

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

func layer(room: Room) -> SpecialTiles:
	return room.get_node(SpecialTiles.NODE_NAME)

func sunk(room: Room) -> float:
	return SpecialTiles.sunk_in(room, player())

func quicksand_room(cells: Array[Vector2i] = [SAND]) -> Room:
	var design := RoomDesign.new()
	for index in cells:
		design.set_cell(index, RoomDesign.Cell.QUICKSAND)
	return await boot_design(design)

func test_quicksand_exports_as_a_tilde_and_reads_back() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.QUICKSAND)
	design.set_cell(Vector2i(4, 4), RoomDesign.Cell.QUICKSAND)
	design.set_object(Vector2i(4, 4), "goblin") # Enemies may stand in it
	var text := design.to_text()
	var grid_row := text.split("grid:\n")[1].split("\n")[0]
	expect(grid_row.begins_with("~"), "first row starts with quicksand: " + grid_row)
	expect(text.contains("4,4 quicksand"), "the goblin's ground is listed")
	var back := RoomDesign.new()
	expect_equal(back.read_text(text), "", "reads back")
	expect_equal(back.get_cell(Vector2i(0, 0)), RoomDesign.Cell.QUICKSAND, "as quicksand")
	expect_equal(back.get_cell(Vector2i(4, 4)), RoomDesign.Cell.QUICKSAND, "under the goblin too")
	expect_equal(back.objects.get(Vector2i(4, 4)), "goblin", "which keeps its place")

func test_quicksand_slows_the_player() -> void:
	var room: Room = await quicksand_room()
	var tuning := autoload("Tuning")
	stand_on(room, SAND)
	await physics_frames(3)
	expect_near(player()._ground_factor, tuning.quicksand_multiplier, 0.001, "slower in quicksand")
	expect(tuning.quicksand_multiplier < 1.0, "which is slower than normal")
	stand_on(room, FLOOR)
	await physics_frames(3)
	expect_near(player()._ground_factor, 1.0, 0.001, "normal off it")

func test_the_player_sinks_over_time() -> void:
	var room: Room = await quicksand_room()
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 2.0
	expect_equal(sunk(room), 0.0, "not sunk before stepping in")
	stand_on(room, SAND)
	await wait_real(0.5)
	var early := sunk(room)
	expect(early > 0.1 && early < 0.5, "a little way under after half a second (%s)" % early)
	await wait_real(0.5)
	expect(sunk(room) > early + 0.1, "further under the longer they stay (%s)" % sunk(room))
	expect(player().visible, "but not gone under yet")
	expect(player().animator.offset.y > 0.0, "drawn lowered into the sand")
	var material := player().animator.material as ShaderMaterial
	expect(float(material.get_shader_parameter("cut_below")) < Player.NO_CUT, "with their feet hidden")

func test_the_player_falls_once_all_the_way_under() -> void:
	var room: Room = await quicksand_room([Vector2i(4, 6), SAND, Vector2i(6, 6)])
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 0.6
	tuning.pitfall_damage = 3.0 # Well above the countdown's own ticking
	stand_on(room, FLOOR)
	await physics_frames(5) # Plain floor: the place to come back to
	var before := player().level_countdown.time_left
	stand_on(room, SAND)
	await wait_real(0.3)
	expect(player().visible, "still up halfway through")
	await wait_real(0.5)
	expect(!player().visible, "gone under after quicksand_sink_time")
	expect(player().respawn_cooldown.time_left > 0, "falling as down a pitfall")
	await wait_real(1.4) # The fall's length, and a little over
	expect(player().visible, "back up")
	expect(!SpecialTiles.is_quicksand(SpecialTiles.frame_at(room, player().global_position + Player.FEET)),
		"on solid ground, not in the quicksand (feet at %s)" % feet_index(room))
	expect_equal(sunk(room), 0.0, "and not sunk at all")
	expect(before - player().level_countdown.time_left
		>= tuning.pitfall_damage * tuning.seconds_per_damage * 0.8, "hurt as by a pitfall")

func test_the_player_never_respawns_in_quicksand() -> void:
	var cells: Array[Vector2i] = []
	for x in range(1, 12):
		for y in range(4, 9):
			cells.append(Vector2i(x, y))
	var room: Room = await quicksand_room(cells)
	expect(!room.is_safe_ground(RoomDesign.tile_cell(SAND)), "quicksand isn't somewhere to respawn")
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 0.8
	tuning.god_mode = true # The fall would take time off
	stand_on(room, Vector2i(6, 3)) # Plain floor above the pool
	await physics_frames(5)
	var safe := player().last_tile
	stand_on(room, Vector2i(6, 6)) # Deep in the middle of it
	await wait_real(0.5)
	expect_equal(player().last_tile, safe, "standing in it doesn't make it the respawn point")
	await wait_real(2.0) # Under, the fall, and back up
	expect(player().visible, "back up")
	expect_equal(feet_index(room), Vector2i(6, 3), "on the floor they last stood on")

func test_stepping_out_climbs_back_up() -> void:
	var room: Room = await quicksand_room()
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 2.0
	tuning.quicksand_recover_time = 2.0
	stand_on(room, SAND)
	await wait_real(0.8)
	var deepest := sunk(room)
	stand_on(room, FLOOR)
	await wait_real(0.4)
	expect(sunk(room) < deepest - 0.1, "climbing out off it (%s from %s)" % [sunk(room), deepest])
	expect(sunk(room) > 0.0, "gradually, not all at once")
	await wait_real(deepest * tuning.quicksand_recover_time)
	expect_equal(sunk(room), 0.0, "all the way out in the end")
	await physics_frames(2)
	expect_equal(player().animator.offset.y, 0.0, "drawn standing on the floor again")
	var material := player().animator.material as ShaderMaterial
	expect_equal(float(material.get_shader_parameter("cut_below")), Player.NO_CUT, "feet showing")

func test_a_stretch_of_quicksand_sinks_as_one() -> void:
	var room: Room = await quicksand_room([Vector2i(4, 6), SAND])
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 2.0
	stand_on(room, Vector2i(4, 6))
	await wait_real(0.6)
	var on_first := sunk(room)
	stand_on(room, SAND)
	await wait_real(0.4)
	expect(sunk(room) > on_first + 0.1, "moving to the next cell carries on sinking (%s, then %s)" % [on_first, sunk(room)])

func test_rolling_neither_sinks_nor_lifts() -> void:
	var room: Room = await quicksand_room()
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 2.0
	stand_on(room, SAND)
	await wait_real(0.5)
	player().rolling.start(10.0) # Rolling in place, as far as the quicksand can tell
	await physics_frames(2)
	var at_roll := sunk(room)
	await wait_real(0.4)
	expect_near(sunk(room), at_roll, 0.001, "a roll in quicksand doesn't sink them")
	expect(sunk(room) > 0.0, "nor lift them out")
	player().rolling.stop()

func test_the_status_bar_counts_down_to_going_under() -> void:
	var room: Room = await quicksand_room()
	autoload("Tuning").quicksand_sink_time = 2.0
	stand_on(room, SAND)
	await wait_real(0.5)
	# The bar's own callable, as the StatusBars node draws it.
	var bars: StatusBars = null
	for child in player().get_children():
		if child is StatusBars:
			bars = child
	var shown := -1.0
	for bar: Dictionary in bars._bars:
		if bar.icon == StatusBars.Icon.QUICKSAND:
			shown = bar.value.call()
	expect_near(shown, 1.0 - sunk(room), 0.001, "the bar shows what's left before going under")
	expect(shown > 0.0 && shown < 1.0, "part way down (%s)" % shown)

func test_enemies_are_slowed_but_never_sink() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(9, 9), RoomDesign.Cell.QUICKSAND)
	design.set_cell(Vector2i(6, 3), RoomDesign.Cell.QUICKSAND)
	design.set_object(Vector2i(9, 9), "goblin")
	var room: Room = await boot_design(design)
	var tuning := autoload("Tuning")
	tuning.quicksand_sink_time = 0.3
	tuning.freeze_enemies = true # So it stays in the quicksand
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	expect(goblin != null, "the goblin is in the room")
	expect_near(goblin.ground_factor(), tuning.quicksand_multiplier, 0.001, "slowed in quicksand")
	await wait_real(0.8)
	expect(is_instance_valid(goblin) && !goblin.is_queued_for_deletion() && goblin.health > 0,
		"still alive well past the time the player would go under")
	expect_equal(SpecialTiles.sunk_in(room, goblin), 0.0, "and not sinking")
	var sand := RoomDesign.tile_cell(Vector2i(6, 3))
	expect(sand in layer(room).avoided_cells(), "enemies keep off it when they can")
	expect(room.nav().is_avoided(RoomDesign.cell_centre(Vector2i(6, 3))), "their paths go round it")
