extends Node

# The playtest bot, started by tools/playtest/playtest.gd (see there for the options). It
# plays the game through the same input actions a player presses: it fights the enemies in
# its room (swinging, parrying twinkles, rolling through red attacks, shooting, spin
# attacks), hits switches and chests, picks a door to a room it hasn't seen and walks
# through, takes the end room's gate when it has the keys, and now and then does something
# random. It isn't trying to win; it's trying to touch as much of the game as it can.
#
# While it plays it watches for things that should never happen and records each kind once
# (with a count) as an anomaly: errors and warnings logged, the player or an enemy outside
# its room or stuck in a wall, a room whose doors stay locked with nothing left to clear,
# an enemy count that disagrees with the enemies in the room, slow motion or a pause that
# never ends, the player unable to act for a long time, counters going negative, long
# frames and growing node counts. Some of these are judgement calls ("potential"); the
# skill reading the report decides which are bugs. Things the bot couldn't do (a puzzle
# it can't solve) are recorded as bot limits, not anomalies.
#
# Everything is timed in real seconds: hit-stop and slow motion change Engine.time_scale.

const OVERWORLD := "res://src/world/Overworld.tscn"
const CHEST_SCRIPT := preload("res://src/objects/Chest.gd")
const SWITCH_SCRIPT := preload("res://src/objects/Switch.gd")
# Real seconds after a moment starts at which its screenshots are taken, so a reader sees
# how it plays out (hit-stop, flashes, knockback, the HUD reacting).
const MOMENT_SHOTS: Array[float] = [0.0, 0.15, 0.45]
const MOVE_ACTIONS: Array[StringName] = [&"left", &"right", &"up", &"down"]
const DOOR_VECTORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT] # Room.Door order
const DOOR_NAMES: Array[String] = ["top", "right", "bottom", "left"]
# Physics layers a player's or enemy's feet should never be inside: walls and wall tops.
const WALL_MASK := (1 << (Constants.Layer.GENERAL - 1)) | (1 << (Constants.Layer.TOP_TILES - 1))

const SWING_RANGE := 26.0 # Pixels between feet at which the bot swings
const APPROACH_GAP := 18.0 # Pixels it stands off an enemy along the axis it attacks on
const ARRIVE := 5.0 # Pixels from a waypoint that count as there
const AXIS_DEADZONE := 3.0 # Pixels off an axis before the bot presses that direction
const UNSTICK_AFTER := 2.5 # Seconds of walking without getting anywhere before it wiggles
const ROOM_GIVE_UP := 75.0 # Seconds in one room before it jumps to another
const LOCKED_GIVE_UP := 25.0 # Seconds in a locked room with nothing to fight before it forces the doors
const SAMPLE_EVERY := 10.0 # Seconds between node-count samples
const OFF_FLOOR_WAIT := 4.0 # Seconds on another scene (title, editor) before it starts a new floor

# How long a state must last (real seconds) before it counts as an anomaly.
const OUT_OF_ROOM_GRACE := 1.5
const IN_WALL_GRACE := 1.5
const SOFTLOCK_GRACE := 5.0
const COUNT_MISMATCH_GRACE := 5.0
const SLOW_TIME_GRACE := 4.0
const PAUSED_GRACE := 9.0
const CANT_ACT_GRACE := 8.0
const ENEMY_IDLE_GRACE := 15.0
const LONG_FRAME := 0.1 # Seconds of physics processing in one frame worth noting
const ORPHAN_GROWTH := 300 # Orphan nodes gained over the run before it's flagged

var options := {} # Set by playtest.gd: key -> value strings
var error_log: Logger # playtest.gd's ErrorLog

var _rng := RandomNumberGenerator.new()
var _out := ""
var _windowed := false
var _start_ms := 0
var _events: FileAccess
var _anomalies := {} # key -> {kind, severity, message, count, first_t, last_t, context, screenshot}
var _bot_limits := {} # key -> {message, count}
var _since := {} # Condition key -> real seconds it has held since
var _pulses := {} # Action -> physics frames left to hold it
var _held := {} # Action -> true while held by _hold
var _overworld: Node = null
var _room: Room = null
var _room_since := 0.0
var _locked_empty_since := -1.0
var _door := -1 # Room.Door the bot is heading for, or -1
var _last_progress_pos := Vector2.INF
var _last_progress_t := 0.0
var _wiggle_until := 0.0
var _wiggle_dir := Vector2.ZERO
var _random_until := 0.0
var _random_dir := Vector2.ZERO
var _off_floor_since := -1.0
var _died_at := -100.0
var _last_teleport := 0.0
var _next_menu := 30.0
var _next_shot := 0.0
var _next_sample := 0.0
var _spin_release_at := -1.0
var _parry_at := -1.0
var _seen_twinkles := {} # Enemy instance id -> the _twinkled_at already reacted to
var _enemy_track := {} # Enemy instance id -> {pos, t}
var _closing_menu_at := -1.0

# Coverage, for the report.
var _floors: Array[Dictionary] = []
var _rooms_seen := {} # Room scene path -> visits
var _enemies_seen := {} # Enemy scene name -> count met
var _enemies_killed := {} # Enemy scene name -> count killed
var _actions := {} # What the bot pressed -> times
var _counts := {deaths = 0, floors_finished = 0, rooms_entered = 0, teleports = 0, stuns_seen = 0,
		hurt = 0, items_used = 0, items_bought = 0, boss_fights = 0}
var _stunned := {} # Enemy instance id -> was stunned last frame
var _samples: Array[Dictionary] = []
var _long_frames := {} # Room scene -> {count, worst}

