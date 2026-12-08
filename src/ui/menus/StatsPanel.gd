extends Control
class_name StatsPanel

# A page of label/value records in a dark, gold-edged panel. The title screen shows the
# lifetime stats with it, and the death screen shows the run that just ended, so the same
# page serves both. The title's page can also clear the lifetime records, asking first. The
# host gives it a size: the title's 704x396 canvas, or the whole screen after a death.
# Everything inside is measured against the title canvas and grows with it, so the page
# reads the same at either size.

signal closed
signal reset_confirmed

const FONT := preload("res://assets/fonts/8-BIT WONDER.TTF")
const DESIGN_HEIGHT := 396.0 # Height the sizes below are measured against (the title canvas)
const PANEL_WIDTH := 408.0
const ROW_HEIGHT := 24.0
const ROW_GAP := 8.0 # Space between a row's label and its value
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
var _message: Label
var _reset: Button
var _close: Button
var _row_nodes: Array[Control] = []
var _confirming := false # Showing the "are you sure?" page instead of the records
var _allow_reset := false
# The page as the host gave it, kept so cancelling the confirmation can put the records back.
var _stats_title := ""
var _stats_rows: Array[PackedStringArray] = []
var _stats_button := ""

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _unhandled_input(event: InputEvent) -> void:
	if visible && event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if !handle_cancel():
			closed.emit()

# Escape or B: leaves the confirmation if it's open (returns true), otherwise the caller
# closes the page (returns false).
func handle_cancel() -> bool:
	if !_confirming:
		return false
	_cancel_confirmation()
	return true

# Fills the page and shows it. Each row is [label, value]; the host says what the page and
# its button are called. With allow_reset, a Reset button sits beside the close button.
func show_stats(title: String, rows: Array[PackedStringArray], button_text: String,
		allow_reset := false) -> void:
	_confirming = false
	_allow_reset = allow_reset
	_stats_title = title
	_stats_rows = rows.duplicate()
	_stats_button = button_text
	_show_rows()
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

	_message = Label.new()
	_message.add_theme_font_override("font", FONT)
	_message.add_theme_color_override("font_color", TEXT_COLOR)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.hide()
	_panel.add_child(_message)

	_reset = _make_button()
	_reset.pressed.connect(_on_reset_pressed)
	_panel.add_child(_reset)

	_close = _make_button()
	_close.pressed.connect(_on_close_pressed)
	_panel.add_child(_close)

func _make_button() -> Button:
	var button := Button.new()
	button.add_theme_font_override("font", FONT)
	button.add_theme_color_override("font_color", TEXT_COLOR)
	button.add_theme_color_override("font_focus_color", FOCUS_COLOR)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	return button

# The records page, after showing it or cancelling the confirmation.
func _show_rows() -> void:
	var s := _scale()
	_clear_rows()
	_message.hide()
	_heading.text = _stats_title
	_heading.add_theme_font_size_override("font_size", roundi(HEADING_FONT_SIZE * s))
	_heading.position = Vector2(0, 14 * s)
	_heading.size = Vector2(PANEL_WIDTH * s, 24 * s)

	var row_height := ROW_HEIGHT * s
	_panel.size = Vector2(PANEL_WIDTH * s, (HEADER_HEIGHT + FOOTER_HEIGHT) * s
		+ row_height * _stats_rows.size())
	_panel.position = ((size - _panel.size) / 2.0).round()

	for i in _stats_rows.size():
		_add_row(_stats_rows[i][0], _stats_rows[i][1],
			HEADER_HEIGHT * s + i * row_height, row_height, s)

	_confirming = false
	_reset.text = "RESET"
	_reset.visible = _allow_reset
	_close.text = _stats_button
	_resize_buttons(s)

