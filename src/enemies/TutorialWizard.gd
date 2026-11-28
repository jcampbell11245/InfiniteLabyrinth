extends "res://src/enemies/RangedEnemy.gd"

# The wizard in the tutorial's deflect lesson (Tutorial runs the lesson round it). It's an
# ordinary wizard made so the lesson can only go one way:
#
# - It stands still, watching the player, until start_attacking() (the shopkeeper has said
#   how to deflect), then casts fireballs at them as usual. It never swipes with its staff,
#   so a player who walks up to it isn't taught something else.
# - It never bats a fireball back: the first one the player hits back reaches it.
# - Only a fireball the player hit back hurts it, and that one finishes it. Sword hits,
#   arrows and spins clank off.
#
# No class_name, like RangedEnemy: a global name would have every script that mentions it
# load the Fireball scene this preloads, and Projectile with it, in a loop.

var active := false # Casting; see start_attacking
var _deflected_hit := false # The hit being taken is a fireball the player hit back

# Fumbles every return, so a fireball the player hits back always lands.
class NeverReturns extends FireballReturner:
	func try_return() -> bool:
		return false

func _ready() -> void:
	super()
	_returner = NeverReturns.new(self, DEFLECT_REACH, DEFLECT_WIDTH, DEFLECT_FLASH)

# The shopkeeper has explained deflecting: start casting.
func start_attacking() -> void:
	active = true

func _physics_process(delta: float) -> void:
	if active:
		super(delta)
		return
	if player.in_transition || !room.player_active || !is_player_in_room():
		return
	_face_player()
	_apply_knockback(delta)

func animate() -> void:
	if active:
		super()
	elif direction != "":
		_play("idle")

func _in_melee_range() -> bool:
	return false

func _on_hurtbox_area_shape_entered(area_id: RID, area: Area2D, area_shape: int, self_shape: int) -> void:
	var shot := area.get_parent() as Projectile
	_deflected_hit = area.get_name() == "ProjectileHitbox" && shot != null && !shot.hostile_to_player
	super(area_id, area, area_shape, self_shape)
	_deflected_hit = false

func take_damage(from_direction: String, amount: float) -> void:
	if _deflected_hit:
		super(from_direction, maxf(amount, health))
		return
	Juice.clank(true)
	Juice.flash(animator, 0.1, DEFLECT_FLASH)
