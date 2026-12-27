extends "res://tools/tests/test_case.gd"

# The door the player comes into a locked room by stays unlocked for good (Room.enter_by),
# and each other side they come in by unlocks that door too. The locks lift while they're
# away, so they can. A locked room is built with plain rooms to its left and below it, and
# the player walks between them through the doorways.

const PLAIN_ID := 7
const LOCKED_ID := 8
const BELOW_ID := 9
const WALK_TIMEOUT := 5.0

var _locked_room: Room

func after_boot(floor_number: int) -> void:
	Overworld.test_design = RoomDesign.new()
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	autoload("SaveData").floor_number = floor_number # The floor whose doors are drawn
	var overworld: Overworld = autoload("Game").overworld
	var row := WorldGenerator.MIDDLE_ROW
	overworld._place_room(RoomDesign.new().build_room(), PLAIN_ID, row, 1)
	_locked_room = RoomDesign.new().build_room()
	_locked_room.completion_criteria = "enemies"
	_locked_room.enemy_count = 1 # An enemy that isn't there, so it stays locked until we say
	overworld._place_room(_locked_room, LOCKED_ID, row, 2)
	overworld._place_room(RoomDesign.new().build_room(), BELOW_ID, row + 1, 2)
	await frames(3)

func frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

# Puts the player in room `from`, in its `door` doorway, and waits for them to be walked
# through into the next room. Returns whether they got to room `to`.
func walk(from: int, door: Room.Door, to: int) -> bool:
	var game := autoload("Game")
	var player: Player = game.player
	var room: Room = game.room_by_id(from)
	if player.current_room != from: # Dropped in from elsewhere, not walked in
		player.current_room = from
		game.room_entered.emit(from)
	player.global_position = room.tiles.to_global(room.tiles.map_to_local(room.door_cells[door])) - Player.FEET
	var waited := 0.0
	while player.current_room != to || player.in_transition:
		if waited > WALK_TIMEOUT:
			return false
		await wait_real(0.05)
		waited += 0.05
	await wait_real(1.0) # The room behind fades out
	return true

# Whether something solid to the player fills the locked room's `door` doorway.
func is_shut(door: Room.Door) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _locked_room.tiles.to_global(_locked_room.tiles.map_to_local(_locked_room.door_cells[door]))
	query.collision_mask = autoload("Game").player.collision_mask
	return !_locked_room.get_world_2d().direct_space_state.intersect_point(query).is_empty()

func expect_shut(top: bool, right: bool, bottom: bool, left: bool, when: String) -> void:
	await frames(3) # Tile changes reach the physics world
	var wanted := {Room.Door.TOP: top, Room.Door.RIGHT: right, Room.Door.BOTTOM: bottom, Room.Door.LEFT: left}
	for door: Room.Door in wanted:
		expect_equal(is_shut(door), wanted[door], "%s, door %s is shut" % [when, Room.Door.keys()[door]])

func check_floor(floor_number: int) -> void:
	await after_boot(floor_number)
	var on := "floor %d: " % floor_number
	expect(await walk(PLAIN_ID, Room.Door.RIGHT, LOCKED_ID), on + "walks in from the left")
	await expect_shut(true, true, true, false, on + "after coming in by the left")
	expect(_locked_room.has_locked_doors(), on + "the other doors are locked")

	expect(await walk(LOCKED_ID, Room.Door.LEFT, PLAIN_ID), on + "walks back out")
	await expect_shut(false, false, false, false, on + "while away")

	expect(await walk(BELOW_ID, Room.Door.TOP, LOCKED_ID), on + "walks in from below")
	await expect_shut(true, true, false, false, on + "after coming in by the bottom too")

	expect(await walk(LOCKED_ID, Room.Door.LEFT, PLAIN_ID), on + "leaves by the first door")
	expect(await walk(PLAIN_ID, Room.Door.RIGHT, LOCKED_ID), on + "and comes back")
	await expect_shut(true, true, false, false, on + "both stay unlocked")

	_locked_room.enemy_count = 0
	_locked_room._refresh_doors()
	await expect_shut(false, false, false, false, on + "once cleared")

func test_entered_doors_stay_unlocked_on_floor_1() -> void:
	await check_floor(1)

func test_entered_doors_stay_unlocked_on_floor_2() -> void:
	await check_floor(2)

func test_tutorial_rooms_lock_every_door() -> void:
	await after_boot(1)
	Overworld.tutorial = true
	_locked_room.enter_by(Room.Door.LEFT)
	Overworld.tutorial = false
	expect(!_locked_room.entered_doors.has(true), "no door is kept unlocked")
