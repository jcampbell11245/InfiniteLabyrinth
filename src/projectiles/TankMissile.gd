extends Projectile

# A tank slime's missile (see TankSlime): a heavy shot fired straight at the player, at any
# angle, that doesn't home (`homes` is off). The player's sword bats it back like a fireball
# (see Projectile.deflect); it then flies straight at the tank that fired it, and hits it for
# Tuning.tank_missile_reflected_damage instead of its own damage. It goes off on whatever it
# hits, walls included.

const BLAST_SOUND := preload("res://assets/sfx/missile_blast.wav")
const EXPLOSION_SIZE := 1.2

func _physics_process(delta: float) -> void:
	super(delta)
	# The sprite (drawn pointing right) turns to the way it flies.
	var heading := _heading if _heading != Vector2.ZERO else Direction.to_vector(direction)
	$AnimatedSprite2D.rotation = heading.angle()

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
