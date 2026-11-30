extends "res://tools/tests/test_case.gd"

# A knight's blade hits only while the sword is sweeping (attack_frame up to
# MeleeEnemy.blade_off_frame). Once it has swung through and just its trail is fading, or it's
# frozen in an unparryable swing's end lag, walking into it doesn't hurt the player. And after
# a light swing it waits a moment before it can swing again.

const ENEMY_AT := Vector2i(6, 6)

func player() -> Player:
	return autoload("Game").player

func boot_knight() -> MeleeEnemy:
	var design := RoomDesign.new()
	design.set_object(ENEMY_AT, "knight")
	design.set_facing(ENEMY_AT, Direction.LEFT)
	design.set_radius(ENEMY_AT, RoomDesign.RADIUS_MAX)
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	var room: Room = autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)
	for child in room.get_children():
		if child is MeleeEnemy:
			return child
	return null

# Starts a swing (red or not) with the player untouchable, and waits until `reached` says so.
func swing_until(knight: MeleeEnemy, red: bool, reached: Callable) -> void:
	autoload("Tuning").unparryable_chance = 1.0 if red else 0.0
	autoload("Tuning").heavy_end_lag = 5.0
	knight.windup_hold_min = 0.0 # Straight to the strike, so the swing plays out in frames
	knight.windup_hold_max = 0.0
	player().invincibility_cooldown.start(100.0) # Untouchable through the swing itself
	knight._start_swing(true)
	for i in 600:
		if reached.call():
			return
		await tree.physics_frame

# Steps the player away, drops their invincibility, then walks them into the blade for a few
# frames, holding the knight's animation where it is. Returns whether they were hit.
func walk_into_blade(knight: MeleeEnemy) -> bool:
	var playing := knight.animator.is_playing()
	knight.animator.pause()
	player().global_position = knight.global_position + Vector2(0, 400)
	for i in 3:
		await tree.physics_frame
	player().invincibility_cooldown.stop()
	for i in 10:
		player().global_position = knight.hitbox.global_position
		await tree.physics_frame
	if playing:
		knight.animator.play()
	return player().invincibility_cooldown.time_left > 0

func test_walking_into_the_blade_in_end_lag_does_no_damage() -> void:
	var knight: MeleeEnemy = await boot_knight()
	await swing_until(knight, true, knight.in_end_lag)
	expect(knight.in_end_lag(), "frozen after the red swing")
	expect(!await walk_into_blade(knight), "walking into the resting blade doesn't hurt")
	expect(knight.in_end_lag(), "still in end lag")

func test_walking_into_the_fading_trail_does_no_damage() -> void:
	var knight: MeleeEnemy = await boot_knight()
	await swing_until(knight, false,
		func() -> bool: return knight.animator.frame >= knight.blade_off_frame)
	expect(knight._animation_is("slash") && knight.animator.frame >= knight.blade_off_frame,
		"an ordinary swing, swung through")
	expect(!knight._unparryable, "not a red swing")
	expect(!await walk_into_blade(knight), "walking into the trail doesn't hurt")

func test_the_blade_hits_while_sweeping() -> void:
	var knight: MeleeEnemy = await boot_knight()
	await swing_until(knight, false,
		func() -> bool: return knight.animator.frame > knight.attack_frame)
	expect(knight.animator.frame > knight.attack_frame
		&& knight.animator.frame < knight.blade_off_frame, "mid-sweep")
	expect(await walk_into_blade(knight), "walking into the sweep hurts")

# After a light swing, a knight waits Tuning.knight_light_recovery before it can swing again,
# so stepping up to it straight after doesn't walk the player into a fresh swing.
func test_a_light_swing_leaves_a_recovery_before_the_next() -> void:
	var knight: MeleeEnemy = await boot_knight()
	autoload("Tuning").knight_light_recovery = 0.6
	await swing_until(knight, false, func() -> bool: return !knight._animation_is("slash"))
	expect(!knight._animation_is("slash"), "the light swing played out")
	expect(knight.attack_cooldown.time_left > 0.5, "it can't swing again for the recovery")
	player().global_position = knight.hitbox.global_position # Right in front of it
	for i in 20:
		await tree.physics_frame
		expect(!knight._animation_is("slash"), "no fresh swing during the recovery")

func test_a_red_swing_has_no_extra_recovery() -> void:
	var knight: MeleeEnemy = await boot_knight()
	autoload("Tuning").knight_light_recovery = 5.0
	autoload("Tuning").heavy_end_lag = 0.1
	await swing_until(knight, true, func() -> bool: return !knight._animation_is("slash"))
	expect(!knight._animation_is("slash"), "the red swing played out")
	expect(knight.attack_cooldown.time_left < 5.0, "only its end lag, not the light recovery")
