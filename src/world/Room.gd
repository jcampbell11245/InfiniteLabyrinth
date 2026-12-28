class_name Room
extends Node2D

# Script on every room scene. On load it dresses the floor (random floor variants,
# decorations, pitfall edges and spikes) and places the door transition detectors. Traps,
# movement tiles and teleporters are on its SpecialTiles layer, if it has one, which runs
# them itself.
# While playing it fades with the player's room changes and draws its doors: closed at the
# dungeon edge, locked while the player clears it, opened once it's cleared. A door the player
# has come in by stays unlocked for good, so they can always go back that way (not in the
# tutorial, whose lessons need them to stay).
#
# Cells are TileMap coordinates. The floor is floor_size cells square, starting at cell 9 on
# both axes (9..21 for the usual 13x13 floor, 9..17 for the boss room's 9x9), and the doors
# sit just outside it, at the middle of each side.
#
# What clears it (completion_criteria): nothing ("none", its doors never lock), killing every
# enemy ("enemies"), killing just its enemies marked must_kill ("marked"), or hitting its
# switches ("switches"). Each enemy that has to die to clear it wears a skull over its head.

enum Door { TOP, RIGHT, BOTTOM, LEFT }

const CELL_SIZE := 24 # Pixels per tile
const FLOOR_FIRST := 9 # First floor cell on both axes
const LEFT_WALL := 8 # Column of the left wall
const TOP_WALL := 7 # Top row of the top wall (its face is the row below)
const STANDARD_FLOOR_SIZE := 13
const DETECTION_INSET := 13.0 # The player counts as inside once this far onto the floor

const UnlockSound := preload("res://assets/sfx/dooropen.wav")
const LaserUnlockSound := preload("res://assets/sfx/laser_unlock.wav") # Floor 2 on: the laser bars switch off
const LASER_UNLOCK_VOLUME_DB := -6.0 # The laser is about 7 dB louder than the floor-1 door sound
const KILL_PITCH_STEP := 0.06 # Each kill in a row raises the death sound's pitch this much
const KILL_PITCH_MAX_STEPS := 6

const FLOOR := 0 # Plain floor source ids that get a random variant
const FLOOR_ALT := 4

# Edge overlays drawn round each pitfall cell, by which neighbours are open floor. "T" is
# drawn on the room's own PitfallTransitions layer; the rest are separate TileMap scenes.
const PITFALL_EDGES := {
	"R": preload("res://src/world/tiles/PitfallTransitionsR.tscn"),
	"B": preload("res://src/world/tiles/PitfallTransitionsB.tscn"),
	"L": preload("res://src/world/tiles/PitfallTransitionsL.tscn"),
	"TR": preload("res://src/world/tiles/PitfallTransitionsTR.tscn"),
	"BR": preload("res://src/world/tiles/PitfallTransitionsBR.tscn"),
	"BL": preload("res://src/world/tiles/PitfallTransitionsBL.tscn"),
	"TL": preload("res://src/world/tiles/PitfallTransitionsTL.tscn"),
}
# How far a pit's collision is pulled in from each side that borders floor, in pixels, so
# the ledge art drawn over the pit's edge counts as ground. The top is the deepest because
# the cliff face fills most of the top of a pit cell. Sides against something solid aren't
# pulled in (_has_ledge), or the player could walk round the pit by hugging the wall.
const PIT_INSET_TOP := 12.0
const PIT_INSET_SIDE := 4.0
const PIT_INSET_BOTTOM := 4.0
# Floor 2 on, a locked door is drawn whole on the Locks layer, below the player and the
# door frames on Top, instead of floor 1's inserts under the arch. floor2_lock_cells lists
# its cells, in the order of its Locks sources: red (enemies) pieces from source 9, blue
# (switches) from 18.
# A room cleared by its marked enemies is locked with the enemies' (red) locks.
const FLOOR2_LOCK_FIRST_SOURCE := {"enemies": 9, "switches": 18}
const TOP_BACK_Z := 0 # The top wall: over the floor, under everything standing on it (z 1 and up)
const BLACK := 16 # Plain black tile, the dark beyond a doorway
# Stalagmite tile source for each set of joined stalagmite neighbours, as a mask of
# 1 top, 2 right, 4 bottom, 8 left. Matches the source order in Stalagmites.tscn.
const STALAGMITE_SOURCES := {
	0: 0, 4: 1, 8: 2, 12: 3, 10: 4, 14: 5, 2: 6, 1: 7,
	5: 8, 9: 9, 13: 10, 11: 11, 15: 12, 3: 13, 7: 14, 6: 15,
}
const PitfallSpikes := preload("res://src/world/tiles/PitfallSpikes.tscn")
const TransitionDetector := preload("res://src/world/tiles/TransitionDetector.tscn")

@export_enum("none", "enemies", "switches", "marked") var completion_criteria := "none"
@export var enemy_count := 0
@export var room_id: int
## Width and height of the walkable floor, in cells. Odd, so each door has a middle cell.
@export var floor_size := STANDARD_FLOOR_SIZE
## Camera zoom while the player is in this room.
@export var camera_zoom := 2.5
## How lit the room is, times the cave's brightness (Tuning.cave_brightness; see
## CaveLighting). 1 is the usual cave; higher is lighter, up to fully lit.
@export_range(0.25, 1.5, 0.05) var brightness := 1.0
const FLOOR_CHOICES := 10 # Floors the checklist covers; later floors follow the last one
const ALL_FLOORS := (1 << FLOOR_CHOICES) - 1

## Floors this room can appear on (WorldGenerator reads it). Floors after 10 follow Floor 10.
@export_flags("Floor 1", "Floor 2", "Floor 3", "Floor 4", "Floor 5", "Floor 6", "Floor 7",
	"Floor 8", "Floor 9", "Floor 10") var floors := ALL_FLOORS

