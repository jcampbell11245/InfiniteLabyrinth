extends "res://tools/tests/test_case.gd"

# Special floor tiles (SpecialTiles): each test builds a room from a RoomDesign, as the room
# creator's play-test does, puts the player on a tile and checks what the tile does.

const SPAWN := Vector2i(0, 6) # Where the play-test puts the player in an empty design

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

func test_export_lists_special_tiles() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.SPIKES)
	design.set_cell(Vector2i(1, 0), RoomDesign.Cell.WIRES)
	design.set_cell(Vector2i(2, 0), RoomDesign.Cell.TELEPORT_2)
	var grid_row := design.to_text().split("grid:\n")[1].split("\n")[0]
	expect(grid_row.begins_with("^E2"), "first row starts with spikes, wires, teleporter 2: " + grid_row)
	expect(design.clear_problem().contains("teleporter"), "a lone teleporter is warned about")
	design.set_cell(Vector2i(5, 5), RoomDesign.Cell.TELEPORT_2)
	expect(!design.clear_problem().contains("teleporter"), "a pair isn't")

func test_special_tiles_keep_enemy_paths() -> void:
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "goblin")
	design.set_roam_mode(Vector2i(6, 6), "path")
	design.set_cell(Vector2i(8, 6), RoomDesign.Cell.SLICK)
	expect(design.add_path_point(Vector2i(6, 6), Vector2i(8, 6)), "a path can cross a special tile")
	design.set_cell(Vector2i(8, 6), RoomDesign.Cell.PIT)
	expect(design.path_points(Vector2i(6, 6)).is_empty(), "but not a pit")

func test_spikes_pop_up_when_stepped_on() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.SPIKES)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(3, 6))
	var tuning := autoload("Tuning")
	var before := player().level_countdown.time_left
	stand_on(room, Vector2i(3, 6))
	await physics_frames(3)
	expect_equal(layer(room).tile_state(cell).phase, SpecialTiles.Phase.WARNING, "stepping on shows the tips")
	expect_near(before - player().level_countdown.time_left, 0.0, 0.3, "flat spikes don't hurt")
	expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, SpecialTiles.Frame.SPIKES_TIPS, "tips drawn")
	await wait_real(tuning.spike_warning_time + 0.2)
	expect_equal(layer(room).tile_state(cell).phase, SpecialTiles.Phase.LIVE, "then they stab up")
	expect(before - player().level_countdown.time_left
		>= maxf(tuning.spike_damage * tuning.seconds_per_damage, 1.0) * 0.8, "and hurt whoever's on them")
	stand_on(room, Vector2i(6, 6))
	await wait_real(tuning.spike_up_time * 0.5)
	expect_equal(layer(room).tile_state(cell).phase, SpecialTiles.Phase.LIVE, "they stay up a while after")
	await wait_real(tuning.spike_up_time * 0.5 + 0.2)
	expect_equal(layer(room).tile_state(cell).phase, SpecialTiles.Phase.RESTING, "then go back down")
	expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, SpecialTiles.Frame.SPIKES, "drawn flat")

func test_new_frames_animate() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.WIRES)
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.CRACKED)
	var room: Room = await boot_design(design)
	var wires := RoomDesign.tile_cell(Vector2i(3, 6))
	var cracked := RoomDesign.tile_cell(Vector2i(5, 6))
	layer(room)._set_phase(wires, SpecialTiles.Phase.WARNING, 10.0)
	var seen := {}
	for i in 40:
		await tree.physics_frame
		seen[layer(room).get_cell_atlas_coords(0, wires).x] = true
	expect(seen.size() >= 3, "sparking wires run through their frames (%s)" % [seen.keys()])
	for frame: int in seen:
		expect(frame in SpecialTiles.ANIMATIONS[SpecialTiles.Frame.WIRES_SPARK], "only sparking frames")
	var tuning := autoload("Tuning")
	stand_on(room, Vector2i(5, 6))
	await physics_frames(3)
	expect_equal(layer(room).get_cell_atlas_coords(0, cracked).x, SpecialTiles.Frame.CRACKING, "starts cracking")
	await wait_real(tuning.crack_time * 0.75)
	expect_equal(layer(room).get_cell_atlas_coords(0, cracked).x, SpecialTiles.Frame.CRACKING_2, "cracks deeper")

# The hand-drawn loops on slow and fast tiles change the drawn frame, not what the tile
# is: it still slows or speeds up whoever's on it.
func test_speed_tiles_animate_and_keep_their_kind() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.SLOW)
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.FAST)
	var room: Room = await boot_design(design)
	var kinds := {Vector2i(3, 6): SpecialTiles.Frame.SLOW, Vector2i(5, 6): SpecialTiles.Frame.FAST}
	for index: Vector2i in kinds:
		var cell := RoomDesign.tile_cell(index)
		var seen := {}
		for i in 30:
			await tree.physics_frame
			seen[layer(room).get_cell_atlas_coords(0, cell).x] = true
		var kind: int = kinds[index]
		expect(seen.size() >= 2, "frame %d animates (%s)" % [kind, seen.keys()])
		for frame: int in seen:
			expect(frame in SpecialTiles.ANIMATIONS[kind], "only its own frames")
		expect_equal(layer(room).painted(cell), kind, "and still counts as what it was painted")

func test_teleporter_sends_to_its_partner() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 3), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(9, 9), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(9, 3), RoomDesign.Cell.TELEPORT_3) # Unpaired: does nothing
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(3, 3))
	await physics_frames(5)
	expect_equal(feet_index(room), Vector2i(9, 9), "arrived on the partner square")
	stand_on(room, Vector2i(9, 3))
	await physics_frames(5)
	expect_equal(feet_index(room), Vector2i(9, 3), "an unpaired teleporter stays put")

func test_cracked_floor_gives_way_then_mends() -> void:
	var tuning := autoload("Tuning")
	tuning.crack_time = 0.1
	tuning.crack_respawn_time = 0.4
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.CRACKED)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(3, 6))
	tuning.god_mode = true # The fall would take time off
	stand_on(room, Vector2i(3, 6))
	await wait_real(0.25)
	expect(layer(room).is_hole(cell), "a hole after being stood on")
	expect(!room.is_safe_ground(cell), "not somewhere to respawn")
	await wait_real(1.6) # Past the fall and the hole's time
	expect(!layer(room).is_hole(cell), "mended")

# One hole and one tile that's only started to crack, left behind by a player who goes away
# for `away` seconds. Both timers are far too long to run out by themselves.
func check_cracked_floor_resets(away: float) -> void:
	var tuning := autoload("Tuning")
	tuning.crack_time = 60.0
	tuning.crack_respawn_time = 60.0
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.CRACKED)
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.CRACKED)
	var room: Room = await boot_design(design)
	var hole := RoomDesign.tile_cell(Vector2i(3, 6))
	var cracking := RoomDesign.tile_cell(Vector2i(5, 6))
	layer(room)._open_hole(hole)
	stand_on(room, Vector2i(5, 6))
	await physics_frames(3)
	stand_on(room, SPAWN)
	await physics_frames(3)
	expect(layer(room).is_hole(hole), "a hole before leaving")
	expect(!layer(room).can_land_on(cracking), "and a tile cracking")

	var game := autoload("Game")
	var elsewhere := room.room_id + 1
	game.overworld._place_room(RoomDesign.new().build_room(), elsewhere, WorldGenerator.MIDDLE_ROW, 1)
	await physics_frames(3)
	player().current_room = elsewhere
	game.room_entered.emit(elsewhere)
	await wait_real(away)
	player().current_room = room.room_id
	game.room_entered.emit(room.room_id)
	await physics_frames(3)
	for cell: Vector2i in [hole, cracking]:
		expect(layer(room).can_land_on(cell), "%s is whole on coming back" % cell)
		expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, SpecialTiles.Frame.CRACKED, "and looks it")
	expect(layer(room)._holes[hole].disabled, "the hole's pit is gone")

func test_cracked_floor_resets_when_the_player_leaves() -> void:
	await check_cracked_floor_resets(1.0) # Long enough to fade out

