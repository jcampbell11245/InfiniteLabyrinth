class_name Tutorial
extends Node

# Runs the tutorial's script: what the merchant says and what it unlocks. Overworld adds one
# when it builds the tutorial (F3 on the title screen).
#
# Talking to the merchant in the start room gets WELCOME (Merchant says it); once it's moved
# on, the start room's lever-locked door opens. Walking into the first room has him speak up
# about the minimap, though he isn't there, with a Spotlight on it, and opening that room's chest has him explain
# the key. His remote lines wait for the player to finish walking through a doorway, so the
# box doesn't freeze them mid-step, and for the room to be mostly faded in
# (ROOM_LINE_FADE), so it's in view before the game pauses.
#
# The second room is the parry lesson, round a TutorialGoblin that can't hurt the player
# or be beaten out of turn; the room stays locked until it's dead. Walking in, he tells the
# player to attack it (GOBLIN). It blocks; he says to parry instead (NOT_LIKE_THAT), and once
# that's moved on it starts attacking. The moment its parry star shows, the game freezes
# with a Spotlight on the star and STRIKE_NOW; pressing attack (or moving the line on) lets
# the game go, and the goblin stays held in its parry window until it's parried. Then
# DAZED, and the player finishes it off.
#
# The third room teaches double attacks, round another TutorialGoblin (double_lesson) that
# comes at the player as they walk in. Parrying its first swing starts its second and has
# him say MULTIPLE_PARRIES; parrying that one dazes it, and the room opens once it's dead.
# Its swings land if they aren't parried, but cost the player nothing (there's no timer).
#
# The fourth room teaches the spin attack, round three TutorialGoblins (rush_lesson).
# Walking in, he warns of group attacks and says how to spin (GROUP_RUSH); once that's
# moved on they all rush the player at once. A spin catching them mid-swing dazes them for
# good, and the room opens once they're dead. A rush the player doesn't spin through comes
# again, with whoever isn't dazed, for as long as at least two are left to rush.
#
# The fifth room has a line of pitfalls across it, one tile wide, between its doors.
# Walking in, he tells the player how to roll over it (ROLL).
#
# The sixth room teaches rolling through attacks, round a TutorialKnight whose every swing
# is the red heavy attack, which can't be parried. The moment its first red star shows, the
# game freezes with a Spotlight on the star and ROLL_THROUGH; pressing roll (or moving the
# line on) lets the game go, and the same press rolls. Struck from behind, the knight is
# dazed for good, and the room opens once it's dead.
#
# The seventh room teaches deflecting, round a TutorialWizard. Walking in, he says to hit its
# fireballs back (DEFLECT); once that's moved on it starts casting. It never bats one back,
# and the first fireball the player returns finishes it, opening the room.
#
# Walking into the end room without the key to open its gate (they didn't open the first
# room's chest) has him say MISSED_CHEST, every time.

const WELCOME: Array[String] = [
	"Welcome to Infinite Labyrinth. [insert story]",
	"I will guide you through some of the basics.",
]
const MINIMAP: Array[String] = [
	"Take a look at your minimap.",
	"You can see the starting and ending rooms in green. Chest rooms are highlighted in yellow.",
]
const KEY: Array[String] = [
	"Oh good, a key!",
	"Normally you'll need two of these to unlock the end door, but for now one will do.",
]
const GOBLIN := "A goblin! Quick, use %s to attack it!" # %s: the attack button
const NOT_LIKE_THAT: Array[String] = ["Not like that! Wait for the right moment then parry its attack!"]
const STRIKE_NOW: Array[String] = ["Strike now!"]
const DAZED: Array[String] = ["Quick, while he's dazed!"]
const ROLL := "You can roll over gaps by pressing %s" # %s: the roll button
const MULTIPLE_PARRIES: Array[String] = ["Sometimes you'll need to parry multiple times to stun an enemy"]
const ROLL_THROUGH: Array[String] = ["Some attacks can't be parried. Roll through it and strike from behind to daze it!"]
const DEFLECT: Array[String] = ["Some projectiles can be deflected by hitting them! Try it now"]
const MISSED_CHEST: Array[String] = ["I think you missed a chest from earlier"]
const GROUP_RUSH := "Sometimes groups of enemies will attack you at once!"
const SPIN := "Hold %s to charge a spin attack and release!" # %s: the attack button

