extends Node2D

# The room creator, opened with F1 on the title screen. Shows a blank 13x13 room to paint:
# pick a tool on the left (Eraser and Select on top, then tiles, traps and enemies in their
# own tabs, as scrolling grids of icons), left-click or drag on the floor to paint it,
# right-click to erase. Play builds the room on its own to test it (F1 there comes back here); Export
# asks for the room's name and writes it to a text file of that name (and the clipboard)
# that can be turned into a room scene, and Open folder shows where the files went. Import (or dropping a file on the window) opens an
# exported file again, replacing the design as one undo step. Ctrl+Z undoes; Ctrl+Y or Ctrl+Shift+Z redo.
#
# A goblin or knight that's just been placed, or clicked with the Select tool, shows its
# detection radius as a circle; dragging the circle's edge (with any tool) resizes it. The
# filled half is the side it watches: it can't see behind itself.
#
# The Roaming buttons set what the selected goblin or knight does before it notices the
# player: None (stands still), Path or Area. Picking Path or Area switches to the Select
# tool. With a Path enemy selected, clicking or dragging on the floor draws its path (it
# walks there and back; finish on the enemy itself to make a loop it walks round);
# right-click a point to take it off. With an Area enemy selected,
# drag the box's edges or corners to grow or shrink it. Every roaming enemy's path or area
# shows faintly; the selected one's brightly.
#
# The Facing buttons set which way the selected goblin or knight faces when the room
# starts: Up, Down, Left, Right, or Auto, which turns it to face the player as they come
# into the room. Its sprite shows the facing; an Auto one is marked "auto".
# For a spike slider they set which way it sets off (not Auto), shown by an arrow on it.
# For a laser spinner they set which way its bar points when the room starts (not Auto), and
# the CW and CCW buttons at the end of the Roaming row which way it turns; its bar's start
# and a curved arrow the way it turns are drawn on it.
#
# The Pilot switch, at the end of the Roaming row while an orc, dragon or centaur is
# selected, puts a goblin pilot on it from the start (Enemy.spawn_with_pilot); the pilot is
# drawn riding it. Without it, any of them may still get one at random in the game
# (Tuning.pilot_spawn_chance).
#
# The Mark tool (beside Eraser and Select) marks an enemy, or unmarks it, with a click
# (right-click unmarks): in a room that clears by Marked, only the marked enemies have to die
# to open the doors (Enemy.must_kill). Every enemy that has to die wears a skull, as in the
# game: all of them in a room that clears by Enemies, the marked ones in one that clears by
# Marked. In a room that clears some other way, marked enemies' skulls show faintly.
#
# Selecting a server swaps those rows for its own: Boost (Attack, Defense, Speed, Random, or
# Swap for one that keeps switching), Pool (which boosts Random and Swap pick from) and
# Area (a circle, whose edge drags like a detection radius, or the whole room). Every
# server's area shows tinted as in the game; the selected one's brighter.

const TITLE_SCENE := "res://src/ui/menus/TitleScreen.tscn"
const PLAY_SCENE := "res://src/world/Overworld.tscn"
# Exports go in a room_designs folder: in the project when it's run from source, beside the
# game's executable in an exported build (where players can find it), and in the user data
# folder if neither can be written to (a read-only install folder, or inside a macOS app).
const EXPORT_FOLDER := "room_designs"
const EXPORT_DIR_FALLBACK := "user://room_designs"
# Godot's own file dialog, where there's no system one: share of the screen, and text scale.
const IMPORT_DIALOG_RATIO := 0.6
const IMPORT_DIALOG_SCALE := 2.0
# Export's name prompt: text scale, width of the name box (in its own scaled pixels), and
# the tint of the line saying which file it will write.
const EXPORT_DIALOG_SCALE := 2.0
const EXPORT_NAME_WIDTH := 320.0
const EXPORT_FILE_COLOR := Color(1, 1, 1, 0.6)

const ZOOM := 2.5
const PANEL_WIDTH := 500.0 # Screen pixels; the room is centred in the space right of it
const FONT_SIZE := 26
const FACING_FONT_SIZE := 22 # Five buttons share the Facing row
const CLEAR_FONT_SIZE := 22 # Four buttons share the Room clears by row
# The side panel has to fit a 1080-high screen with its tallest rows showing (a selected
# enemy's two lines of info, a warning two lines long), so it's spaced tightly.
const PANEL_SEPARATION := 4 # Between the panel's rows
const PANEL_MARGIN_SIDE := 24
const PANEL_MARGIN_END := 16 # Above and below
# The Brightness slider's range and step, as Room.brightness (times the cave's brightness).
const BRIGHTNESS_MIN := 0.25
const BRIGHTNESS_MAX := 1.5
const BRIGHTNESS_STEP := 0.05
const BRIGHTNESS_LABEL_WIDTH := 80.0 # Screen pixels for the "100%" beside the slider
const GRID_COLOR := Color(1, 1, 1, 0.08)
const HOVER_COLOR := Color(1, 0.9, 0.3, 0.9)
const ERASE_COLOR := Color(1, 0.3, 0.3, 0.9)
const SELECTED_COLOR := Color(0.95, 0.8, 0.35) # Background of the selected tool and clear condition
const RADIUS_LINE := Color(0.4, 0.85, 1.0, 0.8) # The selected enemy's detection circle
const RADIUS_LINE_HOT := Color(0.75, 0.95, 1.0, 1.0) # Its edge under the mouse, or being dragged
const RADIUS_FILL := Color(0.4, 0.85, 1.0, 0.12) # The half in front, where it can see
const RADIUS_GRAB := 4.0 # Room pixels either side of the circle's (or area's) edge that grab it
const ROAM_LINE := Color(0.55, 1.0, 0.45, 0.9) # The selected enemy's path or area
const ROAM_LINE_HOT := Color(0.85, 1.0, 0.75, 1.0) # An area edge under the mouse, or being dragged
const ROAM_FILL := Color(0.55, 1.0, 0.45, 0.12)
const ROAM_UNSELECTED := 0.35 # Alpha multiplier for the paths and areas of enemies not selected
const AUTO_MARK := Color(1, 0.9, 0.4, 0.95) # The "auto" over an enemy that turns to face the player
const AUTO_MARK_SIZE := 9 # Room pixels
const AUTO_MARK_RISE := 27.0 # Room pixels above the enemy's origin
const SLIDER_ARROW := Color(1, 0.9, 0.4, 0.95) # The arrow on a spike slider showing which way it sets off
const SLIDER_ARROW_LENGTH := 8.0 # Room pixels from the middle of its cell to the arrow's tip
const SPINNER_BAR := Color(1.0, 0.3, 0.3, 0.8) # A laser spinner's bar where it starts out
const SPINNER_TURN_RADIUS := 9.0 # Room pixels; the curved arrow round a spinner's post
const SPINNER_TURN_SWEEP := PI * 0.6 # Radians of the curved arrow, ending at its head
const SKULL_IDLE_ALPHA := 0.35 # A marked enemy's skull while the room doesn't clear by Marked
const SELECT_TOOL := 1 # Index of Select in TOOLS
# The tool picker (see _build_tool_picker).
const TOOL_TAB_NAMES: Array[String] = ["Tiles", "Traps", "Enemies"]
# Special tiles that go in the Traps tab; the rest of the cells go in Tiles.
const TRAP_CELLS: Array[RoomDesign.Cell] = [RoomDesign.Cell.WIRES, RoomDesign.Cell.SPIKES,
	RoomDesign.Cell.CRACKED, RoomDesign.Cell.PLATE, RoomDesign.Cell.PASTE, RoomDesign.Cell.LAUNCHER_RIGHT,
	RoomDesign.Cell.POISON, RoomDesign.Cell.QUICKSAND, RoomDesign.Cell.BUMPER]
# What each special tile does, shown when hovering its tool.
const SPECIAL_TIPS := {
	RoomDesign.Cell.WIRES: "Exposed wires: spark, then shock whoever's on them. Swing into them while live to break them",
	RoomDesign.Cell.SPIKES: "Spikes: hurt on stepping on, and every second stood on",
	RoomDesign.Cell.CRACKED: "Cracked floor: gives way into a pit when stood on, then mends",
	RoomDesign.Cell.SLICK: "Slick floor: keeps your momentum, so you slide",
	RoomDesign.Cell.PLATE: "Pressure plate: shocks whoever steps on it. Swing into it while live to break it",
	RoomDesign.Cell.PASTE: "Thermal paste: holds whoever steps in; three rolls break free (enemies tear free on their third trip to its edge)",
	RoomDesign.Cell.SLOW: "Slow tile: slower walking, rolling and attacking",
	RoomDesign.Cell.FAST: "Speed tile: faster walking, rolling and attacking",
	RoomDesign.Cell.CONVEYOR_UP: "Conveyor belt: carries whoever stands on it up",
	RoomDesign.Cell.CONVEYOR_DOWN: "Conveyor belt: carries whoever stands on it down",
	RoomDesign.Cell.CONVEYOR_LEFT: "Conveyor belt: carries whoever stands on it left",
	RoomDesign.Cell.CONVEYOR_RIGHT: "Conveyor belt: carries whoever stands on it right",
	RoomDesign.Cell.LAUNCHER_RIGHT: "Arrow launcher: a hole in the wall that shoots an arrow straight out across the room every couple of seconds. Goes against a wall, facing out of it; click one in a corner to turn it to the other wall",
	RoomDesign.Cell.POISON: "Poison: drains your time while you stand on it (rolling too). Enemies don't mind it",
	RoomDesign.Cell.QUICKSAND: "Quicksand: slower walking, rolling and attacking. Stay in it too long and you sink and fall as down a pit; step out and you're straight back up. Rolling doesn't sink you further. Enemies are only slowed",
	RoomDesign.Cell.BUMPER: "Bumper: solid, like a rock; knocks whoever runs into it back the way they came, with no damage",
	RoomDesign.Cell.BARS: "Metal bars: a cage, with bars round the outside of a group. They stop the player and enemies like a wall, but shots fly through and enemies see through them. An enemy placed on bars stands inside the cage",
	RoomDesign.Cell.SIMON: "Simon says tile: in a room cleared by switches, they light up in a random order as you come in; step on them in that order to open the doors. A wrong step hurts and shows the order again. Not in a room with switches",
}
const TOOL_TABS_HEIGHT := 250.0 # Screen pixels, tabs included; each tab scrolls inside it
const TOOL_GRID_COLUMNS := 4
const TOOL_ICON_BUTTON := Vector2(100, 112)
const TOOL_ICON_SIZE := 72 # Widest the picture on a tool button gets
const TOOL_ICON_FONT_SIZE := 14
# Edges of a roaming area, as bits, for dragging them.
const EDGE_LEFT := 1
const EDGE_RIGHT := 2
const EDGE_TOP := 4
const EDGE_BOTTOM := 8
const NO_CELL := Vector2i(-1, -1)
# Floors dropdown items other than the floors themselves (whose ids are 1-10).
const FLOORS_ALL_ID := 100
const FLOORS_NONE_ID := 101

