extends "res://tools/tests/test_case.gd"

# The debug menu's strip about the room the player is in (DebugMenu._room_text): its kind,
# its scene's name and its difficulty, read afresh each time the menu opens.

const ROOM_ID := 7

# Opens the menu with the player in `room_id` and returns what the strip says.
func strip_in(room_id: int) -> String:
	var menu := autoload("DebugMenu")
	autoload("Game").player.current_room = room_id
	menu.open()
	var text: String = menu._room_info.text
	menu.close()
	return text

# Waits a frame, so the lights that attach to the new room do it before the test frees it.
func add_room(path: String) -> void:
	var overworld: Overworld = autoload("Game").overworld
	var old: Room = overworld.rooms_by_id.get(ROOM_ID)
	if old != null:
		old.free()
	overworld._place_room(WorldGenerator.scene(path).instantiate() as Room, ROOM_ID, 0, 1)
	await tree.process_frame

func test_shows_the_kind_name_and_difficulty() -> void:
	await boot_floor()
	await add_room(WorldGenerator.ROOMS_DIR + "Jon33.tscn")
	expect_equal(strip_in(ROOM_ID), "Current room: normal room     Name: Jon33     Difficulty: 4 of 5", "a rated room")
	await add_room(WorldGenerator.KEYROOMS_DIR + "K1.tscn")
	expect_equal(strip_in(ROOM_ID), "Current room: key room     Name: K1     Difficulty: not rated", "a key room")
	expect_equal(strip_in(Constants.START_ROOM),
		"Current room: start room     Name: StartRoom     Difficulty: not rated", "the start room")

func test_play_test_rooms_have_no_name() -> void:
	Overworld.test_design = RoomDesign.new()
	await boot_floor()
	var text := strip_in(Overworld.TEST_ROOM_ID)
	Overworld.test_design = null # So later tests get real floors
	expect(text.contains("room creator play-test") && text.contains("unsaved design"), "says so: " + text)
