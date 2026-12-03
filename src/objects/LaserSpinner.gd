class_name LaserSpinner
extends Node2D

# A trap: a post in the middle of a floor cell with a laser bar `radius` pixels long that
# sweeps round it, clockwise, at Tuning.spinner_speed. The bar lies along the floor, so it
# hurts whoever's feet it crosses: the player (Tuning.spinner_damage), unless they're
# rolling, which carries them through it, and enemies that walk (Tuning.spinner_enemy_damage;
# flying ones pass over it, as over every floor trap). The player flinches and is knocked
# back the way the bar sweeps, as from an enemy's hit. Each is hurt once per pass, since
# being hit makes them invincible for a moment (Tuning.hurt_invincibility for the player). The post itself is solid, so nobody stands
# where the bar can't reach.
#
# The room creator places it as an object (RoomDesign "laser_spinner"), with its radius
# dragged out like an enemy's detection radius. It only turns while the player is in its
# room, as the floor's traps only run then.

const HUB_RADIUS := 6.0 # Pixels; the solid post the bar turns round
const HIT_REACH := 5.0 # Pixels from the bar a body's feet must be within to be hit
const BEAM_GLOW := Color(1.0, 0.15, 0.15, 0.35)
const BEAM := Color(1.0, 0.3, 0.3)
const BEAM_CORE := Color(1.0, 0.88, 0.88)
const SPARK := Color(1.0, 0.45, 0.4)

@export var radius := 48.0 # Pixels from the post's centre to the bar's tip

var angle := 0.0 # Radians the bar points at; 0 is to the right, growing clockwise
var _room: Room

func _ready() -> void:
	_room = get_parent() as Room
	z_index = 1 # Over the floor and its tiles, under the player and enemies
	_add_post()

# A solid circle on the stalagmites' layer, so the player and enemies walk round the post.
func _add_post() -> void:
	var shape := CircleShape2D.new()
	shape.radius = HUB_RADIUS
	var collision := CollisionShape2D.new()
	collision.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = 1 << (Constants.Layer.GENERAL - 1)
	body.collision_mask = 0
	body.add_child(collision)
	add_child(body)

func _physics_process(delta: float) -> void:
	var player := Game.player
	if _room == null || player == null || player.current_room != _room.room_id || player.in_transition:
		return
	angle = wrapf(angle + Tuning.spinner_speed * delta, 0.0, TAU)
	queue_redraw()
	if player.visible && player.rolling.time_left == 0 && touches(player.global_position + Player.FEET):
		# A hit like an enemy's: a flinch and a push the way the bar is sweeping, then the
		# usual invincibility, so one pass hits once.
		if player.take_damage(Tuning.spinner_damage, Direction.from_vector(sweep()), false):
			Juice.burst(_room, player.global_position + Player.FEET, SPARK, 8, 60.0, Vector2.ZERO, 1.5, 0.25)
	for child in _room.get_children():
		var enemy := child as Enemy
		if enemy != null && !enemy.flies() && !enemy.is_queued_for_deletion() && enemy.health > 0 \
				&& touches(enemy.feet_position()):
			enemy.hurt_by_floor(Tuning.spinner_enemy_damage)

# The way the bar is moving: square to it, clockwise. A standing bar (Tuning.spinner_speed 0)
# still pushes that way.
func sweep() -> Vector2:
	return Vector2.from_angle(angle + PI / 2.0)

# True when the bar passes within HIT_REACH of `global_point`.
func touches(global_point: Vector2) -> bool:
	var tip := global_position + Vector2.from_angle(angle) * radius
	var nearest := Geometry2D.get_closest_point_to_segment(global_point, global_position, tip)
	return nearest.distance_to(global_point) <= HIT_REACH

func _draw() -> void:
	if _room == null:
		return
	var tip := Vector2.from_angle(angle) * radius
	draw_line(Vector2.ZERO, tip, BEAM_GLOW, 4.0)
	draw_line(Vector2.ZERO, tip, BEAM, 2.0)
	draw_line(Vector2.ZERO, tip, BEAM_CORE, 1.0)
