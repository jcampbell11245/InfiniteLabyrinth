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
const NOSE_LEAD := 1.0 # Pixels ahead of the hitbox's front edge where walls are looked for
const GRAZE_DEPTH := 16 # Pixels down a shot spawned in a wall looks for open floor (see Walls below)
const WALL_HITS := 8 # Most colliders read at the nose; door blocks can share a point with a wall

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

# Walls: a shot breaks on a wall (or stalagmite) only when its front runs into one, found by
# looking just ahead of its hitbox each physics frame (_check_walls), not when its hitbox
# merely touches one. So a shot flying along a wall, its side brushing it, flies on.
#
# Shots spawn at the shooter's origin, which is above their feet: standing right under a
# wall, that's inside the wall's art. A shot whose front starts in a wall is grazing: it
# looks for walls _graze_drop pixels lower too, the least drop (up to GRAZE_DEPTH) that is
# open floor, so it can run along the wall it was fired under but still breaks on a wall
# across its way at floor level, and on the wall it was fired under if fired into it. It
# keeps looking there for the rest of its flight, since at its own height there's a gap in
# the corner where the wall it runs along meets the next. Its front coming out of the wall
# and running into another breaks it as for any shot. Nowhere open within reach: it breaks.
var _graze_drop := -1 # Pixels; -1 until worked out on its first physics frame, 0 if not grazing
var _nose_in_wall := false # A grazing shot's front was in a wall last frame

func _ready() -> void:
	$ExistenceTime.start(Tuning.projectile_lifetime)
	add_to_group(SpecialTiles.PROJECTILE_GROUP) # So teleporters can find it

func _physics_process(delta: float) -> void:
	if free_in_end_room && Game.player.current_room == Constants.END_ROOM:
		queue_free()

	if _graze_drop < 0:
		_start_grazing()
	if _heading == Vector2.ZERO:
		velocity = Direction.to_vector(direction) * speed
	else:
		_steer(delta)
		velocity = _heading * speed
	move_and_slide()
	_check_walls()

# Spawned with its front in a wall: works out how far below to look for walls instead (see
# Walls above).
func _start_grazing() -> void:
	_graze_drop = 0
	var nose := _nose()
	if !_wall_at(nose):
		return
	for drop in range(1, GRAZE_DEPTH + 1):
		if !_wall_at(nose + Vector2.DOWN * drop):
			_graze_drop = drop
			_nose_in_wall = true
			return
	_impact()

# Breaks on a wall its front has run into (see Walls above).
func _check_walls() -> void:
	if _hit || is_queued_for_deletion():
		return
	var nose := _nose()
	var in_wall := _wall_at(nose)
	if _graze_drop > 0:
		var entered := in_wall && !_nose_in_wall # Out of the wall it started in, then into another
		_nose_in_wall = in_wall
		if entered || _wall_at(nose + Vector2.DOWN * _graze_drop):
			_impact()
	elif in_wall:
		_impact()

# Global point just ahead of the front of its hitbox, the way it's flying.
func _nose() -> Vector2:
	var shape_node := _hitbox().get_node("CollisionShape2D") as CollisionShape2D
	var box := shape_node.global_transform * shape_node.shape.get_rect()
	var ahead := _heading if _heading != Vector2.ZERO else Direction.to_vector(direction)
	var reach := absf(ahead.x) * box.size.x / 2.0 + absf(ahead.y) * box.size.y / 2.0
	return box.get_center() + ahead * (reach + NOSE_LEAD)

# True when `point` is inside a wall or stalagmite this shot is stopped by. The hitbox's
# mask says which (a boss laser flies over stalagmites); a player's shot ignores door blocks.
func _wall_at(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = _hitbox().collision_mask & WALL_MASK
	query.collide_with_areas = false
	for hit in get_world_2d().direct_space_state.intersect_point(query, WALL_HITS):
		var node := hit.collider as Node2D
		if node != null && _is_wall(node) && !_passes_door_blocker(node):
			return true
	return false

func _hitbox() -> Area2D:
	var hitbox := get_node_or_null("ArrowHitbox") as Area2D
	return hitbox if hitbox != null else $ProjectileHitbox as Area2D

# Walls and stalagmites (tiles), and other fixed bodies on their layers (door blocks, the end
# room's key gate). Enemies and the player are on other layers, but checked by type anyway.
func _is_wall(node: Node2D) -> bool:
	if node is TileMap || node is TileMapLayer:
		return true
	var body := node as PhysicsBody2D
	return body != null && !(body is Enemy) && !(body is Player) && (body.collision_layer & WALL_MASK) != 0

# Contacts the hitbox signals ignore: walls, which _check_walls handles, and door blocks a
# player's shot passes.
func _ignores_contact(node: Node2D) -> bool:
	return _is_wall(node) || _passes_door_blocker(node)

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
# tiles) and stalagmites (general) stop both (see _check_walls). Deferred, since deflecting happens inside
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
	if _ignores_contact(area_or_body):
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
