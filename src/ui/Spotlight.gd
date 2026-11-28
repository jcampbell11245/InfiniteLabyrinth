class_name Spotlight
extends CanvasLayer

# Darkens the whole screen except a circle round one point of the world, or a box round a
# piece of the HUD, to point the player at something (the tutorial puts one on a parry star
# and on the minimap). Add it to the tree, then show_on() or show_on_screen_rect();
# hide_light() fades it out and frees it. It runs while the game is paused, so it can fade
# in over a frozen moment.

const LAYER := 49 # Over the HUD, under dialogue boxes (Merchant.SHOP_LAYER)
const RADIUS := 60.0 # Screen pixels
const RECT_MARGIN := 15.0 # Screen pixels of light round a box, which rounds its corners
const FADE_TIME := 0.15 # Seconds, real time
const SHADER := preload("res://src/ui/spotlight.gdshader")

var _rect: ColorRect
var _material: ShaderMaterial

func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.modulate.a = 0.0
	add_child(_rect)

# Lights the circle round `world_point` (a global position in the game world).
func show_on(world_point: Vector2) -> void:
	_light(get_viewport().get_canvas_transform() * world_point, Vector2.ZERO, RADIUS)

# Lights `rect` (screen pixels, such as a HUD control's global rect) and a margin round it.
func show_on_screen_rect(rect: Rect2) -> void:
	_light(rect.get_center(), rect.size / 2, RECT_MARGIN)

func _light(centre: Vector2, half_size: Vector2, radius: float) -> void:
	var size := get_viewport().get_visible_rect().size
	_rect.position = Vector2.ZERO
	_rect.size = size
	_material.set_shader_parameter("rect_size", size)
	_material.set_shader_parameter("centre", centre)
	_material.set_shader_parameter("half_size", half_size)
	_material.set_shader_parameter("radius", radius)
	create_tween().tween_property(_rect, "modulate:a", 1.0, FADE_TIME)

func hide_light() -> void:
	var tween := create_tween()
	tween.tween_property(_rect, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)