# Moments: notable things that happened (hurt, a parry, a kill, a room unlocking...), each
# with the state around it and, in a window, a short burst of screenshots. Automated checks
# can't tell whether these look and feel right; the agent reading the report judges them.
var _moments: Array[Dictionary] = []
var _moment_counts := {} # Kind -> moments recorded
var _rooms_locked := {} # Room id -> had locked doors last frame
var _was_spinning := false
var _was_respawning := false
var _killed_ids := {} # Enemy instance ids already connected to died

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000 # Before the player reads input this frame
	_rng.seed = int(options.get("seed", str(randi())))
	_out = str(options.get("out")).replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(_out)
	_windowed = DisplayServer.get_name() != "headless"
	_events = FileAccess.open(_out.path_join("events.log"), FileAccess.WRITE)
	_start_ms = Time.get_ticks_msec()
	_next_shot = _opt_f("shots", 0.0)
	_next_menu = _rng.randf_range(20.0, 40.0)
	SaveData.floor_number = _opt_i("floor", SaveData.floor_number)
	Tuning.god_mode = _opt_i("god", 0) == 1
	Tuning.freeze_timer = _opt_i("freeze_timer", 1) == 1
	var secondary := _opt_i("secondary", -1)
	if secondary >= 0:
		if !SaveData.owned_secondaries.has(secondary):
			SaveData.owned_secondaries.append(secondary)
		SaveData.equipped_secondary = secondary
	Game.player_died.connect(_on_player_died)
	Game.item_used.connect(func(_slot: int, kind: Items.Kind) -> void:
		_counts.items_used += 1
		_log("item used: %s" % Items.Kind.keys()[kind]))
	Game.time_lost.connect(func(seconds: float, fatal: bool) -> void:
		_counts.hurt += 1
		_log("hurt: -%.1fs%s" % [seconds, " (fatal)" if fatal else ""])
		_moment("hurt", "lost %.1fs%s" % [seconds, ", fatal" if fatal else ""]))
	Game.item_used.connect(func(_slot: int, kind: Items.Kind) -> void:
		_moment("item_used", Items.Kind.keys()[kind]))
	_log("playtest started: %s" % JSON.stringify(options))
	get_tree().change_scene_to_file(OVERWORLD)

func _now() -> float:
	return (Time.get_ticks_msec() - _start_ms) / 1000.0

func _opt_f(key: String, default: float) -> float:
	return float(options.get(key, str(default)))

func _opt_i(key: String, default: int) -> int:
	return int(options.get(key, str(default)))

# --- Main loop ---

func _physics_process(_delta: float) -> void:
	var now := _now()
	_drain_errors()
	if now >= _opt_f("seconds", 120.0):
		_finish()
		return
	_sample(now)
	var scene := get_tree().current_scene
	if scene == null || scene.scene_file_path != OVERWORLD || Game.player == null:
		_release_all()
		_off_floor(scene, now)
		return
	_off_floor_since = -1.0
	if scene != _overworld:
		_on_new_floor(scene)
	if _shot_due(now):
		_screenshot("periodic_%d" % int(now))
	if get_tree().paused:
		_release_all()
		_while_paused(now)
		return
	_since.erase("paused")
	_monitor(now)
	_drive(now)
	_apply_pulses()

func _off_floor(scene: Node, now: float) -> void:
	if _off_floor_since < 0:
		_off_floor_since = now
		_log("left the floor for %s" % (scene.scene_file_path if scene != null else "<no scene>"))
	elif now - _off_floor_since > OFF_FLOOR_WAIT:
		_off_floor_since = -1.0
		get_tree().paused = false
		get_tree().change_scene_to_file(OVERWORLD)

func _on_new_floor(scene: Node) -> void:
	if _overworld != null && Game.overworld != null && Game.overworld.floor_number > _floors.back().floor:
		_counts.floors_finished += 1
	_overworld = scene
	_room = null
	var layout := {}
	for id: int in Game.overworld.rooms_by_id:
		layout[str(id)] = Game.overworld.rooms_by_id[id].scene_file_path.get_file()
	_floors.append({floor = Game.overworld.floor_number, started = _now(), layout = layout})
	_log("floor %d started" % Game.overworld.floor_number)
	_buy_items()
	_rooms_locked.clear()
	_moment("floor_start", "floor %d" % Game.overworld.floor_number, 1.0)

# Gives the floor's coins and spends them on random items, to exercise the item bar.
func _buy_items() -> void:
	var coins := _opt_i("coins", 0)
	if coins <= 0:
		return
	Game.add_coins(coins)
	for i in 8:
		var kind := _rng.randi_range(1, Items.Kind.size() - 1) as Items.Kind
		if Game.buy_item(kind) == Game.Purchase.BOUGHT:
			_counts.items_bought += 1
			_log("bought %s" % Items.Kind.keys()[kind])

func _on_player_died() -> void:
	_counts.deaths += 1
	_died_at = _now()
	_log("player died in room %s" % _room_label())
	_moment("death", "died in %s" % _room_label())

# The tree pauses for menus, dialogue and the game-over screen. The bot's own pause menu
# is closed again; anything else that holds the pause too long is an anomaly, and the bot
# tries to get out of it.
func _while_paused(now: float) -> void:
	if !_since.has("paused"):
		_since["paused"] = now
	var held := now - float(_since["paused"])
	if _closing_menu_at > 0 && now >= _closing_menu_at:
		_closing_menu_at = -1.0
		_moment("pause_menu", "pause menu open", 0.0, false)
		_tap_now(&"pause")
		return
	if now - _died_at < 12.0:
		return # The game-over screen
	if held > PAUSED_GRACE:
		_anomaly("paused_too_long", "potential", "The tree stayed paused for over %ds with no menu the bot opened (dialogue or a menu waiting for input?)" % int(PAUSED_GRACE))
		_tap_now(&"ui_cancel" if int(held) % 2 == 0 else &"ui_accept")
	if held > PAUSED_GRACE + 6.0:
		_bot_limit("forced_unpause", "Unpaused the tree by force to keep playing")
		get_tree().paused = false
		_since.erase("paused")

# --- Watching for anomalies ---

