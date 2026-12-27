extends SceneTree

# Turns room creator exports (RoomDesign.to_text files) into the room scenes the game picks
# from, in WorldGenerator.ROOMS_DIR, each named after its design and marked with its difficulty:
#
#   godot --headless --path . -s res://tools/build_rooms.gd -- <designs folder> <difficulties file>
#   godot --headless --path . --import
#
# The difficulties file has a line for each room to build: its design's name (without .txt),
# a space, and its difficulty, 1 to 5. A room scene that's already there is replaced. Nothing
# is written if any design can't be used. RoomBuilder does the work.

const BUILDER := "res://tools/room_builder.gd"

func _initialize() -> void:
	_run.call_deferred()

# Loaded here, not named in this script: rooms' scripts only compile once the autoloads exist.
func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Usage: -- <designs folder> <difficulties file>")
		quit(2)
		return
	var builder: RefCounted = (load(BUILDER) as GDScript).new()
	quit(0 if builder.call("build", args[0], args[1]) else 1)