const MINIMAP_ROOM := 0 # Room id of the first tutorial room, which holds the chest
const PARRY_ROOM := 1 # Room id of the second, with the lesson goblin
const DOUBLE_PARRY_ROOM := 2 # Room id of the third, with the double attack goblin
const RUSH_ROOM := 3 # Room id of the fourth, with the goblin pack
const ROLL_ROOM := 4 # Room id of the fifth, with the line of pitfalls
const KNIGHT_ROOM := 5 # Room id of the sixth, with the heavy attack knight
const WIZARD_ROOM := 6 # Room id of the seventh, with the wizard
const KEY_LINE_DELAY := 0.6 # Seconds after the chest opens, so the key is seen popping out
const MINIMAP_NODE := "MinimapLayer/Minimap" # Under the GameCamera
const ROOM_LINE_FADE := 0.75 # How far a room has faded in (0 to 1) before he speaks there

var _dialogue: DialogueBox
var _said := {} # Lines already said, so each is said once
# Lines waiting to be said, in order, once the player is free to hear them: each
# {"lines": Array[String], "wait": game seconds before they may start, counted once the
# player's room is mostly faded in, "before": Callable called as they start (or invalid),
# "then": Callable}.
var _queue: Array[Dictionary] = []
var _then := Callable() # Called once the lines being said are moved on
var _spotlight: Spotlight
var _freeze_action := "" # The action that lets a frozen, spotlit moment go, and is done then; "" for none
var _goblin: TutorialGoblin
var _double_goblin: TutorialGoblin
var _wizard: Enemy # A TutorialWizard (no class_name; see there)
var _pack: Array[TutorialGoblin] = [] # The group rush lesson's goblins

# The name of `action`'s button on the device the player last used, for GOBLIN and ROLL.
static func button_name(action: String) -> String:
	if InputGlyphs.device() == InputGlyphs.Device.KEYBOARD:
		return Bindings.key_name(Bindings.key_for(action))
	return Bindings.pad_label(action)

func _ready() -> void:
	# Runs while paused, to let a press end a frozen, spotlit moment (STRIKE_NOW, ROLL_THROUGH).
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = Merchant.SHOP_LAYER
	add_child(layer)
	_dialogue = DialogueBox.new()
	layer.add_child(_dialogue)
	_dialogue.finished.connect(_on_dialogue_finished)
	Game.room_entered.connect(_on_room_entered)

	var start := Game.room_by_id(Constants.START_ROOM)
	(start.get_node("Merchant") as Merchant).talked.connect(start.release_doors)
	var chest := Game.room_by_id(MINIMAP_ROOM).get_node_or_null("Chest")
	if chest != null:
		chest.opened.connect(_say_once.bind("key", KEY, KEY_LINE_DELAY))
	_goblin = Game.room_by_id(PARRY_ROOM).get_node_or_null("Goblin") as TutorialGoblin
	if _goblin != null:
		_goblin.guarded.connect(_say_once.bind("not like that", NOT_LIKE_THAT, 0.0, _goblin.start_attacking))
		_goblin.twinkled.connect(_freeze_on.bind("strike", STRIKE_NOW, "melee_attack"))
		_goblin.dazed.connect(_say_once.bind("dazed", DAZED))
	_double_goblin = Game.room_by_id(DOUBLE_PARRY_ROOM).get_node_or_null("Goblin") as TutorialGoblin
	if _double_goblin != null:
		_double_goblin.followed_up.connect(_say_once.bind("multiple parries", MULTIPLE_PARRIES))
	var knight := Game.room_by_id(KNIGHT_ROOM).get_node_or_null("Knight") as TutorialKnight
	if knight != null:
		knight.twinkled.connect(_freeze_on.bind("roll through", ROLL_THROUGH, "roll"))
	_wizard = Game.room_by_id(WIZARD_ROOM).get_node_or_null("Wizard") as Enemy
	for child in Game.room_by_id(RUSH_ROOM).get_children():
		if child is TutorialGoblin && (child as TutorialGoblin).rush_lesson:
			_pack.append(child)

func _process(delta: float) -> void:
	if get_tree().paused || _queue.is_empty():
		return
	var player := Game.player
	if player == null || player.in_transition || _dialogue.visible:
		return
	var room := Game.room_by_id(player.current_room)
	if room != null && room.fade_in_progress() < ROOM_LINE_FADE:
		return
	var next: Dictionary = _queue[0]
	next["wait"] = float(next["wait"]) - delta
	if float(next["wait"]) > 0.0:
		return
	_queue.pop_front()
	_then = next["then"]
	var before: Callable = next["before"]
	if before.is_valid():
		before.call()
	_say_now(next["lines"])

