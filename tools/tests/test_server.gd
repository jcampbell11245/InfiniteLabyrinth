extends "res://tools/tests/test_case.gd"

# Servers (Server.gd, ServerBuff.gd): each test plays a one-room design with a server and a
# goblin or two, as the room creator's play-test does, with the enemies frozen so they stay
# where they were put. Boosts are reread by calling refresh_buffs, which a frozen enemy's
# watcher doesn't do by itself.

const SERVER_AT := Vector2i(6, 6)
const NEAR := Vector2i(7, 6) # One cell from the server: inside its default circle
const FAR := Vector2i(12, 0) # Out of the default 5-cell circle

func boot_design(design: RoomDesign) -> Room:
	autoload("Tuning").freeze_enemies = true
	autoload("Tuning").floor_server_chance_max = 0.0 # No server turns silver unless a test says so
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

# The design's enemies once it's playing: the server, and goblins by floor cell.
func find_server(room: Room) -> Server:
	for child in room.get_children():
		if child is Server:
			return child
	return null

func goblin_at(room: Room, index: Vector2i) -> Enemy:
	var at := RoomDesign.object_origin("goblin", index)
	for child in room.get_children():
		if child is Enemy && !(child is Server) && (child as Enemy).position.distance_to(at) < 1.0:
			return child
	return null

# A room with a server boosting `buff` and goblins near it and far from it.
func boot_server(buff: String, whole_room := false) -> Room:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, buff)
	design.set_server_whole_room(SERVER_AT, whole_room)
	design.set_object(NEAR, "goblin")
	design.set_object(FAR, "goblin")
	design.clear_by = "enemies"
	return await boot_design(design)

func refresh(room: Room) -> void:
	for child in room.get_children():
		if child is Enemy:
			(child as Enemy).refresh_buffs()

# Hits `enemy` with the sword `times` times, clearing its invincibility between.
func sword_hits(enemy: Enemy, times: int) -> void:
	for i in times:
		enemy.invincibility_cooldown.stop()
		enemy.take_damage(Direction.RIGHT, autoload("Game").player.sword_damage())

func test_breaks_in_three_sword_hits_and_doesnt_count_towards_clearing() -> void:
	var room := await boot_server("attack")
	var server := find_server(room)
	expect(server != null, "the server is in the room")
	expect_equal(room.enemy_count, 2, "only the two goblins count towards clearing")
	sword_hits(server, 2)
	expect(server.health > 0, "two hits leave it standing")
	sword_hits(server, 1)
	expect(server.health <= 0 && server.is_queued_for_deletion(), "the third hit breaks it")
	expect_equal(room.enemy_count, 2, "breaking it clears nothing")

func test_one_swing_hits_it_once() -> void:
	var room := await boot_server("attack")
	var server := find_server(room)
	var player: Player = autoload("Game").player
	player.swing_started_frame = 1000
	server._on_player_sword(Direction.RIGHT)
	var after_one := server.health
	server.invincibility_cooldown.stop() # As if the sword were still out when it wore off
	server._on_player_sword(Direction.RIGHT)
	expect_equal(server.health, after_one, "the same swing doesn't hit it again")
	player.swing_started_frame = 1030
	server.invincibility_cooldown.stop()
	server._on_player_sword(Direction.RIGHT)
	expect(server.health < after_one, "the next swing does")

func test_one_spin_hits_it_once() -> void:
	var room := await boot_server("attack")
	var server := find_server(room)
	var player: Player = autoload("Game").player
	player.spin_started_frame = 1000
	server.spin_hit()
	var after_one := server.health
	server.invincibility_cooldown.stop() # The spin outlasts its invincibility
	server.spin_hit()
	expect_equal(server.health, after_one, "the same spin doesn't hit it again")
	expect(after_one > 0, "and it's still standing after one spin")

# --- Walls between it and a hit ---

# A room with one server and `walls` cells of inner wall.
func boot_walled(walls: Array[Vector2i]) -> Server:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	for wall in walls:
		design.set_cell(wall, RoomDesign.Cell.INNER_WALL)
	var room := await boot_design(design)
	autoload("Tuning").freeze_enemies = false # A frozen enemy's hurtbox is off
	var server := find_server(room)
	server.apply_tuning()
	return server

# Puts the player on floor cell `index`, pressed `towards` as far as they'll go, facing `facing`.
func stand(index: Vector2i, towards: Vector2, facing: String) -> void:
	var player: Player = autoload("Game").player
	var room: Room = autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)
	player.global_position = room.to_global(RoomDesign.cell_centre(index)) - Player.FEET
	player.force_update_transform()
	player.move_and_collide(towards * Room.CELL_SIZE)
	player.direction = facing
	for i in 3:
		await tree.physics_frame

