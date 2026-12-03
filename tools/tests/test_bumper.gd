extends "res://tools/tests/test_case.gd"

# Bumpers (SpecialTiles, Frame.BUMPER): solid round bumpers that knock whoever runs into
# them back the way they came, with no damage. Each test builds a room from a RoomDesign, as the
# room creator's play-test does.

const BUMPER := Vector2i(6, 6) # Where the tests put the bumper: the middle of the floor
const BOUNCE_FRAMES := 90 # Most frames a walk of two cells into the bumper takes to bounce
const BOUNCED := 100.0 # Pixels/sec of knockback that can only have come from a bounce

# Plays `design` as a one-room floor, as the room creator's Play button does.
func boot_design(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func boot_bumper_room() -> Room:
	var design := RoomDesign.new()
	design.set_cell(BUMPER, RoomDesign.Cell.BUMPER)
	return await boot_design(design)

func player() -> Player:
	return autoload("Game").player

# Stands the player with their feet in the middle of floor cell `index`.
func stand_on(room: Room, index: Vector2i) -> void:
	player().global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

func layer(room: Room) -> SpecialTiles:
	return room.get_node(SpecialTiles.NODE_NAME)

func the_goblin(room: Room) -> Enemy:
	for child in room.get_children():
		if child is Enemy:
			return child
	return null

# Holds `action` until the player is first knocked back, then lets go. Returns that
# knockback, or zero if none came within BOUNCE_FRAMES.
func walk_until_bounced(action: String) -> Vector2:
	Input.action_press(action)
	var bounce := Vector2.ZERO
	for i in BOUNCE_FRAMES:
		await tree.physics_frame
		if player().knockback.length() > BOUNCED:
			bounce = player().knockback
			break
	Input.action_release(action)
	return bounce

func test_bumpers_export_and_read_back() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.BUMPER)
	var text := design.to_text()
	var grid_row := text.split("grid:\n")[1].split("\n")[0]
	expect(grid_row.begins_with("*."), "a bumper exports as *: " + grid_row)
	var back := RoomDesign.new()
	expect_equal(back.read_text(text), "", "the export reads back")
	expect_equal(back.get_cell(Vector2i(0, 0)), RoomDesign.Cell.BUMPER, "as a bumper")
	expect(!RoomDesign.is_walkable(RoomDesign.Cell.BUMPER), "it's solid, so paths don't cross it")
	design.set_object(Vector2i(0, 0), "goblin")
	expect_equal(design.get_cell(Vector2i(0, 0)), RoomDesign.Cell.FLOOR, "a goblin put on it takes its place")
	design.set_cell(Vector2i(1, 0), RoomDesign.Cell.BUMPER)
	design.set_object(Vector2i(1, 0), "wyrm")
	expect_equal(design.get_cell(Vector2i(1, 0)), RoomDesign.Cell.FLOOR, "and so does a wyrm, though it flies")

func test_walking_into_a_bumper_knocks_the_player_straight_back() -> void:
	var room: Room = await boot_bumper_room()
	var centre := room.to_global(RoomDesign.cell_centre(BUMPER))
	# From each side: where the player starts, the key that walks them in, the way they go back.
	var sides := [
		[BUMPER + Vector2i(-2, 0), "right", Vector2.LEFT],
		[BUMPER + Vector2i(2, 0), "left", Vector2.RIGHT],
		[BUMPER + Vector2i(0, -2), "down", Vector2.UP],
		[BUMPER + Vector2i(0, 2), "up", Vector2.DOWN],
	]
	for side: Array in sides:
		stand_on(room, side[0])
		player().knockback = Vector2.ZERO
		await physics_frames(2)
		var start := Time.get_ticks_msec()
		var before := player().level_countdown.time_left
		var bounce: Vector2 = await walk_until_bounced(side[1])
		var back: Vector2 = side[2]
		expect(bounce != Vector2.ZERO, "walking %s into the bumper bounces the player" % side[1])
		expect(bounce.normalized().dot(back) > 0.95, "straight back the way they came (%s)" % bounce)
		expect_near(bounce.length(), autoload("Tuning").bumper_knockback, 10.0, "at the bumper's knockback")
		var against := (player().global_position + Player.FEET - centre).dot(back)
		await physics_frames(10)
		expect((player().global_position + Player.FEET - centre).dot(back) > against + 15.0,
			"and it carries them away from it")
		# The level countdown ticks down on its own; a hit would take whole seconds more.
		var elapsed := (Time.get_ticks_msec() - start) / 1000.0
		expect(before - player().level_countdown.time_left < elapsed + 0.5, "no damage is taken")
		expect(!player().is_invincible(), "and no invincibility is given")
		await wait_real(0.6) # The knockback dies away before the next side

# Hitting the bumper off its middle still sends the player back the way they came, not off
# at an angle from its round edge.
func test_an_off_centre_hit_bounces_straight_back() -> void:
	var room: Room = await boot_bumper_room()
	stand_on(room, BUMPER + Vector2i(-2, 0))
	player().global_position.y -= 7.0 # Walking in along the bumper's upper edge
	player().knockback = Vector2.ZERO
	await physics_frames(2)
	var bounce: Vector2 = await walk_until_bounced("right")
	expect(bounce != Vector2.ZERO, "it bounces")
	expect(bounce.normalized().dot(Vector2.LEFT) > 0.95, "straight back left, not up and away (%s)" % bounce)

