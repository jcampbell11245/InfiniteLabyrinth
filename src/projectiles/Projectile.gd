class_name Projectile
extends CharacterBody2D

# A shot: the player's arrows, wizard fireballs and boss lasers. Set `direction` and
# `damage` after instancing it; it flies straight, unless launch_at makes it home (below). The player reads `damage` and `direction`
# when a ProjectileHitbox touches it.
#
# A deflectable shot (fireballs) can be hit back by the player's sword, and batted back
# again by a wizard, each time getting stronger and faster (see deflect). Once the player
# has hit it back it is hostile to enemies instead of the player, and tinted to show it.

const SPAWN_MARGIN := 5.0 # Distance from walls to keep the spawn point, covering the hitbox
# Physics layers of what stops a shot that isn't a target: stalagmites (general), walls (top tiles)
const WALL_MASK := (1 << (Constants.Layer.GENERAL - 1)) | (1 << (Constants.Layer.TOP_TILES - 1))

@export var speed: float # Pixels/sec
@export var rotates: bool # Turn the sprite to face `direction` (art faces left)
@export var rotate_hitbox: bool # Turn the hitbox with the sprite
@export var breaks_on_hit: bool # Stop and play "break" on impact instead of vanishing
@export var free_in_end_room: bool # Vanish once the player reaches the end room
@export var impact_color := Color(0.85, 0.75, 0.55) # Splinters or sparks sprayed on impact
@export var deflectable: bool # The player's sword sends it back instead of breaking it
# Steers after whoever it's launched at (wizard fireballs). Off, launch_at only aims it, and
# it flies straight from there, however it's hit back (tank missiles).
@export var homes := true

const PLAYER_OWNED_TINT := Color(0.6, 0.85, 1.6) # Modulate once the player has hit it back

var direction := "": set = _set_direction
var damage: float
# A staff fan shares one id so its blasts can add up on an enemy instead of being swallowed by
# the flicker after the first. The rock hurts only through its blast, not when its hitbox lands.
var volley_id := -1 # -1 for an ordinary shot
var blast_only := false
var hostile_to_player := true # False once the player has deflected it, until it comes back
var deflections := 0 # Times it has been hit back, by either side
var _hit := false # Impact effects play once, though area and body signals can both fire
var _contacts: Array[Node2D] = [] # Deflectable shots: touched this frame, resolved at its end

# Homing (wizard fireballs; see launch_at): steers towards homing_target at up to
# Tuning.fireball_turn_rate radians/sec, so a hard enough dodge outturns it. Once it has
# passed its target (the target is behind it) it gives up and flies straight on. Hit back
# by the player it homes on the wizard that cast it (`shooter`); batted back by the wizard
# it homes on the player again, the same way each time.
var homing_target: Node2D
var shooter: Node2D # The wizard that cast it, homed on once the player hits it back
var _heading := Vector2.ZERO # Free direction of travel while homing or after; ZERO uses `direction`

func _ready() -> void:
	$ExistenceTime.start(Tuning.projectile_lifetime)
	add_to_group(SpecialTiles.PROJECTILE_GROUP) # So teleporters can find it

# Moves it sideways to its flight, by the least whole pixels up to `max_shift`, until its
# hitbox touches no wall or stalagmite. The player's arrows spawn at their origin, which is
# above their feet: standing right under a wall, that's inside the wall's art, and an arrow
# shot along the wall would break the moment it appeared. Call it in a physics frame, once
# `direction` is set; it stays put if nowhere within reach is clear.
func nudge_clear_of_walls(hitbox_path: NodePath, max_shift: float) -> void:
	var shape_node := get_node(hitbox_path) as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape_node.shape
	query.collision_mask = WALL_MASK
	query.collide_with_areas = false
	var space := get_world_2d().direct_space_state
	var across := Direction.to_vector(direction).orthogonal()
	var start := global_position
	for shift in range(0, int(max_shift) + 1):
		for side: float in ([1.0] if shift == 0 else [1.0, -1.0]):
			var at := start + across * shift * side
			query.transform = Transform2D(shape_node.global_rotation, at + shape_node.global_position - start)
			if !_touches_wall(space.intersect_shape(query, 8)):
				global_position = at
				return

func _touches_wall(hits: Array[Dictionary]) -> bool:
	for hit in hits:
		var node := hit.collider as Node2D
		if node != null && !_passes_door_blocker(node):
			return true
	return false

func _physics_process(delta: float) -> void:
	if free_in_end_room && Game.player.current_room == Constants.END_ROOM:
		queue_free()

	if _heading == Vector2.ZERO:
		velocity = Direction.to_vector(direction) * speed
	else:
		_steer(delta)
		velocity = _heading * speed
	move_and_slide()

# Aims it along a free vector, for shots that aren't limited to the four art directions
# (the staff's spread). `direction` still follows the nearest one, for damage knockback.
func set_heading(vector: Vector2) -> void:
	_heading = vector.normalized()
	if _heading == Vector2.ZERO:
		_heading = Direction.to_vector(direction)
	_update_direction_from_heading()

# Fires it straight at `target`, homing on it from then on if it `homes`.
func launch_at(target: Node2D) -> void:
	homing_target = target if homes else null
	_heading = global_position.direction_to(target.global_position)
	if _heading == Vector2.ZERO:
		_heading = Direction.to_vector(direction)
	_update_direction_from_heading()

