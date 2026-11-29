class_name RockProjectile
extends Projectile

# The miniature catapult's stone: a slow shot that bursts over an area when it reaches an
# enemy, a wall or the end of its life. The blast hurts enemies only (the player is the one
# firing it) and uses Enemy.hurt_by_blast, so a knight's block and the flicker after a sword
# hit don't let a rock that landed a moment later pass straight through.

const BLAST_SMOKE := Color(0.55, 0.48, 0.4)
const BLAST_SPARKS := Color(0.9, 0.8, 0.55)
const STAIN := Color(0.18, 0.15, 0.13, 0.75)
const BLAST_SOUND := preload("res://assets/sfx/rumble1.wav")
const STAIN_OFFSET := Vector2(0, 11)

@export var blast_radius := 28.0 # Pixels; set from Tuning.catapult_radius when fired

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
	var room := get_parent() as Node2D
	if room != null:
		Juice.burst(room, at, BLAST_SMOKE, 12, 90.0, Vector2.ZERO, 2.5, 0.5)
		Juice.burst(room, at, BLAST_SPARKS, 6, 120.0, Vector2.ZERO, 1.5, 0.3)
		Juice.splat(room, at + STAIN_OFFSET, STAIN, blast_radius * 0.4)
		for node in room.get_children():
			var enemy := node as Enemy
			if enemy != null && !enemy.is_queued_for_deletion() \
					&& enemy.global_position.distance_to(at) <= blast_radius:
				enemy.hurt_by_blast(at, damage)
	Juice.one_shot(BLAST_SOUND, 0.06, 0.7)
	Juice.shake(Juice.SHAKE_MEDIUM)
	Juice.hitstop(0.04)
	queue_free()