func _monitor(now: float) -> void:
	var player := Game.player
	var room := Game.room_by_id(player.current_room)
	if room == null:
		_anomaly("no_room", "bug", "player.current_room %d isn't a room on this floor" % player.current_room)
		return
	_check_errors_are_drained()
	var feet := player.global_position + Player.FEET
	var busy := player.in_transition || player.auto_walking

	if !_finite(player.global_position):
		_anomaly("player_nan", "bug", "The player's position isn't finite: %s" % player.global_position)
	var local := room.to_local(feet)
	_hold_check("player_out_of_room", !busy && !room.bounds.grow(4).has_point(local), now, OUT_OF_ROOM_GRACE,
		"bug", "The player's feet were outside their room's tiles (%s, room bounds %s) without walking through a door" % [local.round(), room.bounds])
	_hold_check("player_in_wall", !busy && player.visible && _in_wall(feet, player.get_rid()), now, IN_WALL_GRACE,
		"potential", "The player's feet sat inside a wall or wall top")
	_hold_check("player_cant_act", !player.can_act() && !player._dying && !busy, now, CANT_ACT_GRACE,
		"potential", "The player couldn't act for over %ds (dazed, respawning or stuck in a state)" % int(CANT_ACT_GRACE))
	# The boss door's cutscene (door opens, walk in, door slams) takes longer than a doorway.
	var boss_door := player.current_room in [Constants.START_ROOM, Constants.BOSS_ROOM]
	var transition_grace := 15.0 if boss_door else 6.0
	_hold_check("transition_stuck", busy, now, transition_grace,
		"bug", "The player was walking through a door (auto_walking/in_transition) for over %ds" % int(transition_grace))
	if _closing_menu_at > 0 && now > _closing_menu_at + 0.5:
		_closing_menu_at = -1.0
		_anomaly("pause_ignored", "potential", "Pressing pause didn't pause the game (during: %s)" % _last_intent)
	var slow := absf(Engine.time_scale - 1.0) > 0.05 && !player._dying && now - _died_at > 12.0
	_hold_check("time_scale_stuck", slow, now, SLOW_TIME_GRACE,
		"bug", "Engine.time_scale stayed at %.2f for over %ds" % [Engine.time_scale, int(SLOW_TIME_GRACE)])
	if Game.coins < 0 || Game.keys < 0 || Game.arrows < 0:
		_anomaly("negative_counter", "bug", "A counter went negative: coins %d, keys %d, arrows %d" % [Game.coins, Game.keys, Game.arrows])
	if Game.items.size() > maxi(Tuning.item_slots, 1):
		_anomaly("too_many_items", "bug", "The item bar holds %d items in %d boxes" % [Game.items.size(), Tuning.item_slots])
	var frame_time := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	# The first seconds of a floor are loading and building rooms, not play.
	if _opt_i("perf", 1) == 1 && frame_time > LONG_FRAME && now - float(_floors.back().started) > 3.0:
		var entry: Dictionary = _long_frames.get_or_add(_room_label(), {count = 0, worst = 0.0})
		entry.count += 1
		entry.worst = maxf(entry.worst, frame_time)
	_monitor_room(room, now)
	_monitor_enemies(room, now)
	_watch_for_moments(room, player)

func _watch_for_moments(room: Room, player: Player) -> void:
	var locked := room.has_locked_doors()
	if _rooms_locked.get(room.room_id, false) && !locked:
		_moment("room_unlocked", "%s (%s) opened its doors" % [_room_label(), room.completion_criteria])
	_rooms_locked[room.room_id] = locked
	var spinning := player.is_spinning()
	if spinning && !_was_spinning:
		_moment("spin_attack", "spin attack started")
	_was_spinning = spinning
	var respawning: bool = !player.respawn_cooldown.is_stopped()
	if respawning && !_was_respawning:
		_moment("fell", "fell into a pit (or quicksand) in %s" % _room_label())
	_was_respawning = respawning

func _monitor_room(room: Room, now: float) -> void:
	var living := _living_enemies(room, true)
	var key := "room%d" % room.room_id
	if room.enemy_count < 0:
		_anomaly("negative_enemy_count_" + room.scene_file_path.get_file(), "potential",
			"Room %s (%s) has enemy_count %d" % [_room_label(), room.completion_criteria, room.enemy_count],
			"negative_enemy_count")
	_hold_check("softlock_" + key, room.completion_criteria == "enemies" && room.has_locked_doors() && living.is_empty(),
		now, SOFTLOCK_GRACE, "bug",
		"Room %s kept its doors locked with no living enemies left to clear (enemy_count %d)" % [_room_label(), room.enemy_count],
		"softlock")
	_hold_check("count_" + key, room.completion_criteria == "enemies" && room.enemy_count != living.size(),
		now, COUNT_MISMATCH_GRACE, "potential",
		"Room %s's enemy_count was %d but %d enemies that count towards clearing were alive in it" % [_room_label(), room.enemy_count, living.size()],
		"enemy_count_mismatch")

func _monitor_enemies(room: Room, now: float) -> void:
	for enemy in _living_enemies(room, false):
		var id := enemy.get_instance_id()
		var name := _enemy_name(enemy)
		if !_enemies_seen.has(str(id)):
			_enemies_seen[str(id)] = true
			_enemies_seen[name] = int(_enemies_seen.get(name, 0)) + 1
			if !_killed_ids.has(id):
				_killed_ids[id] = true
				enemy.died.connect(_on_enemy_died.bind(name))
			_moment("met_" + name, "first sight of a %s in %s" % [name, _room_label()], 0.0, true, 1)
		if !_finite(enemy.global_position):
			_anomaly("enemy_nan_" + name, "bug", "A %s's position isn't finite" % name, "enemy_nan")
			continue
		var feet := enemy.feet_position()
		var local := room.to_local(feet)
		var tag := "%s#%d" % [name, id]
		_hold_check("enemy_out_" + tag, !room.bounds.grow(8).has_point(local), now, OUT_OF_ROOM_GRACE, "bug",
			"A %s in room %s stood outside the room's tiles at %s" % [name, _room_label(), local.round()],
			"enemy_out_of_room_" + name)
		_hold_check("enemy_wall_" + tag, !enemy.flies() && _in_wall(feet, enemy.get_rid()), now, IN_WALL_GRACE, "potential",
			"A %s in room %s had its feet inside a wall or wall top at %s" % [name, _room_label(), local.round()],
			"enemy_in_wall_" + name)
		var stunned := enemy.is_stunned()
		if stunned && !_stunned.get(id, false):
			_counts.stuns_seen += 1
			_moment("enemy_stunned", "a %s was stunned (parried, dazed from behind or spun)" % name)
		_stunned[id] = stunned
		# Enemies that never move on purpose aren't expected to.
		if enemy is Server:
			continue
		var track: Dictionary = _enemy_track.get_or_add(id, {pos = enemy.global_position, t = now, anim = ""})
		var anim := _animation_of(enemy)
		if enemy.global_position.distance_to(track.pos) > 2.0 || anim != track.anim || stunned:
			track.pos = enemy.global_position
			track.anim = anim
			track.t = now
		elif now - float(track.t) > ENEMY_IDLE_GRACE && now - _room_since > ENEMY_IDLE_GRACE:
			track.t = now
			# Only worth a look when it could plainly reach and see the player: one cut off
			# by pits or out of its detection radius is meant to wait.
			var player_feet := room.to_local(Game.player.global_position + Player.FEET)
			var nav := room.nav()
			if feet.distance_to(Game.player.global_position + Player.FEET) < 110 \
					&& (enemy.flies() || nav.same_island(local, player_feet)) && nav.has_line_of_sight(local, player_feet):
				_anomaly("enemy_idle_" + name, "potential",
					"A %s in room %s stood still in one animation (%s) for %ds with the player under 110px away, reachable and in sight" % [name, _room_label(), anim, int(ENEMY_IDLE_GRACE)])

