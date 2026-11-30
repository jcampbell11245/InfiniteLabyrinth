class_name AxeProjectile
extends Projectile

# The axe arm: a throwing axe that cuts through a whole line of enemies, slows down and
# comes back to the player's hand. It sits on both the arrow and enemy-projectile layers so
# enemies can take it like an arrow while the player's sword can still meet it. A sword hit
# parries it: a flash and a clang, the enemies it already touched can be hit again, and it
# flies out again in the direction the player faced with double its usual damage.

signal parried

const PARRY_FLASH := Color(1.0, 0.95, 0.4)
const CATCH_FLASH := Color(0.8, 0.5, 1.0)
const SPIN_SPEED := 720.0 # Degrees/sec, so the axe visibly tumbles

var parry_count := 0
var _returning := false
var _elapsed := 0.0
var _travelled := 0.0
var _base_damage := 0.0
var _spin := 0.0

func _ready() -> void:
	super._ready()
	# It belongs to the player. The enemy-projectile layer is only there for the sword to
	# find it; Player._take_deflectable_hit ignores a non-hostile shot.
	hostile_to_player = false
	_base_damage = damage

# Sent out from the player's current position and direction. Call after the projectile is
# in the tree, since _ready picks up the starting damage set by Player.
func launch(throw_direction: String) -> void:
	direction = throw_direction
	_returning = false
	_elapsed = 0.0
	_travelled = 0.0
	_base_damage = damage
	homing_target = null
	set_heading(Direction.to_vector(direction))
	$ExistenceTime.start(Tuning.projectile_lifetime)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_spin = wrapf(_spin + SPIN_SPEED * delta, 0.0, 360.0)
	$SpritePivot.rotation_degrees = _spin
	_elapsed += delta
	_travelled += speed * delta
	if !_returning && (_elapsed >= Tuning.axe_outbound_time || _travelled >= Tuning.axe_range):
		_begin_return()
	elif _returning && is_instance_valid(Game.player) \
			&& global_position.distance_to(Game.player.global_position) <= Tuning.axe_recatch_distance:
		Juice.burst(get_parent(), global_position, CATCH_FLASH, 6, 45.0,
			Vector2.ZERO, 1.5, 0.2)
		queue_free()

func _begin_return() -> void:
	_returning = true
	homing_target = Game.player
	if is_instance_valid(homing_target):
		_heading = global_position.direction_to(Game.player.global_position)
	else:
		_heading = -Direction.to_vector(direction)
	if _heading == Vector2.ZERO:
		_heading = -Direction.to_vector(direction)
	_update_direction_from_heading()

# Same deferred contacts as a fireball, but a flying enemy's body (its shadow) must not
# stop the axe before its hurtbox does.
func _on_hitbox_hit(area_or_body: Node2D) -> void:
	if _hit:
		return
	if _ignores_contact(area_or_body): # Walls are found by Projectile._check_walls
		return
	var enemy := _enemy_owner(area_or_body)
	if enemy != null && enemy.flies():
		return
	if _contacts.is_empty():
		_resolve_contacts.call_deferred()
	_contacts.append(area_or_body)

# Enemies take the axe from their own hurtbox callback, so here it only needs to pick the
# sword out of this frame's contacts. Anything else that isn't the player or theirs breaks it.
func _resolve_contacts() -> void:
	var touched := _contacts.duplicate()
	_contacts.clear()
	if _hit:
		return
	for node in touched:
		if !is_instance_valid(node):
			continue
		if _is_deflecting_sword(node):
			_on_player_parry(node.get_parent().get_parent() as Player)
			return
		if _enemy_owner(node) != null || _belongs_to_player(node):
			continue
		_impact()
		return

func _enemy_owner(node: Node2D) -> Enemy:
	var enemy := node as Enemy
	return enemy if enemy != null else node.get_parent() as Enemy

func _belongs_to_player(node: Node2D) -> bool:
	# Throwing down spawns the axe over the player's feet, so its own body can be a contact.
	var parent := node.get_parent()
	return node is Player || node.get_name() == "Hitbox" || node.get_name() == "SpinHitbox" \
		|| node.get_name() == "Hurtbox" || parent is Player \
		|| (parent != null && parent.get_parent() is Player)

# The sword only parries while it is actually out, not just swung at any time.
func _is_deflecting_sword(node: Node2D) -> bool:
	if node.get_name() != "Hitbox":
		return false
	var player := node.get_parent().get_parent() as Player
	return player != null && player.is_slashing()

# Flings the axe out again with double damage. Enemies remember being hit by this shot, so
# those marks have to go or the second flight would pass through everyone harmlessly.
func _on_player_parry(player: Player) -> void:
	if _hit || player == null:
		return
	parry_count += 1
	damage = _base_damage * Tuning.axe_parry_damage_multiplier
	_clear_hit_marks()
	_returning = false
	_elapsed = 0.0
	_travelled = 0.0
	direction = player.direction
	homing_target = null
	set_heading(Direction.to_vector(direction))
	$ExistenceTime.start(Tuning.projectile_lifetime)
	var out := Direction.to_vector(direction)
	Juice.burst(get_parent(), global_position, PARRY_FLASH, 12, 110.0, -out, 2.0, 0.3)
	Juice.deflect_sound()
	Juice.hitstop(0.05)
	parried.emit()

func _clear_hit_marks() -> void:
	# Enemy._first_hit_by stores the mark on the projectile, keyed by the enemy's id.
	for property in get_meta_list().duplicate():
		var name := String(property)
		if name.begins_with("hit_"):
			remove_meta(property)
