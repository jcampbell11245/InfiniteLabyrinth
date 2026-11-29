extends "res://tools/tests/test_case.gd"

# How far goblins and knights see (MeleeEnemy.is_detected): only the detection_radius set in
# the room creator counts, so a small circle really means a short-sighted enemy. Orcs used to
# carry a fixed detection area from the goblin scene, scaled up, that saw about 190 px ahead
# whatever radius the room gave them.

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
