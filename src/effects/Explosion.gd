class_name Explosion
extends AnimatedSprite2D

# A one-off fireball puff that plays once and frees itself: where a slime's missile goes off
# (RocketMissile, TankMissile). Made in code, so it needs no scene of its own.

const FRAMES := preload("res://src/effects/ExplosionFrames.tres")

# An explosion at global point `at`, added to `parent` (a room), `size` times its drawn size.
static func spawn(parent: Node, at: Vector2, size := 1.0) -> void:
	var boom := Explosion.new()
	boom.sprite_frames = FRAMES
	boom.scale = Vector2.ONE * size
	boom.z_index = 15 # Over the enemies and the player it catches
	parent.add_child(boom)
	boom.global_position = at
	boom.animation_finished.connect(boom.queue_free)
	boom.play(&"default")