func _sample(now: float) -> void:
	if now < _next_sample:
		return
	_next_sample = now + SAMPLE_EVERY
	_samples.append({
		t = snappedf(now, 0.1),
		nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		objects = int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		fps = int(Performance.get_monitor(Performance.TIME_FPS)),
		room = _room_label(),
	})

# A condition that has to hold for `grace` seconds before it counts. `kind` groups the
# anomaly in the report (defaults to the condition key).
func _hold_check(key: String, condition: bool, now: float, grace: float, severity: String,
		message: String, kind := "") -> void:
	if !condition:
		_since.erase(key)
		return
	if !_since.has(key):
		_since[key] = now
	elif now - float(_since[key]) >= grace:
		_anomaly(kind if kind != "" else key, severity, message)
		_since[key] = now + 30.0 # Counted again only if it's still true much later

func _drain_errors() -> void:
	if error_log == null:
		return
	for entry: Dictionary in error_log.call("take"):
		var kind := "warning" if entry.warning else "error"
		_anomaly("%s %s @ %s" % [kind, entry.message, entry.where], "bug" if kind == "error" else "potential",
			"%s logged: %s (at %s)\n    %s" % [kind.capitalize(), entry.message, entry.where, "\n    ".join(entry.stack)])

func _check_errors_are_drained() -> void:
	pass # Errors are drained every frame in _physics_process, even off the floor.

func _anomaly(key: String, severity: String, message: String, kind := "") -> void:
	var now := _now()
	if _anomalies.has(key):
		var existing: Dictionary = _anomalies[key]
		existing.count += 1
		existing.last_t = snappedf(now, 0.1)
		return
	var entry := {
		kind = kind if kind != "" else key,
		severity = severity,
		message = message,
		count = 1,
		first_t = snappedf(now, 0.1),
		last_t = snappedf(now, 0.1),
		context = _context(),
		screenshot = "",
	}
	_anomalies[key] = entry
	entry.screenshot = _screenshot("anomaly_%d" % _anomalies.size())
	_log("ANOMALY [%s] %s" % [severity, message.split("\n")[0]])

func _on_enemy_died(_enemy: Enemy, name: String) -> void:
	_enemies_killed[name] = int(_enemies_killed.get(name, 0)) + 1
	_moment("kill", "killed a %s in %s" % [name, _room_label()])

# Records a moment of `kind` (at most `limit` per kind, the moments option by default) with
# the state around it, and in a window a burst of screenshots starting `delay` seconds on.
# `burst` false takes one screenshot now, for something about to change (a menu closing).
func _moment(kind: String, detail: String, delay := 0.0, burst := true, limit := -1) -> void:
	var max_count := limit if limit >= 0 else _opt_i("moments", 3)
	var seen := int(_moment_counts.get(kind, 0))
	_moment_counts[kind] = seen + 1
	if seen >= max_count:
		return
	var moment := {kind = kind, detail = detail, t = snappedf(_now(), 0.1), context = _context(), shots = []}
	_moments.append(moment)
	_log("moment %s: %s" % [kind, detail])
	if !_windowed:
		return
	var label := "moment_%02d_%s" % [_moments.size(), kind]
	if !burst:
		moment.shots.append(_screenshot(label).get_file())
		return
	for i in MOMENT_SHOTS.size():
		var at := delay + MOMENT_SHOTS[i]
		get_tree().create_timer(at, true, false, true).timeout.connect(func() -> void:
			var path := _screenshot("%s_%d" % [label, i])
			if path != "":
				moment.shots.append(path.get_file()))

func _bot_limit(key: String, message: String) -> void:
	var entry: Dictionary = _bot_limits.get_or_add(key, {message = message, count = 0})
	entry.count += 1
	if entry.count == 1:
		_log("bot limit: " + message)

func _context() -> Dictionary:
	var context := {room = _room_label(), recent = _recent_actions()}
	var player := Game.player
	if player != null && is_instance_valid(player):
		context.player = {
			position = player.global_position.round(),
			action = Player.ACTION_NAMES[player._action()] if player.has_method("_action") else "",
			can_act = player.can_act(),
			in_transition = player.in_transition,
			auto_walking = player.auto_walking,
			time_left = snappedf(player.level_countdown.time_left, 0.1),
		}
		var room := Game.room_by_id(player.current_room)
		if room != null:
			context.enemies = _living_enemies(room, false).map(func(e: Enemy) -> String:
				return "%s at %s (%dpx away) hp %s anim %s%s" % [_enemy_name(e), room.to_local(e.global_position).round(),
					int(e.global_position.distance_to(player.global_position)), e.health, _animation_of(e),
					" stunned" if e.is_stunned() else ""])
			context.room_state = {criteria = room.completion_criteria, enemy_count = room.enemy_count,
				locked = room.has_locked_doors(), doors = room.doors}
	context.floor = Game.overworld.floor_number if Game.overworld != null else -1
	context.time_scale = Engine.time_scale
	context.paused = get_tree().paused
	return context

