class_name TankSlime
extends RocketSlime

# A slime riding a futuristic hover tank: very slow, very tough, and no melee. It keeps the
# player at range, and each attack is one of two, picked at random (Tuning.tank_volley_chance):
#
# - A rocket slime's volley from the missile rack on its back, exactly as a rocket slime fires
#   one (see RocketSlime and RocketMissile), down to a countered missile killing it outright.
# - One big tank missile from the cannon, like a wyvern's charge as a shot. The cannon glows
#   as it charges (the shoot animation holds on its charge frame for Tuning.tank_charge_time),
#   then sparks and the missile shoots out at once, fast and straight at the player (see
#   TankMissile). A swing begun in the parry window from the spark counters it, sending it
#   straight back at the tank for Tuning.tank_missile_reflected_damage.

const CANNON_SCENE := preload("res://src/projectiles/TankMissile.tscn")
const CHARGE_FRAME := 2 # Shoot animation frame it holds on while the cannon charges
const MUZZLE := Vector2(22, -10) # Facing right: the cannon's mouth, from the tank's origin
const RACK := Vector2(-12, -18) # Facing right: the missile rack on its back, from its origin
const FIRE_KICK := 40.0 # Pixels/sec the shot shoves the tank back

var _missile: TankMissile # Its cannon missile still out; it won't attack again till it's gone
var _volley_next := false # Whether the attack under way is a volley (else the cannon)
var _charge_timer: Timer

@onready var _charge_sound: AudioStreamPlayer = $Charge
@onready var _fire_sound: AudioStreamPlayer = $Fire

func _ready() -> void:
	super()
	_charge_timer = _add_timer(_end_charge)

func _keep_away() -> float:
	return Tuning.tank_slime_keep_away

func _approach_distance() -> float:
	return Tuning.tank_slime_approach

func _can_attack() -> bool:
	return super() && !is_instance_valid(_missile)

func _cooldown() -> float:
	return Tuning.tank_fire_cooldown

func _tube_tip() -> Vector2:
	return RACK

func _start_attack() -> void:
	_volley_next = randf() < Tuning.tank_volley_chance
	super()

# A volley goes straight through the shoot animation; the cannon stops to charge.
func _on_frame_changed() -> void:
	super()
	if _animation_is("shoot") && !_volley_next && animator.frame == CHARGE_FRAME \
			&& _charge_timer.is_stopped():
		animator.pause()
		Juice.play(_charge_sound, 0.04)
		_charge_timer.start(Tuning.tank_charge_time / ground_factor())

func _end_charge() -> void:
	if _animation_is("shoot"):
		animator.play()

func is_charging() -> bool:
	return !_charge_timer.is_stopped()

func is_volleying() -> bool:
	return _volley_next

func _shoot() -> void:
	if _volley_next:
		super()
	else:
		_fire_cannon()

func _fire_cannon() -> void:
	var muzzle := MUZZLE
	if direction == Direction.LEFT:
		muzzle.x = -muzzle.x
	var missile: TankMissile = CANNON_SCENE.instantiate()
	_missile = missile
	room.add_child(missile)
	missile.position = room.clamp_to_floor(position + muzzle, Projectile.SPAWN_MARGIN)
	missile.direction = direction
	missile.damage = Tuning.tank_missile_damage * Tuning.enemy_damage_multiplier \
		* buff_multiplier(ServerBuff.Kind.ATTACK)
	missile.shooter = self # Countered, it flies at this tank
	missile.launch_at(player)
	# It sparks and the missile is out at once: a swing in the parry window from now counters
	# it. Timed to reach the player as that window closes (within the speed limits).
	var window := ItemEffects.parry_window()
	missile.parry_from = Time.get_ticks_msec()
	missile.parry_window = window
	var distance := missile.global_position.distance_to(player.global_position)
	missile.speed = clampf(distance / maxf(window, 0.01), Tuning.tank_missile_min_speed,
		maxf(Tuning.tank_missile_min_speed, Tuning.tank_missile_max_speed))
	Juice.twinkle(self, muzzle)
	Juice.burst(room, global_position + muzzle, Enemy.PARRY_SPARK, 10, 60.0, Vector2.ZERO, 1.2, 0.2)
	Juice.play(_fire_sound, 0.05)
	Juice.shake(Juice.SHAKE_LIGHT)
	Juice.burst(room, global_position + muzzle, Color(1, 0.85, 0.4), 8, 70.0,
		Direction.to_vector(direction), 1.5, 0.25)
	knockback = -Direction.to_vector(direction) * FIRE_KICK

func _on_reset() -> void:
	super()
	_volley_next = false
	_charge_timer.stop()
	if is_instance_valid(_missile):
		_missile.queue_free()
	_missile = null
