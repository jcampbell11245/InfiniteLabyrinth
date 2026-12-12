extends "res://tools/tests/test_case.gd"

# Homing loot must fly into the player, not circle them. Simulates Homing.steer the way
# Pickup moves (steer, then check the frame's movement for arrival) from awkward starts:
# fast and sideways close by, at several frame rates.

const FRAME_RATES: Array[float] = [30.0, 60.0, 144.0]
const MAX_TIME := 1.0 # Seconds a pickup may take to arrive from these starts

# Seconds until a pickup starting at `offset` from a still player with `velocity` arrives,
# and how far round the player it swung on the way (radians), as [time, swing].
func _fly(offset: Vector2, velocity: Vector2, fps: float) -> Array[float]:
	var tuning := autoload("Tuning")
	var delta := 1.0 / fps
	var position := offset
	var swing := 0.0
	var time := 0.0
	while time < 5.0:
		velocity = Homing.steer(velocity, -position, tuning.pickup_home_accel,
				tuning.pickup_max_speed, tuning.pickup_turn_rate, delta)
		if Homing.reaches(position, velocity * delta, Vector2.ZERO, tuning.pickup_collect_distance):
			return [time, swing]
		var moved := position + velocity * delta
		swing += absf(position.angle_to(moved))
		position = moved
		time += delta
	return [time, swing]

func test_fast_sideways_pickup_comes_straight_in() -> void:
	for fps in FRAME_RATES:
		# Already at top speed, heading past the player just outside the collect distance.
		var result := _fly(Vector2(0, -20), Vector2(450, 0), fps)
		expect(result[0] < MAX_TIME, "arrives within %ss at %d fps (took %s)" % [MAX_TIME, fps, result[0]])
		expect(result[1] < TAU, "doesn't circle the player at %d fps (swung %s rad)" % [fps, result[1]])

func test_slow_pickup_far_away_arrives() -> void:
	for fps in FRAME_RATES:
		var result := _fly(Vector2(150, 80), Vector2(0, 60), fps)
		expect(result[0] < MAX_TIME, "arrives within %ss at %d fps (took %s)" % [MAX_TIME, fps, result[0]])
		expect(result[1] < TAU, "doesn't circle the player at %d fps (swung %s rad)" % [fps, result[1]])

func test_cannot_step_over_the_player() -> void:
	# A step that starts and ends far from the player but passes through it still arrives.
	expect(Homing.reaches(Vector2(-30, 1), Vector2(60, 0), Vector2.ZERO, 6.0), "passes through")
	expect(!Homing.reaches(Vector2(-30, 10), Vector2(60, 0), Vector2.ZERO, 6.0), "passes wide")
