extends "res://tools/tests/test_case.gd"

# Once a knight's sword comes to rest after a swing (MeleeEnemy.blade_off_frame), the blade
# is harmless: walking into it doesn't hurt the player. That's the pose an unparryable swing
# freezes on for its end lag, and the last pose of an ordinary swing. Before then, while the
# arc is still showing, the blade still hits.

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

func test_walking_into_the_resting_blade_after_an_ordinary_swing_does_no_damage() -> void:
	var knight: MeleeEnemy = await boot_knight()
	await swing_until(knight, false,
		func() -> bool: return knight.animator.frame >= knight.blade_off_frame)
	expect(knight._animation_is("slash") && knight.animator.frame >= knight.blade_off_frame,
		"an ordinary swing with its sword at rest")
	expect(!knight._unparryable, "not a red swing")
	expect(!await walk_into_blade(knight), "walking into the resting blade doesn't hurt")

func test_the_blade_still_hits_while_the_arc_shows() -> void:
	var knight: MeleeEnemy = await boot_knight()
	await swing_until(knight, false,
		func() -> bool: return knight.animator.frame > knight.attack_frame)
	expect(knight.animator.frame > knight.attack_frame
		&& knight.animator.frame < knight.blade_off_frame, "in the follow-through")
	expect(await walk_into_blade(knight), "walking into the arc hurts")