# The Clear menu's items, and what each says it cleared.
enum ClearWhat { EVERYTHING, ENEMIES, TILES }
const CLEAR_LABELS := {
	ClearWhat.EVERYTHING: "Everything",
	ClearWhat.ENEMIES: "Enemies",
	ClearWhat.TILES: "Tiles",
}
const CLEAR_HINTS := {
	ClearWhat.EVERYTHING: "",
	ClearWhat.ENEMIES: "  (switches and moving traps stay)",
	ClearWhat.TILES: "  (pitfalls, rocks, traps)",
}

# Each tool: [label, what it paints ("cell", "object" or "erase"), value].
# The order is the order in each tab's grid; enemies are grouped by family.
const TOOLS := [
	["Eraser", "erase", null],
	["Select", "select", null],
	["Floor", "cell", RoomDesign.Cell.FLOOR],
	["Pitfall", "cell", RoomDesign.Cell.PIT],
	["Inner Wall", "cell", RoomDesign.Cell.INNER_WALL],
	["Stalagmite", "cell", RoomDesign.Cell.STALAGMITE],
	["Metal Bars", "cell", RoomDesign.Cell.BARS],
	["Switch", "object", "switch"],
	["Slick", "cell", RoomDesign.Cell.SLICK],
	["Slow", "cell", RoomDesign.Cell.SLOW],
	["Speed", "cell", RoomDesign.Cell.FAST],
	["Conveyor Up", "cell", RoomDesign.Cell.CONVEYOR_UP],
	["Conveyor Down", "cell", RoomDesign.Cell.CONVEYOR_DOWN],
	["Conveyor Left", "cell", RoomDesign.Cell.CONVEYOR_LEFT],
	["Conveyor Right", "cell", RoomDesign.Cell.CONVEYOR_RIGHT],
	["Simon Says", "cell", RoomDesign.Cell.SIMON],
	["Teleport 1", "cell", RoomDesign.Cell.TELEPORT_1],
	["Teleport 2", "cell", RoomDesign.Cell.TELEPORT_2],
	["Teleport 3", "cell", RoomDesign.Cell.TELEPORT_3],
	["Teleport 4", "cell", RoomDesign.Cell.TELEPORT_4],
	["Wires", "cell", RoomDesign.Cell.WIRES],
	["Spikes", "cell", RoomDesign.Cell.SPIKES],
	["Cracked", "cell", RoomDesign.Cell.CRACKED],
	["Plate", "cell", RoomDesign.Cell.PLATE],
	["Paste", "cell", RoomDesign.Cell.PASTE],
	# Stands for all four launchers: which one goes down depends on the wall (_apply).
	["Arrow Launcher", "cell", RoomDesign.Cell.LAUNCHER_RIGHT],
	["Poison", "cell", RoomDesign.Cell.POISON],
	["Quicksand", "cell", RoomDesign.Cell.QUICKSAND],
	["Laser Spinner", "object", "laser_spinner"],
	["Bumper", "cell", RoomDesign.Cell.BUMPER],
	["Spike Slider", "object", "spike_slider"],
	["Goblin", "object", "goblin"],
	["Troll", "object", "troll"],
	["Orc", "object", "orc"],
	["Hobgoblin", "object", "hobgoblin"],
	["Pilot", "object", "pilot"],
	["Knight", "object", "knight"],
	["Dual Knight", "object", "dual_knight"],
	["Wizard", "object", "wizard"],
	["Warlock", "object", "warlock"],
	["Necromancer", "object", "necromancer"],
	["Wyrm", "object", "wyrm"],
	["Wyvern", "object", "wyvern"],
	["Centaur", "object", "centaur"],
	["Bucentaur", "object", "bucentaur"],
	["Taurtaur", "object", "taurtaur"],
	["Server", "object", "server"],
	["Rocket Slime", "object", "rocket_slime"],
	["Tank Slime", "object", "tank_slime"],
	["Mark", "mark", null], # Sits with Eraser and Select (_tool_tab)
]
# The server rows' buttons: what it boosts (ServerBuff.SETTINGS), and their tooltips.
const SERVER_BUFF_LABELS := {
	"attack": "Attack", "defense": "Defense", "speed": "Speed",
	"invincibility": "Invincible",
	ServerBuff.RANDOM: "Random", ServerBuff.RANDOM_SWAP: "Swap",
}
const SERVER_BUFF_TIPS := {
	"attack": "Attack boost: enemies in its area hit harder",
	"defense": "Defense boost: enemies in its area take less damage",
	"speed": "Speed boost: enemies in its area walk and attack faster",
	"invincibility": "Invincibility: enemies in its area can't be hurt until this server is destroyed. It never becomes a floor-wide (silver) server and is not in the random pool.",
	ServerBuff.RANDOM: "Random: one boost from the ticked ones below, picked when the room is built",
	ServerBuff.RANDOM_SWAP: "Random swap: keeps switching between the ticked boosts below (its area is tinted pink)",
}
const SERVER_AREA_UNSELECTED := 0.4 # Alpha multiplier for the areas of servers not selected
const SERVER_BUFF_FONT_SIZE := 16 # Six buttons share the Boost row

var design: RoomDesign
var tool := 3 # Index into TOOLS; starts on Pitfall
var _preview: Node2D # A blank room the design is painted onto
var _objects: Node2D # Sprites standing in for the design's enemies and switches
var _overlay: Node2D # Grid lines and the hovered cell
var _hover := Vector2i(-1, -1) # Floor index under the mouse, or off the floor
var _painting := 0 # Mouse button held down over the floor (MOUSE_BUTTON_LEFT/RIGHT), or 0
var _stroke_before := {} # The design as the current click-and-drag began, for its undo step
var _selected := NO_CELL # Floor index of the selected object, or NO_CELL
var _dragging_radius := false # Resizing the selected enemy's detection circle
var _edge_hot := false # The mouse is over the selected circle's edge
var _area_drag := 0 # EDGE_ bits of the selected roaming area being dragged, or 0
var _area_hot := 0 # EDGE_ bits of the selected roaming area under the mouse (or being dragged)
var _roam_buttons := {} # "none"/"path"/"area" -> its Button
var _facing_buttons := {} # One of RoomDesign.FACINGS -> its Button
var _pilot_button: Button # The Pilot switch
var _pilot_separator: VSeparator # Before the Pilot switch on the Roaming row, shown with it
var _spin_buttons := {} # true (clockwise) / false (counterclockwise) -> its Button, for a laser spinner
var _spin_separator: VSeparator # Before the CW and CCW buttons on the Roaming row, shown with them
var _seat_cache := {} # Mount kind -> where its pilot sits facing right, in room pixels
var _skull_cache := {} # Enemy kind -> where its skull sits from its origin, in room pixels
var _enemy_rows: Array[Control] = [] # Facing and Roaming (with Pilot), shown unless a server is selected
var _server_rows: Array[Control] = [] # Boost, pool and area, shown while a server is selected
var _server_buff_buttons := {} # One of ServerBuff.SETTINGS -> its Button
var _server_pool_buttons := {} # "attack"/"defense"/"speed" -> its toggle Button
var _server_area_buttons := {} # "radius"/"room" -> its Button
var _server_floor_wide_button: Button # "Floor-wide" toggle for the selected server
var _server_invincibility_note: Label # Warning shown when invincibility is selected
var _undo_button: Button
var _redo_button: Button
var _sprite_cache := {} # Object kind -> AnimatedSprite2D to copy
var _tool_buttons: Array[Button] = [] # One per TOOLS entry, in its order
var _tool_tabs: TabContainer # The Tiles and Enemies tabs
var _info: Label
var _warning: Label
var _clear_buttons := {} # One of RoomDesign.CLEAR_CONDITIONS -> its Button
var _tileset_buttons: Array[Button] = [] # One per FloorTheme.ART_FLOORS, floor 1 first
var _floors_menu: MenuButton # Checklist of the floors the room can appear on
var _brightness_slider: HSlider
var _brightness_value: Label
var _brightness_before := {} # Snapshot from when a slider drag started, for its undo step
var _status: Label
var _open_folder: Button
var _export_dir := "" # Absolute folder the last export went to
var _import_dialog: FileDialog # Made the first time Import is pressed
var _export_dialog: ConfirmationDialog # Asks for the room's name; made the first time Export is pressed
var _export_name: LineEdit
var _export_file_label: Label
var _room_name := "" # Offered in the name prompt: the last name exported, or the file imported

func _ready() -> void:
	Overworld.test_design = null
	Music.stop_all()
	if RoomDesign.current == null:
		RoomDesign.current = RoomDesign.new()
	design = RoomDesign.current

	_preview = (load(RoomDesign.BLANK_ROOM) as PackedScene).instantiate()
	# Only the room's tiles are wanted; its script would run the game's room logic.
	_preview.set_script(null)
	for unwanted in ["Void", "RoomDetection", "GoblinDeath", "KnightDeath"]:
		_preview.get_node(unwanted).free()
	add_child(_preview)
	FloorTheme.apply(_preview, design.preview_floor)
	design.paint_all(_preview)

	_objects = Node2D.new()
	_objects.z_index = 5
	_preview.add_child(_objects)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_overlay)
	_preview.add_child(_overlay)

	var camera := Camera2D.new()
	camera.zoom = Vector2.ONE * ZOOM
	var room_centre := (Vector2(Room.LEFT_WALL, Room.TOP_WALL)
		+ Vector2.ONE * (Room.FLOOR_FIRST + RoomDesign.SIZE + 1)) * Room.CELL_SIZE / 2.0
	camera.position = room_centre - Vector2(PANEL_WIDTH / 2.0 / ZOOM, 0)
	add_child(camera)

	_build_ui()
	_refresh_objects()
	_refresh_info()
	_refresh_history()
	_select_tool(tool)
	get_window().files_dropped.connect(_on_files_dropped)

