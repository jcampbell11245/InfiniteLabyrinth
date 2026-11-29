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
	design.clear_by = "switches"
	design.floors = 0
	design.set_floor(2, true)
	design.set_floor(5, true)
	design.brightness = 0.75

	var imported := RoomDesign.new()
	expect_equal(imported.read_text(design.to_text()), "", "the export reads without a problem")
	expect_equal(imported.snapshot(), design.snapshot(), "the imported design matches the exported one")
	expect_equal(imported.to_text(), design.to_text(), "and exports the same text again")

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
