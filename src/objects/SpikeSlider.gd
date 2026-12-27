class_name SpikeSlider
extends Node2D

# A trap: a spiked block that slides back and forth along a straight line at
# Tuning.slider_speed, turning straight round (180 degrees) when it runs into a wall, an
# inner wall, a rock, a laser spinner's post or anything else solid. Pits (and cracked floor
# that has given way) don't stop it: it slides straight over them as if they were floor, so
# it can sweep across a gap the player has to cross. Its art doesn't change as it turns.
#
# Touching it (anywhere their hurtbox meets it, as with an enemy's swing, not just their
# feet) hurts the player (Tuning.slider_damage), unless they're rolling, which carries
# them through it: they flinch and are knocked away from it, as from an enemy's hit, then
# have the usual invincibility. It hurts enemies that walk into it too
# (Tuning.slider_enemy_damage); flying ones pass over it, as over every floor trap. It isn't
# solid: it hurts rather than blocks.
#
# The room creator places it as an object (RoomDesign "spike_slider") in the middle of a
# floor or pit cell, and its Up/Down/Left/Right facing buttons set which way it sets off
# (starting_direction). It only moves while the player is in its room, as the floor's traps
# only run then.

# Pixels from its middle to where it turns: a pixel short of the tips of its spikes (the
# sprite is 24 square), which just touch the wall.
const HALF := 11.0
# Pixels from its middle, each way, that it hurts: the player's hurtbox overlapping that
# square, or an enemy's feet inside it.
const HIT_HALF := 10.0
# Physics layers that turn it: walls, rocks and posts, and wall tops. Pits aren't among
# them, so it passes over pits; the floor's edge (Room.is_inside_floor) turns it at walls
# and doorways.
const SOLID_MASK := (1 << (Constants.Layer.GENERAL - 1)) | (1 << (Constants.Layer.TOP_TILES - 1)) \
	| (1 << (Constants.Layer.BARS - 1)) # Metal bars stop it, as they stop the player and enemies
const PROBE_DEPTH := 2.0 # Pixels; how far ahead of its spikes it looks for something solid
const PROBE_WIDTH := 16.0 # Pixels across its path the look ahead covers
const SPARK := Color(0.9, 0.9, 1.0)

@export var starting_direction := Direction.RIGHT # Which way it sets off

var direction := Vector2.RIGHT # Which way it's sliding now
var _room: Room
var _probe := PhysicsShapeQueryParameters2D.new()

func _ready() -> void:
	_room = get_parent() as Room
	z_index = 1 # Over the floor and its tiles, under the player and enemies
	direction = Direction.to_vector(starting_direction)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	_probe.collision_mask = SOLID_MASK
	_probe.collide_with_bodies = true
	_probe.collide_with_areas = false

func _physics_process(delta: float) -> void:
	var player := Game.player
	if _room == null || player == null || player.current_room != _room.room_id || player.in_transition:
		return
	_slide(delta)
	if player.visible && player.rolling.time_left == 0 && touches_box(_hurtbox_rect(player)):
		# A hit like an enemy's: a flinch and a push away from the block, then the usual
		# invincibility, so it hits once as it passes.
		var away := player.global_position + Player.FEET - global_position
		if away == Vector2.ZERO:
			away = direction
		if player.take_damage(Tuning.slider_damage, Direction.from_vector(away), false):
			Juice.burst(_room, player.global_position + Player.FEET, SPARK, 8, 60.0, Vector2.ZERO, 1.5, 0.25)
	for child in _room.get_children():
		var enemy := child as Enemy
		if enemy != null && !enemy.flies() && !enemy.is_queued_for_deletion() && enemy.health > 0 \
				&& touches(enemy.feet_position()):
			enemy.hurt_by_floor(Tuning.slider_enemy_damage)

# Moves on along its line, or turns round if the way on is blocked. A block on both sides
# keeps it where it is.
func _slide(delta: float) -> void:
	var step := direction * Tuning.slider_speed * delta
	if blocked(global_position + step, direction):
		direction = -direction
		return
	global_position += step

# True when a block with its middle at `centre`, sliding `way`, would have its leading
# spikes off the floor's square (a wall, a doorway) or in something solid. A pit isn't either.
func blocked(centre: Vector2, way: Vector2) -> bool:
	var lead := centre + way * HALF
	if !_room.is_inside_floor(lead + way):
		return true
	var shape := RectangleShape2D.new()
	shape.size = Vector2(PROBE_DEPTH, PROBE_WIDTH) if way.x != 0 else Vector2(PROBE_WIDTH, PROBE_DEPTH)
	_probe.shape = shape
	_probe.transform = Transform2D(0, lead + way * PROBE_DEPTH / 2.0)
	return !get_world_2d().direct_space_state.intersect_shape(_probe, 1).is_empty()

# True when `global_point` (an enemy's feet) is on the block.
func touches(global_point: Vector2) -> bool:
	var offset := (global_point - global_position).abs()
	return offset.x <= HIT_HALF && offset.y <= HIT_HALF

# True when `box` (global) overlaps the block. The player is hit wherever their hurtbox
# meets it, as by an enemy's swing, not just at their feet: coming up from below, their body
# is over the block well before their feet reach it.
func touches_box(box: Rect2) -> bool:
	return Rect2(global_position - Vector2.ONE * HIT_HALF, Vector2.ONE * HIT_HALF * 2.0).intersects(box)

# The player's hurtbox in global pixels.
func _hurtbox_rect(player: Player) -> Rect2:
	var shape := player.hurtbox.shape as RectangleShape2D
	var size := shape.size * player.hurtbox.global_transform.get_scale()
	return Rect2(player.hurtbox.global_position - size / 2.0, size)