func test_cracked_floor_resets_for_a_player_who_turns_straight_back() -> void:
	await check_cracked_floor_resets(0.1)

func test_paste_takes_three_rolls_to_escape() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PASTE)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	stand_on(room, Vector2i(8, 6)) # Yanked well out of reach
	await physics_frames(3)
	expect(feet_index(room).x <= 5, "pulled back to the paste, at %s" % feet_index(room))
	var rolls: int = autoload("Tuning").paste_rolls_to_escape
	for roll in rolls:
		player().rolling.start(0.2) # As a roll does
		await physics_frames(2)
		player().rolling.stop()
		await physics_frames(2)
		stand_on(room, Vector2i(8, 6))
		await physics_frames(3)
		if roll < rolls - 1:
			expect(feet_index(room).x <= 5, "still held after roll %d" % (roll + 1))
	expect_equal(feet_index(room), Vector2i(8, 6), "free after %d rolls" % rolls)

func test_paste_never_wears_off() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PASTE)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(4, 6))
	stand_on(room, Vector2i(4, 6))
	await wait_real(3.0)
	expect(layer(room).get_cell_source_id(0, cell) != -1, "still there")
	expect(SpecialTiles.is_stuck_in(room, player()), "still holding the player")

func test_pressure_plate_rises_when_left() -> void:
	autoload("Tuning").plate_twinkle_delay = 5.0 # Stays clicked down, not live, while we look
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PLATE)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(4, 6))
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, SpecialTiles.Frame.PLATE_DOWN, "pressed while stood on")
	stand_on(room, Vector2i(8, 6))
	await physics_frames(2)
	expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, SpecialTiles.Frame.PLATE, "raised as soon as it's left")

# A plate twinkles a parry window before it goes live, as an enemy does before it strikes.
func test_plate_twinkles_a_parry_window_before_going_live() -> void:
	var tuning := autoload("Tuning")
	tuning.plate_twinkle_delay = 0.4
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PLATE)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(4, 6))
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	expect(!layer(room)._tiles[cell].get("twinkled", false), "no twinkle as it clicks down")
	await wait_real(0.4 + 0.05)
	expect_equal(layer(room)._tiles[cell].phase, SpecialTiles.Phase.WARNING, "not live yet")
	expect(layer(room)._tiles[cell].get("twinkled", false), "but twinkled a parry window ahead")

# Standing on a plate, a swing in that window breaks it before it can shock: no damage.
func test_countering_the_plate_underfoot_breaks_it_without_damage() -> void:
	var tuning := autoload("Tuning")
	tuning.plate_twinkle_delay = 0.3
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PLATE)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(4, 6))
	player().direction = Direction.RIGHT
	stand_on(room, Vector2i(4, 6))
	# Near the plate's front edge, so the swing's 6 px reach lands past it: only the reach
	# into the player's own cell (SWORD_REACH 0) can break it.
	player().global_position.x += 8.0
	var before := player().level_countdown.time_left
	var started := Time.get_ticks_msec()
	await wait_real(0.3 + 0.05) # Into the window
	Input.action_press("melee_attack")
	await physics_frames(4)
	Input.action_release("melee_attack")
	await wait_real(tuning.parry_window + tuning.plate_live_time)
	expect_equal(layer(room)._tiles[cell].phase, SpecialTiles.Phase.BROKEN, "broken by the counter")
	# The countdown is health and ticks away by itself, so only a drop beyond that is a shock.
	var lost := before - player().level_countdown.time_left - (Time.get_ticks_msec() - started) / 1000.0
	var shock := maxf(tuning.shock_damage * tuning.seconds_per_damage, 1.0)
	expect(lost < shock * 0.5, "and never shocked (lost %.2f s)" % lost)

# Held in paste, an enemy walks as usual until its next step would take it past the paste's
# reach; then it goes nowhere, though it's still walking (straining on the spot).
func test_enemies_strain_at_the_edge_of_paste() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.PASTE)
	design.set_object(Vector2i(4, 6), "goblin")
	design.set_facing(Vector2i(4, 6), Direction.LEFT)
	design.set_radius(Vector2i(4, 6), 0.0)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(12, 0))
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	var step := Vector2(1, 0)
	var free_step := goblin.ground_motion(step, 1.0 / 60.0)
	goblin.global_position += room.to_global(RoomDesign.cell_centre(Vector2i(6, 6))) - goblin.feet_position()
	await physics_frames(3)
	expect(SpecialTiles.is_stuck_in(room, goblin), "caught")
	expect_equal(goblin.ground_motion(step, 1.0 / 60.0), free_step, "walks at its usual speed inside")
	var bounds: Rect2 = SpecialTiles.paste_bounds_in(room, goblin)
	goblin.global_position.x += bounds.end.x - goblin.feet_position().x - 0.5 # Right at the edge
	expect_equal(goblin.ground_motion(step, 1.0 / 60.0), Vector2.ZERO, "goes nowhere past the edge")
	expect(goblin.walked_this_frame(), "but is still walking, straining against it")

# However the pull back goes, one snap is heard for it.
func test_one_snap_per_pull_back() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PASTE)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	var record: Dictionary = layer(room)._bodies[player().get_instance_id()]
	player().global_position.x += 20.0 # Out at the edge of its reach
	for i in 60: # Standing still, pulled back to the middle
		await tree.physics_frame
	expect_equal(record.snaps, 1, "one snap for the pull back")

func test_swinging_into_live_wires_breaks_them() -> void:
	var tuning := autoload("Tuning")
	tuning.wire_idle_time = 100.0 # Only goes live when told to
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.WIRES)
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(4, 6))
	stand_on(room, Vector2i(3, 6))
	player().direction = Direction.RIGHT
	layer(room)._go_live(cell)
	Input.action_press("melee_attack")
	await physics_frames(4)
	Input.action_release("melee_attack")
	await physics_frames(2)
	expect_equal(layer(room)._tiles[cell].phase, SpecialTiles.Phase.BROKEN, "broken by the swing")
	expect(!layer(room).avoided_cells().has(cell), "enemies no longer avoid it")

# Enemies walk round a trap when the way round is short, but cut across a long wall of them
# (Tuning.trap_avoid_weight) rather than go far out of their way.
func test_enemies_walk_round_small_traps_but_cut_across_long_ones() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 3), RoomDesign.Cell.SPIKES) # One trap in the way, top half
	for y in range(6, 13): # A wall of spikes from the middle to the bottom edge
		design.set_cell(Vector2i(6, y), RoomDesign.Cell.SPIKES)
	var room: Room = await boot_design(design)
	await tree.physics_frame
	var nav := room.nav()
	var spikes := RoomDesign.cell_centre(Vector2i(6, 3))
	expect(nav.is_avoided(spikes) && !nav.is_open(spikes), "spikes are avoided")
	var top_left := RoomDesign.cell_centre(Vector2i(3, 3))
	var top_right := RoomDesign.cell_centre(Vector2i(9, 3))
	expect(!nav.is_clear_line(top_left, top_right), "no walking straight across one")
	var round_one := nav.next_waypoint(top_left, top_right)
	expect(absf(round_one.y - top_left.y) >= Room.CELL_SIZE / 2.0, "steps round the one trap, to %s" % round_one)
	var bottom_left := RoomDesign.cell_centre(Vector2i(4, 11))
	var bottom_right := RoomDesign.cell_centre(Vector2i(8, 11))
	var across := nav.next_waypoint(bottom_left, bottom_right)
	expect(absf(across.y - bottom_left.y) < Room.CELL_SIZE * 2, "cuts across the long wall, to %s" % across)

# Walks the player right along row 6, `rise` pixels of feet above the teleporter on (6, 6),
# and says whether they came out of the one on (10, 2).
func walk_past_teleporter(rise: float) -> bool:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(10, 2), RoomDesign.Cell.TELEPORT_1)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(3, 6))
	player().global_position.y -= Room.CELL_SIZE / 2.0 + rise
	await physics_frames(2)
	Input.action_press("right")
	var arrived := false
	for i in 90:
		await tree.physics_frame
		if feet_index(room) == Vector2i(10, 2):
			arrived = true
			break
	Input.action_release("right")
	return arrived

