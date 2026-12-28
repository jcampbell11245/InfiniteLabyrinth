extends "res://tools/tests/test_case.gd"

# Where the player comes back up after a fall: the last safe floor they stood on in the room
# they're in or, in a room where they've found none (all quicksand or cracked floor, say),
# the nearest spot to where they came in that they can stand on. Never the room before,
# whose door may have locked behind them. Two rooms are built side by side for this.

const SECOND_ROOM_ID := 7
const ENTRY := Vector2i(1, 6) # Just inside the second room's left door
const FLOOR_CELLS := 13

# Plays a plain room with `design` as the room to its right. Returns that second room.
func boot_beside_plain_room(design: RoomDesign) -> Room:
	Overworld.test_design = RoomDesign.new()
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	autoload("Tuning").god_mode = true # Falls would take time off
	var room := design.build_room()
	autoload("Game").overworld._place_room(room, SECOND_ROOM_ID, WorldGenerator.MIDDLE_ROW, 1)
	await physics_frames(3)
	return room

func filled_with(kind: RoomDesign.Cell) -> RoomDesign:
	var design := RoomDesign.new()
	for x in FLOOR_CELLS:
		for y in FLOOR_CELLS:
			design.set_cell(Vector2i(x, y), kind)
	return design

func player() -> Player:
	return autoload("Game").player

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

# Stands the player with their feet in the middle of floor cell `index`.
func stand_on(room: Room, index: Vector2i) -> void:
	player().global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET

func feet_index(room: Room) -> Vector2i:
	var feet := room.to_local(player().global_position + Player.FEET)
	return RoomDesign.floor_index(Vector2i((feet / Room.CELL_SIZE).floor()))

# Waits for a fall to begin and then end. False if either didn't happen in time.
func fall_and_return() -> bool:
	for wanted: bool in [false, true]:
		var waited := 0.0
		while player().visible != wanted:
			if waited > 4.0:
				return false
			await wait_real(0.02)
			waited += 0.02
	return true

func test_sinking_in_a_room_of_quicksand_stays_in_that_room() -> void:
	var room: Room = await boot_beside_plain_room(filled_with(RoomDesign.Cell.QUICKSAND))
	autoload("Tuning").quicksand_sink_time = 0.5
	stand_on(room, ENTRY)
	await physics_frames(5)
	expect_equal(player().current_room, SECOND_ROOM_ID, "in the second room")
	stand_on(room, Vector2i(8, 6)) # Further in
	expect(await fall_and_return(), "went under and came back up")
	expect(room.is_inside_floor(player().global_position + Player.FEET),
		"still in the room they fell in (at %s)" % feet_index(room))
	expect_equal(feet_index(room), ENTRY, "back where they came in")

func test_falling_through_cracked_floor_lands_beside_the_hole() -> void:
	var room: Room = await boot_beside_plain_room(filled_with(RoomDesign.Cell.CRACKED))
	stand_on(room, ENTRY)
	await physics_frames(5)
	expect(await fall_and_return(), "the floor gave way and they came back up")
	expect(room.is_floor_at(player().global_position + Player.FEET),
		"on floor of the same room that hasn't gone (at %s)" % feet_index(room))
	expect(feet_index(room) != ENTRY, "not over the hole they fell down")
	expect(feet_index(room).distance_to(ENTRY) < 2.0, "but close to it")

func test_the_way_back_avoids_pits_and_walls() -> void:
	var design := filled_with(RoomDesign.Cell.QUICKSAND)
	for x in 3: # Everything round the entry but one cell further off
		for y in range(4, 9):
			design.set_cell(Vector2i(x, y), RoomDesign.Cell.PIT if y != 6 else RoomDesign.Cell.INNER_WALL)
	design.set_cell(ENTRY, RoomDesign.Cell.CRACKED)
	var room: Room = await boot_beside_plain_room(design)
	stand_on(room, ENTRY)
	await physics_frames(5)
	expect(await fall_and_return(), "the floor gave way and they came back up")
	expect_equal(feet_index(room), Vector2i(3, 6), "on the nearest cell with floor and no wall")

func test_safe_floor_in_the_room_is_still_where_they_return() -> void:
	var design := filled_with(RoomDesign.Cell.QUICKSAND)
	design.set_cell(Vector2i(5, 6), RoomDesign.Cell.FLOOR)
	var room: Room = await boot_beside_plain_room(design)
	autoload("Tuning").quicksand_sink_time = 0.5
	stand_on(room, ENTRY)
	await physics_frames(5)
	stand_on(room, Vector2i(5, 6))
	await physics_frames(5)
	stand_on(room, Vector2i(9, 6))
	expect(await fall_and_return(), "went under and came back up")
	expect_equal(feet_index(room), Vector2i(5, 6), "on the safe floor they last stood on")

# Walking pressed against a wall or rock, the player's feet are a pixel or two inside its square.
func test_never_come_back_up_inside_a_wall_or_rock() -> void:
	for kind: RoomDesign.Cell in [RoomDesign.Cell.INNER_WALL, RoomDesign.Cell.STALAGMITE]:
		var design := RoomDesign.new()
		design.set_cell(Vector2i(6, 6), kind)
		var room: Room = await boot_beside_plain_room(design)
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var beside := Vector2i(6, 6) + side
			stand_on(room, beside)
			player().force_update_transform()
			player().move_and_collide(Vector2(-side) * Room.CELL_SIZE)
			await physics_frames(5)
			player()._fall()
			expect(await fall_and_return(), "fell and came back up")
			expect_equal(feet_index(room), beside,
				"back beside the %s, standing %s of it" % [RoomDesign.Cell.keys()[kind], side])
