extends "res://tools/tests/test_case.gd"

# Alternative secondaries (Secondaries): lasting weapons bought in the shop and switched
# there for free. The bow is the default; all four use the same ranged button and one shared
# arrow supply. These tests check ownership, switching, the shop row and each weapon's rule
# (spread, area blast, boomerang and parry), without needing a playtest.

const MAGIC_BLAST := "res://src/projectiles/MagicBlast.tscn"
const ROCK := "res://src/projectiles/Rock.tscn"
const AXE := "res://src/projectiles/Axe.tscn"
const ARROW := "res://src/projectiles/Arrow.tscn"
const FIREBALL := "res://src/projectiles/Fireball.tscn"
const WIZARD := "res://src/enemies/Wizard.tscn"
const TUTORIAL_WIZARD := "res://src/enemies/TutorialWizard.gd"

func test_bow_is_owned_and_the_other_three_cost_50() -> void:
	var save := autoload("SaveData")
	var owned: Array[int] = [Secondaries.Kind.BOW]
	save.owned_secondaries = owned
	save.equipped_secondary = Secondaries.Kind.BOW
	var tuning := autoload("Tuning")
	expect(Secondaries.owned(Secondaries.Kind.BOW), "the bow is owned from the start")
	expect_equal(Secondaries.price(Secondaries.Kind.BOW), 0, "so choosing it is free")
	for kind: int in [Secondaries.Kind.STAFF, Secondaries.Kind.CATAPULT, Secondaries.Kind.AXE]:
		expect(!Secondaries.owned(kind), "kind %d starts unowned" % kind)
		expect_equal(Secondaries.price(kind), roundi(tuning.secondary_price),
			"kind %d is sold for the tuned price" % kind)

func test_buying_equips_and_switching_owned_weapons_is_free() -> void:
	var game := autoload("Game")
	var save := autoload("SaveData")
	game.coins = 200
	save.coins = 200
	var owned: Array[int] = [Secondaries.Kind.BOW]
	save.owned_secondaries = owned
	save.equipped_secondary = Secondaries.Kind.BOW
	var before: int = save.save_calls
	expect_equal(Secondaries.buy(Secondaries.Kind.STAFF), game.Purchase.BOUGHT, "the staff is bought")
	expect_equal(game.coins, 150, "50 coins leave the purse")
	expect_equal(save.coins, 150, "and the banked total")
	expect(Secondaries.owned(Secondaries.Kind.STAFF), "the staff stays owned")
	expect_equal(Secondaries.equipped(), Secondaries.Kind.STAFF, "and is equipped at once")
	expect_equal(game.secondary, Secondaries.Kind.STAFF, "the running floor sees the switch")
	expect_equal(save.save_calls - before, 1, "one save banks the whole purchase")
	expect_equal(Secondaries.select(Secondaries.Kind.BOW), game.Purchase.BOUGHT, "the bow can be selected again")
	expect_equal(game.coins, 150, "which costs nothing")
	expect_equal(game.secondary, Secondaries.Kind.BOW, "and switches back immediately")
	expect(Secondaries.owned(Secondaries.Kind.STAFF), "the staff is still owned after switching")

func test_invalid_saved_secondary_falls_back_to_the_bow() -> void:
	var game := autoload("Game")
	var save := autoload("SaveData")
	game.coins = 100
	var owned: Array[int] = [Secondaries.Kind.BOW, 99]
	save.owned_secondaries = owned
	save.equipped_secondary = 99
	expect_equal(Secondaries.equipped(), Secondaries.Kind.BOW, "a saved kind that doesn't exist is ignored")
	expect_equal(Secondaries.buy(99), game.Purchase.TOO_POOR, "it can't be bought either")
	expect_equal(Secondaries.select(99), game.Purchase.TOO_POOR, "or selected")
	expect_equal(game.coins, 100, "no coins are taken")
	expect_equal(game.secondary, 0, "the running weapon is untouched")