const MAX_DIFFICULTY := 5

## How hard the room is, 1 (gentle) to 5 (hardest). WorldGenerator picks rooms whose difficulty
## is near the floor's number. 0 is unrated, which can appear on any floor.
@export_range(0, 5) var difficulty := 0

# True if a room with the `floors` flags `mask` can appear on `floor_number`.
static func allowed_on(floor_number: int, mask: int) -> bool:
	return mask & (1 << (clampi(floor_number, 1, FLOOR_CHOICES) - 1)) != 0

# The floor whose art rooms are drawn with: the floor being played, or while play-testing
# from the room creator, the tileset picked there.
static func art_floor() -> int:
	if Overworld.test_design != null:
		return Overworld.test_design.preview_floor
	if Overworld.tutorial:
		return 1
	return SaveData.floor_number

# Keys the end room's gate wants: fewer in the tutorial.
static func keys_to_finish() -> int:
	return Tuning.tutorial_keys_to_finish if Overworld.tutorial else Tuning.keys_to_finish

# Room geometry, all worked out from floor_size. Points are room-local pixels.
var floor_last: int: # Last floor cell on both axes
	get: return FLOOR_FIRST + floor_size - 1
var far_wall: int: # Column of the right wall, and row of the bottom wall
	get: return FLOOR_FIRST + floor_size
@warning_ignore("integer_division")
var door_line: int: # Column of the top and bottom doors, and row of the side doorways
	get: return FLOOR_FIRST + floor_size / 2
var door_cells: Dictionary: # Door -> its doorway cell
	get: return {
		Door.TOP: Vector2i(door_line, TOP_WALL + 1),
		Door.RIGHT: Vector2i(far_wall, door_line),
		Door.BOTTOM: Vector2i(door_line, far_wall),
		Door.LEFT: Vector2i(LEFT_WALL, door_line),
	}
var floor_rect: Rect2: # The walkable floor
	get: return Rect2(Vector2.ONE * FLOOR_FIRST * CELL_SIZE, Vector2.ONE * floor_size * CELL_SIZE)
var bounds: Rect2: # Every tile of the room, walls included
	get:
		var first := Vector2(LEFT_WALL, TOP_WALL) * CELL_SIZE
		return Rect2(first, Vector2.ONE * (far_wall + 1) * CELL_SIZE - first)
var centre: Vector2: # Centre of the room's tiles
	get: return bounds.get_center()
var floor2_lock_cells: Dictionary:
	get: return {
		Door.TOP: [Vector2i(door_line, TOP_WALL), Vector2i(door_line, TOP_WALL + 1)],
		Door.RIGHT: _side_door_cells(far_wall),
		Door.BOTTOM: [Vector2i(door_line, far_wall)],
		Door.LEFT: _side_door_cells(LEFT_WALL),
	}

var player_active := true # False while the player is down a pitfall; enemies wait
var locked := false # Lock tiles have been drawn (first time the player enters)
var faded_out := true
var doors: Array[bool] = [true, true, true, true] # Open state, indexed by Door
# Doors the player has come in by, indexed by Door: these never lock again (enter_by).
var entered_doors: Array[bool] = [false, false, false, false]
var visited := false # The player has been in this room
var marked := false # A metal detector has shown it on the minimap (Items)
var _forced_open := false # A skeleton key opened its locked doors (Items)
var _held_shut := false # Lever-locked until release_doors(), whatever else clears it (the tutorial's start room)
var _detectors: TileMap # Transition detector tiles, one per open doorway
var _key_gate: StaticBody2D # End room only: blocks the top door until the player has keys_to_finish() keys
var _was_cleared := false # Doors were already unlocked last time they were drawn
var _kill_streak := 0 # Kills in quick succession (Tuning.kill_combo_window); pitches death sounds up
var _last_kill_at := -100000 # Ticks (ms) of the last kill in this room
var _floor2_doors := false # Doors use the floor-2 art and lock drawing
var _top_back: TileMap # The top wall's cells from Top, drawn below everything on the floor
var _top_arch: TileMap # The top door's column of them, raised while the player walks through
var _nav: RoomNav # Enemy pathfinding; see nav()
# Enemies killed in this room, for a necromancer to raise (see raise_fallen): each the
# scene it came from, where it fell (room-local) and what the room had set on it.
var fallen: Array[Dictionary] = []
var marked_left := 0 # Enemies marked must_kill still alive, in a room cleared by them

@onready var goblin_death: AudioStreamPlayer = $GoblinDeath
@onready var knight_death: AudioStreamPlayer = $KnightDeath
@onready var player: Player = Game.player
@onready var fade: AnimationPlayer = $Void/Fade
@onready var tiles: TileMap = $Tiles
@onready var top: TileMap = $Top
@onready var pitfalls: TileMap = $Pitfalls

func _ready() -> void:
	for child in get_children():
		if child is Enemy:
			child.died.connect(_on_enemy_died)
			_mark_if_needed(child)
	if completion_criteria == "switches":
		$Switches.switch_hit.connect(_refresh_doors)
		# Simon says tiles stand in for switches (the room creator never puts both in a room).
		var special := _special_tiles()
		if special != null:
			special.simon_done.connect(_refresh_doors)
	Game.room_entered.connect(_on_room_entered)
	Game.keys_changed.connect(_on_keys_changed)
	fade.animation_finished.connect(_on_fade_finished)

	_fit_cover_and_detection()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_join_stalagmites()
	_join_inner_walls()
	_add_decorations(rng)
	_add_floor_variants(rng)
	_add_pitfall_edges()
	_trim_pitfall_collision()
	_add_pitfall_spikes(rng)
	_add_transition_detectors()
	_add_door_blockers()
	_split_top_wall()
	_floor2_doors = FloorTheme.uses_floor2_art(art_floor())
	if _floor2_doors:
		_open_side_doorways()
	# Last, so the layers added above get the floor's art too.
	FloorTheme.apply(self, art_floor())

