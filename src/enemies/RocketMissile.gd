class_name RocketMissile
extends Node2D

# One missile of a rocket slime's volley (see RocketSlime). Its position is the point on the
# floor it's aimed at; the sprite above it shows how high up the missile is.
#
#   RISING:    shoots up out of the slime's launcher and off the top of the screen.
#   TRACKING:  a red reticle on the floor chases the player at Tuning.rocket_reticle_speed for
#              Tuning.rocket_track_time seconds. A missile of a spread volley chases a point
#              aim_offset from the player instead (see MissileBarrage).
#   FALLING:   the reticle locks and blinks, and the missile drops onto it over
#              Tuning.rocket_fall_time. Tuning.rocket_parry_window (tighter than an enemy's) before
#              it lands the usual twinkle shows on it, with sparks.
#              A swing begun after the twinkle, by a player within
#              Tuning.rocket_counter_reach of the circle, counters it: it goes RETURNING.
#              Otherwise it goes off, hurting the player if they're inside the circle and not
#              rolling (a roll's invincibility gets through it, as it does any hit).
#   RETURNING: flies back in an arc onto the slime that fired it, killing it outright.
#
# It vanishes if the player leaves the room, and fizzles if its slime calls the volley off.

enum State { RISING, TRACKING, FALLING, RETURNING }

const WHISTLE_SOUND := preload("res://assets/sfx/missile_whistle.wav")
const BLAST_SOUND := preload("res://assets/sfx/missile_blast.wav")
const RISE_HEIGHT := 260.0 # Pixels it climbs: well off the top of the screen
const FALL_HEIGHT := 200.0 # Pixels above the reticle it starts falling from
const RETURN_ARC := 30.0 # Pixels the arc back to the slime bulges upward
const TRACK_RADIUS_START := 2.0 # The reticle opens out from this many times its radius as it appears
const RETICLE_COLOR := Color(0.95, 0.15, 0.1, 0.9)
const RETICLE_FILL := Color(0.95, 0.15, 0.1, 0.12)
const LOCKED_BLINK := 12.0 # Blinks/sec once locked
const TWINKLE_OFFSET := Vector2(0, 6) # On the missile's nose (the sprite's own units)
const COUNTER_SPARK := Color(1, 0.95, 0.7)
const PARRY_SPARK := Color(1, 0.95, 0.7) # Sparks with the twinkle
const COUNTER_HITSTOP := 0.1
const BLAST_FIRE := Color(1, 0.6, 0.15)
const BLAST_SMOKE := Color(0.35, 0.33, 0.33)

var state := State.RISING
var shooter: RocketSlime
var room: Room
var aim_offset := Vector2.ZERO # Pixels from the player its reticle chases; set by MissileBarrage
var _elapsed := 0.0 # Seconds in the current state
var _height := 0.0 # Pixels above its floor point
var _twinkled_at := -1 # Ticks (ms) its twinkle showed; -1 before
var _return_from := Vector2.ZERO # Room-local floor point it was countered at
var _return_height := 0.0
var _done := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

# Sent up by `slime`, from where it stands now (set position first).
func launch(slime: RocketSlime) -> void:
	shooter = slime
	room = slime.room
	_set_state(State.RISING)

func _process(delta: float) -> void:
	if _done:
		return
	if room == null || !room.player_active || Game.player.current_room != room.room_id:
		queue_free()
		return
	_elapsed += delta
	match state:
		State.RISING: _rise()
		State.TRACKING: _track(delta)
		State.FALLING: _fall()
		State.RETURNING: _return()
	_sprite.position.y = -_height
	queue_redraw()

func _set_state(new_state: State) -> void:
	state = new_state
	_elapsed = 0.0
	match state:
		State.RISING:
			_sprite.flip_v = true # The art points down
		State.TRACKING:
			_sprite.visible = false
			position = _player_point()
		State.FALLING:
			_sprite.visible = true
			_sprite.flip_v = false
			_sprite.rotation = 0.0
			_height = FALL_HEIGHT
			Juice.one_shot(WHISTLE_SOUND, 0.08)

func _rise() -> void:
	var t := clampf(_elapsed / maxf(Tuning.rocket_launch_time, 0.01), 0, 1)
	_height = RISE_HEIGHT * t * t # Speeding up as it goes
	if t >= 1:
		_set_state(State.TRACKING)

func _track(delta: float) -> void:
	position = position.move_toward(_player_point(), Tuning.rocket_reticle_speed * delta)
	if _elapsed >= Tuning.rocket_track_time:
		_set_state(State.FALLING)

func _fall() -> void:
	var fall_time := fall_duration()
	var t := clampf(_elapsed / fall_time, 0, 1)
	_height = FALL_HEIGHT * (1 - t * t)
	if _twinkled_at < 0 && fall_time - _elapsed <= parry_window():
		_twinkled_at = Time.get_ticks_msec()
		Juice.twinkle(_sprite, TWINKLE_OFFSET)
		# Sparks off its nose too, so the moment to swing can't be missed among the rest.
		Juice.burst(room, global_position + Vector2(0, -_height) + TWINKLE_OFFSET, PARRY_SPARK,
			8, 50.0, Vector2.ZERO, 1.2, 0.2)
	if _twinkled_at >= 0 && swing_counters(Game.player.swing_started_at, Game.player.is_slashing(),
			Game.player.global_position):
		counter()
	elif t >= 1:
		explode(true)

# Seconds from locking on to landing: never less than the parry window, so the twinkle
# always gets its full window.
static func fall_duration() -> float:
	return maxf(Tuning.rocket_fall_time, parry_window())