func test_the_equipped_secondary_carries_to_the_next_floor() -> void:
	await boot_floor()
	var game := autoload("Game")
	game.coins = 100
	expect_equal(Secondaries.buy(Secondaries.Kind.AXE), game.Purchase.BOUGHT, "the axe is bought")
	game.finish_floor()
	await boot_floor()
	expect_equal(game.secondary, Secondaries.Kind.AXE, "the axe is equipped on the new floor")
	expect(Secondaries.owned(Secondaries.Kind.AXE), "and still owned")

func test_hud_icon_follows_the_equipped_secondary() -> void:
	await boot_floor()
	var game := autoload("Game")
	expect(!game.camera.has_node("HudLayer/Hud/SecondaryIcon"),
		"there is only the one icon beside the arrow count")
	var icon := game.camera.get_node("HudLayer/Hud/Arrows/Icon") as Sprite2D
	game.secondary = Secondaries.Kind.BOW
	game.secondary_equipped.emit(Secondaries.Kind.BOW)
	expect_equal(icon.texture, Secondaries.ICONS[Secondaries.Kind.BOW], "the bow's arrow icon is shown")
	game.secondary_equipped.emit(Secondaries.Kind.STAFF)
	expect_equal(icon.texture, Secondaries.ICONS[Secondaries.Kind.STAFF], "equipping the staff changes it")

func test_staff_fires_three_blasts_and_spends_one_arrow() -> void:
	await _empty_room()
	var game := autoload("Game")
	game.secondary = Secondaries.Kind.STAFF
	game.arrows = 5
	player().direction = Direction.RIGHT
	await _physics(2)
	Input.action_press("ranged_attack")
	await _physics(3)
	Input.action_release("ranged_attack")
	var shots := _shots(MAGIC_BLAST)
	expect_equal(shots.size(), 3, "a staff shot is a fan of three blasts")
	expect_equal(game.arrows, 4, "one arrow pays for the whole fan")
	if shots.size() == 3:
		var first: Projectile = shots[0]
		var middle: Projectile = shots[1]
		var last: Projectile = shots[2]
		expect(first._heading.y < middle._heading.y && middle._heading.y < last._heading.y,
			"the blasts spread from up to down")
		expect_near(first.speed, autoload("Tuning").staff_speed, 0.01, "they fly at the tuned speed")

func test_staff_fan_adds_up_on_one_enemy() -> void:
	var tuning := autoload("Tuning")
	tuning.staff_spread_degrees = 1.0 # Keep the fan on one goblin to test the damage adding up
	var room := await _room_with_enemies([Vector2i(6, 6)])
	var enemies := _enemies(room)
	if enemies.size() != 1:
		return
	var enemy := enemies[0]
	enemy.health = 20.0
	enemy.speed = 0.0
	stand_on(room, Vector2i(4, 6))
	player().direction = Direction.RIGHT
	var game := autoload("Game")
	game.secondary = Secondaries.Kind.STAFF
	game.arrows = 5
	await _physics(2)
	Input.action_press("ranged_attack")
	await _physics(4)
	Input.action_release("ranged_attack")
	await _physics(20)
	expect_near(enemy.health, 20.0 - tuning.staff_damage * tuning.staff_projectile_count, 0.05,
		"all three blasts of one shot add up on a single enemy")
	expect(enemy.get("noticed") == true, "and still run the goblin's take_damage override")

# The tutorial wizard shrugs off anything but a returned fireball. Blasts must go through its
# take_damage override, not just the base enemy's health subtraction.
func test_staff_blasts_respect_subclass_take_damage_rules() -> void:
	var room := await _empty_room()
	var wizard: Enemy = (load(WIZARD) as PackedScene).instantiate() as Enemy
	wizard.set_script(load(TUTORIAL_WIZARD) as GDScript)
	room.add_child(wizard)
	wizard.global_position = room.to_global(RoomDesign.cell_centre(Vector2i(5, 6)))
	wizard.health = 1.0
	await _physics(1)
	for i in 3:
		wizard.take_volley_damage(Direction.RIGHT, 0.75, 42)
	expect_near(wizard.health, 1.0, 0.01,
		"every blast of a staff fan clanks off a tutorial wizard")

