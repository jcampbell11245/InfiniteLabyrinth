extends "res://tools/tests/test_case.gd"

# Arrows shot along a wall the player is standing against fly on, rather than breaking on
# the wall the moment they appear. They used to: the arrow spawned at the player's origin,
# which sits inside the wall art when hugging the top wall, and its hitbox stayed long side
# across even when flying up or down, so it grazed a side wall beside the player.

const ARROW := "res://src/projectiles/Arrow.tscn"
const MIDDLE := 6 # Floor row and column through the middle of the room
const PUSH := 400.0 # Pixels: far enough to reach any wall from the middle
const FLY_FRAMES := 4 # Physics frames the arrow must survive

func player() -> Player:
	return autoload("Game").player

func boot_room(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

# Stands the player on floor cell `index`, then walks them along `push` until something stops them.
func push_player(room: Room, index: Vector2i, push: Vector2) -> void:
	player().global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET
	player().move_and_collide(push)

func arrows() -> Array[Projectile]:
	var found: Array[Projectile] = []
	for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
		if node.scene_file_path == ARROW && !node.is_queued_for_deletion():
			found.append(node)
	return found

# Fires an arrow `direction` from where the player stands; true if it's still flying a few frames on.
func arrow_survives(direction: String) -> bool:
	for old in arrows():
		old.queue_free()
	await tree.physics_frame
	player().direction = direction
	player()._fire_arrow(false)
	player().knockback = Vector2.ZERO
	for i in FLY_FRAMES:
		await tree.physics_frame
	var flying := arrows()
	return flying.size() == 1 && !flying[0]._hit

func check_along(room: Room, index: Vector2i, push: Vector2, directions: Array[String], wall: String) -> void:
	for direction in directions:
		push_player(room, index, push)
		expect(await arrow_survives(direction), "an arrow shot %s along the %s flies on" % [direction, wall])

func test_arrows_fly_along_the_outer_walls() -> void:
	var room := await boot_room(RoomDesign.new())
	var last := RoomDesign.SIZE - 1
	var vertical: Array[String] = [Direction.UP, Direction.DOWN]
	var horizontal: Array[String] = [Direction.LEFT, Direction.RIGHT]
	await check_along(room, Vector2i(0, MIDDLE), Vector2.LEFT * PUSH, vertical, "left wall")
	await check_along(room, Vector2i(last, MIDDLE), Vector2.RIGHT * PUSH, vertical, "right wall")
	await check_along(room, Vector2i(MIDDLE, 0), Vector2.UP * PUSH, horizontal, "top wall")
	await check_along(room, Vector2i(MIDDLE, last), Vector2.DOWN * PUSH, horizontal, "bottom wall")

func test_arrows_fly_along_an_inner_wall() -> void:
	var design := RoomDesign.new()
	for y in range(2, 11):
		design.set_cell(Vector2i(MIDDLE, y), RoomDesign.Cell.INNER_WALL)
	for x in range(2, 11):
		if x != MIDDLE:
			design.set_cell(Vector2i(x, 2), RoomDesign.Cell.INNER_WALL)
	var room := await boot_room(design)
	var vertical: Array[String] = [Direction.UP, Direction.DOWN]
	var horizontal: Array[String] = [Direction.LEFT, Direction.RIGHT]
	await check_along(room, Vector2i(MIDDLE - 1, MIDDLE), Vector2.RIGHT * PUSH, vertical, "inner wall's left side")
	await check_along(room, Vector2i(MIDDLE + 1, MIDDLE), Vector2.LEFT * PUSH, vertical, "inner wall's right side")
	await check_along(room, Vector2i(4, 4), Vector2.UP * PUSH, horizontal, "inner wall's bottom")
	await check_along(room, Vector2i(4, 1), Vector2.DOWN * PUSH, horizontal, "inner wall's top")
