extends "res://tools/tests/test_case.gd"

# WorldGenerator: the floor layout's shape, the start, end and key rooms, and that every
# room scene it can pick loads.

func test_layout_shape() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var layout := WorldGenerator.generate(rng, 1)
	expect_equal(layout.size(), WorldGenerator.LAYOUT_ROWS, "rows")
	for row in layout.size():
		expect_equal(layout[row].size(), WorldGenerator.LAYOUT_COLUMNS, "columns in row %d" % row)
	var middle := WorldGenerator.MIDDLE_ROW
	var last := WorldGenerator.LAYOUT_COLUMNS - 1
	expect_equal(layout[middle][0], WorldGenerator.START_ROOM, "start room on the middle row, left")
	expect_equal(layout[middle][last], WorldGenerator.END_ROOM, "end room on the middle row, right")
	for row in layout.size():
		if row != middle:
			expect_equal(layout[row][0], "", "nothing left of the grid on row %d" % row)
			expect_equal(layout[row][last], "", "nothing right of the grid on row %d" % row)
		for col in range(1, last):
			expect(layout[row][col] != "", "a room at row %d, column %d" % [row, col])

func test_three_key_rooms_in_distinct_rows_and_columns() -> void:
	for seed in [1, 2, 3, 99, 2026]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var layout := WorldGenerator.generate(rng, 1)
		var rows := {}
		var cols := {}
		for row in layout.size():
			for col in layout[row].size():
				if layout[row][col].begins_with(WorldGenerator.KEYROOMS_DIR):
					rows[row] = true
					cols[col] = true
		expect_equal(rows.size(), 3, "seed %d: key rooms in 3 different rows" % seed)
		expect_equal(cols.size(), 3, "seed %d: key rooms in 3 different columns" % seed)

func test_every_room_scene_loads_as_a_room() -> void:
	var paths := WorldGenerator.list_scenes(WorldGenerator.ROOMS_DIR) \
		+ WorldGenerator.list_scenes(WorldGenerator.KEYROOMS_DIR)
	paths.append_array([WorldGenerator.START_ROOM, WorldGenerator.END_ROOM, WorldGenerator.BOSS_ROOM])
	expect(paths.size() > 10, "found the room scenes")
	for path in paths:
		var packed := WorldGenerator.scene(path)
		expect(packed != null, "%s loads" % path)
		if packed == null:
			continue
		var room := packed.instantiate()
		expect(room is Room, "%s's root is a Room" % path)
		room.free()

func test_every_floor_has_rooms() -> void:
	var all := WorldGenerator.list_scenes(WorldGenerator.ROOMS_DIR)
	for floor_number in range(1, 11):
		expect(!WorldGenerator.rooms_for_floor(all, floor_number).is_empty(),
			"some room can appear on floor %d" % floor_number)

func test_floors_take_rooms_near_their_difficulty() -> void:
	# Floor -> the easiest and hardest rooms it takes, with the default spread of 1.
	var ranges := {1: [1, 2], 2: [1, 3], 3: [2, 4], 4: [3, 5], 5: [4, 5], 6: [4, 5], 12: [4, 5]}
	for floor_number: int in ranges:
		for difficulty in range(1, Room.MAX_DIFFICULTY + 1):
			var wanted: bool = difficulty >= ranges[floor_number][0] && difficulty <= ranges[floor_number][1]
			expect_equal(WorldGenerator.suits_floor(difficulty, floor_number), wanted,
				"a %d on floor %d" % [difficulty, floor_number])
		expect(WorldGenerator.suits_floor(0, floor_number), "an unrated room on floor %d" % floor_number)
	autoload("Tuning").room_difficulty_spread = 0
	expect(!WorldGenerator.suits_floor(2, 1), "no spread: only the floor's own difficulty")
	expect(WorldGenerator.suits_floor(1, 1), "which still fits")

func test_every_room_is_rated() -> void:
	for path in WorldGenerator.list_scenes(WorldGenerator.ROOMS_DIR):
		var difficulty := WorldGenerator.difficulty_of(path)
		expect(difficulty >= 1 && difficulty <= Room.MAX_DIFFICULTY, "%s is rated (%d)" % [path, difficulty])

func test_layouts_only_use_rooms_that_suit_the_floor() -> void:
	for floor_number in range(1, 7):
		var rng := RandomNumberGenerator.new()
		rng.seed = floor_number
		var uses := {}
		for row in WorldGenerator.generate(rng, floor_number):
			for path in row:
				if path.begins_with(WorldGenerator.ROOMS_DIR):
					uses[path] = uses.get(path, 0) + 1
					expect(WorldGenerator.suits_floor(WorldGenerator.difficulty_of(path), floor_number),
						"%s on floor %d" % [path, floor_number])
		# A room comes up again only once every other room for the floor has been used.
		var pool := WorldGenerator.rooms_for_floor(
			WorldGenerator.list_scenes(WorldGenerator.ROOMS_DIR), floor_number).size()
		var slots := 27 # 5 rows by 6 columns, less the three key rooms
		expect_equal(uses.size(), mini(pool, slots), "different rooms on floor %d" % floor_number)
