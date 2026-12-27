extends SceneTree

# Runs every test in tools/tests (files named test_*.gd, extending tools/tests/test_case.gd)
# and exits with code 1 if any expectation failed or any error was logged. CI runs it on
# every pull request; run it yourself before pushing:
#
#   godot --headless --path . -s res://tools/run_tests.gd
#
# Pass a word after -- to run only the test files whose name contains it:
#
#   godot --headless --path . -s res://tools/run_tests.gd -- time
#
# Tests run the real game, which saves progress (game over, finishing a floor, the options
# panel). So the run never writes the save file, and SaveData goes back to what was loaded
# after each test: the developer's own save is left exactly as it was.

const TESTS_DIR := "res://tools/tests/"
# Secondaries.Kind.BOW, written out because this script loads before the autoloads exist;
# naming the class here would compile it before SaveData is registered.
const BOW_SECONDARY := 0
# The SaveData fields a test may change, put back after each one (_restore_save).
const SAVE_FIELDS: Array[StringName] = [&"floor_number", &"coins",
	&"time_level", &"looting_level", &"owned_secondaries", &"equipped_secondary",
	&"music_volume", &"sfx_volume", &"debug_time_limit", &"bindings",
	&"runs_started", &"enemies_killed", &"deaths", &"coins_collected", &"rooms_entered",
	&"floors_cleared", &"bosses_defeated", &"best_floor", &"seconds_played"]

class ErrorCounter extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var where := "%s:%d" % [file, line]
		for bt in script_backtraces:
			if bt.get_frame_count() > 0:
				where = "%s:%d" % [bt.get_frame_file(0), bt.get_frame_line(0)]
				break
		_mutex.lock()
		errors.append("%s @ %s" % [rationale if rationale != "" else code, where])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array[String]:
		_mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return out

var counter := ErrorCounter.new()
var _loaded_save := {} # SAVE_FIELDS as SaveData loaded them, before any test ran

func _initialize() -> void:
	OS.add_logger(counter)
	_run.call_deferred()

func _run() -> void:
	# Let the autoloads finish their _ready first.
	await process_frame
	var save_data := root.get_node("SaveData")
	save_data.write_to_disk = false
	for field in SAVE_FIELDS:
		_loaded_save[field] = save_data.get(field)
	var only := ""
	if OS.get_cmdline_user_args().size() > 0:
		only = OS.get_cmdline_user_args()[0]
	var passed := 0
	var failed: Array[String] = []
	for file_name in ResourceLoader.list_directory(TESTS_DIR):
		if !file_name.begins_with("test_") || !file_name.ends_with(".gd") || file_name == "test_case.gd":
			continue
		if only != "" && !file_name.contains(only):
			continue
		var script := load(TESTS_DIR + file_name) as GDScript
		if script == null || !script.can_instantiate():
			failed.append("%s: doesn't compile" % file_name)
			continue
		for method in script.get_script_method_list():
			var method_name: String = method.name
			if !method_name.begins_with("test_"):
				continue
			_reset_tuning() # The first test starts from the same settings as the rest
			_reset_secondary() # A save with another weapon equipped must not change every test
			_reset_floor() # Nor one saved further down
			var case: RefCounted = script.new()
			case.tree = self
			counter.take() # Errors from before this test aren't its own
			await case.call(method_name)
			var problems: Array[String] = case.failures.duplicate()
			for error in counter.take():
				problems.append("error logged: " + error)
			_reset_tuning()
			_restore_save()
			var label := "%s %s" % [file_name.get_basename(), method_name]
			if problems.is_empty():
				passed += 1
				print("PASS  ", label)
			else:
				print("FAIL  ", label)
				for problem in problems:
					print("        ", problem)
				failed.append(label)
	_leave_game()
	await process_frame
	print("")
	if failed.is_empty():
		print("TESTS PASSED: %d" % passed)
		quit(0)
	else:
		printerr("TESTS FAILED: %d of %d" % [failed.size(), failed.size() + passed])
		quit(1)

# Tuning (and its cheats) back to the shipped values, and normal speed. Random pilots stay
# off (Tuning.pilot_spawn_chance), so a test with an orc, dragon or centaur in it isn't
# sometimes fighting a pilot too; tests about pilots set it themselves.
func _reset_tuning() -> void:
	root.get_node("Tuning").reset_all()
	root.get_node("Tuning").pilot_spawn_chance = 0.0
	root.get_node("Juice").end_time_effects()
	paused = false

# Every test starts with the bow: most ranged-attack tests expect arrows, and a developer's
# save can have any secondary equipped. Tests that need another weapon set it themselves.
func _reset_secondary() -> void:
	var save_data := root.get_node("SaveData")
	var owned: Array[int] = [BOW_SECONDARY]
	save_data.set("owned_secondaries", owned)
	save_data.set("equipped_secondary", BOW_SECONDARY)
	root.get_node("Game").secondary = BOW_SECONDARY

# Every test starts on floor 1: some rules change floor by floor (the parry window narrows),
# and a developer's save can be on any floor. Tests about later floors set it themselves.
func _reset_floor() -> void:
	root.get_node("SaveData").set("floor_number", 1)

# SaveData back to what was loaded, so one test's progress or volumes can't leak into the
# next. Writes stay off, in case a test turned them back on.
func _restore_save() -> void:
	var save_data := root.get_node("SaveData")
	for field: StringName in _loaded_save:
		save_data.set(field, _loaded_save[field])
	save_data.apply_audio_settings()
	save_data.write_to_disk = false
	# Bindings keeps its own InputMap copy, so restore that too after every test.
	var bindings := root.get_node("Bindings")
	bindings.call("load_from_save")
	bindings.call("apply")

func _leave_game() -> void:
	if current_scene != null:
		current_scene.queue_free()
