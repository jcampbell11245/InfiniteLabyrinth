extends "res://tools/tests/test_case.gd"

# The room creator's Import reads back what its Export writes (RoomDesign.read_text and
# to_text), so a room can be reopened and changed. Older exports, missing later sections,
# load with defaults; broken files say what's wrong instead of loading.

func test_export_reads_back_the_same() -> void:
	var design := RoomDesign.new()
	design.set_cell(Vector2i(0, 0), RoomDesign.Cell.PIT) # A grid row starting with "#"
	design.set_cell(Vector2i(1, 0), RoomDesign.Cell.INNER_WALL)
	design.set_cell(Vector2i(2, 2), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(10, 10), RoomDesign.Cell.TELEPORT_1)
	design.set_cell(Vector2i(4, 9), RoomDesign.Cell.SPIKES)
	design.set_object(Vector2i(3, 3), "goblin")
	design.set_radius(Vector2i(3, 3), 90.0)
	design.set_facing(Vector2i(3, 3), MeleeEnemy.AUTO_FACING)
	design.set_roam_mode(Vector2i(3, 3), "path")
	design.add_path_point(Vector2i(3, 3), Vector2i(6, 3))
	design.add_path_point(Vector2i(3, 3), Vector2i(6, 6))
	design.set_object(Vector2i(8, 8), "knight")
	design.set_roam_mode(Vector2i(8, 8), "area")
	design.set_facing(Vector2i(8, 8), Direction.UP)
	design.set_object(Vector2i(5, 1), "orc")
	design.set_pilot(Vector2i(5, 1), true)
	design.set_object(Vector2i(11, 2), "server")
	design.set_server_buff(Vector2i(11, 2), ServerBuff.RANDOM_SWAP)
	design.set_server_pool(Vector2i(11, 2), "defense", false)
	design.set_radius(Vector2i(11, 2), 150.0)
	design.set_object(Vector2i(1, 11), "server")
	design.set_server_buff(Vector2i(1, 11), "speed")
	design.set_server_whole_room(Vector2i(1, 11), true)
	design.set_object(Vector2i(12, 12), "switch")
	design.set_cell(Vector2i(7, 4), RoomDesign.Cell.PASTE) # An enemy standing on a tile
	design.set_object(Vector2i(7, 4), "wizard")
	design.set_object(Vector2i(9, 5), "goblin")
	design.set_cell(Vector2i(9, 5), RoomDesign.Cell.SLICK)
	design.set_cell(Vector2i(0, 6), RoomDesign.Cell.PIT) # A wyvern over a pit, on a row starting "#"
	design.set_object(Vector2i(0, 6), "wyvern")
	design.clear_by = "switches"
	design.floors = 0
	design.set_floor(2, true)
	design.set_floor(5, true)
	design.brightness = 0.75

	var imported := RoomDesign.new()
	expect_equal(imported.read_text(design.to_text()), "", "the export reads without a problem")
	expect_equal(imported.snapshot(), design.snapshot(), "the imported design matches the exported one")
	expect_equal(imported.to_text(), design.to_text(), "and exports the same text again")

# Enemies can stand on slick, slow, speed and paste tiles; other tiles, and any tile under a
# switch, still knock the object off or get cleared to floor.
func test_enemies_stand_on_movement_tiles() -> void:
	var design := RoomDesign.new()
	var cell := Vector2i(4, 4)
	for tile: RoomDesign.Cell in RoomDesign.ENEMY_GROUND:
		var where := cell
		if RoomDesign.LAUNCHER_WAYS.has(tile): # Against the wall it shoots out of
			var way: Vector2i = RoomDesign.LAUNCHER_WAYS[tile]
			# Shooting right (+1) means the left wall (0); left (-1), the right wall (the last
			# column); neither, a cell clear of the doors (2). The same for rows.
			var line := [2, 0, RoomDesign.SIZE - 1]
			where = Vector2i(line[way.x], line[way.y])
		design.set_cell(where, tile)
		design.set_object(where, "knight")
		expect_equal(design.get_cell(where), tile, "a knight placed on the tile keeps it")
		design.set_cell(where, RoomDesign.Cell.SLOW)
		expect_equal(design.objects.get(where, ""), "knight", "painting a tile under it keeps the knight")
		design.erase(where)
		expect(!design.objects.has(where), "erasing takes the knight off first")
		expect_equal(design.get_cell(where), RoomDesign.Cell.SLOW, "and leaves the tile")
	design.set_object(cell, "goblin")
	design.set_cell(cell, RoomDesign.Cell.SPIKES)
	expect(!design.objects.has(cell), "spikes still knock an enemy off")
	design.set_object(cell, "goblin")
	expect_equal(design.get_cell(cell), RoomDesign.Cell.FLOOR, "and an enemy put on spikes clears them")
	design.set_cell(cell, RoomDesign.Cell.SLICK)
	design.set_object(cell, "switch")
	expect_equal(design.get_cell(cell), RoomDesign.Cell.FLOOR, "a switch still needs plain floor")
	design.set_cell(cell, RoomDesign.Cell.FAST)
	expect(!design.objects.has(cell), "and a speed tile knocks it off")

# Wyrms and wyverns fly, so they can hover over a pit; walking enemies can't.
func test_flying_enemies_hover_over_pits() -> void:
	var design := RoomDesign.new()
	var cell := Vector2i(6, 6)
	for kind: String in RoomDesign.FLYING_KINDS:
		design.set_cell(cell, RoomDesign.Cell.PIT)
		design.set_object(cell, kind)
		expect_equal(design.get_cell(cell), RoomDesign.Cell.PIT, "a %s placed on a pit keeps it" % kind)
		design.set_cell(cell, RoomDesign.Cell.PIT)
		expect_equal(design.objects.get(cell, ""), kind, "painting a pit under a %s keeps it" % kind)
		design.erase(cell)
	design.set_object(cell, "goblin")
	expect_equal(design.get_cell(cell), RoomDesign.Cell.FLOOR, "a goblin put on a pit fills it in")
	design.set_cell(cell, RoomDesign.Cell.PIT)
	expect(!design.objects.has(cell), "and a pit painted under a goblin knocks it off")