func test_teleporter_takes_feet_just_over_its_edge() -> void:
	expect(await walk_past_teleporter(-1.0), "feet a pixel onto its top row go through")

func test_teleporter_leaves_feet_walking_past_its_edge() -> void:
	expect(!await walk_past_teleporter(2.0), "feet two pixels above it walk on by")

# Feet are wider than they're deep, so a teleporter reaches a little further to its sides.
func test_teleporter_reaches_further_sideways_than_up_and_down() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(10, 2), RoomDesign.Cell.TELEPORT_1)
	var room: Room = await boot_design(design)
	var tiles := layer(room)
	var centre := room.to_global(RoomDesign.cell_centre(Vector2i(6, 6)))
	var half := Room.CELL_SIZE / 2.0
	var cell := RoomDesign.tile_cell(Vector2i(6, 6))
	expect_equal(tiles.teleporter_at(centre + Vector2(half + 1, 0)), cell, "a pixel past its side still counts")
	expect_equal(tiles.teleporter_at(centre + Vector2(half + 4, 0)), null, "four pixels past its side doesn't")
	expect_equal(tiles.teleporter_at(centre + Vector2(0, -half - 1)), null, "a pixel above it doesn't")
	expect_equal(tiles.teleporter_at(centre + Vector2(0, half + 1)), null, "nor a pixel below it")

func test_projectiles_go_through_teleporters() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_2)
	design.set_cell(Vector2i(6, 1), RoomDesign.Cell.TELEPORT_2)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 12)) # Out of the way
	var arrow: Projectile = (load("res://src/projectiles/Arrow.tscn") as PackedScene).instantiate()
	room.add_child(arrow)
	arrow.global_position = room.to_global(RoomDesign.cell_centre(Vector2i(3, 6))) - SpecialTiles.PROJECTILE_DROP
	arrow.direction = Direction.RIGHT
	arrow.speed = 120.0
	var went := false
	for i in 90:
		await tree.physics_frame
		if !is_instance_valid(arrow):
			break
		var under := room.to_local(arrow.global_position + SpecialTiles.PROJECTILE_DROP)
		if RoomDesign.floor_index(Vector2i((under / Room.CELL_SIZE).floor())).y == 1:
			went = true
			expect_equal(arrow.direction, Direction.RIGHT, "still flying the same way")
			break
	expect(went, "the arrow came out of the other teleporter")
	if is_instance_valid(arrow):
		arrow.queue_free()

func test_destination_glows_when_near() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_3)
	design.set_cell(Vector2i(10, 10), RoomDesign.Cell.TELEPORT_3)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(1, 1))
	await physics_frames(2)
	expect(layer(room).glowing_teleporter() == null, "no glow from far away")
	stand_on(room, Vector2i(5, 6)) # Next to it
	await physics_frames(2)
	expect_equal(layer(room).glowing_teleporter(), RoomDesign.tile_cell(Vector2i(10, 10)), "its partner glows")

func test_parryable_traps_twinkle_as_they_go_live() -> void:
	autoload("Tuning").wire_idle_time = 100.0
	var design := RoomDesign.new()
	design.set_cell(Vector2i(8, 8), RoomDesign.Cell.WIRES)
	var room: Room = await boot_design(design)
	var tiles := layer(room)
	var before := tiles.get_child_count()
	tiles._go_live(RoomDesign.tile_cell(Vector2i(8, 8)))
	expect(tiles.get_child_count() > before, "a twinkle appears on the wires")

func test_enemies_keep_sliding_on_ice() -> void:
	var design := RoomDesign.new()
	for x in range(2, 12):
		for y in range(4, 9):
			design.set_cell(Vector2i(x, y), RoomDesign.Cell.SLICK)
	design.set_object(Vector2i(4, 6), "goblin")
	design.set_facing(Vector2i(4, 6), Direction.LEFT) # Away from the player, so it stands still
	design.set_radius(Vector2i(4, 6), 0.0)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(12, 0)) # Behind it and far off: any movement is the slide
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	goblin.global_position.x += Room.CELL_SIZE * 2 # Off its own floor cell, onto the ice
	await physics_frames(2)
	var start := goblin.global_position
	goblin.slide = Vector2(goblin.speed, 0)
	await physics_frames(20)
	expect(goblin.global_position.x - start.x > 6.0, "still sliding after it stopped walking (moved %.1f px)"
		% (goblin.global_position.x - start.x))
	await wait_real(2.0)
	expect_equal(goblin.slide, Vector2.ZERO, "comes to a stop in the end")

# An arrow flies at chest height: shot sideways from the row below a teleporter, it's drawn
# right across the square though the floor under it isn't, and should still go through.
func test_arrow_drawn_across_a_teleporter_goes_through() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(1, 11), RoomDesign.Cell.TELEPORT_1)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(3, 7)) # The row below
	player().global_position.y -= 6.0 # Arrow drawn about the square's middle
	player().direction = Direction.RIGHT
	await physics_frames(3)
	Input.action_press("ranged_attack")
	await physics_frames(2)
	Input.action_release("ranged_attack")
	var went := false
	for i in 60:
		await tree.physics_frame
		for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
			var under := room.to_local((node as Node2D).global_position + SpecialTiles.PROJECTILE_DROP)
			if RoomDesign.floor_index(Vector2i((under / Room.CELL_SIZE).floor())) == Vector2i(1, 11):
				went = true
		if went:
			break
	expect(went, "the arrow came out of the partner teleporter")

func test_paste_bar_counts_down_the_rolls() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(4, 6), RoomDesign.Cell.PASTE)
	var room: Room = await boot_design(design)
	expect_equal(SpecialTiles.paste_left_in(room, player()), 0.0, "no bar before it's caught")
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	expect_near(SpecialTiles.paste_left_in(room, player()), 1.0, 0.001, "full when caught")
	var rolls: int = autoload("Tuning").paste_rolls_to_escape
	player().rolling.start(0.2)
	await physics_frames(2)
	player().rolling.stop()
	await physics_frames(2)
	expect_near(SpecialTiles.paste_left_in(room, player()), float(rolls - 1) / rolls, 0.001, "down a roll's worth")

func test_speed_tile_speeds_up_and_shows_its_status() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.FAST)
	design.set_cell(Vector2i(8, 6), RoomDesign.Cell.SLOW)
	var room: Room = await boot_design(design)
	var tuning := autoload("Tuning")
	stand_on(room, Vector2i(5, 6))
	await physics_frames(3)
	expect_near(player()._ground_factor, tuning.fast_tile_multiplier, 0.001, "faster on a speed tile")
	stand_on(room, Vector2i(8, 6))
	await physics_frames(3)
	expect_near(player()._ground_factor, tuning.slow_tile_multiplier, 0.001, "slower on a slow tile")
	stand_on(room, Vector2i(2, 2))
	await physics_frames(3)
	expect_near(player()._ground_factor, 1.0, 0.001, "normal off them")

# Feet sit a little below the player's collision box, so walking along a wall under a speed
# or slow tile puts them inside the wall's square; the tile they're over the edge of counts.
func test_speed_tiles_reach_feet_pressed_against_a_wall() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.SLOW)
	design.set_cell(Vector2i(5, 7), RoomDesign.Cell.INNER_WALL)
	design.set_cell(Vector2i(8, 6), RoomDesign.Cell.FAST)
	design.set_cell(Vector2i(8, 7), RoomDesign.Cell.INNER_WALL)
	var room: Room = await boot_design(design)
	var tuning := autoload("Tuning")
	stand_on(room, Vector2i(5, 6))
	player().move_and_collide(Vector2(0, Room.CELL_SIZE)) # Down against the wall below
	await physics_frames(3)
	expect_near(player()._ground_factor, tuning.slow_tile_multiplier, 0.001, "slower along a slow tile's bottom edge")
	stand_on(room, Vector2i(8, 6))
	player().move_and_collide(Vector2(0, Room.CELL_SIZE))
	await physics_frames(3)
	expect_near(player()._ground_factor, tuning.fast_tile_multiplier, 0.001, "faster along a speed tile's bottom edge")

