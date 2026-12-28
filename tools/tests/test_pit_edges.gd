extends "res://tools/tests/test_case.gd"

# Which pit edges can be stood on. A pit has a ledge along any side that borders floor (its
# art is drawn there), but none against something solid: with one, the player could walk
# round a pit by hugging the wall. Each test pushes the player's collision box flat against
# something from over a pit and looks at whether their feet are on the pit.

const MIDDLE := Vector2i(6, 6)
const LAST := RoomDesign.SIZE - 1
const PUSH := 40.0 # Pixels: further than it takes to reach the side of a cell from its middle
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func boot_design(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	autoload("Tuning").god_mode = true # Falls would take time off
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func player() -> Player:
	return autoload("Game").player

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

# Puts the player's feet in the middle of `cell` and pushes them `towards` as far as they'll
# go, one axis at a time, all before the pit can notice them.
func press_against(room: Room, cell: Vector2i, towards: Vector2i) -> void:
	player().respawn_cooldown.stop() # Done with the last fall, if there was one
	player().visible = true
	player().global_position = room.to_global(RoomDesign.cell_centre(cell)) - Player.FEET
	player().force_update_transform()
	player().move_and_collide(Vector2(towards.x * PUSH, 0))
	player().move_and_collide(Vector2(0, towards.y * PUSH))

# True if feet pushed from the middle of `cell` flat against whatever is `towards` are on a pit.
func over_pit(room: Room, cell: Vector2i, towards: Vector2i) -> bool:
	press_against(room, cell, towards)
	await physics_frames(3)
	return player().get_node("FeetBox").has_overlapping_bodies()

func filled_with_pits() -> RoomDesign:
	var design := RoomDesign.new()
	for x in RoomDesign.SIZE:
		for y in RoomDesign.SIZE:
			design.set_cell(Vector2i(x, y), RoomDesign.Cell.PIT)
	return design

func test_no_ledge_along_the_rooms_walls() -> void:
	var room: Room = await boot_design(filled_with_pits())
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			var towards := Vector2i(x, y)
			# Off the middle, where the doorways are
			var cell := Vector2i([0, 3, LAST][x + 1], [0, 3, LAST][y + 1])
			expect(await over_pit(room, cell, towards), "over the pit against the wall towards %s" % towards)

func test_no_ledge_along_solid_things_in_the_room() -> void:
	for kind: RoomDesign.Cell in [RoomDesign.Cell.INNER_WALL, RoomDesign.Cell.STALAGMITE, RoomDesign.Cell.BARS]:
		var design := filled_with_pits()
		design.set_cell(MIDDLE, kind)
		var room: Room = await boot_design(design)
		for side in SIDES:
			expect(await over_pit(room, MIDDLE - side, side),
				"over the pit with a %s towards %s" % [RoomDesign.Cell.keys()[kind], side])

func test_a_fall_starts_when_walking_along_the_top_wall() -> void:
	var design := RoomDesign.new()
	for x in range(4, 9):
		design.set_cell(Vector2i(x, 0), RoomDesign.Cell.PIT)
	var room: Room = await boot_design(design)
	press_against(room, Vector2i(2, 0), Vector2i.UP)
	Input.action_press("right")
	for i in 120:
		await tree.physics_frame
		if !player().visible:
			break
	Input.action_release("right")
	expect(!player().visible, "fell in instead of walking past")

func test_ledges_beside_floor_and_doorways_still_hold() -> void:
	var design := RoomDesign.new()
	design.set_cell(MIDDLE, RoomDesign.Cell.PIT)
	design.set_cell(Vector2i(MIDDLE.x, 0), RoomDesign.Cell.PIT)
	var room: Room = await boot_design(design)
	room.doors[Room.Door.TOP] = true # A test room has no neighbours, so its doors start walled up
	room._trim_pitfall_collision()
	var half := Room.CELL_SIZE / 2.0
	for cell: Vector2i in [MIDDLE, Vector2i(MIDDLE.x, 0)]: # The second is below the top doorway
		player().respawn_cooldown.stop()
		player().visible = true
		player().global_position = room.to_global(
			RoomDesign.cell_centre(cell) + Vector2(0, 4.0 - half)) - Player.FEET
		await physics_frames(3)
		expect(!player().get_node("FeetBox").has_overlapping_bodies(), "on the ledge at the top of %s" % cell)
	room.close_door(Room.Door.TOP)
	expect(await over_pit(room, Vector2i(MIDDLE.x, 0), Vector2i.UP), "no ledge once the doorway is walled up")

func test_a_hole_in_cracked_floor_reaches_the_walls() -> void:
	var design := RoomDesign.new()
	for cell: Vector2i in [Vector2i(3, 0), Vector2i(LAST, 3), Vector2i(3, LAST), Vector2i(0, 3)]:
		design.set_cell(cell, RoomDesign.Cell.CRACKED)
	var room: Room = await boot_design(design)
	var special: SpecialTiles = room.get_node(SpecialTiles.NODE_NAME)
	for shape: CollisionShape2D in special._holes.values():
		shape.disabled = false
	for i in SIDES.size():
		var cell: Vector2i = [Vector2i(3, 0), Vector2i(LAST, 3), Vector2i(3, LAST), Vector2i(0, 3)][i]
		expect(await over_pit(room, cell, SIDES[i]), "over the hole against the wall towards %s" % SIDES[i])