var _recent: Array[String] = []

func _recent_actions() -> Array[String]:
	return _recent.duplicate()

# --- Driving ---

func _drive(now: float) -> void:
	var player := Game.player
	var room := Game.room_by_id(player.current_room)
	if room != _room:
		_enter_room(room, now)
	_menu_probe(now)
	if !player.can_act():
		_set_move(Vector2.ZERO)
		return
	var feet := player.global_position + Player.FEET
	var teleport_every := _opt_f("teleport", 0.0)
	if teleport_every > 0 && now - _last_teleport > teleport_every:
		_teleport(now)
		return
	if now - _room_since > ROOM_GIVE_UP:
		_bot_limit("room_give_up", "Spent over %ds in one room and jumped to another" % int(ROOM_GIVE_UP))
		_teleport(now)
		return
	if now < _random_until:
		_set_move(_random_dir)
		return
	if _rng.randf() < _opt_f("chaos", 0.15) * get_physics_process_delta_time():
		_do_something_random(now)
		return
	_maybe_use_item()
	if _spin_release_at > 0 && now >= _spin_release_at:
		_spin_release_at = -1.0
		_release(&"melee_attack")

	if _answer_shot(room, feet):
		return
	var target := _pick_target(room, feet)
	if target != null:
		_locked_empty_since = -1.0
		_intent("fight %s" % _enemy_name(target))
		_fight(room, target, feet, now)
		return
	var thing := _next_interactable(room, feet)
	if thing != null:
		_intent("hit %s" % thing.name)
		_hit_thing(room, thing, feet)
		return
	if room.has_locked_doors():
		_intent("wander (locked room, nothing reachable to clear)")
		if _locked_empty_since < 0:
			_locked_empty_since = now
		elif now - _locked_empty_since > LOCKED_GIVE_UP:
			_bot_limit("forced_doors_" + room.scene_file_path.get_file(),
				"Couldn't clear %s (%s) and forced its doors open" % [room.scene_file_path.get_file(), room.completion_criteria])
			room.force_unlock()
		_wander(room, feet, now)
		return
	_head_for_exit(room, feet, now)

var _last_intent := ""

# Notes what the bot is trying to do when that changes, so a reader can tell a stuck bot
# from a stuck game.
func _intent(what: String) -> void:
	if what != _last_intent:
		_last_intent = what
		_note(what)
		_log("bot: " + what)

# The nearest enemy it can walk to; failing that, the nearest it could shoot (lined up on
# an axis); otherwise none, so it gets on with the room instead of pacing at a pit edge.
func _pick_target(room: Room, feet: Vector2) -> Enemy:
	var nav := room.nav()
	var from := room.to_local(feet)
	var reachable: Array[Enemy] = []
	var shootable: Array[Enemy] = []
	for enemy in _living_enemies(room, false):
		var at := room.to_local(enemy.feet_position())
		if enemy.flies() || nav.same_island(from, at):
			reachable.append(enemy)
		else:
			shootable.append(enemy)
	if !reachable.is_empty():
		return _nearest(reachable, feet) as Enemy
	for enemy in shootable:
		var to := enemy.feet_position() - feet
		if (absf(to.x) < 10 || absf(to.y) < 10) && Game.arrows > 0 && _rng.randf() < 0.05:
			_face(to)
			_pulse(&"ranged_attack")
			_note("shot at unreachable %s" % _enemy_name(enemy))
			return null
	return null

var _shot_distance := {} # Projectile instance id -> distance last frame

# Bats back a fireball (or any deflectable shot) closing in, and rolls out of the way of
# anything else. True when it did something this frame.
func _answer_shot(room: Room, feet: Vector2) -> bool:
	var body := Game.player.global_position
	for node in room.get_children():
		var shot := node as Projectile
		if shot == null || !shot.hostile_to_player:
			continue
		var id := shot.get_instance_id()
		var distance := body.distance_to(shot.global_position)
		var closing := distance < float(_shot_distance.get(id, INF))
		_shot_distance[id] = distance
		if !closing || distance > 40:
			continue
		var to_shot := shot.global_position - body
		if shot.deflectable && Game.player.can_swing() && _rng.randf() < 0.8:
			_face(to_shot)
			_pulse(&"melee_attack")
			_note("bat back %s" % shot.name)
			return true
		if _rng.randf() < 0.5:
			_set_move(to_shot.orthogonal().normalized())
			_pulse(&"roll")
			_note("roll from %s" % shot.name)
			return true
	return false

func _enter_room(room: Room, now: float) -> void:
	_room = room
	_room_since = now
	_locked_empty_since = -1.0
	_door = -1
	_enemy_track.clear()
	_counts.rooms_entered += 1
	var path := room.scene_file_path
	_rooms_seen[path] = int(_rooms_seen.get(path, 0)) + 1
	if room.room_id == Constants.BOSS_ROOM:
		_counts.boss_fights += 1
	_log("entered room %s" % _room_label())