# Rolls in place (facing right, no direction held) using the real roll input.
func roll_right() -> void:
	player().direction = Direction.RIGHT
	Input.action_press("roll")
	await physics_frames(2)
	Input.action_release("roll")
	await wait_real(Tuning.roll_duration + 0.3)

func test_rolling_over_spikes_in_one_roll_takes_no_hit() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.SPIKES)
	design.set_cell(Vector2i(10, 6), RoomDesign.Cell.SPIKES)
	design.set_cell(Vector2i(11, 6), RoomDesign.Cell.SPIKES)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(4, 6))
	await physics_frames(3)
	var before := player().level_countdown.time_left
	await roll_right()
	expect(feet_index(room).x >= 6, "the roll cleared the spikes (feet at %s)" % feet_index(room))
	expect_near(player().level_countdown.time_left, before, 0.6, "no time taken rolling over them")
	expect_equal(layer(room).tile_state(RoomDesign.tile_cell(Vector2i(5, 6))).phase, SpecialTiles.Phase.RESTING,
		"or setting them off")
	# A roll that ends on spikes sets them off, and they stab whoever stays.
	stand_on(room, Vector2i(9, 6))
	await wait_real(0.6) # Roll cooldown
	before = player().level_countdown.time_left
	await roll_right()
	expect(feet_index(room).x in [10, 11], "the roll ended on the spikes (feet at %s)" % feet_index(room))
	await wait_real(Tuning.spike_warning_time + 0.2)
	expect(before - player().level_countdown.time_left > 1.0, "hurt for landing on them")

func test_teleporters_squish_the_way_they_are_entered() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(10, 2), RoomDesign.Cell.TELEPORT_1)
	var room: Room = await boot_design(design)
	var tiles := layer(room)
	var entry := RoomDesign.tile_cell(Vector2i(6, 6))
	var exit := RoomDesign.tile_cell(Vector2i(10, 2))
	stand_on(room, Vector2i(6, 6))
	player().global_position.x -= 10.0 # Feet coming in from the left
	await physics_frames(6) # Into the squash
	expect(tiles._squishes.has(entry) && tiles._squishes.has(exit), "both squares squish")
	if tiles._squishes.has(entry):
		var squashed: Vector2 = (tiles._squishes[entry] as Sprite2D).scale
		expect(squashed.x < 1.0 && squashed.y > 1.0, "the entered square squashes left to right: %s" % squashed)
	if tiles._squishes.has(exit):
		var stretched: Vector2 = (tiles._squishes[exit] as Sprite2D).scale
		expect(stretched.x > 1.0, "the far square stretches out the same way: %s" % stretched)
	expect(tiles.teleport_destination(exit) == entry, "still pairs up while squished")
	await wait_real(SpecialTiles.SQUISH_IN_TIME + SpecialTiles.SQUISH_HOLD + SpecialTiles.SQUISH_TIME + 0.3)
	expect(tiles._squishes.is_empty(), "sprung back")
	expect(tiles.get_cell_source_id(0, entry) != -1 && tiles.get_cell_source_id(0, exit) != -1, "drawn again")

# An enemy held at the edge of paste runs on the spot for a while, then is hauled back to
# the middle with one snap, and can walk out again once it's there.
func test_enemies_are_hauled_back_after_straining_at_the_edge() -> void:
	var tuning := autoload("Tuning")
	tuning.paste_enemy_strain_time = 0.5
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.PASTE)
	design.set_object(Vector2i(3, 6), "goblin")
	var room: Room = await boot_design(design)
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	tuning.set_value("freeze_enemies", true) # Its AI stays out of it; the test walks it
	var centre := room.to_global(RoomDesign.cell_centre(Vector2i(6, 6)))
	goblin.process_mode = Node.PROCESS_MODE_INHERIT # Back in the physics world, AI aside
	goblin.set_physics_process(false)
	goblin.global_position += centre - goblin.feet_position()
	await physics_frames(3)
	expect(SpecialTiles.is_stuck_in(room, goblin), "caught")
	var bounds: Rect2 = SpecialTiles.paste_bounds_in(room, goblin)
	goblin.global_position.x += bounds.end.x - goblin.feet_position().x - 0.5 # At the edge
	for i in 15: # Straining: trying to walk on, going nowhere
		goblin.move_and_collide(goblin.ground_motion(Vector2(1, 0), 1.0 / 60.0))
		await tree.physics_frame
	expect(goblin.feet_position().x > centre.x + 20.0, "still at the edge while straining")
	expect(!SpecialTiles.is_hauled_in(room, goblin), "not hauled yet")
	var hauled := false
	for i in 150: # Hauled back slowly (Tuning.paste_enemy_pull), until the haul ends
		goblin.move_and_collide(goblin.ground_motion(Vector2(1, 0), 1.0 / 60.0))
		await tree.physics_frame
		if SpecialTiles.is_hauled_in(room, goblin):
			hauled = true
		elif hauled:
			break
	expect(hauled, "it was hauled")
	expect(absf(goblin.feet_position().x - centre.x) <= 3.0, "hauled back to the middle")
	var record: Dictionary = layer(room)._bodies[goblin.get_instance_id()]
	expect_equal(record.snaps, 1, "one snap for it")
	await physics_frames(2)
	expect(goblin.ground_motion(Vector2(1, 0), 1.0 / 60.0) != Vector2.ZERO, "free to walk out again")

# The third time a held enemy reaches the paste's edge, it tears free; its bar counts
# those trips down.
func test_enemies_escape_paste_on_the_third_trip_to_the_edge() -> void:
	var tuning := autoload("Tuning")
	tuning.paste_enemy_strain_time = 0.1
	tuning.paste_enemy_pull = 300.0 # Quick hauls, to keep the test short
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 6), RoomDesign.Cell.PASTE)
	design.set_object(Vector2i(3, 6), "goblin")
	var room: Room = await boot_design(design)
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	tuning.set_value("freeze_enemies", true) # Its AI stays out of it; the test walks it
	goblin.process_mode = Node.PROCESS_MODE_INHERIT
	goblin.set_physics_process(false)
	goblin.global_position += room.to_global(RoomDesign.cell_centre(Vector2i(6, 6))) - goblin.feet_position()
	await physics_frames(3)
	expect(SpecialTiles.is_stuck_in(room, goblin), "caught")
	expect_near(SpecialTiles.paste_left_in(room, goblin), 1.0, 0.001, "full bar when caught")
	var escapes: int = tuning.paste_enemy_escape_edges
	var saw_two_thirds := false
	for i in 400: # Walking right the whole time: out to the edge, hauled back, out again...
		goblin.move_and_collide(goblin.ground_motion(Vector2(1, 0), 1.0 / 60.0))
		await tree.physics_frame
		if absf(SpecialTiles.paste_left_in(room, goblin) - float(escapes - 1) / escapes) < 0.001:
			saw_two_thirds = true
		if !SpecialTiles.is_stuck_in(room, goblin):
			break
	expect(saw_two_thirds, "the bar went down a trip's worth")
	expect(!SpecialTiles.is_stuck_in(room, goblin), "torn free")
	var record: Dictionary = layer(room)._bodies[goblin.get_instance_id()]
	expect_equal(record.edges, escapes, "on trip %d to the edge" % escapes)

# Each conveyor carries the player, standing still on it, its own way at Tuning.conveyor_speed.
func test_conveyors_carry_the_player_their_way() -> void:
	var design := RoomDesign.new()
	var belts := {
		Vector2i(3, 3): [RoomDesign.Cell.CONVEYOR_UP, Vector2.UP],
		Vector2i(9, 3): [RoomDesign.Cell.CONVEYOR_DOWN, Vector2.DOWN],
		Vector2i(3, 9): [RoomDesign.Cell.CONVEYOR_LEFT, Vector2.LEFT],
		Vector2i(9, 9): [RoomDesign.Cell.CONVEYOR_RIGHT, Vector2.RIGHT],
	}
	for index: Vector2i in belts:
		design.set_cell(index, belts[index][0])
	var room: Room = await boot_design(design)
	var tuning := autoload("Tuning")
	for index: Vector2i in belts:
		stand_on(room, index)
		await physics_frames(1)
		var start := player().global_position
		await physics_frames(8) # Well under half a cell at the default speed, so still on the belt
		var moved := player().global_position - start
		var way: Vector2 = belts[index][1]
		expect_near(moved.dot(way), tuning.conveyor_speed * 8.0 / 60.0, 1.0,
			"belt at %s carries the player its way (moved %s)" % [index, moved])
		expect_near(absf(moved.dot(way.orthogonal())), 0.0, 0.01, "and not sideways")