# Running in diagonally bounces back diagonally: both x and y turned round.
func test_a_diagonal_run_in_bounces_back_diagonally() -> void:
	var room: Room = await boot_bumper_room()
	stand_on(room, BUMPER + Vector2i(-2, -2))
	player().knockback = Vector2.ZERO
	await physics_frames(2)
	Input.action_press("down")
	var bounce: Vector2 = await walk_until_bounced("right")
	Input.action_release("down")
	expect(bounce != Vector2.ZERO, "it bounces")
	expect(bounce.x < 0.0 && bounce.y < 0.0, "back up and to the left (%s)" % bounce)
	expect(bounce.normalized().dot(Vector2(-1, -1).normalized()) > 0.9, "the way they came")

# A bounce can send the player into a pit behind them, unlike an enemy's hit.
func test_a_bumper_can_bounce_the_player_into_a_pit() -> void:
	var design := RoomDesign.new()
	design.set_cell(BUMPER, RoomDesign.Cell.BUMPER)
	design.set_cell(BUMPER + Vector2i(-3, 0), RoomDesign.Cell.PIT)
	design.set_cell(BUMPER + Vector2i(-4, 0), RoomDesign.Cell.PIT)
	var room: Room = await boot_design(design)
	stand_on(room, BUMPER + Vector2i(-2, 0))
	player().knockback = Vector2.ZERO
	await physics_frames(2)
	var bounce: Vector2 = await walk_until_bounced("right")
	expect(bounce != Vector2.ZERO, "it bounces")
	var fell := false
	for i in 60:
		await tree.physics_frame
		if !player().visible: # Down the pit
			fell = true
			break
	expect(fell, "back into the pit behind them")

# Pressing on into the bumper bounces again each time the player comes back to it, but
# staying against it doesn't bounce every frame.
func test_one_touch_is_one_bounce() -> void:
	var room: Room = await boot_bumper_room()
	stand_on(room, BUMPER + Vector2i(-2, 0))
	await physics_frames(2)
	Input.action_press("right")
	var bounces := 0
	var was_bounced := false
	for i in 150:
		await tree.physics_frame
		var bounced: bool = player().knockback.length() > autoload("Tuning").bumper_knockback * 0.9
		if bounced && !was_bounced:
			bounces += 1
		was_bounced = bounced
	Input.action_release("right")
	expect(bounces >= 2, "walking on into it bounces again and again (%d)" % bounces)
	expect(bounces <= 6, "but once per touch, not every frame (%d)" % bounces)

func test_rolling_into_a_bumper_still_bounces() -> void:
	var room: Room = await boot_bumper_room()
	stand_on(room, BUMPER + Vector2i(-2, 0))
	await physics_frames(2)
	player().direction = Direction.RIGHT
	Input.action_press("roll")
	await physics_frames(2)
	Input.action_release("roll")
	var bounce := Vector2.ZERO
	for i in 40:
		await tree.physics_frame
		if player().knockback.length() > BOUNCED:
			bounce = player().knockback
			break
	expect(bounce.x < -BOUNCED, "a roll into it bounces back left (%s)" % bounce)
	var feet := room.to_local(player().global_position + Player.FEET)
	expect(feet.x < RoomDesign.cell_centre(BUMPER).x, "and doesn't go through it")

func test_bumpers_bounce_walking_enemies() -> void:
	var design := RoomDesign.new()
	design.set_cell(BUMPER, RoomDesign.Cell.BUMPER)
	design.set_object(BUMPER + Vector2i(-2, 0), "goblin")
	design.set_radius(BUMPER + Vector2i(-2, 0), 0.0)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 0))
	var goblin := the_goblin(room)
	autoload("Tuning").set_value("freeze_enemies", true) # Its AI stays out of it
	goblin.process_mode = Node.PROCESS_MODE_INHERIT
	goblin.set_physics_process(false)
	await physics_frames(2)
	goblin.move_and_collide(Vector2(Room.CELL_SIZE * 2, 0)) # Walked up against the bumper
	await physics_frames(2)
	expect(goblin.knockback.x < -50.0, "the goblin is knocked back left (%s)" % goblin.knockback)
	expect_near(goblin.knockback.length(), autoload("Tuning").bumper_enemy_knockback, 10.0,
		"at the enemies' bumper knockback")

func test_bumpers_block_paths_and_projectiles() -> void:
	var room: Room = await boot_bumper_room()
	stand_on(room, Vector2i(0, 0))
	await physics_frames(2)
	var centre := RoomDesign.cell_centre(BUMPER)
	expect(!room.nav().is_open(centre), "enemies' pathfinding finds the bumper's cell blocked")
	expect(room.nav().is_open(RoomDesign.cell_centre(BUMPER + Vector2i(1, 0))), "but not its neighbours")
	expect_equal(layer(room).bumper_cells(), [RoomDesign.tile_cell(BUMPER)] as Array[Vector2i],
		"the layer knows where its bumper is")
	# An arrow flying at it breaks on it, as on a rock.
	var arrow: Projectile = (load(SpecialTiles.TRAP_ARROW) as PackedScene).instantiate()
	arrow.direction = Direction.RIGHT
	arrow.position = centre + Vector2(-Room.CELL_SIZE * 3, 0)
	room.add_child(arrow)
	await wait_real(1.0)
	expect(!is_instance_valid(arrow) || arrow.is_queued_for_deletion()
		|| room.to_local(arrow.global_position).x < centre.x, "the arrow stops at the bumper")