# Asks before clearing the lifetime records. The panel keeps the records page's size, so
# nothing jumps, and Cancel is focused so a stray press can't wipe them.
func _ask_confirmation() -> void:
	_confirming = true
	var s := _scale()
	_clear_rows()
	_heading.text = "ARE YOU SURE?"
	_heading.add_theme_font_size_override("font_size", roundi(HEADING_FONT_SIZE * s))
	_heading.position = Vector2(0, 14 * s)
	_heading.size = Vector2(PANEL_WIDTH * s, 24 * s)

	var top := HEADER_HEIGHT * s
	var bottom := _panel.size.y - FOOTER_HEIGHT * s
	# Short, explicitly broken lines: an autowrapping label's height depends on its width,
	# which makes its minimum size huge before the width is set.
	_message.text = "THIS CLEARS EVERY\nLIFETIME RECORD.\nCANNOT BE UNDONE."
	_message.add_theme_font_size_override("font_size", roundi(ROW_FONT_SIZE * s))
	_message.position = Vector2(SIDE_PAD * s, top)
	_message.size = Vector2(_panel.size.x - SIDE_PAD * 2.0 * s, bottom - top)
	_message.show()

	_reset.text = "YES"
	_reset.visible = true
	_close.text = "CANCEL"
	_resize_buttons(s)
	_close.grab_focus()

func _cancel_confirmation() -> void:
	_show_rows()
	_close.grab_focus()

func _on_reset_pressed() -> void:
	if _confirming:
		reset_confirmed.emit()
	else:
		_ask_confirmation()

func _on_close_pressed() -> void:
	if _confirming:
		_cancel_confirmation()
	else:
		closed.emit()

func _scale() -> float:
	return size.y / DESIGN_HEIGHT

func _resize_buttons(s: float) -> void:
	var y := _panel.size.y - (FOOTER_HEIGHT + BUTTON_SIZE.y) / 2.0 * s
	_close.add_theme_font_size_override("font_size", roundi(ROW_FONT_SIZE * s))
	_close.size = BUTTON_SIZE * s
	_reset.add_theme_font_size_override("font_size", roundi(ROW_FONT_SIZE * s))
	_reset.size = BUTTON_SIZE * s
	if _reset.visible:
		var pad := SIDE_PAD * s
		_reset.position = Vector2(pad, y)
		_close.position = Vector2(_panel.size.x - pad - _close.size.x, y)
	else:
		_close.position = Vector2((_panel.size.x - _close.size.x) / 2.0, y)

func _add_row(label: String, value: String, y: float, row_height: float, s: float) -> void:
	var font_size := roundi(ROW_FONT_SIZE * s)
	var pad := SIDE_PAD * s
	# The value gets everything the label doesn't use, rather than a fixed half, so a long
	# total can't grow left over the label. It shrinks if even that isn't enough.
	var label_width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var value_x := pad + label_width + ROW_GAP * s
	var value_width := PANEL_WIDTH * s - pad - value_x
	var name_label := Label.new()
	name_label.text = label
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", font_size)
	name_label.add_theme_color_override("font_color", TEXT_COLOR)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(pad, y)
	name_label.size = Vector2(label_width, row_height)
	_panel.add_child(name_label)

	var value_label := Label.new()
	value_label.text = value
	value_label.add_theme_font_override("font", FONT)
	value_label.add_theme_font_size_override("font_size",
		_fitted_font_size(value, value_width, font_size))
	value_label.add_theme_color_override("font_color", HEADING_COLOR)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.position = Vector2(value_x, y)
	value_label.size = Vector2(value_width, row_height)
	_panel.add_child(value_label)
	_row_nodes.append(name_label)
	_row_nodes.append(value_label)

# Steps a value's font down (to half the row's at most) until it fits its column.
func _fitted_font_size(value: String, width: float, font_size: int) -> int:
	var smallest := maxi(roundi(font_size / 2.0), 1)
	var fitted := font_size
	while fitted > smallest && FONT.get_string_size(
			value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
		fitted -= 1
	return fitted

func _clear_rows() -> void:
	for node in _row_nodes:
		_panel.remove_child(node)
		node.queue_free()
	_row_nodes.clear()
