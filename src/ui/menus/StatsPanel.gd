extends Control
class_name StatsPanel

# A page of label/value records in a dark, gold-edged panel. The title screen shows the
# lifetime stats with it, and the death screen shows the run that just ended, so the same
# page serves both. The host gives it a size: the title's 704x396 canvas, or the whole
# screen after a death. Everything inside is measured against the title canvas and grows
# with it, so the page reads the same at either size.

signal closed

const FONT := preload("res://assets/fonts/8-BIT WONDER.TTF")
const DESIGN_HEIGHT := 396.0 # Height the sizes below are measured against (the title canvas)
const PANEL_WIDTH := 364.0
const ROW_HEIGHT := 24.0
const HEADER_HEIGHT := 54.0
const FOOTER_HEIGHT := 62.0
const SIDE_PAD := 24.0
const HEADING_FONT_SIZE := 18
const ROW_FONT_SIZE := 16
const BUTTON_SIZE := Vector2(140, 32)
const GOLD := Color(0.75, 0.65, 0.35)
const HEADING_COLOR := Color(1, 0.9, 0.55)
const TEXT_COLOR := Color(1, 1, 1)
const FOCUS_COLOR := Color(1, 1, 0.65)
const SHADE_COLOR := Color(0, 0, 0, 0.7)

var _shade: ColorRect
var _panel: Panel
var _heading: Label
var _close: Button
var _row_nodes: Array[Control] = []

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _unhandled_input(event: InputEvent) -> void:
	if visible && event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()

# Fills the page and shows it. Each row is [label, value]; the host says what the page and
# its button are called.
func show_stats(title: String, rows: Array[PackedStringArray], button_text: String) -> void:
	var s := size.y / DESIGN_HEIGHT
	_clear_rows()
	_heading.text = title
	_heading.add_theme_font_size_override("font_size", roundi(HEADING_FONT_SIZE * s))
	_heading.position = Vector2(0, 14 * s)
	_heading.size = Vector2(PANEL_WIDTH * s, 24 * s)

	var row_height := ROW_HEIGHT * s
	_panel.size = Vector2(PANEL_WIDTH * s, (HEADER_HEIGHT + FOOTER_HEIGHT) * s + row_height * rows.size())
	_panel.position = ((size - _panel.size) / 2.0).round()

	for i in rows.size():
		_add_row(rows[i][0], rows[i][1], HEADER_HEIGHT * s + i * row_height, row_height, s)

	_close.text = button_text
	_close.add_theme_font_size_override("font_size", roundi(ROW_FONT_SIZE * s))
	_close.size = BUTTON_SIZE * s
	_close.position = Vector2((_panel.size.x - _close.size.x) / 2.0,
		_panel.size.y - (FOOTER_HEIGHT + BUTTON_SIZE.y) / 2.0 * s)
	show()
	_close.grab_focus()

func focus_first() -> void:
	_close.grab_focus()

func _build() -> void:
	_shade = ColorRect.new()
	_shade.color = SHADE_COLOR
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.035, 0.055, 1)
	style.border_color = GOLD
	style.set_border_width_all(3)
	_panel = Panel.new()
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_heading = Label.new()
	_heading.add_theme_font_override("font", FONT)
	_heading.add_theme_color_override("font_color", HEADING_COLOR)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_heading)

	_close = Button.new()
	_close.add_theme_font_override("font", FONT)
	_close.add_theme_color_override("font_color", TEXT_COLOR)
	_close.add_theme_color_override("font_focus_color", FOCUS_COLOR)
	_close.mouse_filter = Control.MOUSE_FILTER_STOP
	_close.pressed.connect(closed.emit)
	_panel.add_child(_close)

func _add_row(label: String, value: String, y: float, row_height: float, s: float) -> void:
	var font_size := roundi(ROW_FONT_SIZE * s)
	var pad := SIDE_PAD * s
	var half := PANEL_WIDTH * s / 2.0
	var name_label := Label.new()
	name_label.text = label
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", font_size)
	name_label.add_theme_color_override("font_color", TEXT_COLOR)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(pad, y)
	name_label.size = Vector2(half - pad, row_height)
	_panel.add_child(name_label)

	var value_label := Label.new()
	value_label.text = value
	value_label.add_theme_font_override("font", FONT)
	value_label.add_theme_font_size_override("font_size", font_size)
	value_label.add_theme_color_override("font_color", HEADING_COLOR)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.position = Vector2(half, y)
	value_label.size = Vector2(half - pad, row_height)
	_panel.add_child(value_label)
	_row_nodes.append(name_label)
	_row_nodes.append(value_label)

func _clear_rows() -> void:
	for node in _row_nodes:
		_panel.remove_child(node)
		node.queue_free()
	_row_nodes.clear()
