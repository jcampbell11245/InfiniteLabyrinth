extends "res://tools/tests/test_case.gd"

# Rocket slimes (missile volleys onto a reticle; a countered missile kills its slime) and tank
# slimes (a rocket volley, or a charged, straight, parryable tank missile).

func boot_design(design: RoomDesign) -> Room:
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

static func first(room: Room, type: Variant) -> Node:
	for child in room.get_children():
		if is_instance_of(child, type) && !child.is_queued_for_deletion():
			return child
	return null

# A room with one slime of `kind` in it, quiet: anything it fired while the floor booted is
# gone and it won't attack on its own during the test.
func quiet_slime(kind: String) -> Slime:
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), kind)
	var room: Room = await boot_design(design)
	var slime: Slime = first(room, Slime)
	slime.reset_to_spawn()
	slime.attack_cooldown.start(100.0)
	for child in room.get_children():
		if child is Projectile:
			child.free()
	return slime

# One of `slime`'s missiles, aimed at the player and about to land.
func falling_missile(slime: RocketSlime) -> RocketMissile:
	var missile: RocketMissile = (load(RocketSlime.MISSILE_SCENE) as PackedScene).instantiate()
	slime.room.add_child(missile)
	missile.launch(slime)
	missile._set_state(RocketMissile.State.FALLING)
	missile.global_position = autoload("Game").player.global_position
	return missile

func test_a_rocket_slime_fires_a_volley_of_missiles() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	var tuning := autoload("Tuning")
	slime._shoot()
	expect_equal(slime.live_missiles().size(), 1, "the first missile goes up at once")
	expect_equal(slime.volley_left(), tuning.rocket_volley_size - 1, "the rest are still to come")
	await wait_real(tuning.rocket_volley_interval * tuning.rocket_volley_size + 0.1)
	expect_equal(slime.live_missiles().size(), tuning.rocket_volley_size, "the whole volley is out")
	expect(!slime._can_attack(), "no new volley while this one is out")

func test_a_missile_hurts_the_player_in_its_circle() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	var player: Player = autoload("Game").player
	falling_missile(slime).explode(true)
	expect(player.invincibility_cooldown.time_left > 0, "the player was hit")

func test_a_missile_spares_a_player_outside_its_circle_or_rolling() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	var player: Player = autoload("Game").player
	var missile := falling_missile(slime)
	missile.global_position = player.global_position \
		+ Vector2(autoload("Tuning").rocket_blast_radius + 5, 0)
	missile.explode(true)
	expect_equal(player.invincibility_cooldown.time_left, 0.0, "out of the circle: not hit")
	player.rolling.start(1.0)
	falling_missile(slime).explode(true)
	expect_equal(player.invincibility_cooldown.time_left, 0.0, "rolling: not hit")
	player.rolling.stop()

func test_only_a_swing_after_the_twinkle_counters() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	var missile := falling_missile(slime)
	var at := missile.global_position
	expect(!missile.swing_counters(5000, true, at), "no counter before the twinkle shows")
	missile._twinkled_at = 1000
	expect(!missile.swing_counters(999, true, at), "a swing begun before the twinkle is early")
	expect(missile.swing_counters(1001, true, at), "a swing begun after it counters")
	expect(!missile.swing_counters(1001, false, at), "the sword has to be out")
	var far := at + Vector2(autoload("Tuning").rocket_blast_radius \
		+ autoload("Tuning").rocket_counter_reach + 5, 0)
	expect(!missile.swing_counters(1001, true, far), "out of reach: no counter")

func test_a_countered_missile_kills_its_slime() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	var missile := falling_missile(slime)
	missile.counter()
	expect_equal(missile.state, RocketMissile.State.RETURNING, "it heads back")
	await wait_real(autoload("Tuning").rocket_return_time + 0.4)
	expect(!is_instance_valid(slime) || slime.is_queued_for_deletion(), "the slime is dead")

func test_a_missile_that_lands_calls_off_the_rest_of_the_volley() -> void:
	var slime: RocketSlime = await quiet_slime("rocket_slime")
	slime._shoot()
	var launched := slime.live_missiles()
	slime.landed_hit()
	expect_equal(slime.volley_left(), 0, "no more are launched")
	for missile in launched:
		expect(missile.is_queued_for_deletion(), "the one still out fizzles")
	await tree.process_frame
	expect(slime.live_missiles().is_empty(), "and is gone from its list once freed")