func test_catapult_waits_before_lobbing_a_rock() -> void:
	await _empty_room()
	var game := autoload("Game")
	game.secondary = Secondaries.Kind.CATAPULT
	game.arrows = 5
	autoload("Tuning").catapult_arm_time = 0.1
	Input.action_press("ranged_attack")
	await _physics(1)
	expect_equal(_shots(ROCK).size(), 0, "the rock is held while the catapult arms")
	await _physics(12)
	Input.action_release("ranged_attack")
	expect_equal(_shots(ROCK).size(), 1, "then one rock flies out")
	expect_equal(game.arrows, 4, "the rock costs one shared arrow")

func test_rock_blast_hits_the_impact_square_and_its_neighbours() -> void:
	var impact := Vector2i(5, 6)
	var near: Array[Vector2i] = [Vector2i(5, 6), Vector2i(6, 6), Vector2i(4, 7), Vector2i(6, 7)]
	var far := Vector2i(8, 6)
	var cells: Array[Vector2i] = near.duplicate()
	cells.append(far)
	var room := await _room_with_enemies(cells)
	var enemies := _enemies(room)
	if enemies.size() != near.size() + 1:
		return
	# The goblins wander during the boot frames, further on a slower machine, so each is put
	# back with its feet on its own square before the blast is measured.
	for i in enemies.size():
		var enemy := enemies[i]
		enemy.health = 10.0
		enemy.speed = 0.0
		enemy.global_position += room.to_global(RoomDesign.cell_centre(cells[i])) \
			- enemy.feet_position()
	# Fired player shots live under Overworld, not the room: the blast must still find enemies.
	var rock := (load(ROCK) as PackedScene).instantiate() as RockProjectile
	autoload("Game").overworld.add_child(rock)
	rock.global_position = room.to_global(RoomDesign.cell_centre(impact))
	rock.damage = 3.0
	rock.blast_cells = 1
	rock.explode()
	for i in near.size():
		expect_near(enemies[i].health, 7.0, 0.01,
			"the enemy on square %s is caught in the blast" % str(near[i]))
	expect_near(enemies[-1].health, 10.0, 0.01, "an enemy two squares away is not")
	rock.explode() # A second call from a wall and a timer in one frame must not double it
	for i in near.size():
		expect_near(enemies[i].health, 7.0, 0.01, "one rock only explodes once")

func test_fired_rock_damages_a_direct_hit_enemy_once() -> void:
	var tuning := autoload("Tuning")
	tuning.catapult_arm_time = 0.01
	var room := await _room_with_enemies([Vector2i(6, 6)])
	var enemies := _enemies(room)
	if enemies.size() != 1:
		return
	var enemy := enemies[0]
	enemy.health = 20.0
	enemy.speed = 0.0
	stand_on(room, Vector2i(4, 6))
	player().direction = Direction.RIGHT
	var game := autoload("Game")
	game.secondary = Secondaries.Kind.CATAPULT
	game.arrows = 5
	await _physics(2)
	Input.action_press("ranged_attack")
	await _physics(2)
	Input.action_release("ranged_attack")
	await _physics(60)
	expect_near(enemy.health, 20.0 - tuning.catapult_damage, 0.05,
		"a rock landing on an enemy hurts it once, by the blast alone")

# Throwing down spawns the axe over the player's feet. Its own body must not count as the
# wall that stops it, so all four directions have to leave an axe in flight.
func test_axe_throws_in_all_four_directions() -> void:
	var room := await _empty_room()
	var hero := player()
	var game := autoload("Game")
	var tuning := autoload("Tuning")
	tuning.axe_outbound_time = 2.0
	tuning.axe_range = 400.0
	game.secondary = Secondaries.Kind.AXE
	for throw_dir: String in [Direction.UP, Direction.RIGHT, Direction.DOWN, Direction.LEFT]:
		hero.shoot_cooldown.stop()
		stand_on(room, Vector2i(4, 6))
		hero.direction = throw_dir
		game.arrows = 5
		await _physics(3)
		Input.action_press("ranged_attack")
		await _physics(5)
		Input.action_release("ranged_attack")
		var shots := _shots(AXE)
		expect_equal(shots.size(), 1, "%s throw leaves one axe flying" % throw_dir)
		if shots.is_empty():
			continue
		var axe := shots[0] as AxeProjectile
		if !is_instance_valid(axe):
			continue
		expect_equal(axe.direction, throw_dir, "the axe leaves in the %s direction" % throw_dir)
		expect(!axe._hit, "the thrower isn't treated as a wall on a %s throw" % throw_dir)
		axe.queue_free()
		await _physics(1)

