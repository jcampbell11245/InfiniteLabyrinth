extends "res://tools/tests/test_case.gd"

# Spike sliders (SpikeSlider): spiked blocks placed in the room creator that slide back and
# forth in a line, turning round at walls and rocks (not pits), and hurt what they touch. Each
# test builds a room from a RoomDesign, as the room creator's play-test does.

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

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

func slider_in(room: Room) -> SpikeSlider:
	for child in room.get_children():
		if child is SpikeSlider:
			return child
	return null

# Puts the slider back in the middle of floor cell `index`, setting off its starting way:
# it slides while boot_floor waits for the floor to settle.
func reset(room: Room, slider: SpikeSlider, index: Vector2i) -> void:
	slider.global_position = room.to_global(RoomDesign.cell_centre(index))
	slider.direction = Direction.to_vector(slider.starting_direction)

# Where the slider's middle is, in room-local pixels.
func slider_at(room: Room, slider: SpikeSlider) -> Vector2:
	return room.to_local(slider.global_position)

# Placed like a laser spinner (a trap on plain floor), with a facing that can't be Auto,
# which goes out in the export and comes back.
func test_spike_sliders_in_the_room_creator() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 3), RoomDesign.Cell.SLICK)
	design.set_object(Vector2i(3, 3), "spike_slider")
	expect_equal(design.get_cell(Vector2i(3, 3)), RoomDesign.Cell.FLOOR, "it stands on plain floor")
	design.set_cell(Vector2i(5, 5), RoomDesign.Cell.PIT)
	design.set_object(Vector2i(5, 5), "spike_slider")
	expect_equal(design.get_cell(Vector2i(5, 5)), RoomDesign.Cell.PIT, "or over a pit")
	expect_equal(design.count("spike_slider"), 2, "placed there")
	expect_equal(design.enemy_count(), 0, "it isn't an enemy to beat")
	expect(!RoomDesign.has_circle("spike_slider"), "it has no circle to drag")
	expect(RoomDesign.can_face("spike_slider"), "the facing buttons set its direction")
	expect_equal(design.facing_at(Vector2i(3, 3)), Direction.RIGHT, "it sets off right to start")
	design.set_facing(Vector2i(3, 3), MeleeEnemy.AUTO_FACING)
	expect_equal(design.facing_at(Vector2i(3, 3)), Direction.RIGHT, "auto isn't taken")
	design.set_facing(Vector2i(3, 3), Direction.UP)
	design.set_object(Vector2i(8, 8), "spike_slider")
	design.set_facing(Vector2i(8, 8), Direction.LEFT)
	design.set_object(Vector2i(10, 2), "spike_slider") # Left facing right, so not listed
	var text := design.to_text()
	expect(text.contains("\n3,3 up\n") && text.contains("\n8,8 left\n"), "its facing goes in the export")
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(text), "", "exports and reads back")
	expect_equal(copy.count("spike_slider"), 4, "every slider comes back")
	expect_equal(copy.get_cell(Vector2i(5, 5)), RoomDesign.Cell.PIT, "the one on a pit still over it")
	expect_equal(copy.facing_at(Vector2i(3, 3)), Direction.UP, "facing up")
	expect_equal(copy.facing_at(Vector2i(8, 8)), Direction.LEFT, "facing left")
	expect_equal(copy.facing_at(Vector2i(10, 2)), Direction.RIGHT, "facing right")
	var auto := RoomDesign.new()
	auto.read_text(text.replace("\n3,3 up\n", "\n3,3 auto\n"))
	expect_equal(auto.facing_at(Vector2i(3, 3)), Direction.RIGHT, "an auto in a file isn't accepted")
	copy.clear_enemies()
	expect_equal(copy.count("spike_slider"), 4, "clearing enemies leaves it")
	copy.clear_tiles()
	expect_equal(copy.count("spike_slider"), 0, "clearing tiles takes it")

# It sets off the way it was set to, at Tuning.slider_speed, and turns round at a wall.
func test_spike_slider_moves_and_turns_at_walls() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 120.0 # Quick, so the test is short
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 10), "spike_slider")
	design.set_facing(Vector2i(6, 10), Direction.DOWN)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 0)) # Out of its way
	var slider := slider_in(room)
	expect_equal(slider.starting_direction, Direction.DOWN, "built with its facing")
	# It has been sliding while the floor settled; put it back where it started.
	reset(room, slider, Vector2i(6, 10))
	var start := slider_at(room, slider)
	await physics_frames(20)
	var moved := slider_at(room, slider) - start
	expect(moved.y > 5.0 && is_zero_approx(moved.x), "it slides down (moved %s)" % moved)
	# Two cells to the bottom wall at 2 px a frame: about 24 frames there, then back up.
	var lowest := -INF
	for i in 80:
		await tree.physics_frame
		lowest = maxf(lowest, slider_at(room, slider).y)
	expect_equal(slider.direction, Vector2.UP, "it turned round at the wall")
	var bottom := RoomDesign.cell_centre(Vector2i(6, RoomDesign.SIZE - 1)).y
	expect(lowest > bottom - 3.0 && lowest <= bottom, "at the last cell's middle (got to %s, middle %s)" % [lowest, bottom])
	expect(slider_at(room, slider).y < lowest - 10.0, "and is on its way back")