func _exit_tree() -> void:
	if get_window().files_dropped.is_connected(_on_files_dropped):
		get_window().files_dropped.disconnect(_on_files_dropped)
	# The cached sprites are never in the tree, so nothing else frees them.
	for sprite: AnimatedSprite2D in _sprite_cache.values():
		sprite.free()
	_sprite_cache.clear()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if _export_dialog != null && _export_dialog.visible:
		return # Typing a name, not painting or using shortcuts
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed:
			get_viewport().gui_release_focus() # Out of a floor box, so keys reach the editor again
		if button.button_index == MOUSE_BUTTON_LEFT \
				&& (_drag_radius_button(button) || _drag_area_button(button)):
			return
		if button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if button.pressed:
				_painting = button.button_index
				_stroke_before = design.snapshot()
				_update_hover()
				_apply(_hover, true)
			elif _painting == button.button_index:
				_painting = 0
				if _path_owner() != NO_CELL:
					design.simplify_path(_path_owner())
					_overlay.queue_redraw()
					_refresh_info()
				# A whole click-and-drag is one undo step.
				design.record(_stroke_before)
				_refresh_history()
	elif event is InputEventMouseMotion:
		_update_hover()
		if _dragging_radius:
			_resize_radius()
		elif _area_drag != 0:
			_resize_area()
		elif _painting != 0:
			_apply(_hover, false)
		_update_edge_hot()
	elif event is InputEventKey && event.pressed && !event.echo:
		var key_event := event as InputEventKey
		var key := key_event.keycode
		if key_event.is_command_or_control_pressed():
			if key == KEY_Z && !key_event.shift_pressed:
				_undo()
			elif key == KEY_Y || (key == KEY_Z && key_event.shift_pressed):
				_redo()
		elif key == KEY_ESCAPE:
			get_tree().change_scene_to_file(TITLE_SCENE)
		elif key == KEY_F5:
			_play()

func _update_hover() -> void:
	var tiles: TileMap = _preview.get_node("Tiles")
	var index := RoomDesign.floor_index(tiles.local_to_map(tiles.get_local_mouse_position()))
	if !RoomDesign.in_floor(index):
		index = Vector2i(-1, -1)
	if index != _hover:
		_hover = index
		_overlay.queue_redraw()

# Paints the current tool (or erases, while the right button is held) on `index`.
# Objects go down on a click only, so a drag doesn't fill the floor with goblins.
func _apply(index: Vector2i, clicked: bool) -> void:
	var what: String = TOOLS[tool][1]
	var path_owner := _path_owner()
	if what == "select" && _painting == MOUSE_BUTTON_LEFT:
		# Clicking the path's own enemy closes the loop back to where it starts, rather than
		# selecting it again.
		var closing := path_owner != NO_CELL && index == path_owner
		if clicked && design.objects.has(index) && !closing:
			_select(index)
		elif path_owner != NO_CELL && RoomDesign.in_floor(index):
			# Drawing the selected enemy's path.
			if design.add_path_point(path_owner, index):
				_overlay.queue_redraw()
				_refresh_info()
		elif clicked: # Clicking off the floor, or on empty floor, drops the selection
			_select(NO_CELL)
		return
	if !RoomDesign.in_floor(index):
		return
	if what == "mark":
		if clicked:
			_toggle_mark(index, _painting == MOUSE_BUTTON_LEFT)
		return
	# Right-clicking a point on the selected enemy's path takes it off, rather than erasing.
	if _painting == MOUSE_BUTTON_RIGHT && path_owner != NO_CELL \
			&& design.remove_path_point(path_owner, index):
		_overlay.queue_redraw()
		_refresh_info()
		return
	var value: Variant = TOOLS[tool][2]
	# The one Arrow Launcher tool puts down whichever launcher shoots out of the wall there
	# (a click on one in a corner turns it to the other wall).
	if what == "cell" && RoomDesign.LAUNCHER_WAYS.has(value):
		value = design.launcher_for(index, clicked)
	# Something the design won't take here (switches and Simon says tiles together, a
	# launcher away from a wall) says why.
	var refused := ""
	if value is int && value == -1:
		refused = RoomDesign.LAUNCHER_PROBLEM
	elif what in ["cell", "object"]:
		refused = design.placement_problem(value, index)
	if refused != "" && _painting != MOUSE_BUTTON_RIGHT:
		_warning.text = refused
		_warning.visible = true
		return
	if _painting == MOUSE_BUTTON_RIGHT || what == "erase":
		design.erase(index)
	elif what == "cell":
		design.set_cell(index, value)
	elif clicked:
		design.set_object(index, value)
		_selected = index # A new enemy shows its circle straight away
	else:
		return
	design.paint(_preview, index)
	_refresh_objects()
	_refresh_info()

# Marks the enemy on `index` (or unmarks it if it is, or if `left` is false: a right-click).
func _toggle_mark(index: Vector2i, left: bool) -> void:
	if !design.objects.has(index):
		return
	if !RoomDesign.can_mark(design.objects[index]):
		_status.text = "Only enemies can be marked"
		return
	var on := left && !design.is_marked(index)
	design.set_marked(index, on)
	_status.text = "Marked: it must die to clear the room" if on else "Unmarked"
	if on && design.clear_by != "marked":
		_status.text += " (once the room clears by Marked)"
	_overlay.queue_redraw()
	_refresh_info()

# --- Detection radius ---

func _select(index: Vector2i) -> void:
	_selected = index
	_update_edge_hot()
	_overlay.queue_redraw()
	_refresh_info()

# The selected object's cell, if it has a circle to drag (a detection radius, or a server's
# area that isn't the whole room), else NO_CELL.
func _radius_owner() -> Vector2i:
	if design.objects.has(_selected) && RoomDesign.has_circle(design.objects[_selected]) \
			&& !design.server_at(_selected).get("whole_room", false):
		return _selected
	return NO_CELL

func _selected_server() -> Vector2i:
	return _selected if design.servers.has(_selected) else NO_CELL

# Room-local centre of the circle: the enemy's origin, which is what it measures from.
func _radius_centre(index: Vector2i) -> Vector2:
	return RoomDesign.object_origin(design.objects[index], index)

func _mouse_on_edge() -> bool:
	var enemy_cell := _radius_owner()
	if enemy_cell == NO_CELL:
		return false
	var distance := _overlay.get_local_mouse_position().distance_to(_radius_centre(enemy_cell))
	return absf(distance - design.radius_at(enemy_cell)) <= RADIUS_GRAB

# Starts or ends a drag of the circle's edge. True if `button` was used for that, so it
# doesn't also paint.
func _drag_radius_button(button: InputEventMouseButton) -> bool:
	if button.pressed && _painting == 0 && _mouse_on_edge():
		_dragging_radius = true
		_stroke_before = design.snapshot()
		return true
	if !button.pressed && _dragging_radius:
		_dragging_radius = false
		design.record(_stroke_before) # The whole drag is one undo step
		_refresh_history()
		_update_edge_hot()
		return true
	return false

# --- Roaming ---

# The selected object's cell, if it roams along a path, else NO_CELL.
func _path_owner() -> Vector2i:
	return _selected if design.roam_mode(_selected) == "path" else NO_CELL

# The selected object's cell, if it roams in an area, else NO_CELL.
func _area_owner() -> Vector2i:
	return _selected if design.roam_mode(_selected) == "area" else NO_CELL

# Sets the selected goblin or knight roaming `mode` ("none", "path" or "area").
func _set_roam(mode: String) -> void:
	if !design.objects.has(_selected) || !RoomDesign.can_roam(design.objects[_selected]):
		_refresh_info()
		return
	var before := design.snapshot()
	design.set_roam_mode(_selected, mode)
	design.record(before)
	if mode != "none":
		_select_tool(SELECT_TOOL) # So clicks draw the path rather than painting
	match mode:
		"path": _status.text = "Click or drag on the floor to draw its path; right-click a point to remove it"
		"area": _status.text = "Drag the box's edges or corners to resize the area it wanders in"
		_: _status.text = "It stands still until it notices the player"
	_overlay.queue_redraw()
	_update_edge_hot()
	_refresh_info()
	_refresh_history()

# --- Facing ---

# Sets which way the selected goblin or knight faces when the room starts (one of
# RoomDesign.FACINGS).
func _set_facing(facing: String) -> void:
	if !design.objects.has(_selected) || !RoomDesign.can_face(design.objects[_selected]):
		_refresh_info()
		return
	var before := design.snapshot()
	design.set_facing(_selected, facing)
	design.record(before)
	if !RoomDesign.can_take_facing(design.objects[_selected], facing):
		_status.text = "A trap starts out one way: pick Up, Down, Left or Right"
	elif design.objects[_selected] == "spike_slider":
		_status.text = "It sets off %s, and turns round at walls, rocks and pits" % facing
	elif design.objects[_selected] == "laser_spinner":
		_status.text = "Its bar points %s when the room starts" % facing
	elif facing == MeleeEnemy.AUTO_FACING:
		_status.text = "It turns to face the player as they come into the room"
	else:
		_status.text = "It faces %s when the room starts" % facing
	_refresh_objects()
	_refresh_info()
	_refresh_history()

# --- Laser spinners ---

# Sets which way the selected laser spinner turns.
func _set_spin(clockwise: bool) -> void:
	if design.objects.get(_selected) != "laser_spinner":
		_refresh_info()
		return
	var before := design.snapshot()
	design.set_spins_clockwise(_selected, clockwise)
	design.record(before)
	_status.text = "Its bar turns %s" % ("clockwise" if clockwise else "counterclockwise")
	_refresh_objects()
	_refresh_info()
	_refresh_history()

# --- Servers ---

# Runs `change` on the selected server's settings as one undo step, then says `message`.
func _change_server(change: Callable, message: String) -> void:
	var server := _selected_server()
	if server == NO_CELL:
		_refresh_info()
		return
	var before := design.snapshot()
	change.call(server)
	design.record(before)
	_status.text = message
	_overlay.queue_redraw()
	_update_edge_hot()
	_refresh_info()
	_refresh_history()

func _set_server_buff(buff: String) -> void:
	_change_server(func(at: Vector2i) -> void: design.set_server_buff(at, buff), SERVER_BUFF_TIPS[buff])

func _toggle_server_pool(kind_name: String) -> void:
	var on: bool = !(design.server_at(_selected_server()).get("pool", []) as Array).has(kind_name)
	var message := "Random picks from the ticked boosts (at least one stays ticked)"
	_change_server(func(at: Vector2i) -> void: design.set_server_pool(at, kind_name, on), message)

func _set_server_area(whole_room: bool) -> void:
	var message := "It boosts every enemy in the room" if whole_room \
		else "It boosts the enemies inside its circle (drag the edge to resize it)"
	_change_server(func(at: Vector2i) -> void: design.set_server_whole_room(at, whole_room), message)