func close_door(door: Door) -> void:
	doors[door] = false
	# The end room's top door is the key gate, which opens later, so it keeps its detector.
	if !(room_id == Constants.END_ROOM && door == Door.TOP):
		_detectors.erase_cell(0, door_cells[door])
	_trim_pitfall_collision() # The doorway is wall now, so a pit beside it loses its ledge
	_refresh_doors()

# Blocks the end room's top door. The gate tile has no collision of its own, so this
# body stands in for it until _refresh_doors sees enough keys.
func add_key_gate() -> void:
	var tile_layers: int = tiles.tile_set.get_physics_layer_collision_layer(0)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tiles.tile_set.tile_size)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	_key_gate = StaticBody2D.new()
	_key_gate.name = "KeyGate"
	_key_gate.collision_layer = tile_layers
	_key_gate.collision_mask = 0
	_key_gate.position = tiles.map_to_local(door_cells[Door.TOP])
	_key_gate.add_child(collision)
	add_child(_key_gate)
	_refresh_doors() # Keys carried over from earlier floors may already be enough

# The point nearest `point` that is at least `margin` inside the floor. Enemies standing
# against a wall overlap it (their origin is above their feet), so projectiles spawn here
# instead of at the enemy, or they would hit the wall the moment they appear.
func clamp_to_floor(point: Vector2, margin: float) -> Vector2:
	var inset := Vector2(margin, margin)
	var rect := floor_rect
	return point.clamp(rect.position + inset, rect.end - inset)

# True when `point` (global) is on the room's floor and not over a pitfall (or a hole where
# cracked floor gave way).
func is_floor_at(point: Vector2) -> bool:
	var cell := tiles.local_to_map(tiles.to_local(point))
	var special := _special_tiles()
	return _on_floor(cell) && !_is_pit(cell) && (special == null || !special.is_hole(cell))

# True when global `point` is inside the floor's square, pits and holes included: not in a
# wall or a doorway.
func is_inside_floor(point: Vector2) -> bool:
	return _on_floor(tiles.local_to_map(tiles.to_local(point)))

# True when the player can safely come back up on `cell` after a fall: not in an inner wall
# or stalagmite (which have floor under them), nor on a trap or teleporter
# (SpecialTiles.is_safe).
func is_safe_ground(cell: Vector2i) -> bool:
	if _is_wall_or_rock(cell):
		return false
	var special := _special_tiles()
	return special == null || special.is_safe(cell)

# The centre (global) of the cell nearest global `point` that the player can come back up on
# after a fall, for a room where they've stood on no safe ground yet: it may slow or hurt
# them, but it's floor they can stand on. Null if there's none.
func landing_near(point: Vector2) -> Variant:
	var best: Variant = null
	for x in range(FLOOR_FIRST, floor_last + 1):
		for y in range(FLOOR_FIRST, floor_last + 1):
			var cell := Vector2i(x, y)
			var centre := tiles.to_global(tiles.map_to_local(cell))
			if best != null && point.distance_squared_to(centre) >= point.distance_squared_to(best):
				continue
			if can_land_on(cell) && !_is_solid_at(centre):
				best = centre
	return best

# True when `cell` is floor that will hold the player for now, traps included.
func can_land_on(cell: Vector2i) -> bool:
	var special := _special_tiles()
	return _on_floor(cell) && !_is_pit(cell) && (special == null || special.can_land_on(cell))

# A wall, an inner wall or a rock fills the middle of the cell centred on global `centre`.
func _is_solid_at(centre: Vector2) -> bool:
	var probe := RectangleShape2D.new()
	probe.size = RoomNav.PROBE_SIZE
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = probe
	query.transform = Transform2D(0, centre)
	query.collision_mask = RoomNav.SOLID_MASK
	return !get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func _special_tiles() -> SpecialTiles:
	return get_node_or_null(SpecialTiles.NODE_NAME) as SpecialTiles

func is_cleared() -> bool:
	if _forced_open:
		return true
	match completion_criteria:
		"switches":
			var special := _special_tiles()
			return $Switches.unlocked() && (special == null || special.is_simon_solved())
		"enemies": return enemy_count == 0
		"marked": return marked_left == 0
	return false

# True if `enemy` has to die for this room to clear: any enemy that counts in a room cleared
# by its enemies, or one marked must_kill in a room cleared by its marked enemies.
func marks_for_clearing(enemy: Enemy) -> bool:
	if !enemy.counts_towards_clearing():
		return false
	match completion_criteria:
		"enemies": return true
		"marked": return enemy.must_kill
	return false

# Puts the skull on `enemy` if it has to die to clear the room, and counts it if it's marked.
func _mark_if_needed(enemy: Enemy) -> void:
	var needed := marks_for_clearing(enemy)
	enemy.show_clear_mark(needed)
	if needed && completion_criteria == "marked":
		marked_left += 1

# True for a room built from a key room scene, which holds one of the floor's keys, or any
# other room with a key chest in it (the tutorial's).
func is_key_room() -> bool:
	return scene_file_path.begins_with(WorldGenerator.KEYROOMS_DIR) || has_node("Chest")

# True while the room's open doorways are locked until it's cleared. Doors shut at the
# dungeon's edge don't count, and neither does the end room's key gate.
func has_locked_doors() -> bool:
	return locked && (completion_criteria != "none" || _held_shut) && !is_cleared() && _any_door_locks()

