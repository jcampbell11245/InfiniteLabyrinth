extends "res://tools/tests/test_case.gd"

# Metal bars (SpecialTiles, RoomDesign.Cell.BARS): the player and enemies are stopped by them
# like a wall, every kind of shot flies through, enemies see the player through them unless
# the bars (with the walls) cut them off from the player, and a group of bar cells is drawn
# with bars only round its outside.

const MIDDLE := 6 # Floor row and column through the middle of the room
const PUSH := 200.0 # Pixels: far enough to cross the bars from a couple of cells away
const CROSS_FRAMES := 180 # Long enough for any shot to cross the room
const SHOTS: Array[String] = [
	"res://src/projectiles/Arrow.tscn",
	"res://src/projectiles/MagicBlast.tscn",
	"res://src/projectiles/Rock.tscn",
	"res://src/projectiles/Fireball.tscn",
	"res://src/projectiles/Laser.tscn",
	"res://src/projectiles/TankMissile.tscn",
	"res://src/projectiles/TrapArrow.tscn",
]
const ENEMY_AT := Vector2i(4, MIDDLE) # Faces right, towards the bars
const WIDE_RADIUS := 160.0 # Reaches every square these tests put the player on

func boot_design(design: RoomDesign) -> Room:
	autoload("Tuning").pilot_spawn_chance = 0.0
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func player() -> Player:
	return autoload("Game").player

func frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

func layer(room: Room) -> SpecialTiles:
	return room.get_node(SpecialTiles.NODE_NAME)

# `design` with bars down column `x` from row `top` to row `bottom`.
func bars_column(design: RoomDesign, x: int, top := 0, bottom := RoomDesign.SIZE - 1) -> RoomDesign:
	for y in range(top, bottom + 1):
		design.set_cell(Vector2i(x, y), RoomDesign.Cell.BARS)
	return design

# Global x of the left edge of floor column `x`.
func column_left(room: Room, x: int) -> float:
	return room.to_global(Vector2(RoomDesign.tile_cell(Vector2i(x, 0))) * Room.CELL_SIZE).x

func is_bars_body(collision: KinematicCollision2D) -> bool:
	var body := collision.get_collider() as CollisionObject2D if collision != null else null
	return body != null && body.get_collision_layer_value(Constants.Layer.BARS)

func test_bars_export_and_import() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.BARS)
	design.set_cell(Vector2i(1, 0), RoomDesign.Cell.BARS)
	var text := design.to_text()
	var grid_row := text.split("grid:\n")[1].split("\n")[0]
	expect(grid_row.begins_with("||."), "bars export as |: " + grid_row)
	var read := RoomDesign.new()
	expect_equal(read.read_text(text), "", "the export reads back")
	expect_equal(read.get_cell(Vector2i(1, 0)), RoomDesign.Cell.BARS, "as bars")
	expect(!RoomDesign.is_walkable(RoomDesign.Cell.BARS), "bars aren't walkable")
	expect(!RoomDesign.can_stand_on("goblin", RoomDesign.Cell.BARS), "a goblin can't be put on bars")
	expect(!RoomDesign.can_stand_on("wyrm", RoomDesign.Cell.BARS), "nor can a wyrm")

