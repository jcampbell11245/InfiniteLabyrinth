extends RefCounted

# Builds room scenes from room creator exports for tools/build_rooms.gd, which says how to
# use it. Kept apart from it because these types need the autoloads, which aren't there yet
# when a script run with -s is compiled.

# Builds every room listed in `difficulties_path` from its design in `folder`. False, with
# the reasons printed and nothing written, if any can't be.
func build(folder: String, difficulties_path: String) -> bool:
	var problems: PackedStringArray = []
	var rooms := {} # Name -> its PackedScene
	for line in FileAccess.get_file_as_string(difficulties_path).split("\n", false):
		var words := line.strip_edges().split(" ", false)
		var difficulty := words[1].to_int() if words.size() == 2 else 0
		if difficulty < 1 || difficulty > Room.MAX_DIFFICULTY:
			problems.append("Bad difficulty line: %s" % line)
			continue
		var design := RoomDesign.new()
		var problem := design.read_text(FileAccess.get_file_as_string(folder.path_join(words[0] + ".txt")))
		if problem != "":
			problems.append("%s: %s" % [words[0], problem])
			continue
		if design.clear_by != "none" && design.clear_problem() != "":
			print("Note: %s: %s" % [words[0], design.clear_problem()])
		rooms[words[0]] = _pack(design, words[0], difficulty)
	if rooms.is_empty():
		problems.append("No rooms to build")
	for problem in problems:
		printerr(problem)
	if !problems.is_empty():
		return false
	for room_name: String in rooms:
		var error := ResourceSaver.save(rooms[room_name], WorldGenerator.ROOMS_DIR + room_name + ".tscn")
		if error != OK:
			printerr("Couldn't save %s: %s" % [room_name, error_string(error)])
			return false
	print("Built %d rooms" % rooms.size())
	return true

func _pack(design: RoomDesign, room_name: String, difficulty: int) -> PackedScene:
	var room := design.build_room(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_relink_special_tiles(room)
	room.name = room_name
	room.scene_file_path = "" # Its own scene, not an instance of the blank room
	room.difficulty = difficulty
	_own(room, room)
	var packed := PackedScene.new()
	packed.pack(room)
	room.free()
	return packed

# SpecialTiles.of makes the layer without remembering its scene; swaps in one that does.
func _relink_special_tiles(room: Room) -> void:
	var old := room.get_node_or_null(SpecialTiles.NODE_NAME) as SpecialTiles
	if old == null:
		return
	var layer: SpecialTiles = (load(SpecialTiles.SCENE) as PackedScene) \
		.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	for cell in old.get_used_cells(0):
		layer.set_cell(0, cell, old.get_cell_source_id(0, cell), old.get_cell_atlas_coords(0, cell))
	var index := old.get_index()
	room.remove_child(old)
	old.free()
	layer.name = SpecialTiles.NODE_NAME
	room.add_child(layer)
	room.move_child(layer, index)

# Only nodes owned by the root are saved. What's inside an instanced scene (an enemy's own
# nodes) belongs to that scene, so it isn't gone into.
func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own(child, root)