# True if a real swing by the player where they stand hurts `server`.
func swing_hurts(server: Server) -> bool:
	var player: Player = autoload("Game").player
	while !player.can_swing(): # Done with the last swing
		await tree.physics_frame
	server.health = 3.0 # So it never breaks
	var before := server.health
	Input.action_press("melee_attack")
	await tree.physics_frame
	await tree.physics_frame
	Input.action_release("melee_attack")
	await wait_real(0.5)
	return server.health < before

func spin_hurts(server: Server) -> bool:
	server.health = 3.0
	var before := server.health
	autoload("Game").player._start_spin()
	await wait_real(0.5)
	return server.health < before

const ABOVE := SERVER_AT + Vector2i.UP

func test_sword_and_spin_dont_reach_it_through_a_wall() -> void:
	var server := await boot_walled([ABOVE])
	await stand(ABOVE + Vector2i.UP, Vector2.DOWN, Direction.DOWN)
	expect(!await swing_hurts(server), "a swing down onto the wall above it")
	expect(!await spin_hurts(server), "a spin above the wall")
	await stand(ABOVE + Vector2i.LEFT, Vector2.RIGHT, Direction.RIGHT)
	expect(!await swing_hurts(server), "a swing into the side of the wall above it")

func test_sword_still_hits_it_with_a_wall_behind() -> void:
	var server := await boot_walled([ABOVE, ABOVE + Vector2i.LEFT, ABOVE + Vector2i.RIGHT])
	await stand(SERVER_AT + Vector2i.LEFT, Vector2.UP, Direction.RIGHT) # Hugging the wall
	expect(await swing_hurts(server), "from its left")
	await stand(SERVER_AT + Vector2i.DOWN, Vector2.UP, Direction.UP)
	expect(await swing_hurts(server), "from below")
	expect(await spin_hurts(server), "a spin from below")

func test_sword_hits_it_with_no_wall_about() -> void:
	var server := await boot_walled([])
	await stand(ABOVE, Vector2.DOWN, Direction.DOWN)
	expect(await swing_hurts(server), "a swing down from above")

# Fires an arrow right across column SERVER_AT.x, shot by a player with their feet at the
# bottom of row `row` (or the top, if `high`). True if it hurt `server`.
func arrow_hurts(server: Server, row: int, high := false) -> bool:
	var before := server.health
	var player: Player = autoload("Game").player
	await stand(Vector2i(SERVER_AT.x - 3, row), Vector2.UP if high else Vector2.DOWN, Direction.RIGHT)
	player._fire_arrow(false)
	await wait_real(0.8)
	return server.health < before

func test_arrows_past_the_far_side_of_a_wall_miss_it() -> void:
	var server := await boot_walled([ABOVE, ABOVE + Vector2i.LEFT, ABOVE + Vector2i.LEFT * 2,
		ABOVE + Vector2i.LEFT * 3, ABOVE + Vector2i.LEFT * 4])
	expect(!await arrow_hurts(server, ABOVE.y - 1), "along the top of the wall")
	expect(await arrow_hurts(server, SERVER_AT.y, true), "along the bottom of the wall")

func test_blasts_dont_reach_it_through_a_wall() -> void:
	var server := await boot_walled([ABOVE])
	var before := server.health
	server.hurt_by_blast(server.feet_position() + Vector2(0, -40), 1.0)
	expect_equal(server.health, before, "from above the wall")
	server.hurt_by_blast(server.feet_position() + Vector2(-20, 0), 1.0)
	expect(server.health < before, "from beside it")

func test_attack_boost_inside_its_circle_only() -> void:
	var room := await boot_server("attack")
	refresh(room)
	var near := goblin_at(room, NEAR)
	var far := goblin_at(room, FAR)
	var base: float = near._base.damage * autoload("Tuning").enemy_damage_multiplier
	expect_equal(near.buff_strength(ServerBuff.Kind.ATTACK), 1.0, "the goblin in the circle has the full boost")
	expect_near(near.damage, base * autoload("Tuning").server_attack_multiplier, 0.001, "its damage is boosted")
	expect_equal(far.buff_strength(ServerBuff.Kind.ATTACK), 0.0, "the goblin outside it has none")
	expect_near(far.damage, base, 0.001, "its damage is normal")
	expect_equal(near.buff_strength(ServerBuff.Kind.DEFENSE), 0.0, "it gives no other boost")
	expect_equal(find_server(room).buff_strength(ServerBuff.Kind.ATTACK), 0.0, "it doesn't boost itself")