# A belt that turns beside an inner wall carries the player round the turn: their feet reach
# the turning square while their collision box still hangs over the wall's corner, and the
# belt slides them off it instead of pinning them there.
func test_conveyors_carry_the_player_round_turns_beside_walls() -> void:
	var design := RoomDesign.new()
	for x in range(2, 6):
		design.set_cell(Vector2i(x, 2), RoomDesign.Cell.CONVEYOR_RIGHT)
	for y in range(2, 9):
		design.set_cell(Vector2i(6, y), RoomDesign.Cell.CONVEYOR_DOWN)
		if y > 2:
			design.set_cell(Vector2i(5, y), RoomDesign.Cell.INNER_WALL) # Corner at (5, 3)
			design.set_cell(Vector2i(7, y), RoomDesign.Cell.INNER_WALL)
	design.set_cell(Vector2i(7, 2), RoomDesign.Cell.INNER_WALL)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(3, 2))
	await physics_frames(1)
	var diagonal_frames := 0
	var last := player().global_position
	for i in 360: # Six seconds: 3 cells right and 6 down take about four
		await tree.physics_frame
		var moved := player().global_position - last
		last = player().global_position
		if absf(moved.x) > 0.05 && absf(moved.y) > 0.05:
			diagonal_frames += 1
	# One clean right angle: across the turning square, then down, never both at once.
	expect_equal(diagonal_frames, 0, "frames moving diagonally round the turn")
	var feet := feet_index(room)
	expect(feet.x == 6 && feet.y >= 7, "carried round the turn and down (feet on %s)" % feet)
	# Slid all the way to the belt's middle in one go, not just clear of the corner.
	var middle := room.to_global(RoomDesign.cell_centre(Vector2i(6, 0))).x
	expect_near(player().global_position.x + Player.FEET.x, middle, 1.0, "on the belt's middle line")

# Pressed against the room's bottom wall, the player's feet sit a little past the last floor
# row; a belt along that wall still carries them, and doesn't drop them down a pit that isn't there.
func test_conveyors_carry_the_player_pressed_against_the_wall() -> void:
	var design := RoomDesign.new()
	var last := RoomDesign.SIZE - 1
	for x in range(2, RoomDesign.SIZE):
		design.set_cell(Vector2i(x, last), RoomDesign.Cell.CONVEYOR_LEFT)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(10, last))
	Input.action_press(&"down")
	await physics_frames(15) # Into the wall
	var start := player().global_position
	await physics_frames(30)
	Input.action_release(&"down")
	var moved := player().global_position - start
	expect(moved.x < -20.0, "carried left along the wall (moved %s)" % moved)
	expect(player().visible && player().respawn_cooldown.time_left == 0, "and not dropped down a pit")

# The same against an inner wall: pressed down onto one below a belt, the feet sit just inside
# the wall's square, and the belt above still carries them.
func test_conveyors_carry_the_player_pressed_against_an_inner_wall() -> void:
	var design := RoomDesign.new()
	for x in range(2, RoomDesign.SIZE):
		design.set_cell(Vector2i(x, 2), RoomDesign.Cell.CONVEYOR_RIGHT)
		design.set_cell(Vector2i(x, 3), RoomDesign.Cell.INNER_WALL)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(4, 2))
	Input.action_press(&"down")
	await physics_frames(15) # Into the wall
	var start := player().global_position
	await physics_frames(30)
	Input.action_release(&"down")
	var moved := player().global_position - start
	expect(moved.x > 20.0, "carried right along the inner wall (moved %s)" % moved)

# Walking from a belt onto one going another way isn't a turn the belt carried them round:
# it leaves them where they stepped, rather than pulling them onto its middle line.
func test_stepping_onto_a_belt_leaves_the_player_where_they_stepped() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(6, 4), RoomDesign.Cell.CONVEYOR_DOWN)
	for x in RoomDesign.SIZE:
		design.set_cell(Vector2i(x, 3), RoomDesign.Cell.CONVEYOR_RIGHT)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(6, 4))
	Input.action_press(&"up")
	for i in 60:
		await tree.physics_frame
		if feet_index(room).y == 3:
			break
	Input.action_release(&"up")
	await physics_frames(1)
	var stepped := player().global_position.y
	await physics_frames(30)
	expect_equal(feet_index(room).y, 3, "on the belt")
	expect_near(player().global_position.y, stepped, 0.5, "not pulled across it")

# The play-test can start the player on a belt or ice when that's what's by the left door,
# but not on a tile that hurts or traps them.
func test_play_test_starts_on_belts_but_not_hazards() -> void:
	var design := RoomDesign.new()
	design.set_cell(SPAWN, RoomDesign.Cell.CONVEYOR_UP)
	expect_equal(design.spawn_index(), SPAWN, "starts on a belt by the door")
	design.set_cell(SPAWN, RoomDesign.Cell.SPIKES)
	expect(design.spawn_index() != SPAWN, "but not on spikes")
	var walled := RoomDesign.new()
	for y in RoomDesign.SIZE:
		for x in 4:
			walled.set_cell(Vector2i(x, y), RoomDesign.Cell.SLICK if x == 0 else RoomDesign.Cell.INNER_WALL)
	expect_equal(walled.spawn_index(), SPAWN, "on ice by the door, not floor past the walls")

# Enemies ride conveyors too, but walls stop them, and paste holds what it's caught.
func test_conveyors_carry_enemies_up_to_walls() -> void:
	var design := RoomDesign.new()
	for x in range(6, 13):
		design.set_cell(Vector2i(x, 6), RoomDesign.Cell.CONVEYOR_RIGHT)
	design.set_object(Vector2i(8, 6), "goblin")
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 0))
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	var tuning := autoload("Tuning")
	tuning.set_value("freeze_enemies", true) # Its AI stays out of it
	goblin.process_mode = Node.PROCESS_MODE_INHERIT
	goblin.set_physics_process(false)
	var start := goblin.global_position
	await physics_frames(10)
	expect(goblin.global_position.x - start.x > 5.0, "carried right (moved %.1f px)"
		% (goblin.global_position.x - start.x))
	await wait_real(3.0) # Long enough to reach the east wall from 4 cells off
	var at_wall := goblin.global_position
	await physics_frames(10)
	expect_near(goblin.global_position.x, at_wall.x, 0.5, "and stops at the wall")
	expect(room.floor_rect.has_point(room.to_local(goblin.feet_position())), "still in the room")

# Flying enemies pass over conveyors, as over every floor tile, and so does a pilot riding one.
func test_conveyors_leave_flying_enemies_alone() -> void:
	autoload("Tuning").pilot_spawn_chance = 0.0
	var design := RoomDesign.new()
	for x in range(2, 15):
		for y in [2, 3, 4, 7, 8, 9, 10]: # Under the pilot's feet too, wherever its seat puts them
			design.set_cell(Vector2i(x, y), RoomDesign.Cell.CONVEYOR_RIGHT)
	design.set_object(Vector2i(5, 3), "wyrm")
	design.set_object(Vector2i(5, 9), "wyvern")
	design.set_pilot(Vector2i(5, 9), true)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(0, 0))
	await physics_frames(2) # The wyvern's pilot climbs on
	var tuning := autoload("Tuning")
	tuning.set_value("freeze_enemies", true) # Their AI stays out of it
	var starts := {}
	for child in room.get_children():
		var enemy := child as Enemy
		if enemy != null:
			enemy.process_mode = Node.PROCESS_MODE_INHERIT
			enemy.set_physics_process(false)
			starts[enemy] = enemy.global_position
	expect_equal(starts.size(), 3, "a wyrm, a wyvern and its pilot")
	await physics_frames(20)
	for enemy: Enemy in starts:
		expect_near(enemy.global_position.distance_to(starts[enemy]), 0.0, 0.01,
			"%s stays put over the belt" % enemy.name)

