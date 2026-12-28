class_name RoomNav
extends RefCounted

# Pathfinding for enemies walking a room's floor: a grid of its floor cells with every cell
# that has something solid in it (pits, stalagmites, wall pieces) marked blocked, found by
# asking the physics world rather than reading tiles, so it covers anything a room puts on
# its floor. Built once per room, the first time an enemy needs it (Room.nav()).
#
# Enemies ask next_waypoint() where to head for: straight at the target when nothing is in
# the way, otherwise the furthest point along the A* path round the obstacles that they can
# walk straight to. Points are room-local pixels, measured at the enemy's feet.
#
# Special tiles that hurt or hold (SpecialTiles.avoided_cells) are avoided rather than
# blocked: they don't count as open for walking straight or picking a spot, and paths cost
# Tuning.trap_avoid_weight times as much through them, so enemies go round unless the way
# round is much longer, then cut across. Cracked floor that gives way is blocked while it's a hole.
#
# It also answers what enemies can see and reach, for noticing the player (MeleeEnemy, Wyrm):
# walls and stalagmites block sight but pits and metal bars don't (has_line_of_sight), and
# floor cut off by pits, walls or bars all round is an island of its own that walkers can't
# get off (same_island). Flyers cross pits but not walls or bars, so they have islands of
# their own, cut off only by those.
#
# Metal bars make cages: a group of bar cells, with bars only round its outside (SpecialTiles).
# To everything outside, the bar cells are blocked, so enemies path round a cage. An enemy
# placed inside one paths only within its own cage (_cage_grid), and both kinds of island
# are cut where a bar cell meets one that isn't, so a caged enemy is cut off from the player.

# Physics layers that stop an enemy's feet: general walls and rocks, pitfalls, wall tops.
# Metal bars are read from the tiles instead: their bodies are thin lines along a cage's
# outside, which the probe in each cell's middle wouldn't find.
const SOLID_MASK := (1 << (Constants.Layer.GENERAL - 1)) | (1 << (Constants.Layer.PITFALL - 1)) \
	| (1 << (Constants.Layer.TOP_TILES - 1))
const PROBE_SIZE := Vector2(16, 16) # Pixels; a cell is blocked if this much of its middle hits something
const LINE_STEP := 4.0 # Pixels between the checks along a straight walk
const FEET_HALF_WIDTH := 6.0 # Pixels either side of a walk's line that must be clear too
# Physics layers that block sight: walls, wall tops, stalagmites. Not pits or bars.
const SIGHT_MASK := (1 << (Constants.Layer.GENERAL - 1)) | (1 << (Constants.Layer.TOP_TILES - 1))
const SIGHT_STEP := 6.0 # Pixels between the checks along a line of sight

var _grid := AStarGrid2D.new()
var _region: Rect2i
var _avoided := {} # Cell -> true for special tiles enemies keep off
var _sight_blocked := {} # Cell -> true for blocked cells that also block sight (not pits)
var _bars := {} # Cell -> true for metal bars, which block flyers as well as walkers but not sight
var _cage_grid := AStarGrid2D.new() # Paths inside cages: every cell but the bar cells blocked
var _islands := {} # Open cell -> island number; built when first asked, cleared when a cell opens or closes
var _air_islands := {} # The same for flyers: cells not walled or barred off -> island number

func _init(room: Room) -> void:
	var cell := Room.CELL_SIZE
	_region = Rect2i(Vector2i.ONE * Room.FLOOR_FIRST, Vector2i.ONE * room.floor_size)
	_grid.region = _region
	_grid.cell_size = Vector2.ONE * cell
	_grid.offset = Vector2.ONE * cell / 2.0 # Points at cell centres, in room-local pixels
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()

	var space := room.get_world_2d().direct_space_state
	var probe := RectangleShape2D.new()
	probe.size = PROBE_SIZE
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = probe
	query.collision_mask = SOLID_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for y in range(_region.position.y, _region.end.y):
		for x in range(_region.position.x, _region.end.x):
			var centre := _cell_centre(Vector2i(x, y))
			query.transform = Transform2D(0, room.to_global(centre))
			if !space.intersect_shape(query, 1).is_empty():
				_grid.set_point_solid(Vector2i(x, y))
				query.collision_mask = SIGHT_MASK
				if !space.intersect_shape(query, 1).is_empty():
					_sight_blocked[Vector2i(x, y)] = true
				query.collision_mask = SOLID_MASK
	var special := room.get_node_or_null(SpecialTiles.NODE_NAME) as SpecialTiles
	if special != null:
		for avoided in special.avoided_cells():
			set_avoided(avoided, true)
			if special.is_hole(avoided):
				set_blocked(avoided, true)
		# Read from the tiles too, so they count even before their bodies are in the physics world.
		for barred in special.bar_cells():
			if _region.has_point(barred):
				_bars[barred] = true
				_grid.set_point_solid(barred)
	_build_cage_grid()
	# The avoided cells' path cost follows Tuning.trap_avoid_weight as it changes (the debug
	# menu), rather than keeping the value it had when the grid was built.
	Tuning.changed.connect(_on_tuning_changed)