# True for an open doorway that's shut while the room is locked: any but those the player
# has come in by.
func _locks_shut(door: Door) -> bool:
	return doors[door] && !entered_doors[door]

func _any_door_locks() -> bool:
	for door: Door in door_cells:
		if _locks_shut(door):
			return true
	return false

# The player is walking in by `door`: it stays unlocked from now on, cleared or not. Call it
# before Game.room_entered, which locks the rest.
func enter_by(door: Door) -> void:
	if Overworld.tutorial || entered_doors[door]:
		return
	var was_shut := has_locked_doors() && doors[door]
	entered_doors[door] = true
	if was_shut:
		_draw_unlocked_door(door)

# Opens the locked doors as if the room had been cleared (a skeleton key), with the same
# sound and dust. Its enemies stay, and its switches still work, but change nothing.
func force_unlock() -> void:
	_forced_open = true
	_held_shut = false
	_refresh_doors()

# Keeps the open doors locked, drawn with the lever (switch) locks, until release_doors().
# Call it before the player first enters, when the locks are drawn. Needs a Locks layer.
func hold_doors() -> void:
	_held_shut = true

# Opens doors held by hold_doors(), like clearing the room.
func release_doors() -> void:
	if _held_shut:
		force_unlock()

# --- Geometry ---

# Pathfinding round this room's pits and rocks for its enemies, built the first time one
# asks. Call it from a physics callback: building it queries the physics world.
func nav() -> RoomNav:
	if _nav == null:
		_nav = RoomNav.new(self)
	return _nav

# The pathfinding if an enemy has asked for it yet, else null. Special tiles changing state
# (a hole opening) update it, but needn't build it: it reads their state when it's built.
func nav_if_built() -> RoomNav:
	return _nav

func _on_floor(cell: Vector2i) -> bool:
	return cell.x >= FLOOR_FIRST && cell.x <= floor_last && cell.y >= FLOOR_FIRST && cell.y <= floor_last

# A side door's three cells in wall column `x`, top to bottom: two of arch, then the doorway.
func _side_door_cells(x: int) -> Array[Vector2i]:
	return [Vector2i(x, door_line - 2), Vector2i(x, door_line - 1), Vector2i(x, door_line)]

# Floor dressing, as [first cell, last cell, first source id, number of variants]: the
# middle, the top, bottom, left and right edges, then the four corners. A cell holding
# FLOOR or FLOOR_ALT becomes one of the variants at random.
func _floor_variant_areas() -> Array[Array]:
	var a := FLOOR_FIRST
	var b := floor_last
	return [
		[Vector2i(a + 1, a + 1), Vector2i(b - 1, b - 1), 32, 3],
		[Vector2i(a + 1, a), Vector2i(b - 1, a), 39, 2],
		[Vector2i(a + 1, b), Vector2i(b - 1, b), 28, 2],
		[Vector2i(a, a + 1), Vector2i(a, b - 1), 30, 2],
		[Vector2i(b, a + 1), Vector2i(b, b - 1), 37, 2],
		[Vector2i(a, a), Vector2i(a, a), 35, 1],
		[Vector2i(b, a), Vector2i(b, a), 36, 1],
		[Vector2i(a, b), Vector2i(a, b), 26, 1],
		[Vector2i(b, b), Vector2i(b, b), 27, 1],
	]

# The black cover and the player-detection area are shared scenes, so they're fitted to
# this room's size here.
func _fit_cover_and_detection() -> void:
	var cover: ColorRect = $Void/ColorRect
	var rect := bounds
	cover.position = rect.position - Vector2(1, 0) # A pixel past the left wall, as before
	cover.size = rect.size + Vector2(1, 0)
	var detection: CollisionShape2D = $RoomDetection/CollisionShape2D
	var shape := RectangleShape2D.new()
	shape.size = floor_rect.size - Vector2.ONE * DETECTION_INSET * 2
	detection.shape = shape
	detection.position = floor_rect.get_center()

# --- Floor dressing ---

func _is_floor(cell: Vector2i) -> bool:
	var source := tiles.get_cell_source_id(0, cell)
	return source == FLOOR || source == FLOOR_ALT

func _is_pit(cell: Vector2i) -> bool:
	return pitfalls.get_cell_source_id(0, cell) != -1

# Redraws every stalagmite with the piece that joins it to its stalagmite neighbours, so a
# patch reads as one rock whatever pieces the room scene was painted with.
func _join_stalagmites() -> void:
	var stalagmites: TileMap = get_node_or_null("Stalagmites")
	if stalagmites == null:
		return
	var cells := stalagmites.get_used_cells(0)
	var sources := {} # Cell -> source to draw, worked out before any cell changes
	for cell in cells:
		var mask := 0
		for i in RoomDesign.NEIGHBOURS.size():
			if stalagmites.get_cell_source_id(0, cell + RoomDesign.NEIGHBOURS[i]) != -1:
				mask |= 1 << i
		sources[cell] = STALAGMITE_SOURCES[mask]
	for cell: Vector2i in sources:
		stalagmites.set_cell(0, cell, sources[cell], Vector2i.ZERO)

# The same for inner walls, whose pieces join diagonal neighbours too (InnerWalls).
func _join_inner_walls() -> void:
	var walls: TileMap = get_node_or_null("InnerWalls")
	if walls == null:
		return
	var is_wall := func(c: Vector2i) -> bool: return walls.get_cell_source_id(0, c) != -1
	var pieces := {} # Cell -> atlas cell to draw, worked out before any cell changes
	for cell in walls.get_used_cells(0):
		pieces[cell] = InnerWalls.atlas_cell(cell, is_wall)
	for cell: Vector2i in pieces:
		walls.set_cell(0, cell, 0, pieces[cell])