# The belt's chevrons scroll through its frames, and it still counts as what it was painted.
func test_conveyors_scroll_and_keep_their_kind() -> void:
	var seen := {}
	for i in 20:
		seen[SpecialTiles.conveyor_frame(SpecialTiles.Frame.CONVEYOR_LEFT, i / 60.0)] = true
	expect_equal(seen.size(), SpecialTiles.CONVEYOR_FRAMES, "scrolls through every frame (%s)" % [seen.keys()])
	for frame: int in seen:
		expect(frame == SpecialTiles.Frame.CONVEYOR_LEFT \
			|| (frame >= SpecialTiles.Frame.CONVEYOR_LEFT_2 && frame < SpecialTiles.Frame.CONVEYOR_RIGHT_2),
			"only the left belt's frames (%d)" % frame)
	var design := RoomDesign.new()
	design.set_cell(Vector2i(3, 6), RoomDesign.Cell.CONVEYOR_DOWN)
	var grid_row := design.to_text().split("grid:\n")[1].split("\n")[6]
	expect(grid_row.begins_with("...d"), "exported as d: " + grid_row)
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(design.to_text()), "", "reads back")
	expect_equal(copy.get_cell(Vector2i(3, 6)), RoomDesign.Cell.CONVEYOR_DOWN, "as a down belt")
	var room: Room = await boot_design(design)
	var cell := RoomDesign.tile_cell(Vector2i(3, 6))
	var drawn := {}
	for i in 30:
		await tree.physics_frame
		drawn[layer(room).get_cell_atlas_coords(0, cell).x] = true
	expect(drawn.size() >= 2, "animates in a room (%s)" % [drawn.keys()])
	expect_equal(layer(room).painted(cell), SpecialTiles.Frame.CONVEYOR_DOWN, "and stays a down belt")

# A room cleared by switches with Simon says tiles in it, quick to show its order.
func boot_simon_room(tiles: Array[Vector2i]) -> Room:
	var tuning := autoload("Tuning")
	tuning.simon_start_delay = 0.1
	tuning.simon_flash_time = 0.1
	tuning.simon_gap = 0.05
	tuning.simon_retry_delay = 0.2
	tuning.simon_replay_delay = 20.0 # Out of the way unless a test wants it
	var design := RoomDesign.new()
	design.clear_by = "switches"
	for index in tiles:
		design.set_cell(index, RoomDesign.Cell.SIMON)
	var room: Room = await boot_design(design)
	# Booting takes a while; show the order again from the start so the test sees all of it.
	layer(room)._start_simon(tuning.simon_start_delay)
	await physics_frames(2) # Inside the lead-in: lets the tiles redraw unlit first
	return room

# Waits until the order has been shown and the tiles wait to be stepped on.
func await_simon_waiting(room: Room) -> void:
	for i in 300:
		if layer(room).simon_state() == SpecialTiles.Simon.WAITING:
			return
		await tree.physics_frame
	expect(false, "the order finished showing")

func step_on_simon(room: Room, cell: Vector2i) -> void:
	stand_on(room, Vector2i(6, 12)) # Plain floor between steps, so each one is a fresh step
	await physics_frames(2)
	stand_on(room, RoomDesign.floor_index(cell))
	await physics_frames(2)

func test_simon_tiles_open_the_room_when_stepped_on_in_order() -> void:
	var tiles: Array[Vector2i] = [Vector2i(3, 3), Vector2i(6, 3), Vector2i(9, 3)]
	var room: Room = await boot_simon_room(tiles)
	var order := layer(room).simon_order()
	expect_equal(order.size(), 3, "all three tiles are in the order")
	expect(!room.is_cleared(), "the room starts locked")
	# The order shows one tile at a time, each lit in turn.
	var lit_first: Array[Vector2i] = []
	for i in 120:
		await tree.physics_frame
		for cell: Vector2i in order:
			if layer(room).get_cell_atlas_coords(0, cell).x == SpecialTiles.Frame.SIMON_LIT \
					&& !lit_first.has(cell):
				lit_first.append(cell)
		if layer(room).simon_state() == SpecialTiles.Simon.WAITING:
			break
	expect_equal(lit_first, order, "lit up in the order to step on them")
	await step_on_simon(room, order[0])
	var before := player().level_countdown.time_left
	await step_on_simon(room, order[0]) # Again: already done, so it doesn't count
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.WAITING, "stepping back on a done tile isn't a mistake")
	expect_near(before - player().level_countdown.time_left, 0.0, 0.3, "and doesn't hurt")
	await step_on_simon(room, order[1])
	expect(!room.is_cleared(), "not open part way through")
	expect_equal(layer(room).get_cell_atlas_coords(0, order[1]).x, SpecialTiles.Frame.SIMON_LIT, "stepped-on tiles stay lit")
	await step_on_simon(room, order[2])
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.SOLVED, "solved")
	expect(room.is_cleared(), "and the room opens")
	expect_equal(layer(room).get_cell_atlas_coords(0, order[0]).x, SpecialTiles.Frame.SIMON_DONE, "the tiles turn green")

func test_wrong_simon_step_hurts_and_shows_the_order_again() -> void:
	var tiles: Array[Vector2i] = [Vector2i(3, 3), Vector2i(6, 3), Vector2i(9, 3)]
	var room: Room = await boot_simon_room(tiles)
	var order := layer(room).simon_order()
	await await_simon_waiting(room)
	var tuning := autoload("Tuning")
	var before := player().level_countdown.time_left
	await step_on_simon(room, order[0])
	await step_on_simon(room, order[2]) # Skipped one
	expect(before - player().level_countdown.time_left
		>= maxf(tuning.simon_damage * tuning.seconds_per_damage, 1.0) * 0.8, "a wrong step hurts")
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.SHOWING, "and the order is shown again")
	expect_equal(layer(room).get_cell_atlas_coords(0, order[2]).x, SpecialTiles.Frame.SIMON_WRONG, "the wrong tile shows red")
	expect_equal(layer(room).get_cell_atlas_coords(0, order[0]).x, SpecialTiles.Frame.SIMON, "progress is lost")
	expect_equal(layer(room).simon_order(), order, "the same order")
	await await_simon_waiting(room)
	for cell: Vector2i in order:
		await step_on_simon(room, cell)
	expect(room.is_cleared(), "done right the second time, it opens")

# Stepping on a tile while the order is being shown cuts the show short, and the step counts.
func test_a_simon_step_cuts_the_show_short() -> void:
	var tiles: Array[Vector2i] = [Vector2i(3, 3), Vector2i(6, 3), Vector2i(9, 3)]
	var room: Room = await boot_simon_room(tiles)
	var order := layer(room).simon_order()
	await step_on_simon(room, order[0])
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.WAITING, "the show stops")
	expect_equal(layer(room).get_cell_atlas_coords(0, order[0]).x, SpecialTiles.Frame.SIMON_LIT, "and the step counts")
	await step_on_simon(room, order[1])
	await step_on_simon(room, order[2])
	expect(room.is_cleared(), "the rest done in order opens it")

# Waiting without stepping on any tile shows the order again; once one is stepped on, it isn't.
func test_simon_order_is_shown_again_when_idle() -> void:
	var tiles: Array[Vector2i] = [Vector2i(3, 3), Vector2i(6, 3)]
	var room: Room = await boot_simon_room(tiles)
	autoload("Tuning").simon_replay_delay = 0.3
	var order := layer(room).simon_order()
	await await_simon_waiting(room)
	await physics_frames(10)
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.WAITING, "it waits a while first")
	var shown_again := false
	for i in 40:
		await tree.physics_frame
		shown_again = shown_again || layer(room).simon_state() == SpecialTiles.Simon.SHOWING
	expect(shown_again, "then shows the order again")
	await await_simon_waiting(room)
	await step_on_simon(room, order[0])
	for i in 40:
		await tree.physics_frame
		expect_equal(layer(room).simon_state(), SpecialTiles.Simon.WAITING, "not once a tile is stepped on")
		if layer(room).simon_state() != SpecialTiles.Simon.WAITING:
			break

