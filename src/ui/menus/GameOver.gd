extends AnimatedSprite2D

# Shown when the player dies: plays the jingle, then shows what the run did and waits for
# Continue, which starts a new run on a fresh floor. Runs while the tree is paused.

const RUN_STATS_TITLE := "THIS RUN"
const CONTINUE_TEXT := "CONTINUE"
const SHOW_TIME := 6.5
# Shown on its own screen layer so walls and neighbouring rooms' covers can't draw over
# it. Whole-number scale so each art pixel lands on whole screen pixels; 12 would make
# the 160x90 frame fill the 1920x1080 screen.
const SHOW_SCALE := 9.0
const LAYER := 10 # Above the HUD's layer

var _stats_panel: StatsPanel
var _continuing := false # Guards against a second press during the restart

func _ready() -> void:
	Game.player_died.connect(_on_player_died)

func _on_player_died() -> void:
	_move_to_screen_layer()
	# Stopped, not left paused, or it plays for a moment when the tree unpauses below.
	Music.stop_all()
	$GameOverSFX.play()
	visible = true
	scale = Vector2.ONE * SHOW_SCALE
	# A death while play-testing a room-creator room isn't part of a run.
	var testing := Game.overworld != null && Game.overworld.is_test()
	# Nor is one before Start (or in the tutorial): those restarts show no run stats.
	var tracking := Stats.is_tracking()
	if !testing:
		SaveData.floor_number = Tuning.start_floor
		if tracking:
			Stats.record_death() # Counts the death, banks the run and saves it
		else:
			SaveData.save()

	await get_tree().create_timer(SHOW_TIME).timeout
	visible = false
	# Lost only now, so the item bar doesn't empty behind the card the moment you die.
	Game.discard_items()
	if testing:
		Game.overworld.leave_test()
		return
	if !tracking:
		get_tree().paused = false
		Game.overworld.reset_world()
		return
	_show_run_stats()

# The run's numbers, in a panel over the frozen game, while the tree stays paused.
func _show_run_stats() -> void:
	_stats_panel = StatsPanel.new()
	_stats_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_stats_panel.size = get_viewport_rect().size
	get_parent().add_child(_stats_panel)
	_stats_panel.closed.connect(_on_continue)
	_stats_panel.show_stats(RUN_STATS_TITLE, Stats.run_rows(), CONTINUE_TEXT)

# Continue: a new run begins on the starting floor, with the same save as before.
func _on_continue() -> void:
	if _continuing:
		return
	_continuing = true
	if _stats_panel != null:
		_stats_panel.queue_free()
		_stats_panel = null
	get_tree().paused = false
	SaveData.floor_number = Tuning.start_floor
	Stats.begin_run() # Before the floor is built, so its start room counts as entered
	Game.overworld.reset_world()

# Reparents onto a CanvasLayer centred on the screen, the first time it's shown.
func _move_to_screen_layer() -> void:
	if get_parent() is CanvasLayer:
		return
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(layer)
	reparent(layer, false)
	position = get_viewport_rect().size / 2