func _add_decorations(rng: RandomNumberGenerator) -> void:
	var decorations: TileMap = get_node_or_null("Decorations")
	if decorations == null:
		return
	var stalagmites: TileMap = get_node_or_null("Stalagmites")
	var walls: TileMap = get_node_or_null("InnerWalls")
	var special := _special_tiles()
	for x in range(FLOOR_FIRST, floor_last):
		for y in range(FLOOR_FIRST, floor_last):
			var cell := Vector2i(x, y)
			if tiles.get_cell_source_id(0, cell) != FLOOR || _is_pit(cell):
				continue
			if stalagmites != null && stalagmites.get_cell_source_id(0, cell) != -1:
				continue
			if walls != null && walls.get_cell_source_id(0, cell) != -1:
				continue
			if special != null && special.painted(cell) != -1: # Would hide the tile
				continue
			# 8 in 67 floor tiles get a decoration: 0 is the rarest, 1 the most common.
			var roll := rng.randi_range(0, 66)
			if roll == 59:
				decorations.set_cell(0, cell, 0, Vector2i.ZERO)
			elif roll >= 60 && roll < 64:
				decorations.set_cell(0, cell, 1, Vector2i.ZERO)
			elif roll >= 64 && roll < 66:
				decorations.set_cell(0, cell, 2, Vector2i.ZERO)
			elif roll == 66:
				decorations.set_cell(0, cell, 3, Vector2i.ZERO)

func _add_floor_variants(rng: RandomNumberGenerator) -> void:
	for area: Array in _floor_variant_areas():
		var first: Vector2i = area[0]
		var last: Vector2i = area[1]
		var first_source: int = area[2]
		var variants: int = area[3]
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				var cell := Vector2i(x, y)
				if _is_floor(cell):
					tiles.set_cell(0, cell, first_source + rng.randi_range(0, variants - 1), Vector2i.ZERO)

func _add_pitfall_edges() -> void:
	var top_layer: TileMap = get_node_or_null("PitfallTransitions")
	if top_layer == null:
		return
	var layers := {}
	for key: String in PITFALL_EDGES:
		var layer: TileMap = PITFALL_EDGES[key].instantiate()
		layer.z_index = -1
		layers[key] = layer

	for x in range(FLOOR_FIRST, floor_last + 1):
		for y in range(FLOOR_FIRST, floor_last + 1):
			var cell := Vector2i(x, y)
			if !_is_pit(cell):
				continue
			var open_top := !_is_pit(cell + Vector2i.UP)
			var open_right := !_is_pit(cell + Vector2i.RIGHT)
			var open_bottom := !_is_pit(cell + Vector2i.DOWN)
			var open_left := !_is_pit(cell + Vector2i.LEFT)
			if open_top:
				top_layer.set_cell(0, cell, 0, Vector2i.ZERO)
				top_layer.z_index = -1
			var edges := {"R": open_right, "B": open_bottom, "L": open_left,
				"TR": open_top && open_right, "BR": open_bottom && open_right,
				"BL": open_bottom && open_left, "TL": open_top && open_left}
			for key: String in edges:
				if edges[key]:
					layers[key].set_cell(0, cell, 0, Vector2i.ZERO)

	for key: String in layers:
		var layer: TileMap = layers[key]
		if layer.get_used_cells(0).is_empty():
			layer.free()
		else:
			add_child(layer)

# Swaps every pit cell for a tile whose collision stops short of the sides that have a
# ledge, by the PIT_INSET amounts. Pit tiles all look the same (plain black), so only the
# collision changes.
func _trim_pitfall_collision() -> void:
	if get_node_or_null("Pitfalls") == null:
		return
	var masks := {}
	for cell: Vector2i in pitfalls.get_used_cells(0):
		var mask := 0
		if _has_ledge(cell + Vector2i.UP): mask |= 1
		if _has_ledge(cell + Vector2i.RIGHT): mask |= 2
		if _has_ledge(cell + Vector2i.DOWN): mask |= 4
		if _has_ledge(cell + Vector2i.LEFT): mask |= 8
		masks[cell] = mask
	for cell: Vector2i in masks:
		pitfalls.set_cell(0, cell, 0, Vector2i.ZERO, _trimmed_pit_tile(masks[cell]))

# True if a pit has a ledge to stand on along its side facing `neighbour`: that's floor or an
# open doorway, not more pit or anything solid (a wall, inner wall, stalagmite or metal bars).
func _has_ledge(neighbour: Vector2i) -> bool:
	if !_on_floor(neighbour):
		var door: Variant = door_cells.find_key(neighbour)
		return door != null && doors[door]
	if _is_pit(neighbour) || _is_wall_or_rock(neighbour):
		return false
	var special := _special_tiles()
	return special == null || !SpecialTiles.is_bars(special.painted(neighbour))

# An inner wall or a stalagmite stands on `cell`.
func _is_wall_or_rock(cell: Vector2i) -> bool:
	for layer_name: String in ["InnerWalls", "Stalagmites"]:
		var layer: TileMap = get_node_or_null(layer_name)
		if layer != null && layer.get_cell_source_id(0, cell) != -1:
			return true
	return false

# The alternative of pit source 0 trimmed for `mask` (the sides with a ledge: 1 top,
# 2 right, 4 bottom, 8 left). Rooms share the pit TileSet, so each one is made once and
# remembered on it.
func _trimmed_pit_tile(mask: int) -> int:
	var tile_set := pitfalls.tile_set
	var made: Dictionary = tile_set.get_meta("trimmed_pits", {})
	if made.has(mask):
		return made[mask]
	var source: TileSetAtlasSource = tile_set.get_source(0)
	var alt := source.create_alternative_tile(Vector2i.ZERO)
	var data := source.get_tile_data(Vector2i.ZERO, alt)
	var half := tile_set.tile_size.x / 2.0
	var top := -half + (PIT_INSET_TOP if mask & 1 else 0.0)
	var right := half - (PIT_INSET_SIDE if mask & 2 else 0.0)
	var bottom := half - (PIT_INSET_BOTTOM if mask & 4 else 0.0)
	var left := -half + (PIT_INSET_SIDE if mask & 8 else 0.0)
	data.set_collision_polygons_count(0, 1)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)]))
	made[mask] = alt
	tile_set.set_meta("trimmed_pits", made)
	return alt