# The colour a server's area is tinted in the game: its boost's, pink for a random swap, and
# white for a random one, whose boost isn't known until the room is built.
static func _server_color(server: Dictionary) -> Color:
	match server.get("buff", ""):
		ServerBuff.RANDOM_SWAP:
			return ServerBuff.SWAP_COLOR
		ServerBuff.RANDOM:
			return Color.WHITE
	return ServerBuff.COLORS.get(ServerBuff.kind_named(server.get("buff", "")), Color.WHITE)

# Every server's area, as the game draws it; the selected one's brighter.
func _draw_server_areas() -> void:
	var floor_rect := Rect2(Vector2.ONE * Room.FLOOR_FIRST * Room.CELL_SIZE, Vector2.ONE * RoomDesign.SIZE * Room.CELL_SIZE)
	for index: Vector2i in design.servers:
		var server := design.server_at(index)
		var color := _server_color(server)
		var alpha := 1.0 if index == _selected else SERVER_AREA_UNSELECTED
		var fill := Color(color, ServerArea.FILL_ALPHA * 1.5 * alpha)
		if server.whole_room:
			_overlay.draw_rect(floor_rect, fill)
			continue
		var ring := Color(color, ServerArea.RING_ALPHA * alpha)
		var centre := RoomDesign.object_origin("server", index)
		for piece: Array in ServerArea.disc_rows(centre, design.radius_at(index)):
			var rect := (piece[0] as Rect2).intersection(floor_rect)
			if rect.has_area():
				_overlay.draw_rect(rect, ring if piece[1] else fill)

# The EDGE_ bits of the selected area the mouse is over (within RADIUS_GRAB), or 0. If it's
# over both sides of a thin area, the nearer one.
func _area_edges_at_mouse() -> int:
	var enemy_cell := _area_owner()
	if enemy_cell == NO_CELL:
		return 0
	var rect := RoomDesign.area_pixels(design.area_rect(enemy_cell))
	var mouse := _overlay.get_local_mouse_position()
	if !rect.grow(RADIUS_GRAB).has_point(mouse):
		return 0
	var edges := 0
	var to_left := absf(mouse.x - rect.position.x)
	var to_right := absf(mouse.x - rect.end.x)
	if minf(to_left, to_right) <= RADIUS_GRAB:
		edges |= EDGE_LEFT if to_left < to_right else EDGE_RIGHT
	var to_top := absf(mouse.y - rect.position.y)
	var to_bottom := absf(mouse.y - rect.end.y)
	if minf(to_top, to_bottom) <= RADIUS_GRAB:
		edges |= EDGE_TOP if to_top < to_bottom else EDGE_BOTTOM
	return edges

# Starts or ends a drag of the selected area's edges. True if `button` was used for that.
func _drag_area_button(button: InputEventMouseButton) -> bool:
	if button.pressed && _painting == 0 && !_dragging_radius:
		var edges := _area_edges_at_mouse()
		if edges != 0:
			_area_drag = edges
			_stroke_before = design.snapshot()
			return true
	if !button.pressed && _area_drag != 0:
		_area_drag = 0
		design.record(_stroke_before) # The whole drag is one undo step
		_refresh_history()
		_update_edge_hot()
		return true
	return false

# Moves the dragged edges to the cell boundary nearest the mouse.
func _resize_area() -> void:
	var enemy_cell := _area_owner()
	if enemy_cell == NO_CELL:
		return
	var rect := design.area_rect(enemy_cell)
	var left := rect.position.x
	var top := rect.position.y
	var right := rect.end.x # One past the last cell
	var bottom := rect.end.y
	var line := Vector2i((_overlay.get_local_mouse_position() / Room.CELL_SIZE).round()) \
		- Vector2i.ONE * Room.FLOOR_FIRST
	if _area_drag & EDGE_LEFT:
		left = line.x
	if _area_drag & EDGE_RIGHT:
		right = line.x
	if _area_drag & EDGE_TOP:
		top = line.y
	if _area_drag & EDGE_BOTTOM:
		bottom = line.y
	design.set_area(enemy_cell, Rect2i(left, top, right - left, bottom - top))
	_overlay.queue_redraw()
	_refresh_info()

func _draw_roams() -> void:
	for index: Vector2i in design.roams:
		var selected := index == _selected
		var tint := Color(1, 1, 1, 1.0 if selected else ROAM_UNSELECTED)
		if design.roam_mode(index) == "path":
			_draw_path(index, tint, selected)
		else:
			_draw_area(index, tint, selected)

func _draw_path(index: Vector2i, tint: Color, selected: bool) -> void:
	var points := PackedVector2Array([RoomDesign.cell_centre(index)])
	for cell: Vector2i in design.path_points(index):
		points.append(RoomDesign.cell_centre(cell))
	if points.size() > 1:
		_overlay.draw_polyline(points, ROAM_LINE * tint, 1.5 if selected else 1.0)
	for i in range(1, points.size()):
		_overlay.draw_circle(points[i], 2.5 if i == points.size() - 1 else 1.5, ROAM_LINE * tint)
	# Where the next click would add a point.
	if selected && TOOLS[tool][1] == "select" && _painting == 0 && RoomDesign.in_floor(_hover) \
			&& !design.objects.has(_hover):
		_overlay.draw_dashed_line(points[-1], RoomDesign.cell_centre(_hover), ROAM_LINE * Color(1, 1, 1, 0.5), 1.0, 3.0)

func _draw_area(index: Vector2i, tint: Color, selected: bool) -> void:
	var rect := RoomDesign.area_pixels(design.area_rect(index))
	_overlay.draw_rect(rect, ROAM_FILL * tint)
	_overlay.draw_rect(rect, ROAM_LINE * tint, false, 1.0)
	if !selected || _area_hot == 0:
		return
	# Light up the edges under the mouse.
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var sides := {EDGE_TOP: [0, 1], EDGE_RIGHT: [1, 2], EDGE_BOTTOM: [2, 3], EDGE_LEFT: [3, 0]}
	for edge: int in sides:
		if _area_hot & edge:
			_overlay.draw_line(corners[sides[edge][0]], corners[sides[edge][1]], ROAM_LINE_HOT, 2.0)

func _resize_radius() -> void:
	var enemy_cell := _radius_owner()
	if enemy_cell == NO_CELL:
		return
	design.set_radius(enemy_cell, _overlay.get_local_mouse_position().distance_to(_radius_centre(enemy_cell)))
	_overlay.queue_redraw()
	_refresh_info()

# Lights up the circle's edge, or the area's edges, and shows a resize cursor while the mouse
# is over them. The circle wins where they cross.
func _update_edge_hot() -> void:
	var idle := _painting == 0 && !_dragging_radius && _area_drag == 0
	var hot := _dragging_radius || (idle && _mouse_on_edge())
	var edges := _area_drag
	if idle && !hot:
		edges = _area_edges_at_mouse()
	if hot != _edge_hot || edges != _area_hot:
		_edge_hot = hot
		_area_hot = edges
		Input.set_default_cursor_shape(_edge_cursor())
		_overlay.queue_redraw()

func _edge_cursor() -> Input.CursorShape:
	if _edge_hot:
		return Input.CURSOR_DRAG
	var horizontal := _area_hot & (EDGE_LEFT | EDGE_RIGHT)
	var vertical := _area_hot & (EDGE_TOP | EDGE_BOTTOM)
	if horizontal && vertical:
		var falling := (_area_hot & EDGE_LEFT && _area_hot & EDGE_TOP) \
			|| (_area_hot & EDGE_RIGHT && _area_hot & EDGE_BOTTOM)
		return Input.CURSOR_FDIAGSIZE if falling else Input.CURSOR_BDIAGSIZE
	if horizontal:
		return Input.CURSOR_HSIZE
	if vertical:
		return Input.CURSOR_VSIZE
	return Input.CURSOR_ARROW

# Drops the selection if what was selected has gone (erased, undone, cleared).
func _check_selection() -> void:
	if _selected != NO_CELL && !design.objects.has(_selected):
		_selected = NO_CELL
	_update_edge_hot()

func _draw_radius() -> void:
	if design.objects.has(_selected):
		var rect := Rect2(Vector2(RoomDesign.tile_cell(_selected)) * Room.CELL_SIZE, Vector2.ONE * Room.CELL_SIZE)
		_overlay.draw_rect(rect, RADIUS_LINE_HOT, false, 1.0)
	var enemy_cell := _radius_owner()
	if enemy_cell == NO_CELL:
		return
	var centre := _radius_centre(enemy_cell)
	var radius := design.radius_at(enemy_cell)
	if radius <= 0:
		_overlay.draw_circle(centre, 1.5, RADIUS_LINE_HOT)
		return
	# The half it watches, facing the way it starts out. An Auto one's depends on the door
	# the player comes in by, so none is shaded. A server's area is drawn by
	# _draw_server_areas; this only adds the edge to grab.
	var facing := design.facing_at(enemy_cell)
	if facing != MeleeEnemy.AUTO_FACING && RoomDesign.has_radius(design.objects[enemy_cell]):
		var ahead := Direction.to_vector(facing).angle()
		var points := PackedVector2Array([centre])
		for i in range(33):
			points.append(centre + Vector2.from_angle(ahead - PI / 2 + PI * i / 32.0) * radius)
		_overlay.draw_colored_polygon(points, RADIUS_FILL)
	# A server's pixel ring is its edge; the smooth one only shows while it's grabbed.
	if !RoomDesign.has_radius(design.objects[enemy_cell]) && !_edge_hot:
		return
	var line := RADIUS_LINE_HOT if _edge_hot else RADIUS_LINE
	_overlay.draw_arc(centre, radius, 0, TAU, 96, line, 1.5 if _edge_hot else 1.0)

# --- Actions ---

func _undo() -> void:
	if _painting == 0 && !_dragging_radius && _area_drag == 0 && design.can_undo():
		design.undo()
		_redraw_design()
		_status.text = "Undone"

func _redo() -> void:
	if _painting == 0 && !_dragging_radius && _area_drag == 0 && design.can_redo():
		design.redo()
		_redraw_design()
		_status.text = "Redone"

# Redraws everything from the design, after it changed wholesale (undo, redo, clear).
func _redraw_design() -> void:
	design.paint_all(_preview)
	_refresh_objects()
	_refresh_info()
	_refresh_history()

func _refresh_history() -> void:
	_undo_button.disabled = !design.can_undo()
	_redo_button.disabled = !design.can_redo()

