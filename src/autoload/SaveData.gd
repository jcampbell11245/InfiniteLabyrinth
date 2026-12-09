extends Node

# Persistent progress, stored in one ConfigFile. Read the fields directly and call
# save() after changing them.

const PATH := "user://save.cfg"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const MIN_AUDIBLE_VOLUME := 0.001
const DEFAULT_SECONDARY := 0 # Secondaries.Kind.BOW; kept here to avoid a class cycle
const MAX_SECONDARY := 3 # Secondaries.Kind.AXE; ditto

var floor_number := 1
var coins := 0
var time_level := 0 # Extra seconds on the level timer
var looting_level := 0 # Extra coins per kill
# Lifetime gameplay records, shown on the title screen's Stats page and counted by Stats.
# coins_collected is what was picked up over every run, not the coins held now.
var runs_started := 0
var enemies_killed := 0
var deaths := 0
var coins_collected := 0
var rooms_entered := 0
var floors_cleared := 0
var bosses_defeated := 0
var best_floor := 0
var seconds_played := 0
# Secondary kinds bought so far and the one in use. The bow is owned from the start; the
# other kinds are ints here so this autoload doesn't have to depend on Secondaries.
var owned_secondaries: Array[int] = [DEFAULT_SECONDARY]
var equipped_secondary := DEFAULT_SECONDARY
var music_volume := 1.0 # Linear volume from 0 (muted) to 1 (full)
var sfx_volume := 1.0 # Linear volume from 0 (muted) to 1 (full)
# Persistent input choices, owned by the Bindings autoload: action -> {key, button}
var bindings := {}
# Testing aid, debug builds only: when above 0, the level timer starts at this many
# seconds instead of the upgrade-based limit. Set it by hand in the save file under
# [debug] time_limit; it survives saves and is ignored by exported release builds.
var debug_time_limit := 0
# Tests turn this off so changing a slider never overwrites the developer's save file.
var write_to_disk := true
# Testing aid: counts save attempts even when writes are disabled.
var save_calls := 0

func _ready() -> void:
	load_from_disk()
	apply_audio_settings()

func load_from_disk() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	floor_number = file.get_value("progress", "floor", floor_number)
	coins = file.get_value("progress", "coins", coins)
	time_level = file.get_value("upgrades", "time", time_level)
	looting_level = file.get_value("upgrades", "looting", looting_level)
	# Old saves have no stats section, so they start every record at zero.
	runs_started = file.get_value("stats", "runs_started", runs_started)
	enemies_killed = file.get_value("stats", "enemies_killed", enemies_killed)
	deaths = file.get_value("stats", "deaths", deaths)
	coins_collected = file.get_value("stats", "coins_collected", coins_collected)
	rooms_entered = file.get_value("stats", "rooms_entered", rooms_entered)
	floors_cleared = file.get_value("stats", "floors_cleared", floors_cleared)
	bosses_defeated = file.get_value("stats", "bosses_defeated", bosses_defeated)
	best_floor = file.get_value("stats", "best_floor", best_floor)
	seconds_played = file.get_value("stats", "seconds_played", seconds_played)
	# Old saves have no secondaries section, so they keep the bow-only default.
	var saved_owned: Variant = file.get_value("secondaries", "owned", [])
	if saved_owned is Array:
		var valid: Array[int] = []
		for value in saved_owned:
			if value is int && value >= DEFAULT_SECONDARY && value <= MAX_SECONDARY && !valid.has(value):
				valid.append(value)
		if !valid.has(DEFAULT_SECONDARY):
			valid.append(DEFAULT_SECONDARY)
		owned_secondaries = valid
	equipped_secondary = int(file.get_value("secondaries", "equipped", equipped_secondary))
	if equipped_secondary < DEFAULT_SECONDARY || equipped_secondary > MAX_SECONDARY \
			|| !owned_secondaries.has(equipped_secondary):
		equipped_secondary = DEFAULT_SECONDARY
	music_volume = clampf(float(file.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(file.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	var saved_bindings: Variant = file.get_value("controls", "bindings", {})
	if saved_bindings is Dictionary:
		bindings = saved_bindings as Dictionary
	debug_time_limit = file.get_value("debug", "time_limit", debug_time_limit)

# Applies the saved linear sliders to their buses. Muting at zero avoids relying on a
# finite dB approximation for silence.
func apply_audio_settings() -> void:
	_set_bus_volume(MUSIC_BUS, music_volume)
	_set_bus_volume(SFX_BUS, sfx_volume)

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume(MUSIC_BUS, music_volume)

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume(SFX_BUS, sfx_volume)

func _set_bus_volume(bus_name: StringName, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		push_error("Missing audio bus: %s" % bus_name)
		return
	AudioServer.set_bus_mute(bus, is_zero_approx(volume))
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, MIN_AUDIBLE_VOLUME)))

func save() -> void:
	save_calls += 1
	if !write_to_disk:
		return
	var file := ConfigFile.new()
	file.set_value("progress", "floor", floor_number)
	file.set_value("progress", "coins", coins)
	file.set_value("upgrades", "time", time_level)
	file.set_value("upgrades", "looting", looting_level)
	file.set_value("stats", "runs_started", runs_started)
	file.set_value("stats", "enemies_killed", enemies_killed)
	file.set_value("stats", "deaths", deaths)
	file.set_value("stats", "coins_collected", coins_collected)
	file.set_value("stats", "rooms_entered", rooms_entered)
	file.set_value("stats", "floors_cleared", floors_cleared)
	file.set_value("stats", "bosses_defeated", bosses_defeated)
	file.set_value("stats", "best_floor", best_floor)
	file.set_value("stats", "seconds_played", seconds_played)
	file.set_value("secondaries", "owned", owned_secondaries)
	file.set_value("secondaries", "equipped", equipped_secondary)
	file.set_value("audio", "music_volume", music_volume)
	file.set_value("audio", "sfx_volume", sfx_volume)
	file.set_value("controls", "bindings", bindings)
	if debug_time_limit > 0:
		file.set_value("debug", "time_limit", debug_time_limit)
	file.save(PATH)

# Clears progress only. Audio levels and control bindings are preferences, so they survive
# a run reset.
func reset() -> void:
	floor_number = 1
	coins = 0
	time_level = 0
	looting_level = 0
	owned_secondaries = [DEFAULT_SECONDARY]
	equipped_secondary = DEFAULT_SECONDARY
	reset_stats()
	save()

# Clears only the lifetime records on the Stats page. Coins, upgrades, floor progress and
# preferences are left alone. Stats.reset_global() and reset() both use this, so their lists
# can't drift apart.
func reset_stats() -> void:
	runs_started = 0
	enemies_killed = 0
	deaths = 0
	coins_collected = 0
	rooms_entered = 0
	floors_cleared = 0
	bosses_defeated = 0
	best_floor = 0
	seconds_played = 0
