extends Node

# Game-wide state and signals for the running floor, plus references to the long-lived
# nodes of the Overworld so other scripts don't have to walk the scene tree to find them.
# Overworld registers itself when it enters the tree.

signal room_entered(room_id: int) # The player walked into a room
signal coins_collected(amount: int) # Coins picked up, rather than spent or handed out
signal enemy_killed # A foe that counts towards clearing its room died
signal boss_defeated
signal floor_cleared # The end room's exit was taken and the next floor begins
signal coins_changed(coins: int)
signal keys_changed(keys: int)
signal arrows_changed(arrows: int)
signal arrows_empty # Tried to shoot with no arrows left
signal secondary_equipped(kind: int) # The secondary in use changed, e.g. in the shop
signal time_lost(seconds: float, fatal: bool) # Taken off the level timer by damage
signal time_gained(seconds: float) # Added to the level timer, e.g. by collecting a chest key
signal fatal_countdown_finished # The timer has shown a killing hit draining it to 0:00
signal player_died
signal item_selected(slot: int) # The highlighted box on the item bar moved
signal item_used(slot: int, kind: Items.Kind) # The item in that box did its thing and is gone
signal item_refused(slot: int) # Use pressed on an empty box, or on an item that would do nothing
signal items_changed # What's in the item bar's boxes changed
signal room_marked(room_id: int) # A metal detector showed this key room on the minimap
signal choosing_item_changed(choosing: bool) # The shop is (or stopped) asking for a box to replace

enum Purchase { BOUGHT, TOO_POOR, BAR_FULL, SAME_ITEM, MAXED } # What came of trying to buy something

var coins := 0 # Banked into SaveData when the floor ends
var keys := 0 # Held now; Tuning.keys_to_finish open the end room
# Spare keys from the floor just finished, added to the next floor's when it starts. Only
# set between finishing a floor and the next one starting, so a death or a new run gets none.
var carried_keys := 0
var arrows := 0 # Left to shoot; refilled to Tuning.start_arrows each floor
var secondary := 0 # Equipped Secondary.Kind, mirrored from SaveData while a floor runs
var item_slot := 0 # Highlighted box on the item bar, 0 to Tuning.item_slots - 1
var items: Array[Items.Kind] = [] # What's in each box of the item bar
var choosing_item := false # The shop wants the player to pick a box on the item bar
# The items left when the floor just finished, handed to the next one like carried_keys:
# a death or a new run starts with an empty bar.
var carried_items: Array[Items.Kind] = []

# Keys given at the start of each floor and the floor a new run starts on are
# Tuning.start_keys and Tuning.start_floor (debug menu, F2).

var overworld: Overworld
var player: Player
var camera_rig: CharacterBody2D
var camera: ShakeCamera

func register(world: Overworld) -> void:
	overworld = world
	player = world.get_node("Player")
	camera_rig = world.get_node("CameraRig")
	camera = camera_rig.get_node("Camera2D")
	coins = SaveData.coins
	keys = Tuning.start_keys + carried_keys
	carried_keys = 0
	arrows = Tuning.start_arrows
	secondary = SaveData.equipped_secondary
	items = carried_items.duplicate()
	carried_items = []
	items_changed.emit()

func unregister(world: Overworld) -> void:
	if overworld == world:
		overworld = null
		player = null
		camera_rig = null
		camera = null

# Every unused item is lost when the player dies. GameOver calls this once its card has
# been shown, so the bar keeps showing them until then.
func discard_items() -> void:
	items.clear()
	items_changed.emit()

func room_by_id(id: int) -> Room:
	return overworld.rooms_by_id.get(id)

func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)

# Coins found on the floor, as opposed to ones spent (a negative amount) or set by the
# debug menu. Records the pickup and then adds them as usual.
func collect_coins(amount: int) -> void:
	add_coins(amount)
	coins_collected.emit(amount)

# The floor is done: the keys the end room took are spent, the rest wait for the next floor.
# `record` is false for the debug menu's next-floor shortcut, which isn't a floor cleared.
func finish_floor(record := true) -> void:
	carried_keys = maxi(keys - Tuning.keys_to_finish, 0)
	carried_items = items.duplicate()
	if record:
		floor_cleared.emit()

func add_keys(amount: int) -> void:
	keys += amount
	keys_changed.emit(keys)

func add_arrows(amount: int) -> void:
	arrows = maxi(arrows + amount, 0)
	arrows_changed.emit(arrows)

# Moves the item bar's highlight by `step` boxes, wrapping round at either end.
func cycle_item(step: int) -> void:
	item_slot = posmod(item_slot + step, maxi(Tuning.item_slots, 1))
	item_selected.emit(item_slot)

# The item in box `slot`, or NONE for an empty box (or one past the end of `items`).
func item_in(slot: int) -> Items.Kind:
	return items[slot] if slot >= 0 && slot < items.size() else Items.Kind.NONE

# The first empty box on the item bar, or -1 when every box is full.
func free_slot() -> int:
	for slot in maxi(Tuning.item_slots, 1):
		if item_in(slot) == Items.Kind.NONE:
			return slot
	return -1

# Buys `kind` for Items.price coins into the first empty box, if the player can pay and
# has room. The coins are banked with the rest when the floor ends (Overworld.reset_world).
func buy_item(kind: Items.Kind) -> Purchase:
	var cost := Items.price(kind)
	if coins < cost:
		return Purchase.TOO_POOR
	var slot := free_slot()
	if slot < 0:
		return Purchase.BAR_FULL
	if items.size() <= slot:
		items.resize(slot + 1) # New boxes are NONE, empty
	items[slot] = kind
	add_coins(-cost)
	items_changed.emit()
	return Purchase.BOUGHT

# Throws away what's in box `slot` and buys `kind` into it, if the player can pay. Swapping
# an item for another of the same kind would only cost coins, so it's refused.
func replace_item(slot: int, kind: Items.Kind) -> Purchase:
	if item_in(slot) == kind:
		return Purchase.SAME_ITEM
	var cost := Items.price(kind)
	if coins < cost:
		return Purchase.TOO_POOR
	if items.size() <= slot:
		items.resize(slot + 1)
	items[slot] = kind
	add_coins(-cost)
	items_changed.emit()
	return Purchase.BOUGHT

func set_choosing_item(choosing: bool) -> void:
	choosing_item = choosing
	choosing_item_changed.emit(choosing)

# Uses the highlighted item. It's only used up if it did something (see Items.use).
func use_item() -> void:
	var kind := item_in(item_slot)
	if kind == Items.Kind.NONE || !Items.use(kind):
		item_refused.emit(item_slot)
		return
	items[item_slot] = Items.Kind.NONE
	item_used.emit(item_slot, kind)
	items_changed.emit()