func _play() -> void:
	Overworld.test_design = design
	get_tree().change_scene_to_file(PLAY_SCENE)

# Export asks for the room's name first; the file is named after it (see export_file_name).
func _open_export_dialog() -> void:
	if _export_dialog == null:
		_build_export_dialog()
	_export_name.text = _room_name
	_on_export_name_changed(_room_name)
	_export_dialog.popup_centered()
	_export_name.grab_focus()
	_export_name.select_all()

func _build_export_dialog() -> void:
	_export_dialog = ConfirmationDialog.new()
	_export_dialog.title = "Export room"
	_export_dialog.ok_button_text = "Export"
	_export_dialog.content_scale_factor = EXPORT_DIALOG_SCALE
	var column := VBoxContainer.new()
	var prompt := Label.new()
	prompt.text = "Room name (the file's name):"
	column.add_child(prompt)
	_export_name = LineEdit.new()
	_export_name.placeholder_text = "Leave empty for a dated name"
	_export_name.custom_minimum_size.x = EXPORT_NAME_WIDTH
	_export_name.text_changed.connect(_on_export_name_changed)
	_export_dialog.register_text_enter(_export_name) # Enter exports, as the button does
	column.add_child(_export_name)
	_export_file_label = Label.new()
	_export_file_label.modulate = EXPORT_FILE_COLOR
	column.add_child(_export_file_label)
	_export_dialog.add_child(column)
	_export_dialog.confirmed.connect(func() -> void: _export(_export_name.text))
	add_child(_export_dialog)

# Shows the file the name will be saved as, and warns before one already there is replaced.
func _on_export_name_changed(room_name: String) -> void:
	var file_name := export_file_name(room_name, _export_stamp())
	var replacing := _export_dirs().size() > 0 \
		&& FileAccess.file_exists(_export_dirs()[0].path_join(file_name))
	_export_file_label.text = ("Replaces %s" if replacing else "Saves as %s") % file_name
	_export_dialog.ok_button_text = "Replace" if replacing else "Export"

# The file name for a room called `room_name`: the name with characters a file name can't
# hold made safe, plus .txt. An empty name falls back to room_<stamp>.txt, as exports were
# named before they had names.
static func export_file_name(room_name: String, stamp: String) -> String:
	var base := room_name.strip_edges()
	if base.to_lower().ends_with(".txt"):
		base = base.left(-4)
	# Windows won't keep a trailing dot or space on a file name.
	base = base.validate_filename().rstrip(". ")
	if base == "":
		base = "room_%s" % stamp
	return base + ".txt"

static func _export_stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")

func _export(room_name: String) -> void:
	var text := design.to_text()
	DisplayServer.clipboard_set(text)
	var file_name := export_file_name(room_name, _export_stamp())
	# Offered again next time, so re-exporting replaces the same file; a dated name isn't.
	_room_name = file_name.get_basename() if room_name.strip_edges() != "" else ""
	var error := OK
	for dir in _export_dirs():
		error = _write(dir.path_join(file_name), text)
		if error == OK:
			_export_dir = dir
			_open_folder.disabled = false
			_status.text = "Exported to %s (also copied to the clipboard)" % dir.path_join(file_name)
			return
	_status.text = "Couldn't save the file (%s), but it's copied to the clipboard" % error_string(error)

# Folders to try exporting to, best first, as absolute paths.
func _export_dirs() -> PackedStringArray:
	var dirs := PackedStringArray()
	if OS.has_feature("editor"):
		dirs.append(ProjectSettings.globalize_path("res://").path_join(EXPORT_FOLDER))
	elif !OS.has_feature("macos"):
		dirs.append(OS.get_executable_path().get_base_dir().path_join(EXPORT_FOLDER))
	dirs.append(ProjectSettings.globalize_path(EXPORT_DIR_FALLBACK))
	return dirs

func _write(path: String, text: String) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK && error != ERR_ALREADY_EXISTS:
		return error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK

func _open_export_folder() -> void:
	if _export_dir != "":
		OS.shell_open(_export_dir)

# Asks for an exported room file to open, starting in the folder exports go to.
func _open_import_dialog() -> void:
	if _import_dialog == null:
		_import_dialog = FileDialog.new()
		_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_import_dialog.filters = PackedStringArray(["*.txt ; Room designs"])
		_import_dialog.title = "Import a room"
		# The system's own file picker where there is one; Godot's (sized to the screen) otherwise.
		_import_dialog.use_native_dialog = true
		_import_dialog.content_scale_factor = IMPORT_DIALOG_SCALE
		_import_dialog.file_selected.connect(_import)
		add_child(_import_dialog)
	var start := _export_dir
	if start == "":
		for dir in _export_dirs():
			if DirAccess.dir_exists_absolute(dir):
				start = dir
				break
	if start != "":
		_import_dialog.current_dir = start
	_import_dialog.popup_centered_ratio(IMPORT_DIALOG_RATIO)

# Files dropped on the window: the first room file is imported.
func _on_files_dropped(files: PackedStringArray) -> void:
	for path in files:
		if path.get_extension().to_lower() == "txt":
			_import(path)
			return
	_status.text = "Drop an exported room file (.txt) to import it"

