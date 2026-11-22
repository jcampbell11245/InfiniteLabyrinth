class_name TankSlime
extends Slime

# A slime riding a futuristic hover tank: very slow, very tough, and no melee. It keeps the
# player at range and fires one big tank missile at a time. The cannon glows as it charges
# (the shoot animation holds on its charge frame for Tuning.tank_charge_time), then fires
# straight at where the player is: the missile doesn't home (see TankMissile). It hits hard,
# but the player can bat it back with the sword like a fireball, and it flies straight back at
# the tank for Tuning.tank_missile_reflected_damage.

const MISSILE_SCENE := preload("res://src/projectiles/TankMissile.tscn")
const CHARGE_FRAME := 2 # Shoot animation frame it holds on while the cannon charges
const MUZZLE := Vector2(22, -10) # Facing right: the cannon's mouth, from the tank's origin
const FIRE_KICK := 40.0 # Pixels/sec the shot shoves the tank back

var _missile: Projectile # Its missile still out; it won't fire another till it's gone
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
	return !is_instance_valid(_missile)

func _cooldown() -> float:
	return Tuning.tank_fire_cooldown

func _on_frame_changed() -> void:
	super()
	if _animation_is("shoot") && animator.frame == CHARGE_FRAME && _charge_timer.is_stopped():
		animator.pause()
		Juice.play(_charge_sound, 0.04)
		_charge_timer.start(Tuning.tank_charge_time / ground_factor())

func _end_charge() -> void:
	if _animation_is("shoot"):
		animator.play()

func is_charging() -> bool:
	return !_charge_timer.is_stopped()

func _shoot() -> void:
	var muzzle := MUZZLE
	if direction == Direction.LEFT:
		muzzle.x = -muzzle.x
	var missile: Projectile = MISSILE_SCENE.instantiate()
	_missile = missile
	room.add_child(missile)
	missile.position = room.clamp_to_floor(position + muzzle, Projectile.SPAWN_MARGIN)
	missile.direction = direction
	missile.damage = Tuning.tank_missile_damage * Tuning.enemy_damage_multiplier \
		* buff_multiplier(ServerBuff.Kind.ATTACK)
	missile.speed = Tuning.tank_missile_speed
	missile.shooter = self # Batted back, it flies at this tank
	missile.launch_at(player)
	Juice.play(_fire_sound, 0.05)
	Juice.shake(Juice.SHAKE_LIGHT)
	Juice.burst(room, global_position + muzzle, Color(1, 0.85, 0.4), 8, 70.0,
		Direction.to_vector(direction), 1.5, 0.25)
	knockback = -Direction.to_vector(direction) * FIRE_KICK

func _on_reset() -> void:
	super()
	_charge_timer.stop()
	if is_instance_valid(_missile):
		_missile.queue_free()
	_missile = null