func test_a_group_of_bars_shows_bars_round_its_outside() -> void:
	var design := RoomDesign.new()
	for index: Vector2i in [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]:
		design.set_cell(index, RoomDesign.Cell.BARS)
	design.set_cell(Vector2i(8, 8), RoomDesign.Cell.BARS)
	var up := 1
	var right := 2
	var down := 4
	var left := 8
	# The side mask of each cell's bar neighbours: bars are drawn along the other sides.
	var expected := {
		Vector2i(3, 3): right | down, Vector2i(4, 3): down | left,
		Vector2i(3, 4): up | right, Vector2i(4, 4): up | left,
		Vector2i(8, 8): 0,
	}
	# As painted for the room creator's preview, and as a playable room has it once loaded.
	var preview := design.build_room()
	var room := await boot_design(design)
	for index: Vector2i in expected:
		var cell := RoomDesign.tile_cell(index)
		var frame: int = SpecialTiles.Frame.BARS + expected[index]
		expect_equal(SpecialTiles.of(preview).get_cell_atlas_coords(0, cell).x, frame,
			"bars painted on %s join their neighbours" % index)
		expect_equal(layer(room).get_cell_atlas_coords(0, cell).x, frame, "and in the room on %s" % index)
		expect_equal(layer(room).painted(cell), SpecialTiles.Frame.BARS, "the room knows %s is bars" % index)
		expect(!layer(room).is_safe(cell), "the player isn't put back on bars after a fall")
	preview.free()
	# A 2x2 group has no bars between its cells: the side of each that faces another is clear.
	var image := SpecialTiles.TEXTURE.get_image()
	var size := Room.CELL_SIZE
	var top_left := Rect2i((SpecialTiles.Frame.BARS + (right | down)) * size, 0, size, size)
	expect(_opaque_in(image, Rect2i(top_left.end.x - 1, size / 2, 1, 1)) == 0,
		"nothing drawn in the middle of the side a cell shares with the group")
	expect(_opaque_in(image, Rect2i(top_left.position.x, 0, size, 1)) > 0, "but bars along its outside")