func _fight(room: Room, enemy: Enemy, feet: Vector2, now: float) -> void:
	var enemy_feet := enemy.feet_position()
	var to_enemy := enemy_feet - feet
	_react_to_twinkle(enemy, to_enemy, now)
	if _parry_at > 0 && now >= _parry_at:
		_parry_at = -1.0
		_face(to_enemy)
		_pulse(&"melee_attack")
		_note("parry attempt")
	var distance := to_enemy.length()
	if distance <= SWING_RANGE:
		_set_move(Vector2.ZERO)
		_face(to_enemy)
		if Game.player.can_swing() && _rng.randf() < 0.5:
			if _rng.randf() < 0.08:
				_hold(&"melee_attack") # Held: a spin attack once it charges
				_spin_release_at = now + _rng.randf_range(0.6, 1.6)
				_note("spin charge")
			else:
				_pulse(&"melee_attack")
				_note("swing")
		elif _rng.randf() < 0.01:
			_pulse(&"roll")
			_note("roll")
		return
	# Line up on the axis it's mostly on, a little way off, and walk in.
	var axis := Vector2(signf(to_enemy.x), 0) if absf(to_enemy.x) > absf(to_enemy.y) else Vector2(0, signf(to_enemy.y))
	var aligned := absf(to_enemy.x if axis.y != 0 else to_enemy.y) < 8.0
	if aligned && distance > 60 && _rng.randf() < 0.03 && Game.arrows > 0:
		_face(to_enemy)
		if _rng.randf() < 0.3:
			_hold(&"ranged_attack") # Charged shot
			get_tree().create_timer(_rng.randf_range(0.5, 1.2), true, false, true).timeout.connect(_release.bind(&"ranged_attack"))
			_note("charged shot")
		else:
			_pulse(&"ranged_attack")
			_note("shot")
		return
	_walk_to(room, enemy_feet - axis * APPROACH_GAP, feet, now)

# A twinkle warns of an attack. A normal one is parried by swinging in its window (the bot
# aims for it with a random delay, so it also tries early and late); a red one can't be,
# so it rolls through it, which sets up a daze from behind.
func _react_to_twinkle(enemy: Enemy, to_enemy: Vector2, now: float) -> void:
	var twinkled: int = enemy._twinkled_at
	var id := enemy.get_instance_id()
	if twinkled < 0 || _seen_twinkles.get(id, -1) == twinkled:
		return
	_seen_twinkles[id] = twinkled
	if to_enemy.length() > 90:
		return
	if enemy._unparryable:
		if _rng.randf() < 0.7:
			_set_move(to_enemy.normalized())
			_pulse(&"roll")
			_note("roll through red attack")
	elif _rng.randf() < 0.75:
		_parry_at = now + _rng.randf_range(0.0, 0.35)

func _hit_thing(room: Room, thing: Node2D, feet: Vector2) -> void:
	var to_thing := thing.global_position - feet
	if to_thing.length() <= SWING_RANGE - 4:
		_set_move(Vector2.ZERO)
		_face(to_thing)
		if Game.player.can_swing():
			_pulse(&"melee_attack")
			_note("swing at " + thing.name)
		return
	_walk_to(room, thing.global_position + Vector2(0, 14), feet, _now())

