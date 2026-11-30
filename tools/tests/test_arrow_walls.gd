extends "res://tools/tests/test_case.gd"

# Shots flying along a wall fly on, rather than breaking on it the moment they appear, and
# still break on a wall across their way (Projectile._check_walls). They used to break on any
# wall their hitbox touched: an arrow shot left or right from right under a wall spawned at
# the player's origin, above their feet and inside the wall's art, and broke at once. The
# same goes for every kind of shot, the enemies' included.

const ARROW := "res://src/projectiles/Arrow.tscn"
const SHOTS: Array[String] = [
	"res://src/projectiles/Arrow.tscn",
	"res://src/projectiles/MagicBlast.tscn",
	"res://src/projectiles/Rock.tscn",
	"res://src/projectiles/Fireball.tscn",
	"res://src/projectiles/Laser.tscn",
	"res://src/projectiles/TankMissile.tscn",
]
const MIDDLE := 6 # Floor row and column through the middle of the room
const PUSH := 400.0 # Pixels: far enough to reach any wall from the middle
const FLY_FRAMES := 4 # Physics frames a shot along a wall must survive
const CROSS_FRAMES := 180 # Long enough for any shot to cross the room
const VERTICAL: Array[String] = [Direction.UP, Direction.DOWN]
const HORIZONTAL: Array[String] = [Direction.LEFT, Direction.RIGHT]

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

func clear_shots() -> void:
	for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
		node.queue_free()
	await tree.physics_frame

func flying(shot: Variant) -> bool: # Not typed as an object: it may already be freed
	return is_instance_valid(shot) && !(shot as Projectile).is_queued_for_deletion() && !(shot as Projectile)._hit

func fire_arrow(direction: String) -> Projectile:
	await clear_shots()
	player().direction = direction
	player()._fire_arrow(false)
	player().knockback = Vector2.ZERO
	for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
		if node.scene_file_path == ARROW:
			return node
	return null

func frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

func check_arrows_along(room: Room, index: Vector2i, push: Vector2, directions: Array[String], wall: String) -> void:
	for direction in directions:
		push_player(room, index, push)
		var arrow := await fire_arrow(direction)
		expect(arrow != null && arrow.global_position == player().global_position,
			"an arrow shot %s along the %s starts where the player stands" % [direction, wall])
		await frames(FLY_FRAMES)
		expect(flying(arrow), "an arrow shot %s along the %s flies on" % [direction, wall])

func test_arrows_fly_along_the_outer_walls() -> void:
	var room := await boot_room(RoomDesign.new())
	var last := RoomDesign.SIZE - 1
	await check_arrows_along(room, Vector2i(0, MIDDLE), Vector2.LEFT * PUSH, VERTICAL, "left wall")
	await check_arrows_along(room, Vector2i(last, MIDDLE), Vector2.RIGHT * PUSH, VERTICAL, "right wall")
	await check_arrows_along(room, Vector2i(MIDDLE, 0), Vector2.UP * PUSH, HORIZONTAL, "top wall")
	await check_arrows_along(room, Vector2i(MIDDLE, last), Vector2.DOWN * PUSH, HORIZONTAL, "bottom wall")

func test_arrows_fly_along_an_inner_wall() -> void:
	var design := RoomDesign.new()
	for y in range(2, 11):
		design.set_cell(Vector2i(MIDDLE, y), RoomDesign.Cell.INNER_WALL)
	for x in range(2, 11):
		if x != MIDDLE:
			design.set_cell(Vector2i(x, 2), RoomDesign.Cell.INNER_WALL)
	var room := await boot_room(design)
	await check_arrows_along(room, Vector2i(MIDDLE - 1, MIDDLE), Vector2.RIGHT * PUSH, VERTICAL, "inner wall's left side")
	await check_arrows_along(room, Vector2i(MIDDLE + 1, MIDDLE), Vector2.LEFT * PUSH, VERTICAL, "inner wall's right side")
	await check_arrows_along(room, Vector2i(4, 4), Vector2.UP * PUSH, HORIZONTAL, "inner wall's bottom")
	await check_arrows_along(room, Vector2i(4, 1), Vector2.DOWN * PUSH, HORIZONTAL, "inner wall's top")

# Flying along the top wall doesn't let an arrow through the side wall at the end of it, and
# one shot up into the wall it stands under still breaks.
func test_arrows_still_break_on_walls_in_their_way() -> void:
	var room := await boot_room(RoomDesign.new())
	push_player(room, Vector2i(MIDDLE, 0), Vector2.UP * PUSH)
	var left := await fire_arrow(Direction.LEFT)
	await frames(CROSS_FRAMES)
	expect(!flying(left), "an arrow along the top wall breaks on the left wall")
	var up := await fire_arrow(Direction.UP)
	await frames(FLY_FRAMES)
	expect(!flying(up), "an arrow shot up into the top wall breaks")
	push_player(room, Vector2i(MIDDLE, MIDDLE), Vector2.ZERO)
	var right := await fire_arrow(Direction.RIGHT)
	await frames(CROSS_FRAMES)
	expect(!flying(right), "an arrow across the room breaks on the right wall")

# Every kind of shot, fired from where the player stands right under the top wall, flies along it.
func test_every_shot_flies_along_a_wall_it_starts_in() -> void:
	var room := await boot_room(RoomDesign.new())
	push_player(room, Vector2i(MIDDLE, 0), Vector2.UP * PUSH)
	var spot := player().global_position
	push_player(room, Vector2i(MIDDLE, RoomDesign.SIZE - 1), Vector2.ZERO) # Out of the shots' way
	for path in SHOTS:
		for direction in HORIZONTAL:
			await clear_shots()
			var shot: Projectile = (load(path) as PackedScene).instantiate()
			room.add_child(shot)
			shot.global_position = spot
			shot.direction = direction
			await frames(FLY_FRAMES)
			expect(flying(shot), "%s fired %s along the top wall flies on" % [path.get_file(), direction])