func _opaque_in(image: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count

func test_bars_stop_the_player_and_enemies() -> void:
	var design := bars_column(RoomDesign.new(), MIDDLE)
	design.set_object(Vector2i(2, 2), "goblin")
	design.set_object(Vector2i(2, 10), "wyrm")
	var room := await boot_design(design)
	var start := room.to_global(RoomDesign.cell_centre(Vector2i(MIDDLE - 2, MIDDLE))) - Player.FEET
	player().global_position = start
	var collision := player().move_and_collide(Vector2.RIGHT * PUSH)
	expect(is_bars_body(collision), "the player walks into the bars")
	expect(player().global_position.x + Player.FEET.x <= column_left(room, MIDDLE) + 0.5,
		"and is stopped at them")
	for child in room.get_children():
		var enemy := child as Enemy
		if enemy == null:
			continue
		var from := Transform2D(0, room.to_global(RoomDesign.cell_centre(Vector2i(MIDDLE - 2, 4))))
		var hit := KinematicCollision2D.new()
		expect(enemy.test_move(from, Vector2.RIGHT * PUSH, hit) && is_bars_body(hit),
			"a %s is stopped by the bars" % enemy.name)
	expect(!room.nav().is_open(RoomDesign.cell_centre(Vector2i(MIDDLE, 3))), "enemies don't path through bars")

func test_every_shot_flies_through_bars() -> void:
	var room := await boot_design(bars_column(RoomDesign.new(), MIDDLE))
	var beyond := column_left(room, MIDDLE + 1) + Room.CELL_SIZE / 2.0
	player().global_position = room.to_global(RoomDesign.cell_centre(Vector2i(0, RoomDesign.SIZE - 1))) - Player.FEET
	for path in SHOTS:
		for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
			node.queue_free()
		var shot: Projectile = (load(path) as PackedScene).instantiate()
		room.add_child(shot)
		shot.global_position = room.to_global(RoomDesign.cell_centre(Vector2i(MIDDLE - 3, 3)))
		shot.direction = Direction.RIGHT
		var furthest := shot.global_position.x
		for i in CROSS_FRAMES:
			await tree.physics_frame
			if !is_instance_valid(shot) || shot._hit:
				break
			furthest = maxf(furthest, shot.global_position.x)
			if furthest > beyond:
				break
		expect(furthest > beyond, "%s flies through the bars" % path.get_file())
		if is_instance_valid(shot):
			shot.queue_free()

func test_the_players_arrow_flies_through_bars() -> void:
	var room := await boot_design(bars_column(RoomDesign.new(), MIDDLE))
	player().global_position = room.to_global(RoomDesign.cell_centre(Vector2i(MIDDLE - 2, MIDDLE))) - Player.FEET
	player().direction = Direction.RIGHT
	player()._fire_arrow(false)
	player().knockback = Vector2.ZERO
	var arrow: Projectile = null
	for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
		arrow = node as Projectile
	expect(arrow != null, "an arrow was shot")
	if arrow == null:
		return
	var beyond := column_left(room, MIDDLE + 1) + Room.CELL_SIZE / 2.0
	for i in CROSS_FRAMES:
		await tree.physics_frame
		if !is_instance_valid(arrow) || arrow._hit || arrow.global_position.x > beyond:
			break
	expect(is_instance_valid(arrow) && arrow.global_position.x > beyond, "the player's arrow flies through the bars")

# --- Seeing through bars ---

# A room with one `kind` facing right at ENEMY_AT, seeing WIDE_RADIUS, in `design`.
func boot_watcher(kind: String, design: RoomDesign) -> Enemy:
	design.set_object(ENEMY_AT, kind)
	design.set_radius(ENEMY_AT, WIDE_RADIUS)
	var room: Room = await boot_design(design)
	for child in room.get_children():
		if child is Enemy && "noticed" in child:
			return child
	return null

func stand_player_on(enemy: Enemy, index: Vector2i) -> void:
	player().global_position = enemy.room.to_global(RoomDesign.cell_centre(index)) - Player.FEET
	await frames(5)

func test_an_enemy_sees_the_player_through_bars() -> void:
	# A short run of bars, with floor round both ends: the goblin could walk round.
	var enemy := await boot_watcher("goblin", bars_column(RoomDesign.new(), MIDDLE, MIDDLE - 1, MIDDLE + 1))
	expect(enemy != null, "goblin was made")
	if enemy == null:
		return
	var nav := enemy.room.nav()
	expect(nav.has_line_of_sight(RoomDesign.cell_centre(ENEMY_AT), RoomDesign.cell_centre(Vector2i(8, MIDDLE))),
		"bars don't block sight")
	await stand_player_on(enemy, Vector2i(8, MIDDLE)) # Straight behind the bars
	expect(enemy.get("noticed"), "a goblin sees a player through bars it could walk round")

func test_an_enemy_walled_off_by_bars_ignores_the_player() -> void:
	var enemy := await boot_watcher("goblin", bars_column(RoomDesign.new(), MIDDLE))
	if enemy == null:
		expect(false, "goblin was made")
		return
	await stand_player_on(enemy, Vector2i(8, MIDDLE)) # In plain sight, but no way to them
	expect(!enemy.get("noticed"), "a goblin doesn't notice a player bars cut it off from")
	await stand_player_on(enemy, Vector2i(MIDDLE - 1, MIDDLE)) # Its own side
	expect(enemy.get("noticed"), "a goblin notices a player on its own side of the bars")

func test_a_flyer_walled_off_by_bars_ignores_the_player() -> void:
	var enemy := await boot_watcher("wyrm", bars_column(RoomDesign.new(), MIDDLE))
	if enemy == null:
		expect(false, "wyrm was made")
		return
	await stand_player_on(enemy, Vector2i(8, MIDDLE))
	expect(!enemy.get("noticed"), "a wyrm doesn't notice a player bars cut it off from")

func test_a_flyer_sees_through_bars_it_could_fly_round() -> void:
	# Bars with a gap at the bottom, and pits under the gap: a flyer can still get round.
	var design := bars_column(RoomDesign.new(), MIDDLE, 0, RoomDesign.SIZE - 2)
	design.set_cell(Vector2i(MIDDLE, RoomDesign.SIZE - 1), RoomDesign.Cell.PIT)
	var enemy := await boot_watcher("wyrm", design)
	if enemy == null:
		expect(false, "wyrm was made")
		return
	await stand_player_on(enemy, Vector2i(8, MIDDLE))
	expect(enemy.get("noticed"), "a wyrm notices a player through bars it could fly round")