# The grid an enemy inside a cage paths on: the same cells, with only bar cells open.
func _build_cage_grid() -> void:
	if _bars.is_empty():
		return
	_cage_grid.region = _region
	_cage_grid.cell_size = _grid.cell_size
	_cage_grid.offset = _grid.offset
	_cage_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_cage_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_cage_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_cage_grid.update()
	_cage_grid.fill_solid_region(_region, true)
	for cell: Vector2i in _bars:
		_cage_grid.set_point_solid(cell, false)

# True when walking straight from `a` into the next cell `b` would pass through a cage's
# outside bars: one of them is a bar cell and the other isn't.
func _crosses_bars(a: Vector2i, b: Vector2i) -> bool:
	return _bars.has(a) != _bars.has(b)

func _on_tuning_changed(key: String) -> void:
	if key == "trap_avoid_weight":
		for cell: Vector2i in _avoided:
			_grid.set_point_weight_scale(cell, Tuning.trap_avoid_weight)

# Marks `cell` as one enemies keep off when they can (or not).
func set_avoided(cell: Vector2i, on: bool) -> void:
	if !_region.has_point(cell):
		return
	if on:
		_avoided[cell] = true
	else:
		_avoided.erase(cell)
	_grid.set_point_weight_scale(cell, Tuning.trap_avoid_weight if on else 1.0)

# Marks `cell` as impassable (a hole opening up) or open again.
func set_blocked(cell: Vector2i, on: bool) -> void:
	if _region.has_point(cell):
		_grid.set_point_solid(cell, on)
		_islands.clear()

func is_avoided(point: Vector2) -> bool:
	return _avoided.has(_cell_of(point))

# Where to walk next, from `from` towards `to` (room-local feet positions). From inside a
# cage, only along paths within it.
func next_waypoint(from: Vector2, to: Vector2) -> Vector2:
	if is_clear_line(from, to):
		return to
	var path := PackedVector2Array()
	if _bars.has(_cell_of(from)):
		var goal_cell := _cell_of(to)
		if !_bars.has(goal_cell):
			return from # Somewhere outside its cage: nowhere to go
		path = _cage_grid.get_point_path(_cell_of(from), goal_cell)
	else:
		var start: Variant = _open_near(_cell_of(from))
		var goal: Variant = _open_near(_cell_of(to))
		if start == null || goal == null:
			return to
		path = _grid.get_point_path(start, goal)
	if path.is_empty():
		return to
	# The furthest point along the path it can head straight for, skipping corners.
	for i in range(path.size() - 1, 0, -1):
		if is_clear_line(from, path[i]):
			return path[i]
	return path[mini(1, path.size() - 1)]

# Open floor an enemy can stand on and means to: not blocked, and not an avoided tile.
func is_open(point: Vector2) -> bool:
	var cell := _cell_of(point)
	return _region.has_point(cell) && !_grid.is_point_solid(cell) && !_avoided.has(cell)

# True when feet could walk straight from `from` to `to` without crossing a blocked or
# avoided cell. The cell it starts in doesn't count, so one standing on a trap can walk off.
# From inside a cage, every cell outside it counts as blocked instead.
func is_clear_line(from: Vector2, to: Vector2) -> bool:
	var along := to - from
	var length := along.length()
	var side := Vector2.ZERO if length == 0 else along.orthogonal() / length * FEET_HALF_WIDTH
	var steps := maxi(1, ceili(length / LINE_STEP))
	var start := _cell_of(from)
	var caged := _bars.has(start)
	for i in range(steps + 1):
		var point := from + along * (float(i) / steps)
		for offset in [Vector2.ZERO, side, -side]:
			var cell := _cell_of(point + offset)
			if !_region.has_point(cell) || (!_bars.has(cell) if caged else _grid.is_point_solid(cell)):
				return false
			if cell != start && _avoided.has(cell):
				return false
	return true

# True when nothing that blocks sight (a wall, a stalagmite) lies on the straight line from
# `from` to `to` (room-local pixels). Pits don't block it. The cells at either end don't
# count, so someone brushing a wall can still be seen.
func has_line_of_sight(from: Vector2, to: Vector2) -> bool:
	var along := to - from
	var steps := maxi(1, ceili(along.length() / SIGHT_STEP))
	var start := _cell_of(from)
	var end := _cell_of(to)
	for i in range(1, steps):
		var cell := _cell_of(from + along * (float(i) / steps))
		if cell != start && cell != end && _sight_blocked.has(cell):
			return false
	return true