func _add_pitfall_spikes(rng: RandomNumberGenerator) -> void:
	if get_node_or_null("Pitfalls") == null:
		return
	var spikes: TileMap = PitfallSpikes.instantiate()
	for x in range(FLOOR_FIRST, floor_last):
		for y in range(FLOOR_FIRST, floor_last):
			var cell := Vector2i(x, y)
			if _is_pit(cell) && rng.randi_range(0, 3) == 0:
				spikes.set_cell(0, cell, 0, Vector2i.ZERO)
	add_child(spikes)

# Detector tiles in each doorway that start the walk into the next room. close_door()
# removes the ones in doorways that get closed. Each spans the doorway's whole width, so
# feet that come in along one edge of the opening (walking in at an angle) still set it
# off instead of leaving the player standing in the doorway; the side doors use a copy
# turned on its side.
const DETECTOR_ACROSS_X := 0 # Tile alternative for the top and bottom doors
const DETECTOR_ACROSS_Y := 8 # For the side doors

func _add_transition_detectors() -> void:
	_detectors = TransitionDetector.instantiate()
	var cells := door_cells
	for door: Door in cells:
		var side := door == Door.LEFT || door == Door.RIGHT
		_detectors.set_cell(0, cells[door], 0, Vector2i.ZERO,
			DETECTOR_ACROSS_Y if side else DETECTOR_ACROSS_X)
	add_child(_detectors)

# Fills every doorway with a block on the top-tiles layer, which enemies (and enemy
# projectiles) collide with but the player doesn't. Without it, an enemy that outlives the
# doors' locks (a knight in a switch room) can walk into a doorway and under its arch.
func _add_door_blockers() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tiles.tile_set.tile_size)
	var cells := door_cells
	for door: Door in cells:
		var collision := CollisionShape2D.new()
		collision.shape = shape
		var blocker := StaticBody2D.new()
		blocker.name = "DoorBlocker%d" % door
		blocker.collision_layer = 0
		blocker.set_collision_layer_value(Constants.Layer.TOP_TILES, true)
		blocker.collision_mask = 0
		blocker.position = tiles.map_to_local(cells[door])
		blocker.add_child(collision)
		add_child(blocker)

# Moves the top wall (Top's rows above the floor) onto layers below everything standing on
# the floor. Top draws over characters so they pass behind the side and bottom walls, but
# the top wall is always behind them; on Top it cut off the heads of tall enemies standing
# against it. The top door's column gets a layer of its own, which set_arch_in_front()
# raises while the player walks through the door, so they still pass under the arch.
func _split_top_wall() -> void:
	_top_back = _new_top_layer("TopBack")
	_top_arch = _new_top_layer("TopArch")
	var arch_x := door_line
	for cell: Vector2i in top.get_used_cells(0):
		if cell.y < FLOOR_FIRST:
			var layer := _top_arch if cell.x == arch_x else _top_back
			layer.set_cell(0, cell, top.get_cell_source_id(0, cell),
				top.get_cell_atlas_coords(0, cell), top.get_cell_alternative_tile(0, cell))
			top.erase_cell(0, cell)

func _new_top_layer(layer_name: String) -> TileMap:
	var layer := TileMap.new()
	layer.name = layer_name
	layer.tile_set = top.tile_set
	layer.z_index = TOP_BACK_Z
	add_child(layer)
	return layer

# Draws the top door's arch over the player (while they walk through it) or back behind
# everything on the floor.
func set_arch_in_front(in_front: bool) -> void:
	_top_arch.z_index = top.z_index if in_front else TOP_BACK_Z

# --- Doors ---

# Redraws the door tiles from the room's state. Safe to call any number of times.
func _refresh_doors() -> void:
	# The room was cleared but isn't now: a necromancer raised an enemy that has to die to
	# clear it (one marked, in a room cleared by marked enemies, where the necromancer needn't
	# be). The doors lock again until it's dead.
	if locked && _was_cleared && !is_cleared():
		_draw_locks()
		Juice.shake(Juice.SHAKE_LIGHT)
	_draw_closed_doors()
	if room_id == Constants.END_ROOM && Game.keys >= keys_to_finish():
		tiles.set_cell(0, door_cells[Door.TOP], 1, Vector2i.ZERO)
		if _key_gate != null:
			_key_gate.queue_free()
			_key_gate = null
	if is_cleared():
		_draw_unlocked_doors()
		if locked && !_was_cleared && _any_door_locks():
			_celebrate_unlock()
	_was_cleared = is_cleared()

# The payoff for clearing a locked room: a heavy unlock sound, a thud and dust at each door
# that was locked.
func _celebrate_unlock() -> void:
	var sound := AudioStreamPlayer.new()
	sound.bus = &"SFX"
	sound.stream = LaserUnlockSound if _floor2_doors else UnlockSound
	if _floor2_doors:
		sound.volume_db = LASER_UNLOCK_VOLUME_DB
	add_child(sound)
	# The floor-1 door is pitched down for weight; the laser plays as recorded.
	Juice.play(sound, 0.03, 1.0 if _floor2_doors else 0.8)
	sound.finished.connect(sound.queue_free)
	Juice.shake(Juice.SHAKE_MEDIUM)
	var cells := door_cells
	for door: Door in cells:
		if _locks_shut(door):
			var at := tiles.to_global(tiles.map_to_local(cells[door]))
			Juice.burst(self, at, Color(0.75, 0.7, 0.6), 12, 50.0, Vector2.ZERO, 2.5, 0.6)