# Tiles and traps don't touch flyers, so wyrms and wyverns can be placed on any special tile,
# and the tile survives an export and import.
func test_flying_enemies_hover_over_special_tiles() -> void:
	var design := RoomDesign.new()
	var tiles: Array = RoomDesign.SPECIAL_FRAMES.keys()
	var kinds := RoomDesign.FLYING_KINDS.size()
	for i in tiles.size():
		var tile := tiles[i] as RoomDesign.Cell
		if RoomDesign.LAUNCHER_WAYS.has(tile):
			continue # They only go against a wall; test_special_tiles covers flyers over them
		if tile == RoomDesign.Cell.BUMPER:
			continue # Solid, so nothing stands on it (test_bumper)
		if tile == RoomDesign.Cell.BARS:
			continue # Bars stop flyers, so none is put on them (test_bars)
		for row in kinds:
			var kind := RoomDesign.FLYING_KINDS[row]
			# One tile a column; more tiles than columns carry on in the rows below.
			@warning_ignore("integer_division")
			var cell := Vector2i(i % RoomDesign.SIZE, i / RoomDesign.SIZE * kinds + row)
			design.set_cell(cell, tile)
			design.set_object(cell, kind)
			expect_equal(design.get_cell(cell), tile, "a %s placed on tile %d keeps it" % [kind, tile])
			design.set_cell(cell, tile)
			expect_equal(design.objects.get(cell, ""), kind, "painting tile %d under a %s keeps it" % [tile, kind])
	var imported := RoomDesign.new()
	expect_equal(imported.read_text(design.to_text()), "", "the export reads without a problem")
	expect_equal(imported.snapshot(), design.snapshot(), "every flyer keeps its tile through an import")
	var cell := Vector2i(0, RoomDesign.SIZE - 1)
	design.set_cell(cell, RoomDesign.Cell.SPIKES)
	design.set_object(cell, "goblin")
	expect_equal(design.get_cell(cell), RoomDesign.Cell.FLOOR, "a goblin put on spikes still clears them")

func test_old_export_loads_with_defaults() -> void:
	# A version 1 file: no floors, brightness, facing, pilot or servers sections.
	var rows := PackedStringArray()
	for y in RoomDesign.SIZE:
		rows.append("G" + ".".repeat(RoomDesign.SIZE - 1) if y == 0 else ".".repeat(RoomDesign.SIZE))
	var text := "version: 1\nfloor_size: %d\ncompletion: enemies\nenemy_count: 1\ngrid:\n%s\ndetection_radius:\n0,0 100\n" \
		% [RoomDesign.SIZE, "\n".join(rows)]
	var imported := RoomDesign.new()
	expect_equal(imported.read_text(text), "", "the old file reads")
	expect_equal(imported.objects.get(Vector2i(0, 0), ""), "goblin", "its goblin is in place")
	expect_equal(imported.radius_at(Vector2i(0, 0)), 100.0, "with its detection radius")
	expect_equal(imported.clear_by, "enemies", "it clears by beating its enemies")
	expect_equal(imported.floors, Room.ALL_FLOORS, "it appears on every floor")
	expect_equal(imported.brightness, 1.0, "at the usual brightness")

func test_broken_files_are_refused() -> void:
	expect(RoomDesign.new().read_text("hello") != "", "a file with no grid is refused")
	var short := "grid:\n" + ".".repeat(RoomDesign.SIZE) + "\n"
	expect(RoomDesign.new().read_text(short) != "", "a grid that's too short is refused")
	var wrong_size := "floor_size: 9\ngrid:\n" + (".".repeat(RoomDesign.SIZE) + "\n").repeat(RoomDesign.SIZE)
	expect(RoomDesign.new().read_text(wrong_size) != "", "a room of another size is refused")
	var unknown := "grid:\n" + "?" + ".".repeat(RoomDesign.SIZE - 1) + "\n" \
		+ (".".repeat(RoomDesign.SIZE) + "\n").repeat(RoomDesign.SIZE - 1)
	expect(RoomDesign.new().read_text(unknown) != "", "an unknown cell is refused")

func test_the_exported_files_in_the_project_load() -> void:
	var dir := "res://room_designs"
	if !DirAccess.dir_exists_absolute(dir):
		return
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(".txt"):
			var text := FileAccess.get_file_as_string(dir.path_join(file_name))
			expect_equal(RoomDesign.new().read_text(text), "", "%s imports" % file_name)

# Export asks for the room's name and names the file after it (RoomEditor.export_file_name).
func test_exports_are_named_after_the_room() -> void:
	var editor: GDScript = load("res://src/editor/RoomEditor.gd")
	var stamp := "2026-11-29_14-00-00"
	expect_equal(editor.export_file_name("Goblin ambush", stamp), "Goblin ambush.txt", "the name as typed")
	expect_equal(editor.export_file_name("  pits.txt ", stamp), "pits.txt", "trimmed, without a doubled .txt")
	expect_equal(editor.export_file_name("a/b:c?", stamp), "a_b_c_.txt", "characters a file can't hold made safe")
	expect_equal(editor.export_file_name("ends with a dot.", stamp), "ends with a dot.txt", "no trailing dot")
	expect_equal(editor.export_file_name("   ", stamp), "room_%s.txt" % stamp, "no name: dated, as before")