# A rock turns it, but a pit doesn't: it slides over the pit to the wall beyond.
func test_spike_slider_turns_at_rocks_but_slides_over_pits() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 120.0
	var design := RoomDesign.new()
	design.set_cell(Vector2i(9, 4), RoomDesign.Cell.STALAGMITE)
	design.set_object(Vector2i(6, 4), "spike_slider")
	design.set_facing(Vector2i(6, 4), Direction.LEFT)
	design.set_cell(Vector2i(3, 4), RoomDesign.Cell.PIT)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 12))
	var slider := slider_in(room)
	reset(room, slider, Vector2i(6, 4))
	var lowest := INF
	var highest := -INF
	for i in 180:
		await tree.physics_frame
		lowest = minf(lowest, slider_at(room, slider).x)
		highest = maxf(highest, slider_at(room, slider).x)
	expect(highest <= RoomDesign.cell_centre(Vector2i(8, 4)).x + 0.5, "never into the rock (%s)" % highest)
	expect(highest > RoomDesign.cell_centre(Vector2i(8, 4)).x - 3.0, "turning right by it (%s)" % highest)
	expect(lowest < RoomDesign.cell_centre(Vector2i(0, 4)).x + 3.0,
		"over the pit to the west wall (%s)" % lowest)

# Placed on a pit, it slides off over the floor and back across the pit, wall to wall.
func test_spike_slider_placed_on_a_pit() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 120.0
	var design := RoomDesign.new()
	for x in range(4, 9):
		design.set_cell(Vector2i(x, 6), RoomDesign.Cell.PIT)
	design.set_object(Vector2i(6, 6), "spike_slider")
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 12))
	var slider := slider_in(room)
	reset(room, slider, Vector2i(6, 6))
	var lowest := INF
	var highest := -INF
	for i in 240:
		await tree.physics_frame
		lowest = minf(lowest, slider_at(room, slider).x)
		highest = maxf(highest, slider_at(room, slider).x)
	var last := RoomDesign.SIZE - 1
	expect(highest > RoomDesign.cell_centre(Vector2i(last, 6)).x - 3.0, "out to the east wall (%s)" % highest)
	expect(lowest < RoomDesign.cell_centre(Vector2i(0, 6)).x + 3.0, "and back over the pit to the west (%s)" % lowest)

# Standing just below it, the player's body is over the block though their feet aren't on
# it: that's a hit too, as an enemy's swing would be. Clear of it, it isn't.
func test_spike_slider_hits_the_body_from_below() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 0.0
	tuning.slider_damage = 1.0 # 10 s off the clock: far more than it ticks down
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "spike_slider")
	var room: Room = await boot_design(design)
	var slider := slider_in(room)
	player().global_position = slider.global_position + Vector2(0, 50) - Player.FEET # Well clear below
	await physics_frames(3)
	var before := player().level_countdown.time_left
	await physics_frames(5)
	expect(before - player().level_countdown.time_left < 1.0, "clear of it, no hit")
	# Feet 20 px below its middle (off the block), body up over it.
	player().global_position = slider.global_position + Vector2(0, 20) - Player.FEET
	await physics_frames(3)
	expect(before - player().level_countdown.time_left > 8.0, "body over it from below: hit")

# Touching it hurts and knocks the player away from it; rolling through it doesn't.
func test_spike_slider_hurts_unless_rolling() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 0.0 # Held still for the test
	tuning.slider_damage = 1.0 # 10 s off the clock: far more than it ticks down
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "spike_slider")
	var room: Room = await boot_design(design)
	var slider := slider_in(room)
	# Feet a little right of its middle, so the push is to the right.
	player().global_position = slider.global_position + Vector2(6, 0) - Player.FEET
	player().rolling.start(1.0)
	var before := player().level_countdown.time_left
	await physics_frames(10)
	expect(before - player().level_countdown.time_left < 1.0, "rolling through it does no harm")
	player().rolling.stop()
	var start := player().global_position
	await physics_frames(3)
	expect(before - player().level_countdown.time_left > 8.0, "touching it hurts")
	expect(player().is_invincible(), "with invincibility after the hit")
	await physics_frames(5)
	expect(player().global_position.x - start.x > 2.0, "and knocks the player away from it (moved %s)"
		% (player().global_position - start))
	expect_equal(room.enemy_count, 0, "it isn't counted as an enemy")

func test_spike_slider_hurts_enemies_it_touches() -> void:
	var tuning := autoload("Tuning")
	tuning.slider_speed = 0.0
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "spike_slider")
	design.set_object(Vector2i(6, 8), "goblin")
	design.set_radius(Vector2i(6, 8), 0.0)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 0))
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	tuning.set_value("freeze_enemies", true) # Its AI stays out of it
	goblin.process_mode = Node.PROCESS_MODE_INHERIT
	goblin.set_physics_process(false)
	var health := goblin.health
	await physics_frames(3)
	expect_equal(goblin.health, health, "a goblin two cells off isn't hurt")
	goblin.global_position = slider_in(room).global_position - Enemy.FEET_OFFSET
	await physics_frames(3)
	expect(goblin.health < health, "the goblin it touches is hurt")