func test_the_tank_charges_then_fires_a_straight_missile() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	autoload("Tuning").tank_volley_chance = 0.0 # The cannon, not a volley
	var player: Player = autoload("Game").player
	player.global_position = tank.global_position + Vector2(-100, 30)
	tank._start_attack()
	await wait_real(0.45) # Past the frames before the charge
	expect(tank.is_charging(), "the cannon is charging")
	expect(first(tank.room, Projectile) == null, "nothing fired yet")
	await wait_real(autoload("Tuning").tank_charge_time - 0.1)
	var missile: TankMissile = null
	for i in 30: # Catch it the frame it's out: it's fast
		await tree.physics_frame
		missile = first(tank.room, TankMissile)
		if missile != null:
			break
	expect(missile != null, "it fired")
	if missile == null:
		return
	expect(missile.homing_target == null, "the missile doesn't home")
	var heading := missile._heading
	expect(heading.x < 0 && heading.y > 0, "aimed at the player, down and to the left")
	player.global_position = tank.global_position + Vector2(0, -100)
	for i in 3:
		await tree.physics_frame
	expect(missile._heading.is_equal_approx(heading), "it flies straight on when the player moves")

# Like a wyvern's charge: the spark and the missile come together, and it's timed to reach
# the player as the parry window closes.
func test_the_cannon_missile_is_out_with_the_spark_and_fast() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	var tuning := autoload("Tuning")
	var player: Player = autoload("Game").player
	player.global_position = tank.global_position + Vector2(-120, 0)
	tank._shoot()
	var missile: TankMissile = first(tank.room, TankMissile)
	expect(missile != null, "out at once")
	if missile == null:
		return
	expect(missile.parry_from >= 0, "with its parry window open from the spark")
	expect_near(missile.parry_window, tuning.parry_window, 0.001, "the usual parry window")
	var distance := missile.global_position.distance_to(player.global_position)
	expect_near(missile.speed, clampf(distance / tuning.parry_window, tuning.tank_missile_min_speed,
		tuning.tank_missile_max_speed), 0.5, "fast enough to arrive as the window closes")

# A swing begun in the window from the spark sends it back at the tank, from right across
# the room; one begun before the spark doesn't.
func test_a_swing_on_the_spark_sends_the_cannon_missile_back() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	var player: Player = autoload("Game").player
	player.global_position = tank.global_position + Vector2(-150, 0)
	player.direction = Direction.RIGHT
	tank._shoot()
	var missile: TankMissile = first(tank.room, TankMissile)
	Input.action_press("melee_attack")
	await physics_frames(2)
	Input.action_release("melee_attack")
	for i in 10: # Until the blade is out
		if !is_instance_valid(missile) || !missile.hostile_to_player:
			break
		await tree.physics_frame
	expect(is_instance_valid(missile) && !missile.hostile_to_player, "countered: it's the player's now")
	if !is_instance_valid(missile):
		return
	var to_tank := missile.global_position.direction_to(tank.global_position)
	expect(missile._heading.dot(to_tank) > 0.99, "and flying back at the tank")

func test_a_swing_begun_before_the_spark_does_not_counter() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	var player: Player = autoload("Game").player
	player.global_position = tank.global_position + Vector2(-150, 0)
	player.direction = Direction.RIGHT
	Input.action_press("melee_attack")
	await physics_frames(2)
	Input.action_release("melee_attack")
	tank._shoot()
	var missile: TankMissile = first(tank.room, TankMissile)
	await physics_frames(2)
	expect(!is_instance_valid(missile) || missile.hostile_to_player, "an early swing doesn't send it back")
	for i in 40: # Until it reaches the player
		if !is_instance_valid(missile):
			break
		await tree.physics_frame
	expect(player.invincibility_cooldown.time_left > 0, "nor block it: the player is hit")

# The barrage's window is its own, tighter than an enemy's.
func test_the_barrage_parry_window_is_tighter() -> void:
	var tuning := autoload("Tuning")
	expect(tuning.rocket_parry_window < tuning.parry_window, "tighter than the usual window")
	expect_near(RocketMissile.parry_window(), tuning.rocket_parry_window, 0.001, "and the one it uses")

func test_the_tank_sometimes_fires_a_rocket_volley_instead() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	var tuning := autoload("Tuning")
	tuning.tank_volley_chance = 1.0
	autoload("Game").player.global_position = tank.global_position + Vector2(-100, 30)
	tank._start_attack()
	expect(tank.is_volleying(), "it picked the volley")
	await wait_real(tuning.rocket_volley_interval * tuning.rocket_volley_size + 0.6)
	expect(!tank.is_charging(), "the cannon never charged")
	expect_equal(tank.live_missiles().size(), tuning.rocket_volley_size, "a whole rocket volley is out")
	expect(first(tank.room, Projectile) == null, "and no cannon missile")
	expect(!tank._can_attack(), "no new attack while the volley is out")