func _draw_closed_doors() -> void:
	# A floor-2 lock would show over the walls drawn for a closed door.
	var locks: TileMap = get_node_or_null("Locks")
	if _floor2_doors && locks != null:
		var lock_cells := floor2_lock_cells
		for door: Door in lock_cells:
			if !doors[door]:
				for cell: Vector2i in lock_cells[door]:
					locks.erase_cell(0, cell)
	var cells := door_cells
	# The end room's top door is the key gate, opened by the keys instead.
	if !doors[Door.TOP] && room_id != Constants.END_ROOM:
		tiles.set_cell(0, cells[Door.TOP], 6, Vector2i.ZERO)
		_top_arch.set_cell(0, cells[Door.TOP], 3, Vector2i.ZERO)
		_top_arch.set_cell(0, cells[Door.TOP] + Vector2i.UP, 1, Vector2i.ZERO)
	if !doors[Door.RIGHT]:
		for cell in _side_door_cells(far_wall):
			top.set_cell(0, cell, 12, Vector2i.ZERO)
			tiles.set_cell(0, cell, 10, Vector2i.ZERO)
	if !doors[Door.BOTTOM]:
		tiles.set_cell(0, cells[Door.BOTTOM], 5, Vector2i.ZERO)
		top.set_cell(0, cells[Door.BOTTOM], 3, Vector2i.ZERO)
	if !doors[Door.LEFT]:
		for cell in _side_door_cells(LEFT_WALL):
			top.set_cell(0, cell, 4, Vector2i.ZERO)
			tiles.set_cell(0, cell, 7, Vector2i.ZERO)

# Floor 2's open side doors show the dark beyond the doorway through the frame, where
# floor 1 has wall above the passage. The upper two cells keep their collision (FLOOR_ALT
# is see-through but solid) and the wall overlay comes off. Closing a door redraws the wall.
func _open_side_doorways() -> void:
	var top_walls: TileMap = get_node_or_null("TopWalls")
	var sides: Array[Door] = [Door.RIGHT, Door.LEFT]
	# The boss door is a sprite drawn over the wall (start room left, boss room right).
	if has_node("BossDoor"):
		sides.erase(Door.LEFT)
	if has_node("BossDoorBody"):
		sides.erase(Door.RIGHT)
	for door in sides:
		var side_cells := _side_door_cells(far_wall if door == Door.RIGHT else LEFT_WALL)
		for i in range(side_cells.size()):
			var cell := side_cells[i]
			tiles.set_cell(0, cell, BLACK if i == side_cells.size() - 1 else FLOOR_ALT, Vector2i.ZERO)
			if top_walls != null:
				top_walls.erase_cell(0, cell)

# Lock tiles differ by what clears the room: switches or enemies. Closed doors are
# redrawn over them straight after, except on the Locks layer. Doors the player has come in
# by are left open.
func _draw_locks() -> void:
	var switches := completion_criteria == "switches" || _held_shut
	if !switches && !(completion_criteria in ["enemies", "marked"]):
		return
	var locks: TileMap = $Locks
	if _floor2_doors:
		# Only open doors get a lock, since the walls of a closed one don't cover it.
		var source: int = FLOOR2_LOCK_FIRST_SOURCE["switches" if switches else "enemies"]
		var lock_cells := floor2_lock_cells
		for door: Door in lock_cells:
			for cell: Vector2i in lock_cells[door]:
				if _locks_shut(door):
					locks.set_cell(0, cell, source, Vector2i.ZERO)
				source += 1
		return
	var cells := door_cells
	if !entered_doors[Door.TOP]:
		tiles.set_cell(0, cells[Door.TOP], 21 if switches else 20, Vector2i.ZERO)
	if !entered_doors[Door.LEFT]:
		locks.set_cell(0, cells[Door.LEFT], 1 if switches else 0, Vector2i.ZERO)
		locks.set_cell(0, cells[Door.LEFT] + Vector2i.UP, 5 if switches else 4, Vector2i.ZERO)
	if !entered_doors[Door.BOTTOM]:
		tiles.set_cell(0, cells[Door.BOTTOM], 18, Vector2i.ZERO)
	if !entered_doors[Door.RIGHT]:
		locks.set_cell(0, cells[Door.RIGHT], 2 if switches else 3, Vector2i.ZERO)
		locks.set_cell(0, cells[Door.RIGHT] + Vector2i.UP, 6 if switches else 7, Vector2i.ZERO)

func _draw_unlocked_doors() -> void:
	for door: Door in door_cells:
		if doors[door]:
			_draw_unlocked_door(door)

func _draw_unlocked_door(door: Door) -> void:
	var locks: TileMap = get_node_or_null("Locks")
	if _floor2_doors:
		if locks != null:
			for cell: Vector2i in floor2_lock_cells[door]:
				locks.erase_cell(0, cell)
		return
	var cell: Vector2i = door_cells[door]
	match door:
		Door.TOP: tiles.set_cell(0, cell, 1, Vector2i.ZERO)
		Door.BOTTOM: tiles.set_cell(0, cell, 16, Vector2i.ZERO)
		_:
			locks.set_cell(0, cell, 8, Vector2i.ZERO)
			locks.set_cell(0, cell + Vector2i.UP, 8, Vector2i.ZERO)

# --- Signals ---

# How far the room has come out of black since the player walked in: 0 at black, 1 once
# it's fully in view (and whenever it isn't fading in).
func fade_in_progress() -> float:
	if !fade.is_playing() || fade.current_animation != "FadeIn":
		return 1.0
	return fade.current_animation_position / fade.current_animation_length