func test_whole_room_reaches_every_enemy() -> void:
	var room := await boot_server("attack", true)
	refresh(room)
	expect_equal(goblin_at(room, FAR).buff_strength(ServerBuff.Kind.ATTACK), 1.0, "the far goblin is boosted")

func test_boost_ends_the_moment_it_breaks() -> void:
	var room := await boot_server("attack")
	refresh(room)
	var near := goblin_at(room, NEAR)
	var server := find_server(room)
	sword_hits(server, 3)
	refresh(room)
	expect_equal(near.buff_strength(ServerBuff.Kind.ATTACK), 0.0, "the boost is gone")
	expect_near(near.damage, near._base.damage * autoload("Tuning").enemy_damage_multiplier, 0.001,
		"damage is back to normal")

func test_boost_bar_stays_full() -> void:
	var room := await boot_server("speed")
	refresh(room)
	var near := goblin_at(room, NEAR)
	await wait_real(0.5)
	refresh(room)
	expect_equal(near.buff_strength(ServerBuff.Kind.SPEED), 1.0, "the bar hasn't run down")

func test_defense_boost_cuts_damage_taken() -> void:
	var room := await boot_server("defense")
	refresh(room)
	var near := goblin_at(room, NEAR)
	var before := near.health
	sword_hits(near, 1)
	expect_near(before - near.health,
		autoload("Game").player.sword_damage() * autoload("Tuning").server_defense_multiplier, 0.001,
		"a sword hit does the defense multiplier's share")

func test_speed_boost_speeds_walking_and_attacking() -> void:
	var room := await boot_server("speed")
	refresh(room)
	var near := goblin_at(room, NEAR)
	var boost: float = autoload("Tuning").server_speed_multiplier
	expect_near(near.speed, near._base.speed * autoload("Tuning").enemy_speed_multiplier * boost, 0.001, "walks faster")
	expect_near(near.ground_factor(), boost, 0.001, "attacks (and animates) faster")

func test_floor_server_gives_half_everywhere_else() -> void:
	var room := await boot_server("attack")
	var server := find_server(room)
	server.make_floor_server()
	refresh(room)
	var far := goblin_at(room, FAR)
	expect_equal(far.buff_strength(ServerBuff.Kind.ATTACK), autoload("Tuning").floor_server_strength,
		"outside its circle it gives the floor share")
	expect_near(far.buff_multiplier(ServerBuff.Kind.ATTACK), 1.25, 0.001, "half of the 1.5x boost")
	expect_equal(goblin_at(room, NEAR).buff_strength(ServerBuff.Kind.ATTACK), 1.0,
		"inside it, the full boost (the stronger one wins)")
	sword_hits(server, 3)
	refresh(room)
	expect_equal(far.buff_strength(ServerBuff.Kind.ATTACK), 0.0, "breaking it ends the floor boost")

func test_floor_server_chance_climbs_to_its_cap() -> void:
	expect_near(ServerBuff.floor_server_chance(1), 0.05, 0.0001, "5% on floor 1")
	expect_near(ServerBuff.floor_server_chance(2), 0.10, 0.0001, "10% on floor 2")
	expect_near(ServerBuff.floor_server_chance(8), 0.40, 0.0001, "40% on floor 8")
	expect_near(ServerBuff.floor_server_chance(20), 0.40, 0.0001, "capped at 40%")

# The floor chance is rolled for each server on its own, not once for the whole floor.
func test_each_server_rolls_its_own_floor_chance() -> void:
	var design := RoomDesign.new()
	for x in 8:
		design.set_object(Vector2i(x + 2, 2), "server")
	var room := await boot_design(design)
	var tuning := autoload("Tuning")
	tuning.floor_server_chance_first = 0.5
	tuning.floor_server_chance_max = 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var premium := ServerBuff.roll_floor_servers(room.get_tree(), 1, rng)
	expect(premium.size() > 0 && premium.size() < 8,
		"some of the eight servers turn silver and some don't (%d did)" % premium.size())
	for server in premium:
		expect(server.floor_server, "each one rolled silver is a premium server")

