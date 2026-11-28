class_name HeldTwinkle
extends Node2D

# The "about to strike" glint (Twinkle) at full size and still, for as long as its owner
# keeps it: the tutorial holds one on a blade while it freezes the game on it (the usual
# glint pops in and away, so a frozen moment could catch it at nothing). With `solid` set
# (a knight's unparryable swing) it's that colour all over, like Twinkle's.

const TwinkleArt := preload("res://src/effects/Twinkle.gd")

var solid := Color(0, 0, 0, 0) # Transparent: the art's own colours

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 5
	if solid.a > 0:
		Juice.add_flash(self)
		var flash := material as ShaderMaterial
		flash.set_shader_parameter("flash_color", solid)
		flash.set_shader_parameter("flash", 1.0)

func _draw() -> void:
	var size := Vector2.ONE * TwinkleArt.SIZE
	draw_texture_rect_region(StatusBars.ICON_SHEET, Rect2(-size / 2, size),
		StatusBars.cell_region(TwinkleArt.SHEET_CELL))
