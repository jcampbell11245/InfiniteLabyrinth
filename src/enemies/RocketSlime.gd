class_name RocketSlime
extends Slime

# A slow slime with a missile launcher strapped to its back. It keeps its distance and fires
# volleys of Tuning.rocket_volley_size missiles up out of the room, one every
# Tuning.rocket_volley_interval seconds. Each comes down on a reticle that chases the player
# and then locks (see RocketMissile): roll out of the circle, or swing at the missile as it
# lands (it twinkles and sparks when, with a window tighter than an enemy's) to send it
# back onto the slime, which kills it outright.
#
# With other rocket slimes about, a volley may be a spread one: its missiles come down round
# the player rather than on them, leaving a lane open (see MissileBarrage).
#
# A missile that hits the player ends the volley (combos end on a landed hit): the ones not
# yet launched aren't, and the ones still coming fizzle out.

# Loaded, not preloaded: the missile's script refers back to RocketSlime, and a preload here
# would make the two load each other.
const MISSILE_SCENE := "res://src/enemies/RocketMissile.tscn"
const TUBE_TIP := Vector2(-5, -14) # Facing right: the launcher's mouth, from the slime's origin

var _volley_left := 0 # Missiles still to launch in the volley under way
var _volley_timer: Timer
var _spread := false # The volley under way spreads round the player (see MissileBarrage)
var _missiles: Array = [] # Its missiles still out (RocketMissile); untyped, as freed ones linger

@onready var _launch_sound: AudioStreamPlayer = $Launch

func _ready() -> void:
	super()
	_volley_timer = _add_timer(_launch_next)

func _keep_away() -> float:
	return Tuning.rocket_slime_keep_away

func _approach_distance() -> float:
	return Tuning.rocket_slime_approach

# One volley at a time: none while one is still launching or coming down.
func _can_attack() -> bool:
	return _volley_left == 0 && live_missiles().is_empty()

func _cooldown() -> float:
	return Tuning.rocket_volley_cooldown

func _shoot() -> void:
	_spread = !MissileBarrage.for_room(room).starts_volley(self)
	_volley_left = Tuning.rocket_volley_size
	_launch_next()

func _launch_next() -> void:
	if _volley_left <= 0 || !is_player_in_room() || is_queued_for_deletion():
		_volley_left = 0
		return
	_volley_left -= 1
	var missile: RocketMissile = (load(MISSILE_SCENE) as PackedScene).instantiate()
	var tip := _tube_tip()
	if direction == Direction.LEFT:
		tip.x = -tip.x
	missile.position = position + tip
	room.add_child(missile)
	missile.launch(self)
	if _spread:
		MissileBarrage.for_room(room).spread(missile)
	_missiles.append(missile)
	Juice.play(_launch_sound, 0.1)
	Juice.burst(room, global_position + tip, Color(0.85, 0.85, 0.85), 5, 40.0, Vector2.DOWN, 1.5, 0.4)
	if _volley_left > 0:
		_volley_timer.start(Tuning.rocket_volley_interval)

# Facing right: where its missiles leave from, relative to its origin. A tank slime fires them
# from its rack instead.
func _tube_tip() -> Vector2:
	return TUBE_TIP

# Its missiles still on their way (rising, tracking or falling).
func live_missiles() -> Array[RocketMissile]:
	var live: Array[RocketMissile] = []
	for missile: Variant in _missiles: # Untyped: some may have been freed
		if is_instance_valid(missile) && !(missile as Node).is_queued_for_deletion():
			live.append(missile)
	_missiles = live
	return live

func volley_left() -> int:
	return _volley_left

func is_spreading() -> bool:
	return _spread

# A missile of its own, countered by the player, came back down on it: dead at once. An
# invincibility server protects the slime like any other source of damage.
func hit_by_own_missile() -> void:
	if health <= 0 || is_queued_for_deletion():
		return
	if buff_strength(ServerBuff.Kind.INVINCIBILITY) > 0.0:
		_blocked_by_invincibility(Direction.DOWN)
		return
	health = 0
	_hit_feedback(Vector2.ZERO, true)
	die()

# A missile of the volley caught the player: the rest of the volley is called off.
func _end_combo_on_hit() -> void:
	_volley_left = 0
	_volley_timer.stop()
	for missile in live_missiles():
		missile.fizzle()

func _on_reset() -> void:
	super()
	_volley_left = 0
	_spread = false
	_volley_timer.stop()
	for missile in live_missiles():
		missile.queue_free()
	_missiles = []
