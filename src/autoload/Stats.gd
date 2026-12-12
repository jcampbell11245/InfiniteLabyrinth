extends Node

# Lifetime and per-run records: enemies killed, coins picked up, rooms entered, floors
# cleared and the like. The lifetime totals live in SaveData so they last between sessions;
# the run being played keeps its own numbers here, from begin_run until it ends on a death,
# leaving for the title screen or closing the game, and those are what the death screen
# shows. Only real runs count: the tutorial and room-creator play-tests are ignored, and so
# is anything before Start.

var run_active := false
var run_floor_best := 1 # Deepest floor it reached
var run_rooms := 0
var run_kills := 0
var run_coins := 0
var run_floors := 0
# Play time so far, in milliseconds, not counting time spent paused. Measured from the wall
# clock, so hit-stop and slow motion don't slow it down.
var _run_elapsed_ms := 0
var _last_tick_ms := 0

func _ready() -> void:
	# Keep the clock's bearings while paused, so the paused frames aren't added when play
	# carries on. It only processes during a run.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_last_tick_ms = Time.get_ticks_msec()
	Game.coins_collected.connect(_on_coins_collected)
	Game.enemy_killed.connect(_on_enemy_killed)
	Game.boss_defeated.connect(_on_boss_defeated)
	Game.room_entered.connect(_on_room_entered)
	Game.floor_cleared.connect(_on_floor_cleared)

func _process(_delta: float) -> void:
	_tick()

func _notification(what: int) -> void:
	# Closing the window mid-run still banks what it had done so far.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		end_run()

# True while a real run is being played, not a tutorial or a room-creator play-test.
func is_tracking() -> bool:
	return run_active && Game.overworld != null && !Game.overworld.is_test() && !Overworld.tutorial

# Starts a fresh run on the floor SaveData currently holds, counting it among the runs
# played. Starts from the title screen and from the death screen's Continue go through here.
func begin_run() -> void:
	run_active = true
	_run_elapsed_ms = 0
	_last_tick_ms = Time.get_ticks_msec()
	run_floor_best = SaveData.floor_number
	run_rooms = 0
	run_kills = 0
	run_coins = 0
	run_floors = 0
	SaveData.runs_started += 1
	SaveData.best_floor = maxi(SaveData.best_floor, run_floor_best)
	set_process(true)

# A killing hit: the run is over and its death joins the lifetime total. Does nothing when
# the player dies outside a run (the tutorial has no timer, but a hazard could still get them).
func record_death() -> void:
	if !is_tracking():
		return
	SaveData.deaths += 1
	end_run()

# Ends the run being played, adding its time and deepest floor to the lifetime totals and
# saving them. Safe to call twice (the pause menu and the death screen both do) and does
# nothing outside a run. The run's own numbers stay for the death screen to show.
func end_run() -> void:
	if !run_active:
		return
	_tick() # Count the time up to now
	run_active = false
	set_process(false)
	_update_best_floor()
	SaveData.seconds_played += run_seconds()
	SaveData.save()

func run_seconds() -> int:
	return maxi(roundi(_run_elapsed_ms / 1000.0), 0)

# Adds the time since the last frame to the run, unless the game is paused.
func _tick() -> void:
	var now := Time.get_ticks_msec()
	if run_active && !get_tree().paused:
		_run_elapsed_ms += now - _last_tick_ms
	_last_tick_ms = now

# The title screen's page: everything the player has done, in reading order.
func global_rows() -> Array[PackedStringArray]:
	return [
		_row("RUNS", SaveData.runs_started),
		_row("DEEPEST FLOOR", SaveData.best_floor),
		_row("FLOORS CLEARED", SaveData.floors_cleared),
		_row("ROOMS ENTERED", SaveData.rooms_entered),
		_row("ENEMIES KILLED", SaveData.enemies_killed),
		_row("COINS COLLECTED", SaveData.coins_collected),
		_row("DEATHS", SaveData.deaths),
		_row("BOSSES DEFEATED", SaveData.bosses_defeated),
		PackedStringArray(["TIME PLAYED", format_time(SaveData.seconds_played)]),
	]

# The death screen's page: what the run that just ended achieved.
func run_rows() -> Array[PackedStringArray]:
	return [
		_row("FLOOR REACHED", run_floor_best),
		_row("FLOORS CLEARED", run_floors),
		_row("ROOMS ENTERED", run_rooms),
		_row("ENEMIES KILLED", run_kills),
		_row("COINS COLLECTED", run_coins),
		PackedStringArray(["TIME", format_time(run_seconds())]),
	]

static func format_number(value: int) -> String:
	var digits := str(absi(value))
	var groups := ""
	while digits.length() > 3:
		groups = "," + digits.substr(digits.length() - 3) + groups
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + digits + groups

# m:ss, or h:mm:ss once it runs past an hour.
static func format_time(seconds: int) -> String:
	seconds = maxi(seconds, 0)
	var hours := floori(seconds / 3600.0)
	var minutes := floori((seconds % 3600) / 60.0)
	var secs := seconds % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%d:%02d" % [minutes, secs]

func _row(label: String, value: int) -> PackedStringArray:
	return PackedStringArray([label, format_number(value)])

# The new floor is the deepest this run has reached, for the death screen's "floor reached".
func _update_best_floor() -> void:
	if Game.overworld != null:
		run_floor_best = maxi(run_floor_best, Game.overworld.floor_number)
	SaveData.best_floor = maxi(SaveData.best_floor, run_floor_best)

func _on_coins_collected(amount: int) -> void:
	if !is_tracking():
		return
	run_coins += amount
	SaveData.coins_collected += amount

func _on_enemy_killed() -> void:
	if !is_tracking():
		return
	run_kills += 1
	SaveData.enemies_killed += 1

func _on_boss_defeated() -> void:
	if !is_tracking():
		return
	SaveData.bosses_defeated += 1
	# The victory screen pauses the game and has no way on, so the run ends here: the clock
	# stops with the win and its records are banked.
	end_run()

# The room a floor starts in is where the player is put, not one they walked into, so it
# doesn't count.
func _on_room_entered(room_id: int) -> void:
	if !is_tracking() || room_id == Constants.START_ROOM:
		return
	run_rooms += 1
	SaveData.rooms_entered += 1

func _on_floor_cleared() -> void:
	if !is_tracking():
		return
	run_floors += 1
	SaveData.floors_cleared += 1

# Clears every lifetime record. Progress, coins, upgrades and settings are left alone.
func reset_global() -> void:
	SaveData.reset_stats()
	SaveData.save()