# Replaces the design with the room file at `path`, as one undo step.
func _import(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text == "" && FileAccess.get_open_error() != OK:
		_status.text = "Couldn't open %s (%s)" % [path.get_file(), error_string(FileAccess.get_open_error())]
		return
	var imported := RoomDesign.new()
	var problem := imported.read_text(text)
	if problem != "":
		_status.text = "Couldn't import %s: %s" % [path.get_file(), problem]
		return
	var before := design.snapshot()
	design.restore(imported.snapshot())
	design.record(before)
	_selected = NO_CELL
	_redraw_design()
	_room_name = path.get_file().get_basename()
	_status.text = "Imported %s (Ctrl+Z to undo)" % path.get_file()

# Clears what the Clear menu's item `what` names (a ClearWhat).
func _clear(what: int) -> void:
	var before := design.snapshot()
	match what:
		ClearWhat.EVERYTHING: design.clear()
		ClearWhat.ENEMIES: design.clear_enemies()
		ClearWhat.TILES: design.clear_tiles()
	design.record(before)
	_redraw_design()
	_status.text = "Cleared %s (Ctrl+Z to undo)" % (CLEAR_LABELS[what] as String).to_lower()

func _select_tool(index: int) -> void:
	tool = index
	for i in range(_tool_buttons.size()):
		_tool_buttons[i].button_pressed = i == index
	# Its tab comes to the front (the starting tool, as the editor opens).
	var tab := _tool_tab(index)
	if tab != "":
		_tool_tabs.current_tab = TOOL_TAB_NAMES.find(tab)
		(_tool_tabs.get_current_tab_control() as ScrollContainer).ensure_control_visible(_tool_buttons[index])
	_overlay.queue_redraw()

func _set_clear_by(condition: String) -> void:
	var before := design.snapshot()
	design.clear_by = condition
	design.record(before)
	_overlay.queue_redraw() # Which enemies wear skulls
	_refresh_info()
	_refresh_history()

# Draws the room with `floor_number`'s tileset (and play-tests with it).
func _set_tileset(floor_number: int) -> void:
	design.preview_floor = floor_number
	FloorTheme.apply(_preview, floor_number)
	_refresh_tool_icons()
	_refresh_info()
	_status.text = "Showing the floor %d tileset" % floor_number

# An item in the floors dropdown: a floor's checkbox (its id is the floor), or tick all/none.
func _on_floor_item(id: int) -> void:
	var before := design.snapshot()
	match id:
		FLOORS_ALL_ID: design.floors = Room.ALL_FLOORS
		FLOORS_NONE_ID: design.floors = 0
		_: design.set_floor(id, !Room.allowed_on(id, design.floors))
	design.record(before)
	_refresh_info()
	_refresh_history()

# --- Drawing ---

func _draw_overlay() -> void:
	var size := Room.CELL_SIZE
	var first := Vector2.ONE * Room.FLOOR_FIRST * size
	var length := RoomDesign.SIZE * size
	for i in range(RoomDesign.SIZE + 1):
		_overlay.draw_line(first + Vector2(i * size, 0), first + Vector2(i * size, length), GRID_COLOR)
		_overlay.draw_line(first + Vector2(0, i * size), first + Vector2(length, i * size), GRID_COLOR)
	if RoomDesign.in_floor(_hover):
		var colour := ERASE_COLOR if TOOLS[tool][1] == "erase" else HOVER_COLOR
		var rect := Rect2(Vector2(RoomDesign.tile_cell(_hover)) * size, Vector2.ONE * size)
		_overlay.draw_rect(rect, colour, false, 1.0)
	_draw_roams()
	_draw_server_areas()
	_draw_radius()
	_draw_auto_marks()
	_draw_slider_arrows()
	_draw_spinner_marks()
	_draw_skulls()

# A skull over each enemy that has to die to clear the room, where the game puts it; faint
# over marked enemies while the room clears some other way.
func _draw_skulls() -> void:
	var region := StatusBars.cell_region(StatusBars.SHEET_CELLS[StatusBars.Icon.SKULL])
	var size := Vector2.ONE * StatusBars.BADGE_SIZE
	for index: Vector2i in design.objects:
		var alpha := 1.0
		if !design.must_die(index):
			if !design.is_marked(index):
				continue
			alpha = SKULL_IDLE_ALPHA
		var kind: String = design.objects[index]
		var at := RoomDesign.object_origin(kind, index) + _skull_offset(kind)
		_overlay.draw_texture_rect_region(StatusBars.ICON_SHEET, Rect2(at - size / 2, size), region,
			Color(1, 1, 1, alpha))

# Where a `kind` enemy's skull sits from its origin, in room pixels: its status bars' spot
# (Enemy._add_status_bars), scaled with the enemy.
func _skull_offset(kind: String) -> Vector2:
	if !_skull_cache.has(kind):
		var scene: Node2D = (load(RoomDesign.OBJECT_SCENES[kind]) as PackedScene).instantiate()
		_skull_cache[kind] = ((scene.get("dizzy_offset") as Vector2) + Enemy.BARS_ABOVE_DIZZY) * scene.scale
		scene.free()
	return _skull_cache[kind]

# "auto" over each enemy that turns to face the player as they come in.
func _draw_auto_marks() -> void:
	var font := ThemeDB.fallback_font
	for index: Vector2i in design.facings:
		if design.facings[index] != MeleeEnemy.AUTO_FACING:
			continue
		var at := RoomDesign.object_origin(design.objects[index], index) - Vector2(0, AUTO_MARK_RISE)
		var width := font.get_string_size("auto", HORIZONTAL_ALIGNMENT_LEFT, -1, AUTO_MARK_SIZE).x
		_overlay.draw_string_outline(font, at - Vector2(width / 2, 0), "auto", HORIZONTAL_ALIGNMENT_LEFT,
			-1, AUTO_MARK_SIZE, 2, Color(0, 0, 0, 0.8))
		_overlay.draw_string(font, at - Vector2(width / 2, 0), "auto", HORIZONTAL_ALIGNMENT_LEFT,
			-1, AUTO_MARK_SIZE, AUTO_MARK)

# An arrow on each spike slider pointing the way it sets off, since its art doesn't turn.
func _draw_slider_arrows() -> void:
	for index: Vector2i in design.objects:
		if design.objects[index] != "spike_slider":
			continue
		var centre := RoomDesign.cell_centre(index)
		var ahead := Direction.to_vector(design.facing_at(index))
		var side := ahead.orthogonal()
		var tip := centre + ahead * SLIDER_ARROW_LENGTH
		var back := centre - ahead * SLIDER_ARROW_LENGTH * 0.25
		var points := PackedVector2Array([tip, back + side * 4.0, back - side * 4.0])
		_overlay.draw_colored_polygon(points, SLIDER_ARROW)
		_overlay.draw_polyline(points + PackedVector2Array([tip]), Color(0, 0, 0, 0.8), 1.0)

# On each laser spinner, its bar where it starts out and a curved arrow round its post the
# way it turns, since the post's art shows neither.
func _draw_spinner_marks() -> void:
	for index: Vector2i in design.objects:
		if design.objects[index] != "laser_spinner":
			continue
		var centre := RoomDesign.cell_centre(index)
		var start := Direction.to_vector(design.facing_at(index)).angle()
		# Stopped at the floor's edge, as in the game.
		var floor_rect := Rect2(Vector2.ONE * Room.FLOOR_FIRST * Room.CELL_SIZE, Vector2.ONE * RoomDesign.SIZE * Room.CELL_SIZE)
		var length := LaserSpinner.reach_within(floor_rect, centre, start, design.radius_at(index))
		_overlay.draw_line(centre, centre + Vector2.from_angle(start) * length, SPINNER_BAR, 2.0)
		# The arc starts behind the bar and ends just past it, the way it turns.
		var turn := 1.0 if design.spins_clockwise(index) else -1.0
		var from := start - turn * SPINNER_TURN_SWEEP * 0.5
		var to := start + turn * SPINNER_TURN_SWEEP * 0.5
		_overlay.draw_arc(centre, SPINNER_TURN_RADIUS, minf(from, to), maxf(from, to), 12, SLIDER_ARROW, 1.5)
		var head := centre + Vector2.from_angle(to) * SPINNER_TURN_RADIUS
		var along := Vector2.from_angle(to + turn * PI / 2.0) # The way the arc runs at its end
		var side := along.orthogonal()
		var points := PackedVector2Array([head + along * 4.0, head + side * 3.0, head - side * 3.0])
		_overlay.draw_colored_polygon(points, SLIDER_ARROW)

func _refresh_objects() -> void:
	_check_selection()
	_overlay.queue_redraw()
	for child in _objects.get_children():
		child.free()
	for index: Vector2i in design.objects:
		var kind: String = design.objects[index]
		var marker := Node2D.new()
		marker.position = RoomDesign.object_origin(kind, index)
		var sprite := _sprite_for(kind)
		if RoomDesign.can_face(kind):
			# Standing the way it starts out; an Auto one as it waits before the player comes in.
			var facing := design.facing_at(index)
			if facing == MeleeEnemy.AUTO_FACING:
				facing = Direction.RIGHT
			if sprite.sprite_frames.has_animation("idle_" + facing):
				sprite.animation = "idle_" + facing
		marker.add_child(sprite)
		if design.has_pilot(index):
			marker.add_child(_pilot_sprite(kind, sprite.animation))
		_objects.add_child(marker)

# A still copy of the first frame `kind`'s scene shows, placed as it is in the scene.
func _sprite_for(kind: String) -> AnimatedSprite2D:
	if !_sprite_cache.has(kind):
		var scene: Node = (load(RoomDesign.OBJECT_SCENES[kind]) as PackedScene).instantiate()
		var source: AnimatedSprite2D = scene.get_node("AnimatedSprite2D")
		# The scene's root can be scaled too (enemies are 0.75), so that's folded in.
		var root_scale: Vector2 = (scene as Node2D).scale
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = source.sprite_frames
		sprite.animation = source.animation
		sprite.position = source.position * root_scale
		sprite.offset = source.offset
		sprite.scale = source.scale * root_scale
		sprite.centered = source.centered
		sprite.flip_h = source.flip_h
		sprite.self_modulate = source.self_modulate # A troll's gold tint
		_sprite_cache[kind] = sprite
		scene.free()
	return (_sprite_cache[kind] as AnimatedSprite2D).duplicate()

func _refresh_info() -> void:
	_info.text = "Enemies: %d\nSwitches: %d" % [design.enemy_count(), design.count("switch")]
	if !design.marks.is_empty():
		_info.text += "    Marked: %d" % design.marks.size()
	if design.count("server") > 0:
		_info.text += "    Servers: %d" % design.count("server")
	if design.objects.has(_selected):
		var kind: String = design.objects[_selected]
		if kind == "server":
			var server := design.server_at(_selected)
			# One line, since it has a row more than a goblin's Facing and Roaming.
			var area := "whole room" if server.whole_room else "%d px circle" % design.radius_at(_selected)
			var scope := "" if server.get("floor_wide", true) else ", no floor-wide"
			_info.text += "\nSelected server: %s, %s%s" \
				% [(SERVER_BUFF_LABELS.get(server.buff, server.buff) as String).to_lower(), area, scope]
		elif kind == "laser_spinner":
			_info.text += "\nSelected laser spinner: bar %d px, starts %s,\nturns %s (drag the circle's edge)" \
				% [design.radius_at(_selected), design.facing_at(_selected),
				"clockwise" if design.spins_clockwise(_selected) else "counterclockwise"]
		elif kind == "spike_slider":
			_info.text += "\nSelected spike slider: sets off %s\n(the Facing buttons)" % design.facing_at(_selected)
		elif RoomDesign.has_radius(kind):
			_info.text += "\nSelected %s: detection %d px\n(drag the circle's edge)" \
				% [kind, design.radius_at(_selected)]
		elif kind in ["wizard", "warlock", "necromancer"]:
			_info.text += "\nSelected %s: no detection\nradius (sees the whole room)" % kind
		match design.roam_mode(_selected):
			"path":
				_info.text += "\nRoams a path of %d points" % design.path_points(_selected).size()
			"area":
				var area := design.area_rect(_selected)
				_info.text += "\nRoams an area of %dx%d cells" % [area.size.x, area.size.y]
	var can_face := design.objects.has(_selected) && RoomDesign.can_face(design.objects[_selected])
	for facing: String in _facing_buttons:
		var button: Button = _facing_buttons[facing]
		# A spike slider has no Auto.
		button.disabled = !can_face || !RoomDesign.can_take_facing(design.objects[_selected], facing)
		button.set_pressed_no_signal(can_face && facing == design.facing_at(_selected))
	var can_carry := design.objects.has(_selected) && RoomDesign.can_carry_pilot(design.objects[_selected])
	if _pilot_button != null:
		_pilot_button.visible = can_carry
		_pilot_separator.visible = can_carry
		_pilot_button.set_pressed_no_signal(can_carry && design.has_pilot(_selected))
	var can_spin: bool = design.objects.get(_selected) == "laser_spinner"
	if _spin_separator != null:
		_spin_separator.visible = can_spin
	for clockwise: bool in _spin_buttons:
		var button: Button = _spin_buttons[clockwise]
		button.visible = can_spin
		button.set_pressed_no_signal(can_spin && clockwise == design.spins_clockwise(_selected))
	var can_roam := design.objects.has(_selected) && RoomDesign.can_roam(design.objects[_selected])
	for mode: String in _roam_buttons:
		var button: Button = _roam_buttons[mode]
		button.disabled = !can_roam
		button.set_pressed_no_signal(can_roam && mode == design.roam_mode(_selected))
	_refresh_server_rows()
	for condition: String in _clear_buttons:
		_clear_buttons[condition].button_pressed = condition == design.clear_by
	for i in range(_tileset_buttons.size()):
		_tileset_buttons[i].set_pressed_no_signal(design.preview_floor == i + 1)
	_floors_menu.text = design.floors_text() + "  ▾"
	_brightness_slider.set_value_no_signal(design.brightness)
	_brightness_value.text = "%d%%" % roundi(design.brightness * 100.0)
	var popup := _floors_menu.get_popup()
	for n in range(1, Room.FLOOR_CHOICES + 1):
		popup.set_item_checked(popup.get_item_index(n), Room.allowed_on(n, design.floors))
	_warning.text = design.clear_problem()
	_warning.visible = _warning.text != ""

# Shows the server rows in place of Facing and Roaming while a server is selected, set to
# what it does.
func _refresh_server_rows() -> void:
	var at := _selected_server()
	for row in _enemy_rows:
		row.visible = at == NO_CELL
	for row in _server_rows:
		row.visible = at != NO_CELL
	if at == NO_CELL:
		if _server_invincibility_note != null:
			_server_invincibility_note.visible = false
		return
	var server := design.server_at(at)
	for buff: String in _server_buff_buttons:
		var b: Button = _server_buff_buttons[buff]
		b.set_pressed_no_signal(buff == server.buff)
	var random: bool = server.buff in [ServerBuff.RANDOM, ServerBuff.RANDOM_SWAP]
	for kind_name: String in _server_pool_buttons:
		var button: Button = _server_pool_buttons[kind_name]
		button.disabled = !random
		button.set_pressed_no_signal(random && (server.pool as Array).has(kind_name))
	_server_area_buttons.radius.set_pressed_no_signal(!server.whole_room)
	_server_area_buttons.room.set_pressed_no_signal(server.whole_room)
	if _server_floor_wide_button != null:
		_server_floor_wide_button.set_pressed_no_signal(server.get("floor_wide", true))
	if _server_invincibility_note != null:
		_server_invincibility_note.visible = server.buff == "invincibility"

# --- UI ---

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE

	# The screen is taller than 1080 on screens narrower than 16:9 (stretch aspect "expand").
	var screen := get_viewport().get_visible_rect().size
	var panel := PanelContainer.new()
	panel.theme = theme
	panel.position = Vector2.ZERO
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, screen.y)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, PANEL_MARGIN_SIDE)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, PANEL_MARGIN_END)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", PANEL_SEPARATION)
	margin.add_child(column)

	var title := Label.new()
	title.text = "Room Creator"
	title.add_theme_font_size_override("font_size", 36)
	column.add_child(title)

	_build_tool_picker(column)

	column.add_child(HSeparator.new())
	column.add_child(_tileset_row())
	column.add_child(_floors_row())
	column.add_child(_brightness_row())
	column.add_child(HSeparator.new())
	_info = Label.new()
	column.add_child(_info)
	_enemy_rows = [_facing_row(), _roam_row()]
	_server_rows = [_server_buff_row(), _server_pool_row(), _server_area_row()]
	for row in _enemy_rows + _server_rows:
		column.add_child(row)
	_server_invincibility_note = Label.new()
	_server_invincibility_note.text = "Invincibility can't be a floor-wide server and is not in the random pool."
	_server_invincibility_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_server_invincibility_note.add_theme_font_size_override("font_size", 16)
	_server_invincibility_note.visible = false
	column.add_child(_server_invincibility_note)
	var clear_label := Label.new()
	clear_label.text = "Room clears by:"
	column.add_child(clear_label)
	var choices := HBoxContainer.new()
	column.add_child(choices)
	var clear_group := ButtonGroup.new()
	var tips := {
		"none": "The doors never lock",
		"enemies": "The doors open once every enemy is dead",
		"marked": "The doors open once every marked enemy is dead (mark them with the Mark tool)",
		"switches": "The doors open once every switch is hit (or the Simon says tiles are stepped on in order)",
	}
	for condition: String in RoomDesign.CLEAR_CONDITIONS:
		var button := _add_button(choices, condition.capitalize(), _set_clear_by.bind(condition))
		button.tooltip_text = tips[condition]
		button.add_theme_font_size_override("font_size", CLEAR_FONT_SIZE)
		button.toggle_mode = true
		button.button_group = clear_group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_clear_buttons[condition] = button
	_warning = Label.new()
	_warning.add_theme_color_override("font_color", Color(1, 0.6, 0.3))
	_warning.add_theme_font_size_override("font_size", 20)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_warning)
	column.add_child(HSeparator.new())
	# Four to a row, so the panel fits the screen.
	var play_row := HBoxContainer.new()
	column.add_child(play_row)
	var file_row := HBoxContainer.new()
	column.add_child(file_row)
	var play := _add_button(play_row, "Play", _play)
	play.tooltip_text = "F5"
	var clear_menu := _clear_menu()
	play_row.add_child(clear_menu)
	_undo_button = _add_button(play_row, "Undo", _undo)
	_redo_button = _add_button(play_row, "Redo", _redo)
	_undo_button.tooltip_text = "Ctrl+Z"
	_redo_button.tooltip_text = "Ctrl+Y or Ctrl+Shift+Z"
	var import := _add_button(file_row, "Import", _open_import_dialog)
	import.tooltip_text = "Open an exported room file (or drop one on the window)"
	var export := _add_button(file_row, "Export", _open_export_dialog)
	_open_folder = _add_button(file_row, "Open folder", _open_export_folder)
	_open_folder.disabled = true # Until something has been exported
	var back := _add_button(file_row, "Back", get_tree().change_scene_to_file.bind(TITLE_SCENE))
	back.tooltip_text = "Back to the title screen (Esc)"
	for control: Control in [play, clear_menu, _undo_button, _redo_button, import, export, _open_folder, back]:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if control is Button:
			(control as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER

	var help := Label.new()
	help.theme = theme
	help.text = "Left click: paint    Right click: erase    Ctrl+Z: undo    Ctrl+Y: redo"
	help.position = Vector2(PANEL_WIDTH + 32, 24)
	layer.add_child(help)
	_status = Label.new()
	_status.theme = theme
	_status.position = Vector2(PANEL_WIDTH + 32, screen.y - 64)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size = Vector2(screen.x - PANEL_WIDTH - 64, 48)
	layer.add_child(_status)

# The tools: Eraser and Select in a row on top, then a tab each for tiles and enemies (see
# _tool_tab), each a scrolling grid of icons.
func _build_tool_picker(column: VBoxContainer) -> void:
	_tool_buttons.resize(TOOLS.size())
	var group := ButtonGroup.new()
	var always := HBoxContainer.new()
	column.add_child(always)
	_tool_tabs = TabContainer.new()
	_tool_tabs.custom_minimum_size = Vector2(0, TOOL_TABS_HEIGHT)
	_tool_tabs.focus_mode = Control.FOCUS_NONE
	column.add_child(_tool_tabs)
	var grids := {}
	for tab: String in TOOL_TAB_NAMES:
		var scroll := ScrollContainer.new()
		scroll.name = tab
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tool_tabs.add_child(scroll)
		var grid := GridContainer.new()
		grid.columns = TOOL_GRID_COLUMNS
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		scroll.add_child(grid)
		grids[tab] = grid
	for i in range(TOOLS.size()):
		var tab := _tool_tab(i)
		var button: Button
		if tab == "":
			button = _add_button(always, TOOLS[i][0], _select_tool.bind(i))
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			button = _icon_button(grids[tab], i)
		button.toggle_mode = true
		button.button_group = group
		_tool_buttons[i] = button
	_refresh_tool_icons()

# Which tab tool `i` sits in: "Traps" for TRAP_CELLS, "Tiles" for other ground and
# switches, "Enemies" for enemies, or "" for the tools that aren't things to place (Eraser,
# Select), which sit above the tabs. New cell kinds and objects land in a tab without
# listing them here.
func _tool_tab(i: int) -> String:
	match TOOLS[i][1]:
		"cell":
			return "Traps" if TOOLS[i][2] in TRAP_CELLS else "Tiles"
		"object":
			if TOOLS[i][2] in RoomDesign.TRAP_OBJECTS:
				return "Traps"
			return "Tiles" if TOOLS[i][2] == "switch" else "Enemies"
	return ""

# A square button with the tool's picture over its name. The picture is filled in by
# _refresh_tool_icons.
func _icon_button(grid: GridContainer, i: int) -> Button:
	var button := _add_button(grid, TOOLS[i][0], _select_tool.bind(i))
	button.custom_minimum_size = TOOL_ICON_BUTTON
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # Pixel art stays crisp
	button.add_theme_font_size_override("font_size", TOOL_ICON_FONT_SIZE)
	button.add_theme_constant_override("icon_max_width", TOOL_ICON_SIZE)
	button.clip_text = true
	button.tooltip_text = TOOLS[i][0]
	if TOOLS[i][2] is String && TOOLS[i][2] == "laser_spinner":
		button.tooltip_text = "Laser spinner: a laser bar sweeps round the post, hurting the player and enemies it crosses (roll through it). Select it and drag its circle to set the bar's length; the Facing buttons set where the bar starts and CW/CCW which way it turns"
	if TOOLS[i][2] is String && TOOLS[i][2] == "spike_slider":
		button.tooltip_text = "Spike slider: a spiked block that slides back and forth in a line, turning round at walls and rocks (it slides over pits, and can be placed on one), and hurts whoever it touches (roll through it). Select it and use the Facing buttons to set which way it sets off"
	if TOOLS[i][1] == "cell":
		var kind: RoomDesign.Cell = TOOLS[i][2]
		if SPECIAL_TIPS.has(kind):
			button.tooltip_text = SPECIAL_TIPS[kind]
		elif kind in RoomDesign.TELEPORTS:
			button.tooltip_text = "Teleporter (%s): sends whoever steps on it to the other %s square" \
				% [RoomDesign.TELEPORT_NAMES[RoomDesign.TELEPORTS.find(kind)],
				RoomDesign.TELEPORT_NAMES[RoomDesign.TELEPORTS.find(kind)]]
	return button

# Puts each tile and enemy's picture on its button: the tile as the current tileset draws
# it (so it follows the Tileset buttons), or the first frame the enemy's scene shows, with
# its tint.
func _refresh_tool_icons() -> void:
	for i in range(TOOLS.size()):
		if _tool_tab(i) == "":
			continue
		var button := _tool_buttons[i]
		var tint := Color.WHITE
		if TOOLS[i][1] == "cell":
			button.icon = _tile_icon(TOOLS[i][2])
		else:
			var sprite := _sprite_for(TOOLS[i][2])
			var animation := sprite.animation
			if sprite.sprite_frames.has_animation("idle_down"): # Facing out of the button
				animation = "idle_down"
			button.icon = sprite.sprite_frames.get_frame_texture(animation, 0)
			tint = sprite.self_modulate
			sprite.free()
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
				"icon_hover_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(state, tint)

# One tile of `kind` cut from the preview room's tileset: a plain floor tile, a pit, or a
# stalagmite or inner wall standing on its own. A special tile's comes from its own art.
func _tile_icon(kind: RoomDesign.Cell) -> Texture2D:
	if RoomDesign.is_special(kind):
		return SpecialTiles.icon(RoomDesign.SPECIAL_FRAMES[kind])
	var map_name := "Tiles"
	var source_id := Room.FLOOR
	var atlas_cell := Vector2i.ZERO
	match kind:
		RoomDesign.Cell.PIT:
			map_name = "Pitfalls"
			source_id = 0
		RoomDesign.Cell.STALAGMITE:
			map_name = "Stalagmites"
			source_id = Room.STALAGMITE_SOURCES[0]
		RoomDesign.Cell.INNER_WALL:
			map_name = "InnerWalls"
			source_id = 0
			atlas_cell = InnerWalls.BASE_ATLAS[0]
	var tile_set: TileSet = (_preview.get_node(map_name) as TileMap).tile_set
	var source := tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null || source.texture == null:
		return null
	var icon := AtlasTexture.new()
	icon.atlas = source.texture
	icon.region = source.get_tile_texture_region(atlas_cell)
	return icon

# "Tileset" and a button per floor with its own art.
func _tileset_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Tileset"
	row.add_child(label)
	var group := ButtonGroup.new()
	for floor_number in range(1, FloorTheme.ART_FLOORS + 1):
		var button := _add_button(row, "Floor %d" % floor_number, _set_tileset.bind(floor_number))
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "Draw the room with floor %d's art (the play-test uses it too)" % floor_number
		_tileset_buttons.append(button)
	return row

# "Facing" and a button per spawn facing, for the selected goblin or knight (disabled
# otherwise).
func _facing_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Facing"
	row.add_child(label)
	var group := ButtonGroup.new()
	for facing: String in RoomDesign.FACINGS:
		var button := _add_button(row, facing.capitalize(), _set_facing.bind(facing))
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", FACING_FONT_SIZE)
		if facing == MeleeEnemy.AUTO_FACING:
			button.tooltip_text = "Turns to face the player as they come into the room"
		else:
			button.tooltip_text = "Faces %s when the room starts" % facing
		button.tooltip_text += " (select a goblin, knight, spike slider or laser spinner first)"
		_facing_buttons[facing] = button
	return row

# "Roaming" and a button per mode, for the selected goblin or knight (disabled otherwise).
func _roam_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Roaming"
	row.add_child(label)
	var group := ButtonGroup.new()
	var tips := {
		"none": "Stands still until it notices the player",
		"path": "Walks a path you draw, there and back, until it notices the player",
		"area": "Wanders a box you size until it notices the player",
	}
	for mode: String in RoomDesign.ROAM_MODES:
		var button := _add_button(row, mode.capitalize(), _set_roam.bind(mode))
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = tips[mode] + " (select a goblin or knight first)"
		_roam_buttons[mode] = button
	_add_pilot_toggle(row) # On this row so the panel still fits the screen
	_add_spin_buttons(row) # Likewise
	return row

# A row of toggle buttons after a label, for the selected server. `buttons` gets each
# button under its key from `labels`; `action` is called with the key.
func _server_row(title: String, labels: Dictionary, tips: Dictionary, action: Callable,
		buttons: Dictionary, grouped := true, font_size := FACING_FONT_SIZE) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	row.add_child(label)
	var group := ButtonGroup.new() if grouped else null
	for key: String in labels:
		var button := _add_button(row, labels[key], action.bind(key))
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", font_size)
		button.tooltip_text = tips[key]
		buttons[key] = button
	return row

# "Boost": what the selected server gives the enemies in its area. Five long names share
# the row, so they're smaller.
func _server_buff_row() -> HBoxContainer:
	return _server_row("Boost", SERVER_BUFF_LABELS, SERVER_BUFF_TIPS, _set_server_buff, _server_buff_buttons,
		true, SERVER_BUFF_FONT_SIZE)

# "Pool": which boosts Random and Swap pick from (ticked ones are in).
func _server_pool_row() -> HBoxContainer:
	var labels := {"attack": "Attack", "defense": "Defense", "speed": "Speed"}
	var tips := {}
	for key: String in labels:
		tips[key] = "Random and Swap can pick the %s boost when ticked" % key
	return _server_row("Pool", labels, tips, _toggle_server_pool, _server_pool_buttons, false)

# "Area": a circle round the server (drag its edge), or the whole room.
func _server_area_row() -> HBoxContainer:
	var labels := {"radius": "Circle", "room": "Whole room"}
	var tips := {"radius": "Boosts the enemies inside a circle round it; drag the circle's edge to resize it",
		"room": "Boosts every enemy in its room"}
	var row := _server_row("Area", labels, tips,
		func(key: String) -> void: _set_server_area(key == "room"), _server_area_buttons)
	# A server the player can't reach must not be allowed to become a premium floor-wide
	# server, or it would grant a floor-wide boost that can never be removed.
	_server_floor_wide_button = _add_button(row, "Floor-wide", func() -> void:
		_change_server(func(at: Vector2i) -> void: design.set_server_floor_wide(at, _server_floor_wide_button.button_pressed),
			"Can become a floor-wide (silver) server" if _server_floor_wide_button.button_pressed else "Will never become a floor-wide server (for inaccessible servers)"))
	_server_floor_wide_button.toggle_mode = true
	_server_floor_wide_button.tooltip_text = "If on, this server can roll as a premium (silver) server that boosts the whole floor. Turn off for servers the player can't reach."
	_server_floor_wide_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_server_floor_wide_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_floor_wide_button.add_theme_font_size_override("font_size", FACING_FONT_SIZE)
	return row

# "Floors [Every floor ▾]": a dropdown of checkboxes, one per floor, for the floors the room
# can appear on. It stays open while ticking, so several can be changed in one go.
func _floors_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Floors"
	row.add_child(label)
	_floors_menu = MenuButton.new()
	_floors_menu.flat = false # Drawn like the other buttons
	_floors_menu.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_floors_menu.focus_mode = Control.FOCUS_NONE
	_floors_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floors_menu.tooltip_text = "Floors this room can appear on (later floors follow Floor %d)" \
		% Room.FLOOR_CHOICES
	var popup := _floors_menu.get_popup()
	popup.add_theme_font_size_override("font_size", FONT_SIZE)
	popup.hide_on_checkable_item_selection = false
	popup.add_item("Every floor", FLOORS_ALL_ID)
	popup.add_item("No floors", FLOORS_NONE_ID)
	popup.add_separator()
	for n in range(1, Room.FLOOR_CHOICES + 1):
		popup.add_check_item("Floor %d" % n, n)
	popup.id_pressed.connect(_on_floor_item)
	row.add_child(_floors_menu)
	return row

# "Brightness" and a slider for how lit the room is, times the cave's brightness. Only
# the play-test shows it; the editor draws the room fully lit so it's easy to paint.
func _brightness_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Brightness"
	row.add_child(label)
	_brightness_slider = HSlider.new()
	_brightness_slider.min_value = BRIGHTNESS_MIN
	_brightness_slider.max_value = BRIGHTNESS_MAX
	_brightness_slider.step = BRIGHTNESS_STEP
	_brightness_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brightness_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_brightness_slider.focus_mode = Control.FOCUS_NONE
	_brightness_slider.tooltip_text = "How lit the room is: 100% is the usual cave, higher is lighter " 		+ "(about 120% is fully lit). Play the room to see it."
	_brightness_slider.value_changed.connect(_on_brightness_changed)
	_brightness_slider.drag_started.connect(func() -> void: _brightness_before = design.snapshot())
	_brightness_slider.drag_ended.connect(_on_brightness_drag_ended)
	row.add_child(_brightness_slider)
	_brightness_value = Label.new()
	_brightness_value.custom_minimum_size.x = BRIGHTNESS_LABEL_WIDTH
	_brightness_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_brightness_value)
	return row