# Chests not yet opened and switches not yet hit.
func _next_interactable(room: Room, feet: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in room.find_children("*", "Node2D", true, false):
		var script: Script = node.get_script()
		var wanted: bool = (script == CHEST_SCRIPT && !node.get("open")) \
			|| (script == SWITCH_SCRIPT && !node.get("activated"))
		if !wanted:
			continue
		var d := feet.distance_to((node as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _head_for_exit(room: Room, feet: Vector2, now: float) -> void:
	if _door < 0 || !room.doors[_door]:
		_door = _pick_door(room)
	if _door < 0:
		_bot_limit("no_exit", "Found no door to leave room %s by" % room.scene_file_path.get_file())
		_wander(room, feet, now)
		return
	_intent("leave by the %s door" % DOOR_NAMES[_door])
	var door_cell: Vector2i = room.door_cells[_door]
	var inside := door_cell - DOOR_VECTORS[_door]
	if _door == Room.Door.TOP:
		inside = door_cell + Vector2i.DOWN
	var inside_point := room.tiles.to_global(room.tiles.map_to_local(inside))
	var lane := Vector2(DOOR_VECTORS[_door])
	# Lined up across the doorway: walk straight out; otherwise get to the cell inside it.
	var off := inside_point - feet
	var across := off - lane * off.dot(lane)
	if across.length() < 4.0 && off.dot(lane) <= ARRIVE:
		_set_move(lane + across * 0.2)
	else:
		_walk_to(room, inside_point, feet, now)

func _pick_door(room: Room) -> int:
	var unvisited: Array[int] = []
	var visited: Array[int] = []
	for door in 4:
		if !room.doors[door]:
			continue
		if room.room_id == Constants.START_ROOM && door == Room.Door.LEFT:
			if _rng.randf() < _opt_f("boss", 0.1):
				return door # The boss door
			continue
		if room.room_id == Constants.END_ROOM && door == Room.Door.TOP:
			if Game.keys >= Room.keys_to_finish():
				return door # The gate to the next floor
			continue
		var next := _neighbour(room, door)
		if next == null:
			continue
		(visited if next.visited else unvisited).append(door)
	if !unvisited.is_empty():
		return unvisited[_rng.randi() % unvisited.size()]
	if !visited.is_empty():
		return visited[_rng.randi() % visited.size()]
	return -1

func _neighbour(room: Room, door: int) -> Room:
	var target := room.position + Vector2(DOOR_VECTORS[door]) * Constants.ROOM_SIZE
	for other: Room in Game.overworld.rooms_by_id.values():
		if other.position.distance_to(target) < 8.0:
			return other
	return null

func _wander(room: Room, feet: Vector2, now: float) -> void:
	if now >= _random_until:
		_random_until = now + _rng.randf_range(0.4, 1.2)
		_random_dir = _safe_direction(room, feet)
	_set_move(_random_dir)

# A random direction whose next couple of cells are open floor, so wandering and wiggling
# loose don't walk the bot into pits (falling in is tested by knockback and chaos instead).
func _safe_direction(room: Room, feet: Vector2) -> Vector2:
	var nav := room.nav()
	var from := room.to_local(feet)
	for i in 12:
		var dir := Vector2.from_angle(_rng.randf() * TAU)
		if nav.is_open(from + dir * 14) && nav.is_open(from + dir * 28):
			return dir
	return Vector2.ZERO

func _walk_to(room: Room, point: Vector2, feet: Vector2, now: float) -> void:
	if now < _wiggle_until:
		_set_move(_wiggle_dir)
		return
	if feet.distance_to(_last_progress_pos) > 6.0:
		_last_progress_pos = feet
		_last_progress_t = now
	elif now - _last_progress_t > UNSTICK_AFTER:
		_last_progress_t = now
		_wiggle_until = now + 0.5
		_wiggle_dir = _safe_direction(room, feet)
		_bot_limit("unstick", "Walked without getting anywhere and wiggled loose")
		return
	var from := room.to_local(feet)
	var goal := room.to_local(point)
	if !room.nav().is_open(goal):
		var open: Variant = room.nav().nearest_open(goal)
		if open != null:
			goal = open
	var waypoint := room.nav().next_waypoint(from, goal)
	var step := waypoint - from
	_set_move(step if step.length() > ARRIVE * 0.5 else Vector2.ZERO)

func _do_something_random(now: float) -> void:
	var choice := _rng.randi() % 6
	match choice:
		0, 1:
			_random_until = now + _rng.randf_range(0.3, 1.5)
			_random_dir = Vector2.from_angle(_rng.randf() * TAU)
			_note("random walk")
		2:
			_pulse(&"roll")
			_note("random roll")
		3:
			_pulse(&"melee_attack")
			_note("random swing")
		4:
			_pulse(&"ranged_attack")
			_note("random shot")
		5:
			_pulse(&"item_next" if _rng.randf() < 0.5 else &"item_previous")
			_note("cycle item")

func _maybe_use_item() -> void:
	if Game.item_in(Game.item_slot) == Items.Kind.NONE:
		if !Game.items.is_empty() && _rng.randf() < 0.005:
			_pulse(&"item_next")
		return
	if _rng.randf() < 0.002:
		_pulse(&"use_item")
		_note("use item")

# Opens the pause menu now and then, and closes it again a moment later.
func _menu_probe(now: float) -> void:
	if _opt_i("menus", 1) != 1 || now < _next_menu:
		return
	_next_menu = now + _rng.randf_range(30.0, 60.0)
	_tap_now(&"pause")
	_closing_menu_at = now + _rng.randf_range(0.5, 1.5)
	_note("open pause menu")

func _teleport(now: float) -> void:
	_last_teleport = now
	var rooms: Array[Room] = []
	for room: Room in Game.overworld.rooms_by_id.values():
		if !room.visited && room.room_id != Constants.BOSS_ROOM && room != _room:
			rooms.append(room)
	if rooms.is_empty():
		for room: Room in Game.overworld.rooms_by_id.values():
			if room != _room && room.room_id != Constants.BOSS_ROOM:
				rooms.append(room)
	if rooms.is_empty():
		return
	var room := rooms[_rng.randi() % rooms.size()]
	var spot: Variant = room.nav().nearest_open(room.floor_rect.get_center())
	if spot == null:
		_bot_limit("teleport_no_floor", "Found no open floor to teleport into in %s" % room.scene_file_path.get_file())
		return
	var player := Game.player
	player.global_position = room.to_global(spot as Vector2) - Player.FEET
	player.last_tile = player.position
	player.velocity = Vector2.ZERO
	_counts.teleports += 1
	_log("teleported to room %d (%s)" % [room.room_id, room.scene_file_path.get_file()])
	# Walking in through a door is what normally tells everything the room changed.
	if player.current_room != room.room_id:
		player.current_room = room.room_id
		Game.room_entered.emit(room.room_id)
		Game.camera_rig.position = room.position + room.centre

# --- Input ---

func _set_move(direction: Vector2) -> void:
	var want := {
		&"left": direction.x < -0.01 && absf(direction.x) * 10 > AXIS_DEADZONE,
		&"right": direction.x > 0.01 && absf(direction.x) * 10 > AXIS_DEADZONE,
		&"up": direction.y < -0.01 && absf(direction.y) * 10 > AXIS_DEADZONE,
		&"down": direction.y > 0.01 && absf(direction.y) * 10 > AXIS_DEADZONE,
	}
	# Only the main axis of a nearly straight line, so the player doesn't zigzag.
	if direction != Vector2.ZERO:
		var n := direction.normalized()
		if absf(n.x) < 0.3:
			want[&"left"] = false
			want[&"right"] = false
		if absf(n.y) < 0.3:
			want[&"up"] = false
			want[&"down"] = false
	for action: StringName in MOVE_ACTIONS:
		if _pulses.has(action):
			continue
		if want[action] && !Input.is_action_pressed(action):
			Input.action_press(action)
		elif !want[action] && Input.is_action_pressed(action):
			Input.action_release(action)

# Turns to face `direction` for this frame's swing or shot.
func _face(direction: Vector2) -> void:
	var horizontal := absf(direction.x) > absf(direction.y)
	var action: StringName
	if horizontal:
		action = &"right" if direction.x > 0 else &"left"
	else:
		action = &"down" if direction.y > 0 else &"up"
	_set_move(Vector2.ZERO)
	_pulse(action, 1)

func _pulse(action: StringName, frames := 2) -> void:
	_pulses[action] = frames
	Input.action_press(action)
	_actions[str(action)] = int(_actions.get(str(action), 0)) + 1

func _hold(action: StringName) -> void:
	_held[action] = true
	Input.action_press(action)
	_actions[str(action)] = int(_actions.get(str(action), 0)) + 1

func _release(action: StringName) -> void:
	_held.erase(action)
	Input.action_release(action)

# For menus: a real input event, press then release, since menus read events (_input)
# rather than polling Input like the player does.
func _tap_now(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	get_tree().create_timer(0.05, true, false, true).timeout.connect(func() -> void:
		var release := InputEventAction.new()
		release.action = action
		release.pressed = false
		Input.parse_input_event(release))
	_actions[str(action)] = int(_actions.get(str(action), 0)) + 1

func _apply_pulses() -> void:
	for action: StringName in _pulses.keys():
		_pulses[action] -= 1
		if _pulses[action] <= 0:
			_pulses.erase(action)
			if !_held.has(action):
				Input.action_release(action)

func _release_all() -> void:
	_pulses.clear()
	_held.clear()
	_spin_release_at = -1.0
	for action: StringName in MOVE_ACTIONS + ([&"melee_attack", &"ranged_attack", &"roll", &"use_item"] as Array[StringName]):
		if Input.is_action_pressed(action):
			Input.action_release(action)

func _note(what: String) -> void:
	_recent.append("%.1f %s" % [_now(), what])
	if _recent.size() > 8:
		_recent.pop_front()

# --- Helpers ---

func _living_enemies(room: Room, only_counting: bool) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for node in room.find_children("*", "Enemy", true, false):
		var enemy := node as Enemy
		if enemy.is_queued_for_deletion() || enemy.health <= 0 || !enemy.visible:
			continue
		if only_counting && !enemy.counts_towards_clearing():
			continue
		out.append(enemy)
	return out

func _nearest(nodes: Array[Enemy], from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in nodes:
		var d := from.distance_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _enemy_name(enemy: Enemy) -> String:
	var file := enemy.scene_file_path.get_file().get_basename()
	return file if file != "" else enemy.get_class()

func _animation_of(enemy: Enemy) -> String:
	var sprite := enemy.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	return str(sprite.animation) if sprite != null else ""

func _in_wall(point: Vector2, exclude: RID) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = WALL_MASK
	query.exclude = [exclude]
	return !get_viewport().world_2d.direct_space_state.intersect_point(query, 1).is_empty()

func _finite(v: Vector2) -> bool:
	return is_finite(v.x) && is_finite(v.y)

func _room_label() -> String:
	if Game.player == null || Game.overworld == null:
		return "-"
	var room := Game.room_by_id(Game.player.current_room)
	if room == null:
		return str(Game.player.current_room)
	return "%d:%s" % [room.room_id, room.scene_file_path.get_file().get_basename()]

func _shot_due(now: float) -> bool:
	var every := _opt_f("shots", 0.0)
	if !_windowed || every <= 0 || now < _next_shot:
		return false
	_next_shot = now + every
	return true

func _screenshot(label: String) -> String:
	if !_windowed:
		return ""
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return ""
	var path := _out.path_join("%s.png" % label)
	image.save_png(path)
	return path

func _log(line: String) -> void:
	var text := "[%7.2f] %s" % [_now(), line]
	if _events != null:
		_events.store_line(text)
		_events.flush()

# --- Report ---

func _finish() -> void:
	set_physics_process(false)
	_release_all()
	_drain_errors()
	if _samples.size() >= 2:
		var growth: int = _samples.back().orphans - _samples[0].orphans
		if growth > ORPHAN_GROWTH:
			_anomalies["orphan_growth"] = {kind = "orphan_growth", severity = "potential", count = 1,
				message = "Orphan nodes grew by %d over the run (%d -> %d): something is removed from the tree but never freed" % [growth, _samples[0].orphans, _samples.back().orphans],
				first_t = 0.0, last_t = _now(), context = {}, screenshot = ""}
	for room: String in _long_frames:
		var entry: Dictionary = _long_frames[room]
		if entry.worst > 0.25 || entry.count > 20:
			_anomalies["slow_frames_" + room] = {kind = "slow_frames", severity = "potential", count = entry.count,
				message = "%d physics frames over %dms in room %s (worst %dms)" % [entry.count, int(LONG_FRAME * 1000), room, int(entry.worst * 1000)],
				first_t = 0.0, last_t = _now(), context = {}, screenshot = ""}
	var enemies_met := {}
	for key: String in _enemies_seen:
		if !key.is_valid_int():
			enemies_met[key] = _enemies_seen[key]
	var report := {
		options = options,
		seconds = snappedf(_now(), 0.1),
		windowed = _windowed,
		anomalies = _anomalies.values(),
		bot_limits = _bot_limits.values(),
		moments = _moments,
		coverage = {
			floors = _floors,
			rooms_seen = _rooms_seen,
			enemies_met = enemies_met,
			enemies_killed = _enemies_killed,
			moments_by_kind = _moment_counts,
			actions = _actions,
			counts = _counts,
		},
		samples = _samples,
	}
	var file := FileAccess.open(_out.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	_write_summary(report)
	print("PLAYTEST DONE: %d anomalies, %d rooms entered, %d deaths -> %s" % [_anomalies.size(),
		_counts.rooms_entered, _counts.deaths, _out])
	_log("playtest finished")
	get_tree().paused = false
	get_tree().quit(0)

func _write_summary(report: Dictionary) -> void:
	var lines: Array[String] = ["# Playtest %s" % _out.get_file(), "",
		"Options: `%s`, %.0fs, %s" % [JSON.stringify(options), report.seconds, "windowed" if _windowed else "headless"], ""]
	lines.append("## Anomalies (%d)" % _anomalies.size())
	var sorted: Array = _anomalies.values()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.severity == "bug") && (b.severity != "bug"))
	for a: Dictionary in sorted:
		lines.append("- **[%s] %s** x%d, first at %.1fs in %s%s" % [a.severity, a.kind, a.count, a.first_t,
			a.context.get("room", "-"), (" (screenshot: %s)" % a.screenshot.get_file()) if a.screenshot != "" else ""])
		lines.append("  " + str(a.message).replace("\n", "\n  "))
	lines.append("")
	lines.append("## Moments to judge (%d)" % _moments.size())
	for m: Dictionary in _moments:
		lines.append("- %.1fs **%s**: %s%s" % [m.t, m.kind, m.detail,
			(" (shots: %s)" % ", ".join(m.shots)) if !m.shots.is_empty() else ""])
	lines.append("")
	lines.append("## Bot limits")
	for l: Dictionary in _bot_limits.values():
		lines.append("- %s (x%d)" % [l.message, l.count])
	lines.append("")
	lines.append("## Coverage")
	lines.append("- Counts: %s" % JSON.stringify(_counts))
	lines.append("- Rooms (%d distinct): %s" % [_rooms_seen.size(), ", ".join(_rooms_seen.keys().map(func(p: String) -> String: return p.get_file().get_basename()))])
	lines.append("- Enemies met: %s" % JSON.stringify(report.coverage.enemies_met))
	lines.append("- Enemies killed: %s" % JSON.stringify(_enemies_killed))
	lines.append("- Inputs: %s" % JSON.stringify(_actions))
	var file := FileAccess.open(_out.path_join("summary.md"), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