# A lit tile's glow is drawn above the cave's darkness, so one left on shows in the void
# beside whichever room the player went to.
func test_simon_glow_goes_out_when_the_player_leaves() -> void:
	var tiles: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 3), Vector2i(7, 3)]
	var room: Room = await boot_simon_room(tiles)
	autoload("Tuning").simon_flash_time = 5.0 # Still lit as the player goes
	var glows: Array = layer(room)._simon_glows.values()
	var is_lit := func(glow: Sprite2D) -> bool: return glow.visible
	for i in 60:
		if glows.any(is_lit):
			break
		await physics_frames(1)
	expect(glows.any(is_lit), "a tile glows while the order is shown")
	player().in_transition = true
	await physics_frames(2)
	expect(!glows.any(is_lit), "no tile glows once the player is on their way out")

func test_simon_tiles_do_nothing_outside_a_switch_room() -> void:
	var design := RoomDesign.new()
	design.clear_by = "none"
	design.set_cell(Vector2i(3, 3), RoomDesign.Cell.SIMON)
	expect(design.clear_problem().contains("Simon"), "the room creator warns about it")
	var room: Room = await boot_design(design)
	await physics_frames(60)
	expect_equal(layer(room).simon_state(), SpecialTiles.Simon.OFF, "never shows an order")

func test_switches_and_simon_tiles_never_share_a_room() -> void:
	var design := RoomDesign.new()
	design.set_object(Vector2i(2, 2), "switch")
	design.set_cell(Vector2i(4, 4), RoomDesign.Cell.SIMON)
	expect_equal(design.get_cell(Vector2i(4, 4)), RoomDesign.Cell.FLOOR, "no Simon tile in a room with a switch")
	expect(design.placement_problem(RoomDesign.Cell.SIMON) != "", "and the room creator says why")
	design.erase(Vector2i(2, 2))
	design.set_cell(Vector2i(4, 4), RoomDesign.Cell.SIMON)
	expect_equal(design.get_cell(Vector2i(4, 4)), RoomDesign.Cell.SIMON, "with the switch gone it goes down")
	design.set_object(Vector2i(2, 2), "switch")
	expect(!design.objects.has(Vector2i(2, 2)), "and now a switch can't")
	design.clear_by = "switches"
	expect_equal(design.clear_problem(), "", "Simon tiles alone are enough to clear by switches")
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(design.to_text()), "", "exports and reads back")
	expect_equal(copy.get_cell(Vector2i(4, 4)), RoomDesign.Cell.SIMON, "with the Simon tile")

# Launchers only go against a wall, facing out of it, never where a doorway opens (but in
# the side doors' upper cells), and go when the inner wall they're in does.
func test_launchers_go_only_against_walls() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 2), RoomDesign.Cell.LAUNCHER_RIGHT)
	expect_equal(design.get_cell(Vector2i(0, 2)), RoomDesign.Cell.LAUNCHER_RIGHT, "against the left wall, shooting right")
	design.set_cell(Vector2i(0, 3), RoomDesign.Cell.LAUNCHER_LEFT)
	expect_equal(design.get_cell(Vector2i(0, 3)), RoomDesign.Cell.FLOOR, "not facing into the wall")
	design.set_cell(Vector2i(5, 5), RoomDesign.Cell.LAUNCHER_RIGHT)
	expect_equal(design.get_cell(Vector2i(5, 5)), RoomDesign.Cell.FLOOR, "not out in the room")
	design.set_cell(Vector2i(0, 6), RoomDesign.Cell.LAUNCHER_RIGHT)
	expect_equal(design.get_cell(Vector2i(0, 6)), RoomDesign.Cell.FLOOR, "not in the side doorway")
	for row in [4, 5]: # The side door's art above its doorway
		design.set_cell(Vector2i(0, row), RoomDesign.Cell.LAUNCHER_RIGHT)
		expect_equal(design.get_cell(Vector2i(0, row)), RoomDesign.Cell.LAUNCHER_RIGHT,
			"but in the door's upper cell on row %d" % row)
		design.set_cell(Vector2i(RoomDesign.SIZE - 1, row), RoomDesign.Cell.LAUNCHER_LEFT)
		expect_equal(design.get_cell(Vector2i(RoomDesign.SIZE - 1, row)), RoomDesign.Cell.LAUNCHER_LEFT,
			"on the right side's too, row %d" % row)
	design.set_cell(Vector2i(RoomDesign.SIZE - 1, 6), RoomDesign.Cell.LAUNCHER_LEFT)
	expect_equal(design.get_cell(Vector2i(RoomDesign.SIZE - 1, 6)), RoomDesign.Cell.FLOOR,
		"nor the right side's doorway")
	design.set_cell(Vector2i(6, 0), RoomDesign.Cell.LAUNCHER_DOWN)
	expect_equal(design.get_cell(Vector2i(6, 0)), RoomDesign.Cell.FLOOR, "nor the top one")
	design.set_cell(Vector2i(8, 8), RoomDesign.Cell.INNER_WALL)
	design.set_cell(Vector2i(9, 8), RoomDesign.Cell.LAUNCHER_RIGHT)
	expect_equal(design.get_cell(Vector2i(9, 8)), RoomDesign.Cell.LAUNCHER_RIGHT, "an inner wall will do")
	design.set_cell(Vector2i(8, 8), RoomDesign.Cell.FLOOR)
	expect_equal(design.get_cell(Vector2i(9, 8)), RoomDesign.Cell.FLOOR, "and takes it with it when it goes")
	# The tool picks the way from the wall; a corner turns on a second click.
	expect_equal(design.launcher_for(Vector2i(12, 10), false), RoomDesign.Cell.LAUNCHER_LEFT, "right wall shoots left")
	expect_equal(design.launcher_for(Vector2i(5, 5), false), -1, "nowhere to go mid-room")
	design.set_cell(Vector2i(0, 0), design.launcher_for(Vector2i(0, 0), false))
	var first := design.get_cell(Vector2i(0, 0))
	design.set_cell(Vector2i(0, 0), design.launcher_for(Vector2i(0, 0), true))
	expect(design.get_cell(Vector2i(0, 0)) != first && RoomDesign.LAUNCHER_WAYS.has(design.get_cell(Vector2i(0, 0))),
		"a corner launcher turns to the other wall")
	design.set_object(Vector2i(0, 2), "wyrm") # Flying over one
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(design.to_text()), "", "exports and reads back")
	expect_equal(copy.snapshot(), design.snapshot(), "launchers and all")

func test_launchers_shoot_arrows_across_the_room() -> void:
	var tuning := autoload("Tuning")
	tuning.launcher_first_delay = 0.2
	tuning.launcher_interval = 0.6
	tuning.launcher_damage = 1.0 # 10 s off the clock: far more than it ticks down in the test
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 2), RoomDesign.Cell.LAUNCHER_RIGHT)
	design.set_cell(Vector2i(4, 12), RoomDesign.Cell.LAUNCHER_UP)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(8, 2)) # In the line of the left wall's launcher
	var before := player().level_countdown.time_left
	var arrows := {}
	for i in 180: # The first volley takes over a second to cross to the player
		await tree.physics_frame
		for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
			var shot := node as Projectile
			if shot != null && shot.scene_file_path == SpecialTiles.TRAP_ARROW:
				arrows[shot.direction] = true
		if before - player().level_countdown.time_left > 8.0:
			break
	expect(arrows.has(Direction.RIGHT) && arrows.has(Direction.UP), "both launchers shoot out of their walls (%s)" % [arrows.keys()])
	expect(before - player().level_countdown.time_left > 8.0, "and the arrow hurts the player in its way")

func spinner_in(room: Room) -> LaserSpinner:
	for child in room.get_children():
		if child is LaserSpinner:
			return child
	return null

