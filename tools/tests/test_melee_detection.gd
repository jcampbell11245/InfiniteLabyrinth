extends "res://tools/tests/test_case.gd"

# How far goblins and knights see (MeleeEnemy.is_detected): only the detection_radius set in
# the room creator counts, so a small circle really means a short-sighted enemy. Orcs used to
# carry a fixed detection area from the goblin scene, scaled up, that saw about 190 px ahead
# whatever radius the room gave them. Walls and stalagmites block their sight, and walkers
# don't notice a player on floor that pits cut off from theirs (Enemy.can_notice_player).

const ENEMY_AT := Vector2i(10, 6) # Faces right, away from the play-test's spawn at (0, 6)
const SMALL_RADIUS := 20.0

func boot_design(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func player() -> Player:
	return autoload("Game").player

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

# A room with one `kind` of melee enemy facing right with a small detection radius.
func boot_short_sighted(kind: String) -> MeleeEnemy:
	autoload("Tuning").pilot_spawn_chance = 0.0
	var design := RoomDesign.new()
	design.set_object(ENEMY_AT, kind)
	design.set_radius(ENEMY_AT, SMALL_RADIUS)
	var room: Room = await boot_design(design)
	for child in room.get_children():
		if child is MeleeEnemy:
			return child
	return null

func check_sees_only_within_radius(kind: String) -> void:
	var enemy := await boot_short_sighted(kind)
	expect(enemy != null, "%s was made" % kind)
	if enemy == null:
		return
	expect_near(enemy.detection_radius, SMALL_RADIUS, 0.01, "%s got the room's radius" % kind)
	# In front, well outside the circle but where the old fixed area reached.
	player().global_position = enemy.global_position + Vector2(SMALL_RADIUS * 3.0, 0)
	await physics_frames(10)
	expect(!enemy.noticed, "%s doesn't see a player in front, outside its radius" % kind)
	# Behind, inside the circle: still sneaked up on.
	player().global_position = enemy.global_position + Vector2(-SMALL_RADIUS * 0.6, 0)
	await physics_frames(5)
	expect(!enemy.noticed, "%s doesn't see a player behind it" % kind)
	# In front, inside the circle.
	player().global_position = enemy.global_position + Vector2(SMALL_RADIUS * 0.6, 0)
	await physics_frames(5)
	expect(enemy.noticed, "%s sees a player in front, within its radius" % kind)

func test_an_orc_sees_only_as_far_as_its_radius() -> void:
	await check_sees_only_within_radius("orc")

func test_a_goblin_sees_only_as_far_as_its_radius() -> void:
	await check_sees_only_within_radius("goblin")

func test_a_knight_sees_only_as_far_as_its_radius() -> void:
	await check_sees_only_within_radius("knight")

# --- Walls and islands ---

const SIGHT_ENEMY_AT := Vector2i(4, 6) # Faces right
const WIDE_RADIUS := 160.0 # Reaches every square these tests put the player on

# A room with one `kind` facing right at SIGHT_ENEMY_AT, seeing WIDE_RADIUS, and `cells`
# painted `cell`.
func boot_with_cells(kind: String, cells: Array[Vector2i], cell: RoomDesign.Cell) -> Enemy:
	autoload("Tuning").pilot_spawn_chance = 0.0
	var design := RoomDesign.new()
	for index in cells:
		design.set_cell(index, cell)
	design.set_object(SIGHT_ENEMY_AT, kind)
	design.set_radius(SIGHT_ENEMY_AT, WIDE_RADIUS)
	var room: Room = await boot_design(design)
	for child in room.get_children():
		if child is Enemy && "noticed" in child:
			return child
	return null

# Puts the player's feet on floor square `index` and lets a few physics frames run.
func stand_player_on(enemy: Enemy, index: Vector2i) -> void:
	player().global_position = enemy.room.to_global(RoomDesign.cell_centre(index)) - Player.FEET
	await physics_frames(5)

func test_a_wall_hides_the_player() -> void:
	var wall: Array[Vector2i] = [Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7)]
	var enemy := await boot_with_cells("goblin", wall, RoomDesign.Cell.INNER_WALL)
	expect(enemy != null, "goblin was made")
	if enemy == null:
		return
	await stand_player_on(enemy, Vector2i(8, 6)) # Straight behind the wall
	expect(!enemy.get("noticed"), "a goblin doesn't see a player behind a wall")
	await stand_player_on(enemy, Vector2i(8, 10)) # Round its end, in plain sight
	expect(enemy.get("noticed"), "a goblin sees a player with no wall in the way")

func test_a_stalagmite_hides_the_player() -> void:
	var rock: Array[Vector2i] = [Vector2i(6, 6)]
	var enemy := await boot_with_cells("knight", rock, RoomDesign.Cell.STALAGMITE)
	if enemy == null:
		expect(false, "knight was made")
		return
	await stand_player_on(enemy, Vector2i(8, 6))
	expect(!enemy.get("noticed"), "a knight doesn't see a player behind a stalagmite")

func pit_column() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in RoomDesign.SIZE:
		cells.append(Vector2i(7, y))
	return cells

func test_a_walker_ignores_a_player_on_another_island() -> void:
	var enemy := await boot_with_cells("goblin", pit_column(), RoomDesign.Cell.PIT)
	if enemy == null:
		expect(false, "goblin was made")
		return
	await stand_player_on(enemy, Vector2i(9, 6)) # Across the pits, in plain sight
	expect(!enemy.get("noticed"), "a goblin doesn't notice a player it can't reach")
	await stand_player_on(enemy, Vector2i(6, 6)) # Its own side
	expect(enemy.get("noticed"), "a goblin notices a player on its own floor")

func test_a_flyer_sees_across_pits() -> void:
	var enemy := await boot_with_cells("wyrm", pit_column(), RoomDesign.Cell.PIT)
	if enemy == null:
		expect(false, "wyrm was made")
		return
	await stand_player_on(enemy, Vector2i(9, 6))
	expect(enemy.get("noticed"), "a wyrm notices a player across the pits")

# --- Alerting the room (Enemy._alert_pack) ---

# Three goblins in a row, each 3 tiles (72 px) from the next: inside Tuning.alert_radius of
# their neighbours, outside it of the far one. They face right, away from the player.
const PACK_AT: Array[Vector2i] = [Vector2i(5, 6), Vector2i(8, 6), Vector2i(11, 6)]

func test_an_alert_is_not_passed_on() -> void:
	autoload("Tuning").pilot_spawn_chance = 0.0
	var design := RoomDesign.new()
	for index in PACK_AT:
		design.set_object(index, "goblin")
		design.set_radius(index, SMALL_RADIUS)
	var room: Room = await boot_design(design)
	var pack: Array[MeleeEnemy] = []
	for child in room.get_children():
		if child is MeleeEnemy:
			pack.append(child)
	pack.sort_custom(func(a: MeleeEnemy, b: MeleeEnemy) -> bool: return a.position.x < b.position.x)
	expect_equal(pack.size(), 3, "three goblins were made")
	if pack.size() != 3:
		return
	await physics_frames(5)
	expect(!pack.any(func(e: MeleeEnemy) -> bool: return e.noticed), "nobody has noticed yet")
	pack[0].noticed = true # As if it saw the player: it alerts its neighbour
	await physics_frames(10)
	expect(pack[1].noticed, "the goblin next to it is alerted")
	expect(!pack[2].noticed, "the alerted goblin doesn't pass the alert on to the far one")