# True when `point` (room-local) is in a cell that blocks sight: a wall or a stalagmite.
func blocks_sight(point: Vector2) -> bool:
	return _sight_blocked.has(_cell_of(point))

# True when feet at `a` could walk to `b` (room-local pixels): both on the same stretch of
# floor, not cut apart by pits, walls, rocks or bars. A point over a pit edge or a rock counts
# as the open cell nearest it; one with no open floor near it is never on the same island.
func same_island(a: Vector2, b: Vector2) -> bool:
	var cell_a: Variant = _island_cell(a, _blocks_walkers)
	var cell_b: Variant = _island_cell(b, _blocks_walkers)
	if cell_a == null || cell_b == null:
		return false
	if _islands.is_empty():
		_islands = _find_islands(_blocks_walkers)
	return _islands.get(cell_a, -1) == _islands.get(cell_b, -2)

# The same for something flying from `a` to `b`: only walls, rocks and bars cut it off, not
# pits. A point in a wall counts as the nearest cell it could fly in.
func same_air_island(a: Vector2, b: Vector2) -> bool:
	var cell_a: Variant = _island_cell(a, _blocks_flyers)
	var cell_b: Variant = _island_cell(b, _blocks_flyers)
	if cell_a == null || cell_b == null:
		return false
	if _air_islands.is_empty():
		_air_islands = _find_islands(_blocks_flyers)
	return _air_islands.get(cell_a, -1) == _air_islands.get(cell_b, -2)

# The cell `point` counts as on for the islands: a bar cell (inside a cage) as it is, so a
# caged enemy isn't taken for one just outside, otherwise the nearest one `blocked` doesn't block.
func _island_cell(point: Vector2, blocked: Callable) -> Variant:
	var cell := _cell_of(point)
	return cell if _bars.has(cell) else _near(cell, blocked)

# Cells no walker stands in: pits, walls and rocks. Bar cells are open inside their cage;
# its outside bars are where islands are cut (_find_islands).
func _blocks_walkers(cell: Vector2i) -> bool:
	return _grid.is_point_solid(cell) && !_bars.has(cell)

func _blocks_flyers(cell: Vector2i) -> bool:
	return _sight_blocked.has(cell)

# Numbers every cell `blocked` (Vector2i -> bool) doesn't block by the stretch it's on,
# flooding out across the four sides of each (the paths never cut a corner between two
# blocked cells either), but never across a cage's outside bars.
func _find_islands(blocked: Callable) -> Dictionary:
	var islands := {}
	var island := 0
	for y in range(_region.position.y, _region.end.y):
		for x in range(_region.position.x, _region.end.x):
			var seed_cell := Vector2i(x, y)
			if blocked.call(seed_cell) || islands.has(seed_cell):
				continue
			islands[seed_cell] = island
			var stack: Array[Vector2i] = [seed_cell]
			while !stack.is_empty():
				var cell: Vector2i = stack.pop_back()
				for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
					var next := cell + side
					if _region.has_point(next) && !blocked.call(next) && !islands.has(next) \
							&& !_crosses_bars(cell, next):
						islands[next] = island
						stack.append(next)
			island += 1
	return islands

# `point` if it's on open floor, otherwise the centre of the nearest unblocked cell, or
# null if the whole floor is blocked.
func nearest_open(point: Vector2) -> Variant:
	if is_open(point):
		return point
	var cell: Variant = _open_near(_cell_of(point), maxi(_region.size.x, _region.size.y))
	return null if cell == null else _cell_centre(cell)

func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / Room.CELL_SIZE).floor())

func _cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Room.CELL_SIZE

# `cell` if it's open floor, otherwise the nearest open cell (an enemy brushing a pit edge,
# or a target over a rock), or null if there's none close by.
func _open_near(cell: Vector2i, max_radius := 3) -> Variant:
	return _near(cell, _grid.is_point_solid, max_radius)

# `cell` if `blocked` (Vector2i -> bool) doesn't block it, otherwise the nearest cell it
# doesn't, or null if there's none within `max_radius` cells.
func _near(cell: Vector2i, blocked: Callable, max_radius := 3) -> Variant:
	for radius in range(0, max_radius + 1):
		var best: Variant = null
		var best_distance := INF
		for y in range(cell.y - radius, cell.y + radius + 1):
			for x in range(cell.x - radius, cell.x + radius + 1):
				var c := Vector2i(x, y)
				if maxi(absi(x - cell.x), absi(y - cell.y)) != radius:
					continue
				if !_region.has_point(c) || blocked.call(c):
					continue
				var distance := Vector2(c - cell).length()
				if distance < best_distance:
					best = c
					best_distance = distance
		if best != null:
			return best
	return null