# The banner names each boost once, and wraps rather than running off the screen.
func test_banner_names_the_boosts_and_wraps() -> void:
	var design := RoomDesign.new()
	var buffs := ["attack", "defense", "attack", "random_swap"]
	for x in buffs.size():
		design.set_object(Vector2i(x * 3 + 1, 2), "server")
		design.set_server_buff(Vector2i(x * 3 + 1, 2), buffs[x])
	var room := await boot_design(design)
	var premium: Array[Server] = []
	for child in room.get_children():
		if child is Server:
			premium.append(child)
	expect_equal(FloorBanner.describe(premium),
		"4 premium servers are boosting enemy attack and defense across this floor. "
		+ "Some keep changing their boosts. Destroy them to end it.", "each boost named once")
	expect_equal(FloorBanner.describe(premium.slice(0, 1)),
		"A premium server is boosting enemy attack across this floor. Destroy it to end it.", "one server")
	var banner := FloorBanner.show_for(room, premium)
	for i in 2:
		await room.get_tree().process_frame
	var panel := banner.get_child(0).get_child(0) as Control
	expect(panel.size.x < 1920, "the banner fits across the screen (%d px)" % panel.size.x)
	banner.queue_free()

func test_random_picks_from_its_pool_and_swap_keeps_switching() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, ServerBuff.RANDOM_SWAP)
	design.set_server_pool(SERVER_AT, "attack", false)
	var room := await boot_design(design)
	var server := find_server(room)
	var pool := [ServerBuff.Kind.DEFENSE, ServerBuff.Kind.SPEED]
	expect(server.kind in pool, "it starts on a boost from its pool")
	var first := server.kind
	server._swap()
	expect(server.kind in pool && server.kind != first, "a swap moves to the other boost in its pool")
	expect_equal(server.area_color(), ServerBuff.SWAP_COLOR, "its tint stays pink whatever it gives")

func test_invincibility_is_not_in_default_random_pool() -> void:
	expect(!ServerBuff.RANDOM_POOL.has(ServerBuff.Kind.INVINCIBILITY), "random pool excludes invincibility")
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, ServerBuff.RANDOM)
	var room := await boot_design(design)
	var server := find_server(room)
	expect(server.kind != ServerBuff.Kind.INVINCIBILITY, "random pick never gives invincibility by default")

func test_invincibility_server_blocks_hits_until_broken() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, "invincibility")
	design.set_object(NEAR, "goblin")
	design.set_object(FAR, "goblin")
	design.clear_by = "enemies"
	var room := await boot_design(design)
	refresh(room)
	var near := goblin_at(room, NEAR)
	var far := goblin_at(room, FAR)
	var server := find_server(room)
	expect_equal(near.buff_strength(ServerBuff.Kind.INVINCIBILITY), 1.0, "nearby enemy is invincible")
	expect_equal(far.buff_strength(ServerBuff.Kind.INVINCIBILITY), 0.0, "enemy outside the area is not invincible")
	var before := near.health
	sword_hits(near, 3)
	expect_equal(near.health, before, "sword hits do no damage while invincible")
	near.hurt_by_floor(1.0)
	expect_equal(near.health, before, "floor damage does nothing while invincible")
	near.hurt_by_blast(near.global_position + Vector2(10, 0), 1.0)
	expect_equal(near.health, before, "blast damage does nothing while invincible")
	sword_hits(server, 3)
	refresh(room)
	expect_equal(near.buff_strength(ServerBuff.Kind.INVINCIBILITY), 0.0, "invincibility ends when server breaks")
	before = near.health
	sword_hits(near, 1)
	expect(near.health < before, "enemy can be damaged after server breaks")

func test_floor_wide_eligible_off_blocks_premium_floor_boost() -> void:
	var room := await boot_server("attack")
	var server := find_server(room)
	server.floor_wide_eligible = false
	server.make_floor_server() # Simulate being marked premium; strength_on must still refuse floor-wide.
	refresh(room)
	var far := goblin_at(room, FAR)
	expect_equal(far.buff_strength(ServerBuff.Kind.ATTACK), 0.0, "ineligible server gives no floor-wide boost")
	expect_equal(goblin_at(room, NEAR).buff_strength(ServerBuff.Kind.ATTACK), 1.0, "in-area boost still works")

func test_roll_floor_servers_skips_ineligible() -> void:
	var design := RoomDesign.new()
	for x in 4:
		var idx := Vector2i(x + 2, 2)
		design.set_object(idx, "server")
		design.set_server_floor_wide(idx, false)
	var room := await boot_design(design)
	var tuning := autoload("Tuning")
	tuning.floor_server_chance_first = 1.0
	tuning.floor_server_chance_max = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var premium := ServerBuff.roll_floor_servers(room.get_tree(), 1, rng)
	expect_equal(premium.size(), 0, "ineligible servers are never rolled as premium")

