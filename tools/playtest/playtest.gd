extends SceneTree

# Exploratory playtest: boots a floor and lets a bot (tools/playtest/bot.gd) play it for a
# while, watching for errors and for states the game should never get into (a softlock, a
# player inside a wall, slow motion that never ends...). Writes report.json, summary.md
# and events.log to the output folder, plus screenshots when run in a window. The
# playtest skill (.claude/skills/playtest/SKILL.md) runs batches of these and reads them.
#
#   godot --headless --path . -s res://tools/playtest/playtest.gd -- out=<dir> [key=value ...]
#
# Options (all optional except out):
#   seconds=120       real seconds to play before writing the report and quitting
#   floor=1           floor to start on (deaths go back to Tuning.start_floor, as in a run)
#   god=0             1: hits and falls cost no time
#   freeze_timer=1    1: the level timer doesn't count down, so a run isn't cut short
#   coins=0           coins given at the start of every floor, spent on random items
#   secondary=-1      0 bow, 1 staff, 2 catapult, 3 axe; -1 keeps the save's
#   chaos=0.15        0..1: how often the bot does something random instead of sensible
#   teleport=0        seconds between jumps to an unvisited room (0: walk everywhere)
#   boss=0.1          chance, each visit to the start room, of walking into the boss door
#   menus=1           1: now and then open and close the pause menu
#   shots=0           windowed only: also save a screenshot every this many seconds
#   moments=3         most moments (hurt, kill, parry...) of each kind recorded for review
#   perf=1            0: don't flag long frames (other runs are sharing the CPU)
#   seed=<random>     the bot's own random choices (floors are still generated at random)
#
# The developer's save file is never written: SaveData.write_to_disk is off for the run.

const BOT_SCRIPT := "res://tools/playtest/bot.gd"

# Collects every error and warning the engine or a script logs, from any thread.
class ErrorLog extends Logger:
	var _entries: Array[Dictionary] = []
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var where := "%s:%d" % [file, line]
		var stack: Array[String] = []
		for bt in script_backtraces:
			for i in mini(bt.get_frame_count(), 6):
				stack.append("%s:%d %s" % [bt.get_frame_file(i), bt.get_frame_line(i), bt.get_frame_function(i)])
			if bt.get_frame_count() > 0 && where == "%s:%d" % [file, line]:
				where = "%s:%d" % [bt.get_frame_file(0), bt.get_frame_line(0)]
		_mutex.lock()
		_entries.append({
			warning = error_type == ERROR_TYPE_WARNING,
			message = rationale if rationale != "" else code,
			where = where,
			stack = stack,
		})
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array[Dictionary]:
		_mutex.lock()
		var out := _entries.duplicate()
		_entries.clear()
		_mutex.unlock()
		return out

var error_log := ErrorLog.new()

func _initialize() -> void:
	OS.add_logger(error_log)
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	if !options.has("out"):
		printerr("Usage: godot --path . -s res://tools/playtest/playtest.gd -- out=<dir> [key=value ...]")
		quit(2)
		return
	_start.call_deferred(options)

func _start(options: Dictionary) -> void:
	# Let the autoloads finish their _ready before anything reads them.
	await process_frame
	var save_data := root.get_node("SaveData")
	save_data.write_to_disk = false
	# Loaded now, after the autoloads exist, so the bot can name their classes.
	var script := load(BOT_SCRIPT) as GDScript
	if script == null || !script.can_instantiate():
		printerr("PLAYTEST FAILED: %s doesn't compile" % BOT_SCRIPT)
		quit(1)
		return
	var bot: Node = script.new()
	bot.set("options", options)
	bot.set("error_log", error_log)
	root.add_child(bot)
