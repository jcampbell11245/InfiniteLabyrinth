class_name TankMissile
extends Projectile

# A tank slime's cannon missile (see TankSlime). Like a wyvern's charge, it's all in the
# timing: the cannon sparks and the missile shoots out the same instant, fast, straight at the
# player (at any angle; `homes` is off), timed to reach them as the parry window closes. A
# swing the player begins in that window, from the spark (`parry_from`), counters it from
# wherever they stand: it turns straight round and flies back at the tank, hitting it for
# Tuning.tank_missile_reflected_damage. A swing begun before the spark, or after the window,
# does nothing, and the sword merely touching it doesn't bat it back as it does a fireball. It
# goes off on whatever it hits, walls included.

const BLAST_SOUND := preload("res://assets/sfx/missile_blast.wav")
const EXPLOSION_SIZE := 1.2
const COUNTER_SPARK := Color(1, 0.95, 0.7)
const COUNTER_HITSTOP := 0.1

var parry_from := -1 # Ticks (ms) the cannon sparked: a swing begun from then, in the window, counters
var parry_window := 0.0 # Seconds that window lasts

func _physics_process(delta: float) -> void:
	if hostile_to_player && _countered_by(Game.player):
		_counter(Game.player)
	super(delta)
	# The sprite (drawn pointing right) turns to the way it flies.
	var heading := _heading if _heading != Vector2.ZERO else Direction.to_vector(direction)
	$AnimatedSprite2D.rotation = heading.angle()

# `player` has begun a swing in the window from the spark. It counts from the moment it
# starts, not when the blade comes out a few frames later, so a swing late in the window
# isn't beaten by the missile arriving as the window closes.
func _countered_by(player: Player) -> bool:
	if parry_from < 0 || !is_instance_valid(player):
		return false
	var started := player.swing_started_at
	return started >= parry_from && started <= parry_from + int(parry_window * 1000.0)

func _counter(player: Player) -> void:
	player.mark_swing_parried()
	deflect(player.direction) # Relaunched at the tank (Projectile.deflect)
	Juice.burst(get_parent(), global_position, COUNTER_SPARK, 14, 110.0, Vector2.ZERO, 2.0, 0.3)
	Juice.clank()
	Juice.deflect_sound()
	Juice.hitstop(COUNTER_HITSTOP)
	Juice.shake(Juice.SHAKE_MEDIUM)

# Only the timed counter above sends it back. It isn't `deflectable`, and it flies through
# the player's blade rather than going off on it, so an early swing still out when it
# arrives neither bats it back nor blocks it.
func _on_hitbox_hit(area_or_body: Node2D) -> void:
	if area_or_body.get_name() == "Hitbox" && area_or_body.get_parent() != null \
			&& area_or_body.get_parent().get_parent() is Player:
		return
	super(area_or_body)

func deflect(new_direction: String) -> void:
	super(new_direction)
	if !hostile_to_player:
		damage = Tuning.tank_missile_reflected_damage

func _impact() -> void:
	if !_hit:
		Explosion.spawn(get_parent(), global_position, EXPLOSION_SIZE)
		Juice.one_shot(BLAST_SOUND, 0.08)
		Juice.shake(Juice.SHAKE_LIGHT)
	super()
