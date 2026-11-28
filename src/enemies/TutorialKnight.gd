class_name TutorialKnight
extends MeleeEnemy

# The knight in the tutorial's roll lesson (Tutorial runs the lesson round it). It's an
# ordinary knight that only uses its heavy attack, the red one that can't be parried, so the
# player has to roll through it and strike from behind (Enemy._dazed_from_behind):
#
# - Every swing glints red. The first red star sends `twinkled` with where the star is, so
#   the tutorial can freeze on it, and that star stays on its blade (HeldTwinkle) until the
#   swing strikes, so the frozen moment shows it.
# - Until it's dazed, hits do it no harm: its shield blocks them as usual outside its attack,
#   and inside one (the windup, follow-through or end lag) they just clank off.
# - Dazed (struck from behind), it stays dazed for good, the daze never running down, and now
#   it takes damage, its shield staying down, so the player can finish it off.

signal twinkled(at: Vector2) # Its red star showed (global position), the first time
signal dazed # Struck from behind through its heavy attack

const LESSON_STUN := 1.0 # Seconds the daze starts at; it never runs down from there

var is_dazed := false
var _has_twinkled := false
var _held_star: HeldTwinkle # The first red star, kept until that swing strikes

# Every swing is the heavy attack.
func _start_swing(horizontal: bool) -> void:
	super(horizontal)
	_unparryable = true
	_follow_up_ready = false

func _twinkle() -> void:
	super()
	if !_has_twinkled:
		_has_twinkled = true
		_held_star = HeldTwinkle.new()
		_held_star.solid = UNPARRYABLE_TWINKLE_COLOR
		_held_star.position = _twinkle_position()
		add_child(_held_star)
		twinkled.emit(to_global(_twinkle_position()))

# The held star goes once its window is over (the swing strikes) or the swing is cut short.
func _process(delta: float) -> void:
	super(delta)
	if is_instance_valid(_held_star) && _parry_timer.is_stopped():
		_held_star.queue_free()
		_held_star = null

# Outside its attack its shield blocks as usual (no damage); in one, nothing but rolling
# through and striking from behind gets through until it's dazed.
func take_damage(from_direction: String, amount: float) -> void:
	if is_dazed || !_animation_is("slash") && !in_end_lag():
		super(from_direction, amount)
		return
	noticed = true
	Juice.clank(true)
	Juice.flash(animator, 0.1, GUARD_FLASH)

# Dazed for good, its shield stays down: a knight's usually blocks again after the first hit
# of a daze, which here would leave it unbeatable.
func _blocks_hit() -> bool:
	return !is_dazed && super()

func stagger(from_direction: String, stun_time := -1.0) -> void:
	super(from_direction, LESSON_STUN if stun_time <= 0 else stun_time)
	_stun_timer.paused = true # Dazed until it's dead
	if !is_dazed:
		is_dazed = true
		dazed.emit()