func test_axe_goes_through_enemies_and_a_parry_sends_it_back_harder() -> void:
	var room := await _room_with_enemies([Vector2i(4, 6), Vector2i(7, 6)])
	var tuning := autoload("Tuning")
	tuning.axe_damage = 2.0
	tuning.axe_range = 200.0
	tuning.axe_outbound_time = 2.0
	player().global_position = room.to_global(RoomDesign.cell_centre(Vector2i(1, 6))) - Player.FEET
	player().direction = Direction.RIGHT
	var enemies := _enemies(room)
	if enemies.size() != 2:
		return
	for enemy in enemies:
		enemy.health = 10.0
		enemy.speed = 0.0
	var axe: AxeProjectile = (load(AXE) as PackedScene).instantiate()
	room.add_child(axe)
	axe.global_position = player().global_position + Vector2(5, 0)
	axe.damage = tuning.axe_damage
	axe.speed = tuning.axe_speed
	axe.launch(Direction.RIGHT)
	await _physics(50)
	expect(is_instance_valid(axe), "the axe keeps flying after a hit")
	if !is_instance_valid(axe):
		return
	for enemy in enemies:
		expect_near(enemy.health, 8.0, 0.01, "each enemy in its path takes one hit")
		expect(axe.has_meta("hit_%d" % enemy.get_instance_id()), "and is marked as having hit it")
	var flags := [false]
	axe.parried.connect(func() -> void: flags[0] = true)
	axe._on_player_parry(player())
	expect(flags[0], "a sword parry emits the axe's parried signal")
	expect_near(axe.damage, 4.0, 0.01, "the relaunch does double damage")
	expect_equal(axe.direction, player().direction, "and leaves in the direction the player faces")
	for enemy in enemies:
		expect(!axe.has_meta("hit_%d" % enemy.get_instance_id()),
			"the second flight can hit enemies the first one passed through")

func test_returning_axe_is_caught_by_the_player() -> void:
	var room := await _empty_room()
	var tuning := autoload("Tuning")
	tuning.axe_range = 20.0
	tuning.axe_outbound_time = 2.0
	tuning.axe_recatch_distance = 6.0
	var axe: AxeProjectile = (load(AXE) as PackedScene).instantiate()
	room.add_child(axe)
	axe.global_position = player().global_position
	axe.launch(Direction.RIGHT)
	await _physics(7)
	if !is_instance_valid(axe):
		expect(false, "the axe should still be in the air while returning")
		return
	expect(axe.homing_target == player(), "the axe turns back towards the player")
	axe.global_position = player().global_position + Vector2(1, 0)
	await _physics(2)
	expect(!is_instance_valid(axe), "and vanishes into their hand on the way back")

# The axe looks like a fireball the player hit back (deflectable, not hostile), but no caster
# sent it. A wizard's returner must leave it alone rather than turn it on the player.
func test_casters_do_not_bat_the_axe_back() -> void:
	var room := await _room_with_enemies([Vector2i(5, 6)])
	var enemies := _enemies(room)
	if enemies.size() != 1:
		return
	var tuning := autoload("Tuning")
	tuning.wizard_deflect_miss_chance = 0.0
	tuning.wizard_volley_reaction_time = 0.0
	var axe: AxeProjectile = (load(AXE) as PackedScene).instantiate()
	room.add_child(axe)
	axe.global_position = enemies[0].global_position - Vector2(10, 0)
	axe.direction = Direction.RIGHT
	axe.velocity = Vector2.RIGHT * 100.0
	axe.damage = 1.5
	var returner := FireballReturner.new(enemies[0], 50.0, 50.0, Color.WHITE)
	expect(!returner.try_return(), "a caster does not swing at the thrown axe")
	expect(!axe.hostile_to_player && axe.deflections == 0, "so it stays the player's")