# A drag is one undo step, recorded when it ends; a click on the track is one on its own.
func _on_brightness_changed(value: float) -> void:
	var dragging := !_brightness_before.is_empty()
	var before := design.snapshot()
	design.brightness = value
	if !dragging:
		design.record(before)
		_refresh_history()
	_refresh_info()

func _on_brightness_drag_ended(_value_changed: bool) -> void:
	design.record(_brightness_before)
	_brightness_before = {}
	_refresh_history()

# The Clear button, which opens a menu: clear everything, just the enemies, or just the tiles.
func _clear_menu() -> MenuButton:
	var menu := MenuButton.new()
	menu.text = "Clear  ▾"
	menu.flat = false # Drawn like the other buttons
	menu.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu.focus_mode = Control.FOCUS_NONE
	var popup := menu.get_popup()
	popup.add_theme_font_size_override("font_size", FONT_SIZE)
	for what: int in CLEAR_LABELS:
		popup.add_item(CLEAR_LABELS[what] + CLEAR_HINTS[what], what)
	popup.id_pressed.connect(_clear)
	return menu

func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE # Keys belong to the editor, not a focused button
	# The selected tool or clear condition stands out; the default pressed look is a shade darker.
	var selected := StyleBoxFlat.new()
	selected.bg_color = SELECTED_COLOR
	selected.set_content_margin_all(4)
	selected.content_margin_left = 6
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.add_theme_color_override("font_hover_pressed_color", Color.BLACK)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# --- Pilots ---

