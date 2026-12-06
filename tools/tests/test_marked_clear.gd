extends "res://tools/tests/test_case.gd"

# Rooms cleared by their marked enemies (Room.completion_criteria "marked", Enemy.must_kill),
# and the skull worn by every enemy that has to die to clear its room. Each test plays a
# one-room design, as the room creator's play-test does, with the enemies frozen.

const MARKED := Vector2i(3, 3)
const UNMARKED := Vector2i(9, 9)
const SERVER_AT := Vector2i(6, 6)

func boot_design(design: RoomDesign) -> Room:
	autoload("Tuning").freeze_enemies = true
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	return autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)

# Two goblins, the one on MARKED marked, and a server, in a room cleared by `clear_by`.
func two_goblins(clear_by: String) -> RoomDesign:
	var design := RoomDesign.new()
	design.set_object(MARKED, "goblin")
	design.set_object(UNMARKED, "goblin")
	design.set_object(SERVER_AT, "server")
	design.set_marked(MARKED, true)
	design.clear_by = clear_by
	return design

func enemy_at(room: Room, kind: String, index: Vector2i) -> Enemy:
	var at := RoomDesign.object_origin(kind, index)
	for child in room.get_children():
		if child is Enemy && (child as Enemy).position.distance_to(at) < 1.0:
			return child
	return null

func test_only_marked_enemies_must_die() -> void:
	var room := await boot_design(two_goblins("marked"))
	var marked := enemy_at(room, "goblin", MARKED)
	var unmarked := enemy_at(room, "goblin", UNMARKED)
	expect(marked.must_kill && !unmarked.must_kill, "only the marked goblin is built must_kill")
	expect_equal(room.marked_left, 1, "one marked enemy to kill")
	expect(!room.is_cleared(), "the room starts locked")
	unmarked.die()
	expect(!room.is_cleared(), "killing an unmarked enemy doesn't clear it")
	marked.die()
	expect(room.is_cleared(), "killing the marked one does")

func test_marked_room_clears_with_unmarked_enemies_left() -> void:
	var room := await boot_design(two_goblins("marked"))
	enemy_at(room, "goblin", MARKED).die()
	expect(room.is_cleared(), "the unmarked goblin can stay alive")

func test_skulls_over_marked_enemies_only() -> void:
	var room := await boot_design(two_goblins("marked"))
	expect(enemy_at(room, "goblin", MARKED).has_clear_mark(), "the marked goblin wears a skull")
	expect(!enemy_at(room, "goblin", UNMARKED).has_clear_mark(), "the unmarked one doesn't")
	expect(!enemy_at(room, "server", SERVER_AT).has_clear_mark(), "nor does the server")

func test_skulls_over_every_enemy_in_an_enemies_room() -> void:
	var room := await boot_design(two_goblins("enemies"))
	expect(enemy_at(room, "goblin", MARKED).has_clear_mark(), "a marked goblin wears a skull")
	expect(enemy_at(room, "goblin", UNMARKED).has_clear_mark(), "an unmarked one too: they all have to die")
	expect(!enemy_at(room, "server", SERVER_AT).has_clear_mark(), "a server doesn't count, so no skull")

func test_no_skulls_in_a_room_that_never_locks() -> void:
	var room := await boot_design(two_goblins("none"))
	expect(!enemy_at(room, "goblin", MARKED).has_clear_mark(), "marks mean nothing in a room cleared by nothing")

func test_raised_marked_enemy_must_die_again() -> void:
	var room := await boot_design(two_goblins("marked"))
	enemy_at(room, "goblin", MARKED).die()
	expect(room.is_cleared(), "cleared once the marked goblin is dead")
	var raised := room.raise_fallen(room.fallen.size() - 1)
	expect(raised != null && raised.must_kill && raised.has_clear_mark(), "raised, it's marked again")
	expect(!room.is_cleared(), "and the room needs it dead again")

# Floor 1's lock tile on the left door: an enemy lock (red) while locked, 8 once open.
const LEFT_ENEMY_LOCK := 0
const LEFT_OPEN := 8

func test_doors_lock_again_when_a_marked_enemy_is_raised() -> void:
	var room := await boot_design(two_goblins("marked"))
	# The play-test shuts every door; open one, locked as if the player had just come in.
	room.doors[Room.Door.LEFT] = true
	room.locked = true
	room._draw_locks()
	room._refresh_doors()
	var locks: TileMap = room.get_node("Locks")
	var left: Vector2i = room.door_cells[Room.Door.LEFT]
	expect_equal(locks.get_cell_source_id(0, left), LEFT_ENEMY_LOCK, "the door starts locked")
	enemy_at(room, "goblin", MARKED).die()
	expect_equal(locks.get_cell_source_id(0, left), LEFT_OPEN, "killing the marked goblin opens it")
	room.raise_fallen(room.fallen.size() - 1)
	expect(!room.is_cleared(), "raising it uncleared the room")
	expect_equal(locks.get_cell_source_id(0, left), LEFT_ENEMY_LOCK, "and the door locks again")
	expect(room.has_locked_doors(), "the room says its doors are locked")

func test_raising_an_unmarked_enemy_leaves_the_doors_open() -> void:
	var room := await boot_design(two_goblins("marked"))
	room.doors[Room.Door.LEFT] = true
	room.locked = true
	room._draw_locks()
	enemy_at(room, "goblin", UNMARKED).die()
	enemy_at(room, "goblin", MARKED).die()
	var unmarked_fallen := 0 # The unmarked goblin fell first
	room.raise_fallen(unmarked_fallen)
	expect(room.is_cleared(), "an unmarked enemy back doesn't unclear the room")
	var left: Vector2i = room.door_cells[Room.Door.LEFT]
	expect_equal((room.get_node("Locks") as TileMap).get_cell_source_id(0, left), LEFT_OPEN, "so the door stays open")

func test_design_marks() -> void:
	var design := two_goblins("marked")
	expect(design.is_marked(MARKED), "a goblin can be marked")
	design.set_marked(SERVER_AT, true)
	expect(!design.is_marked(SERVER_AT), "a server can't")
	expect_equal(design.clear_problem(), "", "a marked room with a marked enemy is fine")
	design.set_marked(MARKED, false)
	expect(design.clear_problem().begins_with("No marked enemies"), "with none marked it would open at once")
	design.set_marked(MARKED, true)
	design.set_object(MARKED, "knight")
	expect(!design.is_marked(MARKED), "putting a different enemy there drops the mark")

func test_marks_survive_export_and_undo() -> void:
	var design := two_goblins("marked")
	var copy := RoomDesign.new()
	expect_equal(copy.read_text(design.to_text()), "", "the export reads back")
	expect_equal(copy.clear_by, "marked", "it still clears by marked enemies")
	expect(copy.is_marked(MARKED) && !copy.is_marked(UNMARKED), "and keeps which enemy is marked")
	var before := design.snapshot()
	design.set_marked(UNMARKED, true)
	design.record(before)
	design.undo()
	expect(!design.is_marked(UNMARKED), "undo takes a mark off again")