func _steer(delta: float) -> void:
	if !is_instance_valid(homing_target):
		return
	var to_target := homing_target.global_position - global_position
	if to_target.dot(_heading) <= 0: # Overshot: it was dodged
		homing_target = null
		return
	var turn := clampf(_heading.angle_to(to_target), -Tuning.fireball_turn_rate * delta,
		Tuning.fireball_turn_rate * delta)
	_heading = _heading.rotated(turn)
	_update_direction_from_heading()

# `direction` (read for the player's flinch and knockback, and impact sparks) follows the
# heading's nearest of the four directions.
func _update_direction_from_heading() -> void:
	if absf(_heading.x) >= absf(_heading.y):
		direction = Direction.RIGHT if _heading.x > 0 else Direction.LEFT
	else:
		direction = Direction.DOWN if _heading.y > 0 else Direction.UP

func _set_direction(value: String) -> void:
	direction = value
	if !rotates:
		return
	var degrees := 0.0
	$SpritePivot/Sprite2D.flip_h = direction == Direction.RIGHT
	match direction:
		Direction.RIGHT: pass
		Direction.UP: degrees = 90.0
		Direction.DOWN: degrees = 270.0
	$SpritePivot.rotation_degrees = degrees
	if rotate_hitbox:
		$ProjectileHitbox.rotation_degrees = degrees

# Sends the shot off `new_direction`, stronger and faster, and switches which side it
# can hurt. Called for the player's sword and for a wizard batting it back.
func deflect(new_direction: String) -> void:
	deflections += 1
	direction = new_direction
	damage *= Tuning.deflect_damage_multiplier
	speed = minf(speed * Tuning.deflect_speed_multiplier, Tuning.deflect_max_speed)
	_set_hostile_to_player(!hostile_to_player)
	# A homing shot is relaunched at the other side, whichever way it was hit; with no one
	# left to home on (the wizard is dead) it flies straight off the way it was hit.
	if _heading != Vector2.ZERO:
		var target: Node2D = Game.player if hostile_to_player else shooter
		if is_instance_valid(target):
			launch_at(target)
		else:
			homing_target = null
			_heading = Direction.to_vector(new_direction)
	$ExistenceTime.start(Tuning.projectile_lifetime)
	Juice.burst(get_parent(), global_position, Color(1, 0.95, 0.7), 8, 80.0,
		Direction.to_vector(new_direction), 1.5, 0.2)

# Enemy shots sit on the enemy projectile layer and look for the player; deflected ones
# move to the arrow layer and look for enemies, like the player's arrows. Walls (top
# tiles) and stalagmites (general) stop both. Deferred, since deflecting happens inside
# collision callbacks.
func _set_hostile_to_player(hostile: bool) -> void:
	hostile_to_player = hostile
	var hitbox: Area2D = $ProjectileHitbox
	var layer := Constants.Layer.ENEMY_PROJECTILE if hostile else Constants.Layer.ARROW
	var target := Constants.Layer.PLAYER if hostile else Constants.Layer.ENEMY
	var mask := (1 << (target - 1)) | (1 << (Constants.Layer.TOP_TILES - 1)) \
		| (1 << (Constants.Layer.GENERAL - 1))
	hitbox.set_deferred("collision_layer", 1 << (layer - 1))
	hitbox.set_deferred("collision_mask", mask)
	set_deferred("collision_layer", 1 << (layer - 1))
	modulate = Color.WHITE if hostile else PLAYER_OWNED_TINT

# True for the player's sword mid-swing, which deflects a shot aimed at the player.
func _is_deflecting_sword(node: Node2D) -> bool:
	if !deflectable || !hostile_to_player || node.get_name() != "Hitbox":
		return false
	var player := node.get_parent().get_parent() as Player
	return player != null && player.is_slashing()

# Door blocks stop enemies and their shots walking under the arch. Player shots pass on
# through; without this they die against an invisible block in every doorway.
func _passes_door_blocker(node: Node2D) -> bool:
	return node.get_name().begins_with("DoorBlocker") \
		&& (collision_layer & (1 << (Constants.Layer.ARROW - 1))) != 0

func _on_hitbox_hit(area_or_body: Node2D) -> void:
	if _hit:
		return
	if _passes_door_blocker(area_or_body):
		return
	# A flying enemy's body is its shadow on the ground, below the sprite: only its hurtbox,
	# up where it's drawn, can be hit. Otherwise a shot from below breaks on the shadow first.
	var enemy := area_or_body as Enemy
	if enemy != null && enemy.flies():
		return
	if !deflectable:
		_impact()
		return
	# The sword and the player's hurtbox can both touch it in the same frame; wait for
	# everything this frame to come in, so a deflect wins over a hit.
	if _contacts.is_empty():
		_resolve_contacts.call_deferred()
	_contacts.append(area_or_body)

func _resolve_contacts() -> void:
	var touched := _contacts.duplicate()
	_contacts.clear()
	if _hit:
		return
	for node in touched:
		if is_instance_valid(node) && _is_deflecting_sword(node):
			var player: Player = node.get_parent().get_parent()
			deflect(player.direction)
			Juice.deflect_sound()
			Juice.hitstop(0.05)
			return
	_impact()

func _impact() -> void:
	if !_hit:
		_hit = true
		Juice.burst(get_parent(), global_position, impact_color, 6, 60.0,
			-Direction.to_vector(direction), 1.5, 0.25)
	if breaks_on_hit:
		speed = 0
		$AnimatedSprite2D.play("break")
	else:
		queue_free()

func _on_existence_time_timeout() -> void:
	queue_free()

func _on_animated_sprite_2d_animation_finished() -> void:
	if $AnimatedSprite2D.animation == "break":
		queue_free()