# The room creator places a laser spinner like an enemy, with a radius, but it's a trap.
func test_laser_spinners_in_the_room_creator() -> void:
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "laser_spinner")
	expect(RoomDesign.has_circle("laser_spinner"), "it has a circle to drag")
	expect_equal(design.radius_at(Vector2i(6, 6)), RoomDesign.SPINNER_DEFAULT_RADIUS, "two cells long to start")
	design.set_radius(Vector2i(6, 6), 70.0)
	expect_equal(design.enemy_count(), 0, "it isn't an enemy to beat")
	design.set_cell(Vector2i(3, 3), RoomDesign.Cell.SLICK)
	design.set_object(Vector2i(3, 3), "laser_spinner")
	expect_equal(design.get_cell(Vector2i(3, 3)), RoomDesign.Cell.FLOOR, "it stands on plain floor")
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(design.to_text()), "", "exports and reads back")
	expect_equal(copy.radius_at(Vector2i(6, 6)), 70.0, "with its bar's length")
	copy.clear_enemies()
	expect_equal(copy.count("laser_spinner"), 2, "clearing enemies leaves it")
	copy.clear_tiles()
	expect_equal(copy.count("laser_spinner"), 0, "clearing tiles takes it")

# The bar hurts the player its tip sweeps through, but not one rolling through it.
func test_laser_spinner_hurts_unless_rolling() -> void:
	autoload("Tuning").spinner_speed = 0.0 # Held still, pointing right, for the test
	autoload("Tuning").spinner_damage = 1.0 # 10 s off the clock: far more than it ticks down
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "laser_spinner")
	var room: Room = await boot_design(design)
	var spinner := spinner_in(room)
	expect_equal(spinner.radius, RoomDesign.SPINNER_DEFAULT_RADIUS, "built with its radius")
	spinner.angle = 0.0
	stand_on(room, Vector2i(7, 6)) # One cell right of the post, under the bar
	player().rolling.start(1.0)
	var before := player().level_countdown.time_left
	await physics_frames(10)
	expect(before - player().level_countdown.time_left < 1.0, "rolling through it does no harm")
	player().rolling.stop()
	var start := player().global_position
	await physics_frames(3)
	expect(before - player().level_countdown.time_left > 8.0, "standing in it hurts")
	expect(player().is_invincible(), "with invincibility after the hit")
	await physics_frames(5)
	# Pointing right, the bar sweeps clockwise: down. The hit knocks the player that way.
	expect(player().global_position.y - start.y > 2.0, "and knocks the player back the way the bar sweeps (moved %s)"
		% (player().global_position - start))
	var after := player().level_countdown.time_left
	await physics_frames(3)
	expect(after - player().level_countdown.time_left < 1.0, "the invincibility stops the bar hitting again at once")

func test_laser_spinner_hurts_enemies_it_sweeps() -> void:
	var tuning := autoload("Tuning")
	tuning.spinner_speed = 0.0
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "laser_spinner")
	design.set_object(Vector2i(6, 7), "goblin")
	design.set_radius(Vector2i(6, 7), 0.0)
	var room: Room = await boot_design(design)
	var goblin: Enemy = null
	for child in room.get_children():
		if child is Enemy:
			goblin = child
	tuning.set_value("freeze_enemies", true) # Its AI stays out of it
	goblin.process_mode = Node.PROCESS_MODE_INHERIT
	goblin.set_physics_process(false)
	var health := goblin.health
	spinner_in(room).angle = PI / 2.0 # Pointing down, through the goblin's cell
	await physics_frames(3)
	expect(goblin.health < health, "the goblin under the bar is hurt")
	expect_equal(room.enemy_count, 1, "and the spinner isn't counted as an enemy")

# The Facing buttons set where a spinner's bar starts (never Auto), and CW/CCW which way it
# turns; both export and read back, and an older export without the spin word turns clockwise.
func test_laser_spinner_direction_in_the_room_creator() -> void:
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "laser_spinner")
	expect(design.spins_clockwise(Vector2i(6, 6)), "clockwise to start")
	design.set_facing(Vector2i(6, 6), MeleeEnemy.AUTO_FACING)
	expect_equal(design.facing_at(Vector2i(6, 6)), Direction.RIGHT, "auto isn't taken")
	design.set_facing(Vector2i(6, 6), Direction.UP)
	design.set_spins_clockwise(Vector2i(6, 6), false)
	design.set_object(Vector2i(2, 2), "laser_spinner")
	design.set_object(Vector2i(4, 4), "goblin")
	design.set_spins_clockwise(Vector2i(4, 4), false)
	expect(design.spins_clockwise(Vector2i(4, 4)), "only a spinner turns counterclockwise")
	var text := design.to_text()
	expect(text.contains("
6,6 48 ccw
") && text.contains("
2,2 48 cw
"), "the spin goes in the export")
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(text), "", "exports and reads back")
	expect_equal(copy.facing_at(Vector2i(6, 6)), Direction.UP, "with where the bar starts")
	expect(!copy.spins_clockwise(Vector2i(6, 6)) && copy.spins_clockwise(Vector2i(2, 2)), "and which way it turns")
	var old := RoomDesign.new()
	expect_equal(old.read_text(text.replace("
6,6 48 ccw
", "
6,6 48
")), "", "an older export reads")
	expect(old.spins_clockwise(Vector2i(6, 6)), "and its spinner turns clockwise")
	design.set_object(Vector2i(6, 6), "switch")
	expect(design.spins_clockwise(Vector2i(6, 6)), "replacing the spinner forgets its spin")

# The bar starts out pointing the way set, turns the way set, and pushes the way it turns.
func test_laser_spinner_starts_and_turns_the_way_set() -> void:
	autoload("Tuning").spinner_speed = 0.0 # Held still through the boot, to see where it starts
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "laser_spinner")
	design.set_facing(Vector2i(6, 6), Direction.UP)
	design.set_spins_clockwise(Vector2i(6, 6), false)
	var room: Room = await boot_design(design)
	var spinner := spinner_in(room)
	expect(!spinner.clockwise, "built counterclockwise")
	expect(absf(angle_difference(spinner.angle, -PI / 2.0)) < 0.01, "starting out pointing up (%s)" % spinner.angle)
	autoload("Tuning").spinner_speed = 1.0
	var before := spinner.angle
	await physics_frames(10)
	expect(angle_difference(before, spinner.angle) < 0.0, "turning counterclockwise")
	spinner.angle = -PI / 2.0
	expect(spinner.sweep().distance_to(Vector2.LEFT) < 0.01, "pointing up, it sweeps left")

# A bar long enough to reach past the floor stops at its edge: it isn't drawn into the walls
# and the void past them, and can't hurt anything there.
func test_laser_spinner_stops_at_the_walls() -> void:
	autoload("Tuning").spinner_speed = 0.0
	var design := RoomDesign.new()
	design.set_object(Vector2i(RoomDesign.SIZE - 2, 6), "laser_spinner") # One cell from the right wall
	design.set_radius(Vector2i(RoomDesign.SIZE - 2, 6), 200.0)
	var room: Room = await boot_design(design)
	var spinner := spinner_in(room)
	spinner.angle = 0.0
	expect(absf(spinner.reach() - Room.CELL_SIZE * 1.5) < 0.01, "pointing right, it reaches the wall (%s)" % spinner.reach())
	spinner.angle = PI
	expect(absf(spinner.reach() - 200.0) < 0.01, "pointing into the room, its full length")
	spinner.angle = 0.0
	var past := room.to_global(Vector2(room.floor_rect.end.x + Room.CELL_SIZE, spinner.position.y))
	expect(!spinner.touches(past), "nothing past the wall is hit")

# A belt that runs into a pit carries the player off its end and down.
func test_conveyor_carries_the_player_into_a_pit() -> void:
	var design := RoomDesign.new()
	for x in range(2, 6):
		design.set_cell(Vector2i(x, 3), RoomDesign.Cell.CONVEYOR_RIGHT)
	design.set_cell(Vector2i(6, 3), RoomDesign.Cell.PIT)
	design.set_cell(Vector2i(7, 3), RoomDesign.Cell.PIT)
	var room: Room = await boot_design(design)
	stand_on(room, Vector2i(4, 3))
	var fell := false
	for i in 120:
		await tree.physics_frame
		if !player().visible: # Down the pit
			fell = true
			break
	expect(fell, "carried into the pit, and falls (feet ended on %s)" % feet_index(room))