# Turns the selected mount's Pilot switch on or off.
func _set_pilot(on: bool) -> void:
	if !design.objects.has(_selected) || !RoomDesign.can_carry_pilot(design.objects[_selected]):
		_refresh_info()
		return
	var before := design.snapshot()
	design.set_pilot(_selected, on)
	design.record(before)
	_status.text = "It starts with a goblin pilot riding it" if on \
		else "No pilot to start with (it may still get one at random)"
	_refresh_objects()
	_refresh_info()
	_refresh_history()

# The Pilot switch, at the end of the Roaming row, shown only while an orc, dragon or centaur
# is selected. Lit like the selected Facing or Roaming button while on.
func _add_pilot_toggle(row: HBoxContainer) -> void:
	_pilot_separator = VSeparator.new()
	_pilot_separator.visible = false
	row.add_child(_pilot_separator)
	_pilot_button = _add_button(row, "Pilot",
		func() -> void: _set_pilot(_pilot_button.button_pressed))
	_pilot_button.toggle_mode = true
	_pilot_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pilot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pilot_button.tooltip_text = "A goblin pilot rides it from the start"
	_pilot_button.visible = false

# The CW and CCW buttons, at the end of the Roaming row, shown only while a laser spinner is
# selected: which way its bar turns.
func _add_spin_buttons(row: HBoxContainer) -> void:
	_spin_separator = VSeparator.new()
	_spin_separator.visible = false
	row.add_child(_spin_separator)
	var group := ButtonGroup.new()
	for clockwise: bool in [true, false]:
		var button := _add_button(row, "CW" if clockwise else "CCW", _set_spin.bind(clockwise))
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "The bar turns %s" % ("clockwise" if clockwise else "counterclockwise")
		button.visible = false
		_spin_buttons[clockwise] = button

# The pilot's sprite, sitting where it rides a `kind` mount shown playing `mount_animation`
# (mirrored facing left and centred facing up or down, as Enemy.seat_position does).
func _pilot_sprite(kind: String, mount_animation: StringName) -> AnimatedSprite2D:
	var sprite := _sprite_for("pilot")
	var facing := String(mount_animation).get_slice("_", 1)
	var seat := _seat_for(kind)
	if facing == Direction.LEFT:
		seat.x = -seat.x
	elif facing == Direction.UP || facing == Direction.DOWN:
		seat.x = 0.0
	sprite.position += seat
	if sprite.sprite_frames.has_animation("idle_" + facing):
		sprite.animation = "idle_" + facing
	return sprite

# Where a pilot's origin sits on a `kind` mount facing right, in room pixels.
func _seat_for(kind: String) -> Vector2:
	if !_seat_cache.has(kind):
		var scene: Node2D = (load(RoomDesign.OBJECT_SCENES[kind]) as PackedScene).instantiate()
		_seat_cache[kind] = (scene.get("pilot_seat") as Vector2) * scene.scale
		scene.free()
	return _seat_cache[kind]
