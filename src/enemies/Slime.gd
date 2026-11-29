class_name Slime
extends Enemy

# Shared by the slimes (RocketSlime, TankSlime): slow blobs of goo that fight from a
# distance. A slime creeps to keep the player between _keep_away() and _approach_distance()
# pixels away, always facing them (left or right; the art is drawn side on), and once its
# attack cooldown is up and _can_attack() agrees, it plays its "shoot" animation. Subclasses
# say what happens on the frame it shoots (_shoot) and add anything else (a charge, a volley).
#
# Slimes have no melee and nothing to parry on their own bodies: a sword hit is an ordinary
# hit. Their counters live on what they fire (see RocketMissile and TankMissile).

const HIT_PITCH_SPREAD := 0.1

@onready var _hit_sound: AudioStreamPlayer = $Hit
@onready var _death_sound: AudioStreamPlayer = $Death

func _ready() -> void:
	super()
	direction = Direction.RIGHT
	_play("idle")
	animator.frame_changed.connect(_on_frame_changed)
	animator.animation_finished.connect(_on_animation_finished)

func _physics_process(delta: float) -> void:
	if player.in_transition || !room.player_active || !is_player_in_room():
		return
	if is_stunned(): # A spin's stagger
		_apply_knockback(delta)
		return
	if !_animation_is("shoot"):
		_face_player_horizontally()
		var moving := _creep(delta)
		_play("walk" if moving else "idle")
		if attack_cooldown.is_stopped() && _can_attack():
			_start_attack()
	_apply_knockback(delta)

# Walks towards or away from the player to stay in its band. True if it moved.
func _creep(delta: float) -> bool:
	var to_player := _to_player()
	var distance := to_player.length()
	var motion := Vector2.ZERO
	if distance < _keep_away():
		motion = -to_player.normalized()
	elif distance > _approach_distance():
		motion = to_player.normalized()
	if motion == Vector2.ZERO:
		return false
	motion *= speed * delta
	if !_safe_step(motion): # Won't creep onto a trap
		return false
	motion = ground_motion(motion, delta)
	move_and_collide(motion)
	_keep_off_side_walls()
	return motion != Vector2.ZERO

func _start_attack() -> void:
	_combo_started()
	_play("shoot")
	animator.frame = 0
	attack_cooldown.start(_cooldown() * Tuning.enemy_attack_cooldown_multiplier / ground_factor())

func _on_frame_changed() -> void:
	if _animation_is("shoot") && animator.frame == attack_frame && is_player_in_room():
		_shoot()

func _on_animation_finished() -> void:
	if _animation_is("shoot"):
		_play("idle")
		_combo_finished()

func _after_hit() -> void:
	Juice.play(_hit_sound, HIT_PITCH_SPREAD)

func die() -> void:
	# On Juice: the slime and its own player are freed this frame.
	Juice.one_shot(_death_sound.stream, HIT_PITCH_SPREAD)
	super()

func _on_reset() -> void:
	_play("idle")

# --- For subclasses ---

# Pixels: closer than this it backs away.
func _keep_away() -> float:
	return 0.0

# Pixels: further than this it creeps closer.
func _approach_distance() -> float:
	return INF

# Seconds from the start of one attack to the next, before the F2 multiplier.
func _cooldown() -> float:
	return _base.attack_cooldown_length

# Ready to attack, cooldown aside.
func _can_attack() -> bool:
	return true

# The shoot animation reached attack_frame.
func _shoot() -> void:
	pass
