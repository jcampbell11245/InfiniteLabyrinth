class_name RockProjectile
extends Projectile

# The miniature catapult's stone: a slow shot that bursts when it reaches an enemy, a wall
# or the end of its life. Its blast covers the impact square and every square touching it.
# Player shots are parented to the Overworld, not the room, so enemies are found through their
# group and checked by room; Enemy.hurt_by_blast makes a knight's block and the flicker after
# a sword hit unable to let a rock that landed a moment later pass straight through.

const BLAST_SMOKE := Color(0.55, 0.48, 0.4)
const BLAST_SPARKS := Color(0.9, 0.8, 0.55)
const STAIN := Color(0.18, 0.15, 0.13, 0.75)
const BLAST_SOUND := preload("res://assets/sfx/rumble1.wav")
const STAIN_OFFSET := Vector2(0, 11)
const ENEMY_GROUP := "enemies"

@export var blast_cells := 1 # Squares out from the impact in each direction, corners included

var _exploded := false

# Overrides Projectile._impact, which the hitbox signals call. The impact effect and the
# damage happen here instead of the shot simply vanishing.
func _impact() -> void:
	explode()

func _on_existence_time_timeout() -> void:
	explode()

func explode() -> void:
	if _exploded:
		return
	_exploded = true
	var at := global_position
	_hit = true
	var room := _blast_room()
	var cells := maxi(blast_cells, 0)
	if room != null:
		Juice.burst(room, at, BLAST_SMOKE, 12, 90.0, Vector2.ZERO, 2.5, 0.5)
		Juice.burst(room, at, BLAST_SPARKS, 6, 120.0, Vector2.ZERO, 1.5, 0.3)
		Juice.splat(room, at + STAIN_OFFSET, STAIN, (cells * 2 + 1) * Room.CELL_SIZE * 0.5)
		var impact := _cell_of(room, at)
		for node in get_tree().get_nodes_in_group(ENEMY_GROUP):
			var enemy := node as Enemy
			if enemy == null || enemy.room != room || enemy.is_queued_for_deletion():
				continue
			var cell := _cell_of(room, enemy.feet_position())
			if maxi(absi(cell.x - impact.x), absi(cell.y - impact.y)) <= cells:
				enemy.hurt_by_blast(at, damage)
	Juice.one_shot(BLAST_SOUND, 0.06, 0.7)
	Juice.shake(Juice.SHAKE_MEDIUM)
	Juice.hitstop(0.04)
	queue_free()

# The player is always in the room the rock was fired in, even though the rock itself lives
# beside them under the Overworld. A manually placed rock can fall back to its parent.
func _blast_room() -> Room:
	if Game.player != null:
		var room := Game.room_by_id(Game.player.current_room)
		if room != null:
			return room
	return get_parent() as Room

func _cell_of(room: Room, point: Vector2) -> Vector2i:
	return Vector2i((room.to_local(point) / Room.CELL_SIZE).floor())