func test_roll_floor_servers_skips_invincibility() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, "invincibility")
	design.set_object(FAR, "goblin")
	var room := await boot_design(design)
	var tuning := autoload("Tuning")
	tuning.floor_server_chance_first = 1.0
	tuning.floor_server_chance_max = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var premium := ServerBuff.roll_floor_servers(room.get_tree(), 1, rng)
	expect_equal(premium.size(), 0, "invincibility servers never become premium floor-wide")
	var server := find_server(room)
	expect(!server.floor_server, "invincibility server stays non-premium")
	refresh(room)
	var far := goblin_at(room, FAR)
	expect_equal(far.buff_strength(ServerBuff.Kind.INVINCIBILITY), 0.0, "invincibility gives no off-area floor-wide boost")

func test_invincibility_floor_server_flag_gives_no_off_area_boost() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, "invincibility")
	design.set_object(NEAR, "goblin")
	design.set_object(FAR, "goblin")
	var room := await boot_design(design)
	var server := find_server(room)
	server.make_floor_server() # Safeguard: even if marked premium, invincibility must not spread.
	refresh(room)
	var far := goblin_at(room, FAR)
	expect_equal(far.buff_strength(ServerBuff.Kind.INVINCIBILITY), 0.0, "off-area enemy is not invincible from premium invincibility server")
	expect_equal(goblin_at(room, NEAR).buff_strength(ServerBuff.Kind.INVINCIBILITY), 1.0, "in-area enemy is still protected")

func test_invincible_rocket_slime_survives_own_missile() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_server_buff(SERVER_AT, "invincibility")
	design.set_object(NEAR, "rocket_slime")
	var room := await boot_design(design)
	refresh(room)
	var slime: RocketSlime = null
	for child in room.get_children():
		if child is RocketSlime:
			slime = child
			break
	expect(slime != null, "room has a rocket slime")
	if slime == null:
		return
	var before := slime.health
	slime.hit_by_own_missile()
	expect_equal(slime.health, before, "invincible rocket slime survives its own returned missile")
	expect(!slime.is_queued_for_deletion(), "invincible rocket slime is not killed by own missile")

func test_design_keeps_and_exports_server_settings() -> void:
	var design := RoomDesign.new()
	design.set_object(SERVER_AT, "server")
	design.set_object(NEAR, "goblin")
	expect_equal(design.enemy_count(), 1, "servers aren't counted as enemies to beat")
	var before := design.snapshot()
	design.set_server_buff(SERVER_AT, "defense")
	design.set_radius(SERVER_AT, 60.0)
	design.record(before)
	expect(design.to_text().contains("servers:\n6,6 defense 60"), "the export lists it")
	expect(!design.to_text().contains("detection_radius:\n6,6"), "its radius isn't a detection radius")
	design.undo()
	expect_equal(design.server_at(SERVER_AT).buff, ServerBuff.RANDOM, "undo puts its boost back")
	expect_equal(design.radius_at(SERVER_AT), RoomDesign.SERVER_DEFAULT_RADIUS, "and its radius")
	design.set_server_pool(SERVER_AT, "attack", false)
	design.set_server_pool(SERVER_AT, "defense", false)
	design.set_server_pool(SERVER_AT, "speed", false)
	expect_equal(design.server_at(SERVER_AT).pool, ["speed"], "the last boost in the pool stays")

func test_area_tint_is_on_its_room_and_goes_with_it() -> void:
	var room := await boot_server("defense")
	var server := find_server(room)
	await tree.process_frame
	var area: ServerArea = null
	for child in room.get_children():
		if child is ServerArea:
			area = child
	expect(area != null, "its area is drawn on the room")
	if area == null:
		return
	expect_equal(area._color, ServerBuff.COLORS[ServerBuff.Kind.DEFENSE], "tinted the defense boost's colour")
	expect(area.visible && area.is_visible_in_tree(), "and visible")
	sword_hits(server, 3)
	await tree.process_frame
	expect(!is_instance_valid(area) || area.is_queued_for_deletion(), "it goes when the server breaks")

func test_pixel_ring_stays_inside_its_radius() -> void:
	var pieces := ServerArea.disc_rows(Vector2.ZERO, 50.0)
	expect(!pieces.is_empty(), "a disc has rows")
	var ring := 0
	for piece: Array in pieces:
		var rect: Rect2 = piece[0]
		for corner in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
			expect(corner.length() <= 50.0 + ServerArea.PIXEL * 1.5, "every block is inside the circle")
		if piece[1]:
			ring += 1
	expect(ring > 0, "it has a ring round the edge")