func test_all_four_secondaries_spend_one_shared_arrow() -> void:
	await _empty_room()
	var game := autoload("Game")
	var hero := player()
	autoload("Tuning").catapult_arm_time = 0.01
	for kind: int in [Secondaries.Kind.BOW, Secondaries.Kind.STAFF,
			Secondaries.Kind.CATAPULT, Secondaries.Kind.AXE]:
		game.secondary = kind
		game.arrows = 5
		hero.shoot_cooldown.stop()
		Input.action_press("ranged_attack")
		await _physics(3)
		Input.action_release("ranged_attack")
		if kind == Secondaries.Kind.BOW:
			await _physics(2) # The bow spends when the drawn string is let go
		expect_equal(game.arrows, 4, "%s takes one arrow from the shared count" % Secondaries.NAMES[kind])
		hero.shoot_cooldown.stop()
		await _physics(1)
	Input.action_release("ranged_attack")

# Door blocks are invisible StaticBody2Ds that keep enemies under the arch. Player shots
# used to die against them in hallways; enemy shots should still be stopped. Each shot is
# fired at a block from two squares away (Projectile._check_walls finds it ahead of the shot).
func test_player_shots_pass_door_blockers() -> void:
	var room := await _empty_room()
	var blocker := StaticBody2D.new()
	blocker.name = "DoorBlockerTEST"
	blocker.collision_layer = 1 << (Constants.Layer.TOP_TILES - 1)
	blocker.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2.ONE * Room.CELL_SIZE
	blocker.add_child(shape)
	blocker.position = RoomDesign.cell_centre(BLOCK_AT)
	room.add_child(blocker)
	for path: String in [ARROW, MAGIC_BLAST, ROCK, AXE]:
		var shot: Variant = await _fire_at_block(room, path)
		expect(is_instance_valid(shot) && !shot.is_queued_for_deletion() && !shot._hit,
			"%s flies on through the doorway" % path.get_file())
		if is_instance_valid(shot):
			shot.queue_free()
	var fireball: Variant = await _fire_at_block(room, FIREBALL)
	expect(!is_instance_valid(fireball) || fireball._hit, "an enemy shot still breaks on the block")

const BLOCK_AT := Vector2i(6, 3) # Away from the player, who starts on row 6
const BLOCK_FRAMES := 30 # Long enough for the slowest shot to reach the block, too short to cross the room

# A `path` shot fired right at the block from two squares to its left, BLOCK_FRAMES later.
func _fire_at_block(room: Room, path: String) -> Variant:
	var shot: Projectile = (load(path) as PackedScene).instantiate()
	room.add_child(shot)
	shot.position = RoomDesign.cell_centre(BLOCK_AT - Vector2i(2, 0))
	shot.direction = Direction.RIGHT
	await _physics(BLOCK_FRAMES)
	return shot

func _empty_room() -> Room:
	Overworld.test_design = RoomDesign.new()
	await boot_floor()
	Overworld.test_design = null
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func _room_with_enemies(positions: Array[Vector2i]) -> Room:
	var design := RoomDesign.new()
	for index: Vector2i in positions:
		design.set_object(index, "goblin")
		design.set_facing(index, Direction.LEFT)
		design.set_radius(index, 0.0)
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func player() -> Player:
	return autoload("Game").player

# Stands the player with their feet in the middle of floor cell `index`.
func stand_on(room: Room, index: Vector2i) -> void:
	player().global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET

func _enemies(room: Room) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for child in room.get_children():
		if child is Enemy:
			found.append(child)
	return found

# Player shots are children of Overworld, so the projectile group is the reliable place to
# look for them (RockProjectile joins it in Projectile._ready too).
func _shots(scene: String) -> Array[Node]:
	var found: Array[Node] = []
	for node in tree.get_nodes_in_group(SpecialTiles.PROJECTILE_GROUP):
		if node.scene_file_path == scene:
			found.append(node)
	return found

func _physics(count: int) -> void:
	for i in count:
		await tree.physics_frame
