class_name LaserSpinner
extends Node2D

# A trap: a post in the middle of a floor cell with a laser bar `radius` pixels long that
# sweeps round it, clockwise or counterclockwise (`clockwise`), at Tuning.spinner_speed,
# starting out pointing `starting_direction`. The bar stops at the room's walls (and at its
# doorways): a longer one is cut short where it meets them, so it never shows past the
# floor's edge or hurts anyone beyond it. The bar lies along the floor, so it
# hurts whoever's feet it crosses: the player (Tuning.spinner_damage), unless they're
# rolling, which carries them through it, and enemies that walk (Tuning.spinner_enemy_damage;
# flying ones pass over it, as over every floor trap). The player flinches and is knocked
# back the way the bar sweeps, as from an enemy's hit. Each is hurt once per pass, since
# being hit makes them invincible for a moment (Tuning.hurt_invincibility for the player). The post itself is solid, so nobody stands
# where the bar can't reach.
#
# The bar is drawn from three pieces of art, all pointing up: a start that sits over the
# post's lens, an end with the bar's tip, and a middle stretched to fill whatever is left
# between them, so it can be any length.
#
# The room creator places it as an object (RoomDesign "laser_spinner"), with its radius
# dragged out like an enemy's detection radius, its Facing buttons setting which way the bar
# starts out and its CW/CCW buttons which way it turns. It only turns while the player is in its
# room, as the floor's traps only run then.

const HUB_RADIUS := 6.0 # Pixels; the solid post the bar turns round
const HIT_REACH := 5.0 # Pixels from the bar a body's feet must be within to be hit
const SPARK := Color(1.0, 0.45, 0.4)

const StartTexture := preload("res://assets/sprites/traps/laser_start.png") # A strip of BEAM_FRAMES
const MiddleTexture := preload("res://assets/sprites/traps/laser_middle.png") # The same all along its length
const EndTexture := preload("res://assets/sprites/traps/laser_end.png") # A strip of BEAM_FRAMES
const PIECE_SIZE := 16.0 # Pixels; each piece (and each frame of the strips) is this square
const BEAM_FRAMES := 4
const BEAM_FPS := 10.0
const START_PIVOT := 12.0 # Pixels down the start piece to the middle of its flare, put on the post's centre
const START_FLARE := 4.0 # Pixels the flare reaches along the bar; the rest of the piece is plain bar
const END_TIP := 3.0 # Empty pixels above the end piece's tip in its tallest frame

@export var radius := 48.0 # Pixels from the post's centre to the bar's tip
@export var starting_direction := Direction.RIGHT # Which way the bar points when the room starts
@export var clockwise := true # Which way the bar turns

var angle := 0.0 # Radians the bar points at; 0 is to the right, growing clockwise
var _beam_time := 0.0 # Seconds the bar has been running, for its animation
var _room: Room

func _ready() -> void:
	_room = get_parent() as Room
	z_index = 1 # Over the floor and its tiles, under the player and enemies
	var start := Direction.to_vector(starting_direction)
	angle = start.angle() if start != Vector2.ZERO else 0.0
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
	angle = wrapf(angle + _turn_sign() * Tuning.spinner_speed * delta, 0.0, TAU)
	_beam_time += delta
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

# 1 turning clockwise (angles grow clockwise, as y points down), -1 counterclockwise.
func _turn_sign() -> float:
	return 1.0 if clockwise else -1.0

# The way the bar is moving: square to it, the way it turns. A standing bar
# (Tuning.spinner_speed 0) still pushes that way.
func sweep() -> Vector2:
	return Vector2.from_angle(angle + _turn_sign() * PI / 2.0)

# How long the bar is pointing at `angle`: `radius`, or less where the room's floor ends
# first, since the walls round it (and the void past them) would otherwise show the bar
# poking through.
func reach() -> float:
	if _room == null:
		return radius
	return reach_within(_room.floor_rect, position, angle, radius)

# How far a bar `length` long from `from`, pointing at `bar_angle`, gets before leaving
# `rect` (the floor, in the same coordinates). The room creator uses it to draw the bar too.
static func reach_within(rect: Rect2, from: Vector2, bar_angle: float, length: float) -> float:
	var ahead := Vector2.from_angle(bar_angle)
	if ahead.x > 0.0:
		length = minf(length, (rect.end.x - from.x) / ahead.x)
	elif ahead.x < 0.0:
		length = minf(length, (rect.position.x - from.x) / ahead.x)
	if ahead.y > 0.0:
		length = minf(length, (rect.end.y - from.y) / ahead.y)
	elif ahead.y < 0.0:
		length = minf(length, (rect.position.y - from.y) / ahead.y)
	return maxf(length, 0.0)

# True when the bar passes within HIT_REACH of `global_point`.
func touches(global_point: Vector2) -> bool:
	var tip := global_position + Vector2.from_angle(angle) * reach()
	var nearest := Geometry2D.get_closest_point_to_segment(global_point, global_position, tip)
	return nearest.distance_to(global_point) <= HIT_REACH

func _draw() -> void:
	if _room == null:
		return
	var length := reach()
	# Where the start gives way to the middle, and the middle to the end. On a bar too short
	# for both pieces they give up their plain ends, the start first, so the tip stays put.
	var start_length := clampf(length - (PIECE_SIZE - END_TIP), START_FLARE, START_PIVOT)
	var end_length := clampf(length - start_length, 0.0, PIECE_SIZE - END_TIP)
	var middle_length := length - start_length - end_length
	var frame_x := PIECE_SIZE * (int(_beam_time * BEAM_FPS) % BEAM_FRAMES)
	draw_set_transform(Vector2.ZERO, angle + PI / 2.0) # The art points up
	if middle_length > 0.0:
		_draw_piece(MiddleTexture, Rect2(0.0, 0.0, PIECE_SIZE, PIECE_SIZE), start_length + middle_length, middle_length)
	var start_top := START_PIVOT - start_length
	_draw_piece(StartTexture, Rect2(frame_x, start_top, PIECE_SIZE, PIECE_SIZE - start_top), start_length, PIECE_SIZE - start_top)
	if end_length > 0.0:
		_draw_piece(EndTexture, Rect2(frame_x, END_TIP, PIECE_SIZE, end_length), length, end_length)

# Draws `region` of a piece of the bar with its top `top` pixels along the bar from the
# post's centre, reaching `piece_length` pixels back towards it.
func _draw_piece(texture: Texture2D, region: Rect2, top: float, piece_length: float) -> void:
	draw_texture_rect_region(texture, Rect2(-PIECE_SIZE / 2.0, -top, PIECE_SIZE, piece_length), region)
