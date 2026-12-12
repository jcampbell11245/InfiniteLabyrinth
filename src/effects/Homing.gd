class_name Homing
extends RefCounted

# Steering shared by everything that flies into a target: loot homing on the player
# (Pickup, FloatingPickup) and coins a troll steals (StolenCoin).
#
# The old steering added acceleration with no top speed and turned a fixed fraction of the
# angle each frame, keeping the speed. A fast coin that just missed the player (it could
# jump past the collect radius in one frame) kept all its speed sideways and only turned
# slowly, so it circled the player, sometimes for seconds, before drifting in. Here speed
# is capped, the velocity is blended towards "straight at the target" (which bleeds off
# the sideways part instead of rotating it), and arrival is checked along the whole of
# the frame's movement, so a coin can't step over the target.

# Returns the new velocity for something at `to_target` from its target. `accel` is
# pixels/sec² of speed gained, `max_speed` caps it and `turn_rate` (per second) is how fast
# the velocity swings round to point at the target, independent of frame rate.
static func steer(velocity: Vector2, to_target: Vector2, accel: float, max_speed: float,
		turn_rate: float, delta: float) -> Vector2:
	var distance := to_target.length()
	if distance < 0.001:
		return velocity
	var direction := to_target / distance
	# Turn first (the lerp shortens the sideways part rather than keeping its speed), then
	# accelerate in full: blending the acceleration too would scale it by the turn weight
	# and so by the frame rate.
	var weight := 1.0 - exp(-turn_rate * delta)
	var turned := velocity.lerp(direction * velocity.length(), weight)
	return (turned + direction * accel * delta).limit_length(max_speed)

# Whether moving by `step` from `from` passes within `radius` of `target` at any point.
static func reaches(from: Vector2, step: Vector2, target: Vector2, radius: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(target, from, from + step)
	return closest.distance_to(target) < radius