func test_a_batted_back_tank_missile_flies_at_the_tank() -> void:
	var tank: TankSlime = await quiet_slime("tank_slime")
	var player: Player = autoload("Game").player
	player.global_position = tank.global_position + Vector2(-100, 0)
	tank._shoot()
	var missile: Projectile = first(tank.room, Projectile)
	missile.global_position = player.global_position + Vector2(10, 0)
	missile.deflect("right")
	expect(!missile.hostile_to_player, "it's the player's now")
	expect_near(missile.damage, autoload("Tuning").tank_missile_reflected_damage, 0.001,
		"it hits for the batted-back damage")
	var to_tank := missile.global_position.direction_to(tank.global_position)
	expect(missile._heading.dot(to_tank) > 0.99, "aimed at the tank")
	expect(missile.homing_target == null, "still not homing")

# A room with two quiet rocket slimes in it (as quiet_slime), and the player well away from the
# room's middle so the open lane's heading is known.
func quiet_pair() -> Array[RocketSlime]:
	var design := RoomDesign.new()
	design.set_object(Vector2i(3, 3), "rocket_slime")
	design.set_object(Vector2i(9, 9), "rocket_slime")
	var room: Room = await boot_design(design)
	var slimes: Array[RocketSlime] = []
	for child in room.get_children():
		if child is RocketSlime && !child.is_queued_for_deletion():
			slimes.append(child)
	for slime in slimes:
		slime.reset_to_spawn()
		slime.attack_cooldown.start(100.0)
	return slimes

func test_a_second_slime_firing_at_once_spreads_round_the_player() -> void:
	var slimes: Array[RocketSlime] = await quiet_pair()
	expect_equal(slimes.size(), 2, "two slimes in the room")
	if slimes.size() < 2:
		return
	var tuning := autoload("Tuning")
	slimes[0]._shoot()
	slimes[1]._shoot()
	expect(!slimes[0].is_spreading(), "the first to fire leads, aimed at the player")
	expect(slimes[1].is_spreading(), "the second spreads its volley")
	expect(slimes[0].live_missiles()[0].aim_offset == Vector2.ZERO, "the lead's missile tracks the player")
	var ring: float = tuning.rocket_spread_ring * tuning.rocket_blast_radius
	expect_near(slimes[1].live_missiles()[0].aim_offset.length(), ring, 0.01,
		"the spread missile tracks a point on the ring round them")

func test_the_spread_ring_always_leaves_a_lane() -> void:
	var tuning := autoload("Tuning")
	for gap_degrees: float in [60.0, 100.0, 180.0]:
		for ring_radii: float in [1.5, 2.0, 3.0]:
			var radius: float = tuning.rocket_blast_radius
			var distance := ring_radii * radius
			var gap := deg_to_rad(gap_degrees)
			var lane := 0.7
			var headings := MissileBarrage.slot_headings(lane, gap, distance, radius)
			var label := "gap %s, ring %s" % [gap_degrees, ring_radii]
			expect(!headings.is_empty(), "some headings: " + label)
			# Walking straight down the lane, from the player out past the ring, no circle is hit.
			for step in 20:
				var point := Vector2.from_angle(lane) * (radius + step * distance / 8.0)
				for heading in headings:
					expect(point.distance_to(Vector2.from_angle(heading) * distance) > radius,
						"the lane is clear: " + label)
			# Outside the lane, neighbouring circles touch: no second way out between them.
			for i in headings.size() - 1:
				var apart := Vector2.from_angle(headings[i]).distance_to(
					Vector2.from_angle(headings[i + 1])) * distance
				expect(apart <= 2.0 * radius + 0.01, "the ring is closed: " + label)

func test_the_lead_passes_on_once_its_volley_is_down() -> void:
	var slimes: Array[RocketSlime] = await quiet_pair()
	if slimes.size() < 2:
		return
	var barrage := MissileBarrage.for_room(slimes[0].room)
	slimes[0]._shoot()
	expect(barrage.lead() == slimes[0], "the first to fire leads")
	slimes[0]._on_reset() # Its volley is called off and its missiles gone
	await tree.process_frame
	slimes[1]._shoot()
	expect(barrage.lead() == slimes[1], "with the lead's volley over, the next to fire leads")
	expect(!slimes[1].is_spreading(), "and aims at the player")

func test_slimes_are_in_the_room_creator() -> void:
	for kind: String in ["rocket_slime", "tank_slime"]:
		expect(RoomDesign.OBJECT_SCENES.has(kind), "%s has a scene" % kind)
		expect(RoomDesign.OBJECT_CHARS.has(kind), "%s has an export character" % kind)
	var design := RoomDesign.new()
	design.set_object(Vector2i(1, 1), "rocket_slime")
	design.set_object(Vector2i(2, 1), "tank_slime")
	expect_equal(design.enemy_count(), 2, "both count towards clearing the room")