func _on_room_entered(id: int) -> void:
	if id != room_id && !faded_out:
		fade.play("FadeOut")
		faded_out = true
	elif id == room_id && faded_out:
		fade.play("FadeIn")
		faded_out = false
		_mend_cracked_floor() # In case they turned back before the fade out ended
	if id == room_id:
		_kill_streak = 0
		visited = true

	# Lock the doors the first time the player comes in, and each time they come back to a
	# room they left uncleared, whose locks were lifted behind them (_on_fade_finished).
	if id == room_id && (!locked || !is_cleared()) && get_node_or_null("Locks") != null:
		locked = true
		_draw_locks()
	_refresh_doors()

# Once the room has faded to black behind a player who left, any enemy still alive goes
# back to where it started, unseen, and cracked floor mends. (A player who turns back before
# the fade ends cuts it short, and finds the enemies where they left them.)
func _on_fade_finished(anim_name: StringName) -> void:
	if anim_name != "FadeOut":
		return
	# Locks are solid from outside too, so they lift while the player is away: they can come
	# back in by any side.
	if has_locked_doors():
		_draw_unlocked_doors()
	_mend_cracked_floor()
	for child in get_children():
		var enemy := child as Enemy
		if enemy != null && !enemy.is_queued_for_deletion():
			enemy.reset_to_spawn()

func _mend_cracked_floor() -> void:
	var special := _special_tiles()
	if special != null:
		special.mend_cracked_floor()

func _on_keys_changed(_keys: int) -> void:
	_refresh_doors()

# Death sounds live on the room because the enemy is freed as it dies. Keyed by the
# enemy's scene file name; wizards have none. Each kill within Tuning.kill_combo_window of
# the last pitches the sound up, like a combo; a slower kill starts again at normal pitch.
func _on_enemy_died(enemy: Enemy) -> void:
	if !enemy.counts_towards_clearing(): # A server: its own sound, no kill combo
		return
	enemy_count -= 1
	if completion_criteria == "marked" && enemy.must_kill:
		marked_left -= 1
	_remember_fallen(enemy)
	var now := Time.get_ticks_msec() # Real time, so hit-stop doesn't stretch the window
	if now - _last_kill_at > Tuning.kill_combo_window * 1000:
		_kill_streak = 0
	_last_kill_at = now
	var pitch := 1.0 + KILL_PITCH_STEP * mini(_kill_streak, KILL_PITCH_MAX_STEPS)
	_kill_streak += 1
	match enemy.scene_file_path.get_file().get_basename():
		# The rest of the goblin family share its death sound, at their own voice_pitch.
		"Goblin", "Troll", "Orc", "Hobgoblin", "Pilot": Juice.play(goblin_death, 0.04, pitch * enemy.voice_pitch)
		"Knight", "DualKnight": Juice.play(knight_death, 0.04, pitch)
	_refresh_doors()

# --- The fallen (see Necromancer) ---

# What a room sets on the enemies it places, carried over to one raised again.
# Never raised: necromancers (by each other or anyone) and the boss.
const NECROMANCER_SCENE := "res://src/enemies/Necromancer.tscn"
const BOSS_SCENE := "res://src/enemies/Boss.tscn"
# A marked enemy raised again is marked again: it has to die a second time.
const RAISED_KEEPS: Array[String] = ["starting_direction", "detection_radius", "roam_mode", "roam_path", "roam_area",
	"must_kill"]

func _remember_fallen(enemy: Enemy) -> void:
	if enemy.scene_file_path in ["", NECROMANCER_SCENE, BOSS_SCENE]:
		return
	var kept := {}
	for property in RAISED_KEEPS:
		if property in enemy:
			kept[property] = enemy.get(property)
	fallen.append({scene = enemy.scene_file_path, position = enemy.position, kept = kept})

# Brings fallen[index] back to life where it fell, or on the nearest open floor cell if
# that spot is a pit, rock or wall (it was knocked over a pit edge, say). It knows the
# player is there and joins the fight at once, and counts towards clearing the room
# again, but drops no coins or arrows. Returns it, or null if there was nowhere to put it.
func raise_fallen(index: int) -> Enemy:
	var record: Dictionary = fallen[index]
	var enemy: Enemy = (load(record.scene) as PackedScene).instantiate()
	for property: String in record.kept:
		enemy.set(property, record.kept[property])
	enemy.raised = true # Drops no loot when it dies again
	var feet := Enemy.FEET_OFFSET
	var spot: Variant = nav().nearest_open(record.position + feet)
	if spot == null:
		return null
	fallen.remove_at(index)
	enemy.position = (spot as Vector2) - feet
	add_enemy(enemy)
	if "noticed" in enemy:
		enemy.noticed = true
	_refresh_doors()
	return enemy

func _on_next_floor_area_entered(_area: Area2D) -> void:
	if Overworld.tutorial:
		Game.overworld.finish_tutorial()
		return
	Game.finish_floor()
	SaveData.floor_number = Game.overworld.floor_number + 1
	SaveData.save()
	Game.overworld.reset_world()

func _on_boss_door_animation_finished() -> void:
	if $BossDoor.animation == "opening":
		player.start_transition()

# Adds an enemy that joins after the room was built (raised from the fallen, a pilot that
# came with its mount): it counts towards clearing the room like the ones it started with,
# and wears a skull if it has to die to clear it.
func add_enemy(enemy: Enemy) -> void:
	add_child(enemy, true)
	enemy_count += 1
	if is_node_ready(): # Otherwise _ready connects and marks it with the rest
		enemy.died.connect(_on_enemy_died)
		_mark_if_needed(enemy)