# Pressing the frozen moment's action lets the game go, and the same press does it (the
# press came while paused, so the player didn't see it): attack swings, roll rolls.
func _input(event: InputEvent) -> void:
	if _spotlight == null || _freeze_action == "" || !_dialogue.visible 			|| !event.is_action_pressed(_freeze_action):
		return
	var action := _freeze_action # Closing the box clears it
	_dialogue.close()
	if action == "melee_attack":
		Game.player.queue_swing()
	elif action == "roll":
		Game.player.queue_roll()

# True while the merchant has something to say or is saying it.
func is_speaking() -> bool:
	return _dialogue.visible || !_queue.is_empty()

# Queues `lines` to say once, `delay` game seconds from now, calling `before` just as they
# start (to light something up) and `then` once they've been moved on. A line already said
# (by `id`) isn't said again.
func _say_once(id: String, lines: Array[String], delay := 0.0, then := Callable(),
		before := Callable()) -> void:
	if _said.has(id):
		return
	_said[id] = true
	_say(lines, delay, then, before)

# Queues `lines` to say, as _say_once does, however often they've been said before.
func _say(lines: Array[String], delay := 0.0, then := Callable(), before := Callable()) -> void:
	_queue.append({"lines": lines, "wait": delay, "then": then, "before": before})

func _say_now(lines: Array[String]) -> void:
	Music.play_through_pause(true)
	_dialogue.say(Merchant.NAME, lines)

func _on_dialogue_finished() -> void:
	Music.play_through_pause(false)
	if _spotlight != null:
		_spotlight.hide_light()
		_spotlight = null
	_freeze_action = ""
	var then := _then
	_then = Callable()
	if then.is_valid():
		then.call()

# A star has just shown at `at`: freeze there, light it up and say `lines`, once (by `id`).
# Pressing `action` lets the game go and does it (see _input).
func _freeze_on(at: Vector2, id: String, lines: Array[String], action: String) -> void:
	if _said.has(id):
		return
	_said[id] = true
	_freeze_action = action
	_spotlight = Spotlight.new()
	add_child(_spotlight)
	_spotlight.show_on(at)
	_say_now(lines)

# Lights up the minimap in the corner of the HUD, for the lines about it.
func _light_minimap() -> void:
	var minimap := Game.camera.get_node_or_null(MINIMAP_NODE) as Control
	if minimap == null:
		return
	_spotlight = Spotlight.new()
	add_child(_spotlight)
	_spotlight.show_on_screen_rect(minimap.get_global_rect())

func _on_room_entered(id: int) -> void:
	if id == MINIMAP_ROOM:
		_say_once("minimap", MINIMAP, 0.0, Callable(), _light_minimap)
	elif id == PARRY_ROOM && _goblin != null:
		var goblin_line: Array[String] = [GOBLIN % button_name("melee_attack")]
		_say_once("goblin", goblin_line)
	elif id == DOUBLE_PARRY_ROOM && _double_goblin != null:
		_double_goblin.start_attacking()
	elif id == ROLL_ROOM:
		var roll_line: Array[String] = [ROLL % button_name("roll")]
		_say_once("roll", roll_line)
	elif id == WIZARD_ROOM && _wizard != null:
		_say_once("deflect", DEFLECT, 0.0, Callable(_wizard, "start_attacking"))
	elif id == RUSH_ROOM && !_pack.is_empty():
		var lines: Array[String] = [GROUP_RUSH, SPIN % button_name("melee_attack")]
		_say_once("group rush", lines, 0.0, _rush)
	elif id == Constants.END_ROOM && Game.keys < Room.keys_to_finish():
		_say(MISSED_CHEST)

# The pack starts attacking, all rushing in together as soon as they're in the fight.
func _rush() -> void:
	for goblin in _pack:
		if is_instance_valid(goblin):
			goblin.start_attacking()
	var coordinator := AttackCoordinator.for_room(Game.room_by_id(RUSH_ROOM))
	coordinator.rush_ended.connect(_rush_again.bind(coordinator))
	_rush_again(coordinator)

# Rushes again with every goblin of the pack still standing and not yet dazed, if there are
# enough for a group rush; a lone one is left to fight as usual.
func _rush_again(coordinator: AttackCoordinator) -> void:
	var left := 0
	for goblin in _pack:
		if is_instance_valid(goblin) && goblin.health > 0 && goblin.stage != TutorialGoblin.Stage.DAZED:
			left += 1
	if left >= Tuning.group_rush_min:
		coordinator.rush_when(left)