# Seconds from the twinkle to landing: tighter than an enemy's (Tuning.rocket_parry_window),
# widened by a ram stick like any other.
static func parry_window() -> float:
	return ItemEffects.parry_window(Tuning.rocket_parry_window)

# A player swing begun at `swing_started_at` (ticks ms), `slashing` now, standing at global
# `player_at`, sends the missile back: begun after the twinkle (an earlier swing, still out,
# doesn't count, as an early swing doesn't parry an enemy), close enough to reach it.
func swing_counters(swing_started_at: int, slashing: bool, player_at: Vector2) -> bool:
	if state != State.FALLING || _twinkled_at < 0 || !slashing || swing_started_at < _twinkled_at:
		return false
	return player_at.distance_to(global_position) <= Tuning.rocket_blast_radius + Tuning.rocket_counter_reach

# Countered: sparks and the clash's hit-stop, then back towards the slime.
func counter() -> void:
	if state != State.FALLING:
		return
	var player := Game.player
	player.mark_swing_parried()
	Juice.burst(room, global_position + Vector2(0, -_height), COUNTER_SPARK, 14, 110.0, Vector2.ZERO, 2.0, 0.3)
	Juice.clank()
	Juice.deflect_sound()
	Juice.hitstop(COUNTER_HITSTOP)
	Juice.shake(Juice.SHAKE_MEDIUM)
	_return_from = position
	_return_height = _height
	_sprite.modulate = Projectile.PLAYER_OWNED_TINT
	state = State.RETURNING
	_elapsed = 0.0

func _return() -> void:
	var target := _return_from
	if is_instance_valid(shooter) && !shooter.is_queued_for_deletion():
		target = shooter.position
	var t := clampf(_elapsed / maxf(Tuning.rocket_return_time, 0.01), 0, 1)
	var before := position + Vector2(0, -_height)
	position = _return_from.lerp(target, t)
	_height = lerpf(_return_height, 0, t) + sin(PI * t) * RETURN_ARC
	var travel := position + Vector2(0, -_height) - before
	if travel.length() > 0.01:
		_sprite.rotation = travel.angle() - PI / 2 # The art points down
	if t >= 1:
		if is_instance_valid(shooter) && !shooter.is_queued_for_deletion():
			shooter.hit_by_own_missile()
		explode(false)

# Goes off where it is: the player is hurt if `hurts_player` and they're in the circle and
# not rolling.
func explode(hurts_player: bool) -> void:
	if _done:
		return
	_done = true
	var at := global_position
	Explosion.spawn(room, at)
	Juice.burst(room, at, BLAST_FIRE, 12, 90.0, Vector2.ZERO, 2.0, 0.35)
	Juice.burst(room, at, BLAST_SMOKE, 6, 40.0, Vector2.UP, 3.0, 0.6)
	Juice.splat(room, at, BLAST_SMOKE.darkened(0.4), Tuning.rocket_blast_radius * 0.4)
	Juice.one_shot(BLAST_SOUND, 0.08)
	Juice.shake(Juice.SHAKE_MEDIUM)
	if hurts_player:
		_hurt_player(at)
	queue_free()

func _hurt_player(at: Vector2) -> void:
	var player := Game.player
	var offset := player.global_position - at
	if offset.length() > Tuning.rocket_blast_radius || player.rolling.time_left > 0:
		return
	if player.take_damage(blast_damage(), _nearest_direction(offset), false) \
			&& is_instance_valid(shooter) && !shooter.is_queued_for_deletion():
		shooter.landed_hit()

# Through the F2 enemy damage multiplier and its slime's server attack boost, as `damage` is.
func blast_damage() -> float:
	var boost := shooter.buff_multiplier(ServerBuff.Kind.ATTACK) \
		if is_instance_valid(shooter) else 1.0
	return Tuning.rocket_blast_damage * Tuning.enemy_damage_multiplier * boost

# Called off by its slime before landing: a puff of smoke, and gone. Not once countered.
func fizzle() -> void:
	if _done || state == State.RETURNING:
		return
	_done = true
	if state != State.RISING:
		Juice.burst(room, global_position + Vector2(0, -_height), BLAST_SMOKE, 6, 30.0, Vector2.UP, 2.0, 0.4)
	queue_free()

func _draw() -> void:
	if state != State.TRACKING && state != State.FALLING:
		return
	var radius := Tuning.rocket_blast_radius
	var color := RETICLE_COLOR
	if state == State.TRACKING:
		var t := clampf(_elapsed / 0.25, 0, 1) # Opens in over a quarter second
		radius *= lerpf(TRACK_RADIUS_START, 1.0, t)
		color.a *= 0.7
	elif int(_elapsed * LOCKED_BLINK) % 2 == 1:
		color = color.lightened(0.5)
	draw_circle(Vector2.ZERO, radius, RETICLE_FILL)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, color, 1.0)
	# Crosshair ticks across the ring, and a dot in the middle
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(dir * (radius - 3), dir * (radius + 3), color, 1.0)
	draw_rect(Rect2(-0.5, -0.5, 1, 1), color)

# The floor point its reticle chases, room-local: the player's, or aim_offset from it.
func _player_point() -> Vector2:
	return room.to_local(Game.player.global_position) + aim_offset

static func _nearest_direction(v: Vector2) -> String:
	if absf(v.x) >= absf(v.y):
		return Direction.LEFT if v.x < 0 else Direction.RIGHT
	return Direction.UP if v.y < 0 else Direction.DOWN
