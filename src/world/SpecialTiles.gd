class_name SpecialTiles
extends TileMap

# The room's special floor tiles (traps, movement tiles and teleporters), painted on a
# TileMap layer of their own named "SpecialTiles" above the floor. Each painted cell's atlas
# column is a Frame; what it was painted with is the tile's kind, and the script swaps the
# frame as the tile changes state (wires sparking, a plate pressed, a floor cracking).
#
# The same layer is the room creator's preview of a design and, in a room, runs the rules.
# The rules only run under a Room (the room creator's preview has its room script taken
# off), and only while the player is in that room. It runs after the player and enemies
# have moved each physics frame (process_physics_priority), then looks at whose feet are on
# which cell:
#
#   Wires     cycle: resting, sparking (the warning), live (shocks whoever is on them).
#             The sparking and live frames are animated (ANIMATIONS), as are a live
#             plate and the slow and fast tiles.
#   Plate     is stepped on, clicks down, then goes live like wires, then re-arms.
#             Swinging the sword into live wires or a live plate breaks it for good. Wires
#             twinkle as they go live. A plate twinkles the floor's parry window before it goes
#             live, as an enemy does before it strikes, and a swing in that window breaks
#             it before it can shock anyone: that's how the player counters a plate they
#             have stepped on (the swing reaches their own cell, SWORD_REACH).
#   Spikes    lie flat until stepped on, then show their tips (the warning) for
#             Tuning.spike_warning_time and stab up. Up, they hurt whoever is on them, on
#             stepping on and again every Tuning.spike_interval, and stay up while anyone
#             is on them; Tuning.spike_up_time after the last one leaves, they go back down.
#   Cracked   cracks when stood on (two frames, deeper halfway), then opens into a pit,
#             then mends. It's whole again whenever the player comes back to the room
#             (mend_cracked_floor).
#   Paste     holds whoever steps in within Tuning.paste_reach of its edge, pulling them back
#             when they stop. It never wears off: the player breaks free with
#             Tuning.paste_rolls_to_escape rolls, counted down by a bar over their head
#             (paste_left), and enemies, which can't roll, stay held. It squelches on
#             catching, creaks when pulled against, and snaps as it pulls back.
#   Slick, Slow, Fast   change how things move while on them; the player and enemies ask
#             speed_factor() and is_slick() themselves.
#   Conveyor  (one for each way) carries whoever stands on it that way at
#             Tuning.conveyor_speed, on top of their own walking, unless paste holds them.
#             Its chevrons scroll at the same speed (conveyor_frame).
#   Simon     white tiles that, in a room cleared by switches (and so with no switches of its
#             own: the room creator keeps them apart), are what opens it. As the player comes
#             in they light up one at a time in a random order (each with its own note), and
#             the player steps on them in that order; each one stepped on right stays lit.
#             The wrong one hurts (Tuning.simon_damage), flashes red, and the same order is
#             shown again from the start. Once all are done they turn green, simon_done is
#             emitted and the room opens (Room.is_cleared asks is_simon_solved). Only the
#             player presses them, by stepping onto one (not rolling over it); a step onto a
#             tile already stepped on right doesn't count. A step while the order is being shown
#             cuts the show short and counts. If the player hasn't stepped on one
#             Tuning.simon_replay_delay seconds after the order was shown, it's shown again.
#   Launcher  a hole in the wall behind a floor cell (the room creator only puts one against a
#             wall, never in front of a door) that shoots an arrow straight out of the wall
#             every Tuning.launcher_interval, starting Tuning.launcher_first_delay after the
#             player comes in. Every launcher in the room shoots together. The arrow (a
#             TrapArrow) hurts the player and breaks on walls and rocks; enemies aren't hit.
#             The cell itself is plain floor to walk on.
#   Poison    drains the player's level countdown by Tuning.poison_drain seconds every second
#             their feet are on it, rolling or not (it's the floor they're over), with no
#             flinch, knockback or invincibility (Player.drain_time). A bar over their head
#             and green motes rising from their feet show it working, and a quiet bubble
#             (slime_hit.wav pitched up) repeats while it does. Enemies aren't touched, so they
#             don't walk round it; the surface bubbles faster while the player is on it.
#   Quicksand slows whoever's on it (Tuning.quicksand_multiplier) and draws the player under:
#             each second on it (not rolling) sinks them 1 / Tuning.quicksand_sink_time of the
#             way, and all the way under they fall as down a pitfall (Player.sink_under). The
#             moment their feet are off it they pop straight back up; a roll neither sinks
#             nor lifts them. How far under they are is per body, not per cell, so a stretch
#             of it sinks them as one. Enemies are only slowed (they walk round it when they can).
#   Bumper    a round pinball bumper standing in its cell, solid like a rock (RoomNav finds it
#             blocked, and projectiles break on it). Whoever runs into it, rolling or not, is
#             knocked back the opposite way to the one they were going (both x and y turned
#             round, so a diagonal run in goes back out diagonally; one not moving is knocked
#             straight out from its middle): the player at Tuning.bumper_knockback
#             through their usual knockback, with no damage, flinch or invincibility, and enemies
#             that walk at Tuning.bumper_enemy_knockback. One touch is one bounce; touching it
#             again once clear bounces again. It squashes the way it was hit, lights up for
#             BUMPER_LIT_TIME and boings.
#   Bars      metal bars: a group of bar cells is a cage, with bars only round its outside
#             (bars_frame), so whatever frame of BARS a room was painted with, the bars are
#             rejoined as it loads. The player and every enemy (flyers too) are stopped at
#             those outside bars, from either side: an enemy placed on a bar cell stands
#             inside the cage, free to move about in it but not out. Projectiles fly through
#             and enemies see through them. Thin bodies on the BARS physics layer run along
#             each outside edge (_add_bars_body): bodies' masks include it, projectiles' and
#             RoomNav's sight checks don't. RoomNav keeps walkers outside from pathing in,
#             and counts a caged enemy cut off from everything outside its cage.
#   Teleport  sends whoever steps on it, and any projectile flying over it, to the next
#             square of the same colour and symbol. Feet go through once their middle is on
#             the square, or a couple of pixels to either side of it (TELEPORT_GRACE), since
#             feet are wider than they are deep: there's no such margin above or below, so
#             walking past along its top or bottom edge doesn't pull anyone in. The square
#             the player would be sent to glows while they're within
#             Tuning.teleport_glow_range of one. Going through squashes the square in
#             the way it was entered and stretches the far one out the same way.
#
# The player's roll keeps them from harm (the hurtbox is off while rolling, as for hits),
# and rolling is the way out of paste. Enemies are hurt and moved the same way, but walk
# round the dangerous tiles when they can (RoomNav reads avoided_cells()).

signal simon_done # The last Simon says tile was stepped on in order; Room opens its doors

# Atlas columns of assets/sprites/tiles/special_tiles.png. A tile is painted with the first
# frame of its kind: one of WIRES to TELEPORT_4, CONVEYOR_UP to CONVEYOR_RIGHT, or SIMON. The other
# frames are only ever shown by the rules. New frames go on the end so the columns rooms are
# painted with never move.
enum Frame {
	WIRES, WIRES_SPARK, WIRES_LIVE, WIRES_BROKEN,
	SPIKES,
	CRACKED, CRACKING, HOLE,
	SLICK,
	PLATE, PLATE_DOWN, PLATE_LIVE, PLATE_BROKEN,
	PASTE,
	SLOW, FAST,
	TELEPORT_1, TELEPORT_2, TELEPORT_3, TELEPORT_4,
	WIRES_SPARK_2, WIRES_SPARK_3, WIRES_SPARK_4, WIRES_SPARK_5, WIRES_SPARK_6,
	WIRES_LIVE_2, WIRES_LIVE_3,
	SPIKES_TIPS, SPIKES_STAB, SPIKES_UP,
	CRACKING_2,
	# The rest of the hand-drawn loops of the tiles above, each running on from its _2 frame
	# (see ANIMATIONS); the numbers say where each run starts, so the runs can't shift.
	PLATE_LIVE_2 = 31, # To 37
	SLOW_2 = 38, # To 50
	FAST_2 = 51, # To 61
	CONVEYOR_UP = 62, CONVEYOR_DOWN, CONVEYOR_LEFT, CONVEYOR_RIGHT,
	# The rest of each conveyor's scroll (CONVEYOR_FRAMES in all), shown by conveyor_frame.
	CONVEYOR_UP_2 = 66, # To 68
	CONVEYOR_DOWN_2 = 69, # To 71
	CONVEYOR_LEFT_2 = 72, # To 74
	CONVEYOR_RIGHT_2 = 75, # To 77
	SIMON = 78, SIMON_LIT, SIMON_WRONG, SIMON_DONE,
	LAUNCHER_UP = 82, LAUNCHER_DOWN, LAUNCHER_LEFT, LAUNCHER_RIGHT,
	POISON = 102, POISON_2, # To 109: its bubbling loop (ANIMATIONS)
	# Columns 118 to 129 are quicksand's: the still frame, then the rest of its ripple loop.
	QUICKSAND = 118,
	QUICKSAND_2 = 119, # To 125
	BUMPER = 110, # Lit, it shows BUMPER_LIT_ART. Columns 111-117 are kept for more bumper art
	# Metal bars, BARS_PIECES frames: BARS plus a mask of the sides with bars next door (1 up,
	# 2 right, 4 down, 8 left), each drawn with bars along its other sides (bars_frame).
	BARS = 86, # To 101
	PASTE_2 = 130, # To 137: the rest of paste's bubbling loop (ANIMATIONS)
}
const BARS_PIECES := 16
# Pixels thick the barrier along a cage's outside edge is, inside the edge cell. Thin, rather
# than following the art (whose front and back fences are 10 px tall), so a one-cell cage
# still has room in it for an enemy's feet.
const BARS_WALL := 2.0
const BARS_FRONT_HEIGHT := 10 # Pixels at the bottom of a bars frame its front fence takes up
# The sides of a cell, in the order of the bars mask's bits.
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
# Each arrow launcher's frame -> the way it shoots (a Direction).
const LAUNCHERS := {
	Frame.LAUNCHER_UP: Direction.UP,
	Frame.LAUNCHER_DOWN: Direction.DOWN,
	Frame.LAUNCHER_LEFT: Direction.LEFT,
	Frame.LAUNCHER_RIGHT: Direction.RIGHT,
}
# Loaded when first needed, not preloaded: Projectile refers back to this script, and a
# preload here would make the two depend on each other as they load.
const TRAP_ARROW := "res://src/projectiles/TrapArrow.tscn"
const LAUNCH_SOUND := preload("res://assets/sfx/shoot1.wav")
const LAUNCH_DB := -8.0
const LAUNCH_PITCH := 0.8
# Pixels in from the wall a launcher's arrow appears, so it starts just out of its slot.
const LAUNCH_INSET := 3.0
# Pixels above a row's middle that arrows from the side walls fly, so they hit whoever stands
# in that row (the player's hurtbox is above their feet). The slot art is drawn as high.
const LAUNCH_LIFT := 4.0
# Each conveyor's first frame -> the way it carries things.
const CONVEYORS := {
	Frame.CONVEYOR_UP: Vector2.UP,
	Frame.CONVEYOR_DOWN: Vector2.DOWN,
	Frame.CONVEYOR_LEFT: Vector2.LEFT,
	Frame.CONVEYOR_RIGHT: Vector2.RIGHT,
}
const CONVEYOR_FRAMES := 4 # Frames in a conveyor's scroll, each its chevrons moved on CONVEYOR_STEP
const CONVEYOR_STEP := 3.0 # Pixels its art moves from one frame to the next
const BELT_CENTRED := 0.5 # Pixels off a belt's middle line that count as on it (_centre_on_belt)
const WALK_THRESHOLD := 1.0 # Px/s of a body's own velocity that counts as walking (not lined up on turns)
const HEAD_ON := 0.7 # How squarely (cosine) a belt must run into a wall to be caught, not graze it
const EDGE_REACH := 4.0 # Px feet may be pressed into a wall past a tile and still be on it (_edge_cell)
# Frames that loop while shown, ANIMATION_FPS a second: the first frame -> the whole loop.
static var ANIMATIONS := {
	Frame.WIRES_SPARK: [Frame.WIRES_SPARK, Frame.WIRES_SPARK_2, Frame.WIRES_SPARK_3,
		Frame.WIRES_SPARK_4, Frame.WIRES_SPARK_5, Frame.WIRES_SPARK_6],
	Frame.WIRES_LIVE: [Frame.WIRES_LIVE, Frame.WIRES_LIVE_2, Frame.WIRES_LIVE_3],
	Frame.PLATE_LIVE: _loop(Frame.PLATE_LIVE, Frame.PLATE_LIVE_2, 8),
	Frame.SLOW: _loop(Frame.SLOW, Frame.SLOW_2, 14),
	Frame.FAST: _loop(Frame.FAST, Frame.FAST_2, 12),
	Frame.PASTE: _loop(Frame.PASTE, Frame.PASTE_2, PASTE_FRAMES),
	# Each of poison's frames held for two, so its bubbles rise slowly.
	Frame.POISON: _held_loop(_loop(Frame.POISON, Frame.POISON_2, POISON_FRAMES), POISON_HOLD),
	Frame.QUICKSAND: _loop(Frame.QUICKSAND, Frame.QUICKSAND_2, QUICKSAND_FRAMES),
}
const PASTE_FRAMES := 9 # Frames in paste's bubbling loop
const POISON_FRAMES := 8 # Frames in poison's bubbling loop
const POISON_HOLD := 2 # Animation frames each of poison's frames is shown for
const QUICKSAND_FRAMES := 8 # Frames in quicksand's ripple loop
const ANIMATION_FPS := 10.0
# The pressure plate is drawn bigger than its cell (its rim and sparks spill onto the cells
# round it), so in a room a sprite over the cell shows it from this strip: raised, pressed,
# the eight live frames, broken. The cell itself keeps the middle 24x24 of each frame, which
# is what the room creator shows.
const PLATE_ART := preload("res://assets/sprites/tiles/pressure_plate.png")
const PLATE_ART_SIZE := 30
const SPIKE_STAB_TIME := 0.1 # Seconds the spikes show their stab frame on coming up
const TEXTURE := preload("res://assets/sprites/tiles/special_tiles.png")
const NODE_NAME := "SpecialTiles"
const SCENE := "res://src/world/tiles/SpecialTiles.tscn"
const TELEPORT_PAIRS := 4

# Tile states.
enum Phase { RESTING, WARNING, LIVE, BROKEN }

# Where the room's Simon says tiles are up to (see the top of the script). OFF: not in play
# (no tiles, a room not cleared by switches, or the player hasn't come in yet).
enum Simon { OFF, SHOWING, WAITING, SOLVED }
const SIMON_SOUND := preload("res://assets/sfx/countdown_tick.wav") # Each tile's note, pitched
const SIMON_DB := -4.0
const SIMON_LOWEST_PITCH := 0.8 # The note of the first tile in reading order
const SIMON_PITCH_STEP := 0.15 # How much higher each next tile's note is
const SIMON_WRONG_SOUND := preload("res://assets/sfx/clank_bad.wav")
const SIMON_DONE_SOUND := preload("res://assets/sfx/switch1.wav")
const POISON_SOUND := preload("res://assets/sfx/slime_hit.wav") # A wet squelch, pitched up into a bubble
const POISON_DB := -14.0 # Quiet: it repeats all the while the player is on poison
const POISON_PITCH := 2.2
const POISON_SOUND_GAP := 0.45 # Seconds between bubbles while on poison
const POISON_COLOR := Color(0.55, 0.95, 0.3)
const SIMON_LIT_COLOR := Color(1.0, 0.95, 0.7)
const SIMON_WRONG_COLOR := Color(0.9, 0.3, 0.3)

# Sword clashes: points ahead of the player's feet, in pixels, whose cells the swing reaches.
# 0 is the cell under their feet, so they can counter the plate they're standing on.
const SWORD_REACH: Array[float] = [0.0, 6.0, 18.0]
const HOLE_INSET := 3.0 # Pixels the hole's fall area stops short of each side of its cell
const SHOCK_COLOR := Color(0.62, 0.91, 1.0)
const SPARK_COLOR := Color(1.0, 0.95, 0.6)
const SPARK_CHANCE := 8.0 # Per second, per sparking tile: a few sparks fly as a warning
const DUST := Color(0.6, 0.52, 0.45)
const PASTE_COLOR := Color(0.85, 0.5, 0.17)
const SAND_COLOR := Color(0.82, 0.68, 0.42)
const SAND_CHANCE := 6.0 # Per second, while the player sinks: a puff of sand at their feet
const QUICKSAND_STEP_PITCH := 0.6 # The paste's squelch, lower, on stepping into quicksand
const MOVING_SPEED := 5.0 # Pixels/sec below which something caught in paste counts as still
const SHOCK_SOUND := preload("res://assets/sfx/laser_unlock.wav")
const SHOCK_DB := -10.0
const SHOCK_PITCH := 1.8
const CRUMBLE_SOUND := preload("res://assets/sfx/rumble1.wav")
const CRUMBLE_DB := -8.0
const TELEPORT_SOUND := preload("res://assets/sfx/magic1.wav")
const TELEPORT_DB := -8.0
const SFX_BUS := &"SFX"
const PASTE_STICK_SOUND := preload("res://assets/sfx/paste_stick.wav")
const PASTE_STRETCH_SOUND := preload("res://assets/sfx/paste_stretch.wav")
const PASTE_SNAP_SOUND := preload("res://assets/sfx/paste_snap.wav")
const PASTE_DB := -6.0
# Pulled back from at least this far past the paste's middle, the snap back is heard.
const PASTE_SNAP_DISTANCE := 10.0
const PASTE_REARM_DISTANCE := 3.0 # Back within this of the middle, the next pull back snaps again
const PASTE_EDGE_SLACK := 2.0 # Pixels short of the paste's limit that count as at it
const ENEMY_PASTE_IMMUNITY := 1.0 # Seconds after tearing free before paste can catch an enemy again
# Pixels outside its square, to the sides (x) and above or below (y), that a teleporter
# still takes feet from. Feet stick out a few pixels either side of their middle, but are
# only a pixel or two deep, so a margin above or below would pull in feet that weren't on it.
const TELEPORT_GRACE := Vector2(2, 0)
# Projectiles fly at about chest height; this far below one is the floor it's over.
const PROJECTILE_DROP := Vector2(0, 12)
const PROJECTILE_SPAN_STEPS := 3 # Points checked from the shot down to the floor under it, less one
const PROJECTILE_GRACE := 3.0 # Pixels outside a teleporter's square a shot still counts as over it
const PROJECTILE_GROUP := &"projectiles" # Every Projectile joins it (Projectile._ready)
const GLOW_PULSE := 7.0 # Radians/sec the destination glow pulses at
const GLOW_ALPHA := Vector2(0.6, 1.0) # Its least and most strength
# Over 1, so the art added on top of itself washes out towards white.
const GLOW_BRIGHTNESS := 2.5
const TWINKLE_OFFSET := Vector2(0, -4) # From a trap's centre to where its twinkle shows
# Teleporter squish (_squish): the entered square's scale along and across the way it was
# entered, and how far it's pushed; the same for the square stretched out of; and how long
# they take to spring back.
const SQUISH_ALONG := 0.55
const SQUISH_ACROSS := 1.3
const SQUISH_SHIFT := 3.0
const STRETCH_ALONG := 1.35
const STRETCH_ACROSS := 0.75
const STRETCH_SHIFT := 2.0
const SQUISH_IN_TIME := 0.06
const SQUISH_HOLD := 0.05
const SQUISH_TIME := 0.5
# Bumpers: the solid circle in the middle of the cell (pixels), how near a body must come to
# count as touching it, how long it stays lit after a bump, and the most bodies one bump check
# finds at once.
const BUMPER_RADIUS := 9.0
const BUMPER_TOUCH_SLACK := 1.0
const BUMPER_LIT_TIME := 0.2
# A lit bumper's glow spills past its cell, so its art is a picture of its own (28 px square,
# shown over the cell's middle) rather than a frame.
const BUMPER_LIT_ART := preload("res://assets/sprites/tiles/bumper_lit.png")
const BUMPER_MAX_BODIES := 8
const BUMPER_SPARK := Color(1.0, 0.85, 0.4)
# Pixels a body's feet must have moved the frame before it hit a bumper for it to count as
# going somewhere, and be knocked back the opposite way (_bump).
const BUMP_MIN_STEP := 0.2
const BUMP_SOUND := preload("res://assets/sfx/bumper_boing.wav")
const BUMP_DB := -6.0
# Physics layers whose bodies bounce off bumpers: the player's and the enemies'.
const BUMPER_BOUNCE_MASK := (1 << (Constants.Layer.PLAYER - 1)) | (1 << (Constants.Layer.ENEMY - 1))

var _room: Room
# Cell -> {frame: Frame it was painted with, phase: Phase, left: seconds in the phase,
# cycle: times it has gone live (wires, plates)}.
var _tiles := {}
var _holes := {} # Cell -> StaticBody2D on the pitfall layer, its shape on while the hole is open
var _bodies := {} # Instance id -> per-body record (see _record)
var _time := 0.0
var _clashed_swing := -1 # Player.swing_started_frame of the swing that last broke a tile
var _sounds := {}
var _glow: Sprite2D # Brightens the teleporter the player would be sent to
var _occupied := {} # Cells someone's feet are on this frame
var _held := {} # Paste cells holding someone this frame
var _poisoning := {} # Poison cells under the player's feet this frame
var _squishes := {} # Teleporter cell -> the Sprite2D springing back on it (_squish)
var _fx: SpecialTilesFx # Draws the tiles' little animations over them
var _plates := {} # Plate cell -> the Sprite2D drawing it full size (PLATE_ART)
var _player_here := false # The player was in this room last physics frame
var _simon := Simon.OFF
var _simon_order: Array[Vector2i] = [] # The Simon says tiles in the order to step on them
var _simon_done := 0 # How many of _simon_order have been stepped on right
var _simon_clock := 0.0 # Seconds since the order began to be shown (from minus the lead-in)
var _simon_shown := -1 # The place in _simon_order lit last while showing, so each note plays once
var _simon_wrong: Variant = null # The tile stepped on wrongly, shown red until _simon_wrong_left runs out
var _simon_wrong_left := 0.0
var _simon_idle := 0.0 # Seconds waited since the order was shown with no tile stepped on
var _launchers: Array[Vector2i] = [] # Cells with an arrow launcher behind them
var _cage_fronts := {} # Copy of a cage's front fences (Node2D) -> the caged enemy it's drawn over
var _launch_left := 0.0 # Seconds until the launchers next shoot
var _simon_glows := {} # Simon says cell -> its copy drawn above the darkness while lit in the show (_add_simon_glow)
var _bumpers: Array[Vector2i] = [] # Cells with a bumper standing in them
var _bump_query: PhysicsShapeQueryParameters2D # Finds the bodies touching a bumper (_bodies_against)

# `first`, then the `count` - 1 frames from `rest_from` on: a loop for ANIMATIONS.
static func _loop(first: int, rest_from: int, count: int) -> Array:
	var loop := [first]
	for k in count - 1:
		loop.append(rest_from + k)
	return loop

# Each frame of `loop` repeated `hold` times: the same loop played `hold` times slower.
static func _held_loop(loop: Array, hold: int) -> Array:
	var held := []
	for frame: int in loop:
		for k in hold:
			held.append(frame)
	return held

# --- Looking things up (any body, room or not) ---

# The frame painted on `cell`, or -1.
func painted(cell: Vector2i) -> int:
	if _tiles.has(cell):
		return _tiles[cell].frame
	if get_cell_source_id(0, cell) == -1:
		return -1
	return get_cell_atlas_coords(0, cell).x

# What a body standing at `global_point` stands on: the SpecialTiles of the room it's in
# and the painted frame there, or -1 if nothing special.
static func frame_at(room: Node, global_point: Vector2) -> int:
	var layer := _layer_in(room)
	return layer.frame_under(global_point) if layer != null else -1

# The frame painted under `global_point` on this layer, or -1. Feet pressed against a wall
# sit a pixel or two inside its square (see _edge_cell), so there the tile they're over the
# edge of counts: walking along a wall beside a slow tile still slows.
func frame_under(global_point: Vector2) -> int:
	var cell := _cell_of(global_point)
	var frame := painted(cell)
	if frame != -1 || _room == null:
		return frame
	return painted(_edge_cell(cell, global_point, func(f: int) -> bool: return f != -1))

# Walk, roll and attack speed on `frame`, as a multiple of normal.
static func speed_factor(frame: int) -> float:
	match frame:
		Frame.SLOW: return Tuning.slow_tile_multiplier
		Frame.FAST: return Tuning.fast_tile_multiplier
		Frame.QUICKSAND: return Tuning.quicksand_multiplier
	return 1.0

static func is_slick(frame: int) -> bool:
	return frame == Frame.SLICK

static func is_quicksand(frame: int) -> bool:
	return frame == Frame.QUICKSAND

static func is_conveyor(frame: int) -> bool:
	return CONVEYORS.has(frame)

# The way the conveyor painted with `frame` carries things, or zero if it isn't one.
static func conveyor_direction(frame: int) -> Vector2:
	return CONVEYORS.get(frame, Vector2.ZERO)

# The frame a conveyor painted with `first` shows `time` seconds in: its chevrons scroll at
# Tuning.conveyor_speed, so the belt looks to move as fast as it carries things.
static func conveyor_frame(first: int, time: float) -> int:
	var step := floori(time * Tuning.conveyor_speed / CONVEYOR_STEP) % CONVEYOR_FRAMES
	if step == 0:
		return first
	var rest_from: int = Frame.CONVEYOR_UP_2 + (first - Frame.CONVEYOR_UP) * (CONVEYOR_FRAMES - 1)
	return rest_from + step - 1

static func is_poison(frame: int) -> bool:
	return frame == Frame.POISON

static func is_launcher(frame: int) -> bool:
	return LAUNCHERS.has(frame)

static func is_bumper(frame: int) -> bool:
	return frame == Frame.BUMPER

# Any of the metal bars' frames.
static func is_bars(frame: int) -> bool:
	return frame >= Frame.BARS && frame < Frame.BARS + BARS_PIECES

# The bars frame for a cell whose sides `is_bars` (Vector2i -> bool) says have bars next door:
# bars are drawn only where a side doesn't, so a group shows them round its outside.
static func bars_frame(cell: Vector2i, has_bars: Callable) -> int:
	var mask := 0
	for i in SIDES.size():
		if has_bars.call(cell + SIDES[i]):
			mask |= 1 << i
	return Frame.BARS + mask

static func is_teleport(frame: int) -> bool:
	return frame >= Frame.TELEPORT_1 && frame <= Frame.TELEPORT_4

# A picture of `frame`, for the room creator's tool buttons.
static func icon(frame: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = TEXTURE
	# Flat spikes would read as a grate, so their button shows them up.
	var shown := Frame.SPIKES_UP if frame == Frame.SPIKES else frame
	texture.region = Rect2(shown * Room.CELL_SIZE, 0, Room.CELL_SIZE, Room.CELL_SIZE)
	return texture

# The room's layer, made (empty) if it has none yet.
static func of(room: Node) -> SpecialTiles:
	var layer := room.get_node_or_null(NODE_NAME) as SpecialTiles
	if layer == null:
		layer = (load(SCENE) as PackedScene).instantiate()
		layer.name = NODE_NAME
		room.add_child(layer)
	return layer

# Every painted cell. In a room that's what was painted when it loaded, so a tile that's
# briefly not drawn (a teleporter mid-squish, _squish) still counts.
func painted_cells() -> Array[Vector2i]:
	if !_tiles.is_empty():
		var cells: Array[Vector2i] = []
		cells.assign(_tiles.keys())
		return cells
	return get_used_cells(0)

# --- Read by SpecialTilesFx ---

# The running state of the tile on `cell` (frame, phase, seconds left in it), or an empty
# dictionary outside a room. For reading only.
func tile_state(cell: Vector2i) -> Dictionary:
	return _tiles.get(cell, {})

# True if the paste on `cell` is holding someone this frame.
func is_holding_at(cell: Vector2i) -> bool:
	return _held.has(cell)

# True if the player's feet are on the poison on `cell` this frame.
func is_poisoning_at(cell: Vector2i) -> bool:
	return _poisoning.has(cell)

# Seconds the rules have run for, which the animations are timed by.
func clock() -> float:
	return _time

# Cells enemies should keep off when they can: anything that hurts or holds them.
func avoided_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in painted_cells():
		if _is_avoided(cell):
			cells.append(cell)
	return cells

# Cells with metal bars on: cages, which nothing walks into or out of (RoomNav).
func bar_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in painted_cells():
		if is_bars(painted(cell)):
			cells.append(cell)
	return cells

# Cells the player shouldn't respawn on after a fall: anything but plain floor, slick,
# slow and fast tiles, and the floor in front of an arrow launcher (so never quicksand).
func is_safe(cell: Vector2i) -> bool:
	return painted(cell) in [-1, Frame.SLICK, Frame.SLOW, Frame.FAST] || is_launcher(painted(cell))

# Cells the player can come back up on when the room has shown them nowhere safe
# (Room.landing_near): not one that's a hole or about to be, that would move them or count as
# a step in a puzzle, or that's solid.
func can_land_on(cell: Vector2i) -> bool:
	var frame := painted(cell)
	if is_teleport(frame) || is_bumper(frame) || is_bars(frame) || frame == Frame.SIMON:
		return false
	return frame != Frame.CRACKED || !_tiles.has(cell) || _tiles[cell].phase == Phase.RESTING

# The cell is an open hole (cracked floor that gave way).
func is_hole(cell: Vector2i) -> bool:
	return _tiles.has(cell) && _tiles[cell].frame == Frame.CRACKED && _tiles[cell].phase == Phase.LIVE

func _is_avoided(cell: Vector2i) -> bool:
	var frame := painted(cell)
	if !(frame in [Frame.WIRES, Frame.SPIKES, Frame.CRACKED, Frame.PLATE, Frame.PASTE, Frame.QUICKSAND]):
		return false
	return !_tiles.has(cell) || _tiles[cell].phase != Phase.BROKEN || frame == Frame.CRACKED

# Where a body on `cell` gets sent: the next square, in reading order, painted with the
# same teleporter, or null if it has no partner.
func teleport_destination(cell: Vector2i) -> Variant:
	var frame := painted(cell)
	if !is_teleport(frame):
		return null
	var squares: Array[Vector2i] = []
	for other: Vector2i in painted_cells():
		if painted(other) == frame:
			squares.append(other)
	if squares.size() < 2:
		return null
	squares.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y || (a.y == b.y && a.x < b.x))
	return squares[(squares.find(cell) + 1) % squares.size()]

# The teleporter that takes something at `global_point`: one whose square, grown by `grace`
# pixels to the sides (x) and above and below (y), it's inside (its own cell's first), or null.
func teleporter_at(global_point: Vector2, grace := TELEPORT_GRACE) -> Variant:
	var local := to_local(global_point)
	var centre := local_to_map(local)
	if is_teleport(painted(centre)):
		return centre
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cell := centre + Vector2i(x, y)
			if is_teleport(painted(cell)) 					&& _cell_rect(cell).grow_individual(grace.x, grace.y, grace.x, grace.y).has_point(local):
				return cell
	return null

# The nearest teleporter within `reach` pixels of `global_point` that has somewhere to send
# things, or null.
func teleporter_near(global_point: Vector2, reach: float) -> Variant:
	var local := to_local(global_point)
	var best: Variant = null
	var best_distance := INF
	for cell: Vector2i in painted_cells():
		if !is_teleport(painted(cell)) || teleport_destination(cell) == null:
			continue
		# Measured to the square's edge, so the range is the same from every side.
		var rect := _cell_rect(cell)
		var distance := (local.clamp(rect.position, rect.end) - local).length()
		if distance <= reach && distance < best_distance:
			best = cell
			best_distance = distance
	return best

# The teleporter the destination glow is on, or null if it's off. Only the tests use it.
func glowing_teleporter() -> Variant:
	if _glow == null || !_glow.visible:
		return null
	return local_to_map(_glow.position)

func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * Room.CELL_SIZE, Vector2.ONE * Room.CELL_SIZE)

# --- Running in a room ---

func _ready() -> void:
	_room = get_parent() as Room
	process_physics_priority = 10 # After the player and enemies have moved
	set_physics_process(_room != null)
	if _room == null:
		return
	for cell: Vector2i in get_used_cells(0):
		var frame := get_cell_atlas_coords(0, cell).x
		if is_bars(frame):
			frame = Frame.BARS # The kind; it's drawn joined below
		var tile := {frame = frame, phase = Phase.RESTING, left = 0.0, cycle = 0}
		if frame == Frame.WIRES: # Out of step with each other
			tile.left = randf_range(0.0, Tuning.wire_idle_time)
		_tiles[cell] = tile
		if frame == Frame.CRACKED:
			_add_hole_body(cell)
		elif frame == Frame.PLATE:
			_add_plate_sprite(cell)
		elif frame == Frame.SIMON:
			_simon_order.append(cell)
			_simon_glows[cell] = _add_simon_glow()
		elif is_launcher(frame):
			_launchers.append(cell)
		elif frame == Frame.BUMPER:
			_bumpers.append(cell)
			_add_bumper_body(cell)
	for cell: Vector2i in bar_cells():
		_show_frame(cell, bars_frame(cell, func(next: Vector2i) -> bool: return painted(next) == Frame.BARS))
		_add_bars_body(cell)
	if !bar_cells().is_empty():
		_add_cage_fronts.call_deferred() # The room's enemies come after this layer, and aren't ready yet
	_simon_order.shuffle()
	_sounds = {
		"launch": _add_sound(LAUNCH_SOUND, LAUNCH_DB),
		"simon": _add_sound(SIMON_SOUND, SIMON_DB),
		"simon_wrong": _add_sound(SIMON_WRONG_SOUND, SIMON_DB),
		"simon_done": _add_sound(SIMON_DONE_SOUND, SIMON_DB),
		"shock": _add_sound(SHOCK_SOUND, SHOCK_DB),
		"crumble": _add_sound(CRUMBLE_SOUND, CRUMBLE_DB),
		"teleport": _add_sound(TELEPORT_SOUND, TELEPORT_DB),
		"stick": _add_sound(PASTE_STICK_SOUND, PASTE_DB),
		"stretch": _add_sound(PASTE_STRETCH_SOUND, PASTE_DB),
		"snap": _add_sound(PASTE_SNAP_SOUND, PASTE_DB),
		"poison": _add_sound(POISON_SOUND, POISON_DB),
		"bump": _add_sound(BUMP_SOUND, BUMP_DB),
	}
	_glow = _add_glow_sprite()
	_fx = SpecialTilesFx.new()
	_fx.layer = self
	add_child(_fx)

# A hidden copy of a lit Simon says tile drawn above the cave's darkness (as GlowMask
# does), so the order being shown can be seen however dark the room is.
func _add_simon_glow() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Frame.SIMON_LIT * Room.CELL_SIZE, 0, Room.CELL_SIZE, Room.CELL_SIZE)
	sprite.light_mask = 0
	sprite.z_as_relative = false
	sprite.z_index = RenderingServer.CANVAS_ITEM_Z_MAX # Above CaveLighting's overlay
	sprite.visible = false
	add_child(sprite)
	return sprite

# A hidden sprite of a tile's art added on top of it, so showing it brightens the tile
# towards white: the teleporter destination glow.
func _add_glow_sprite() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.region_enabled = true
	sprite.z_index = 1 # Over the tiles, under the player
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD # Brightens towards white
	sprite.material = additive
	sprite.visible = false
	add_child(sprite)
	return sprite

func _add_sound(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = volume_db
	# Sound effects go on the SFX bus, which the SFX volume slider controls, once the
	# project has one; until then they stay on Master.
	if AudioServer.get_bus_index(SFX_BUS) != -1:
		sound.bus = SFX_BUS
	add_child(sound)
	return sound

# A body on the pitfall layer covering `cell`, off until the floor gives way. The player's
# FeetBox falls into it like any pit, and enemies' feet are stopped by it.
func _add_hole_body(cell: Vector2i) -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2.ONE * (Room.CELL_SIZE - HOLE_INSET * 2)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.disabled = true
	var body := StaticBody2D.new()
	body.collision_layer = 1 << (Constants.Layer.PITFALL - 1)
	body.collision_mask = 0
	body.position = map_to_local(cell)
	body.add_child(collision)
	add_child(body)
	_holes[cell] = collision

# A solid circle in the middle of a bumper's cell, on the walls' and rocks' layer, so bodies
# stop against it, projectiles break on it and RoomNav finds the cell blocked.
func _add_bumper_body(cell: Vector2i) -> void:
	var shape := CircleShape2D.new()
	shape.radius = BUMPER_RADIUS
	var collision := CollisionShape2D.new()
	collision.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = 1 << (Constants.Layer.GENERAL - 1)
	body.collision_mask = 0
	body.position = map_to_local(cell)
	body.add_child(collision)
	add_child(body)
	if _bump_query == null:
		var reach := CircleShape2D.new()
		reach.radius = BUMPER_RADIUS + BUMPER_TOUCH_SLACK
		_bump_query = PhysicsShapeQueryParameters2D.new()
		_bump_query.shape = reach
		_bump_query.collision_mask = BUMPER_BOUNCE_MASK
		_bump_query.collide_with_bodies = true
		_bump_query.collide_with_areas = false

# Each enemy placed inside a cage gets a copy of its cage's front (bottom) fences drawn over
# it, so it stands inside the cage rather than in front of it. Enemies set their own draw
# levels as they move (MeleeEnemy, Wizard, Wyrm), so the copy follows its enemy's level each
# frame (_raise_cage_fronts) and goes on the room after the enemies, which puts it over its
# enemy at the same level; it sits wherever the enemy does against the player. Called once
# the room's enemies are ready.
func _add_cage_fronts() -> void:
	for child in _room.get_children():
		var enemy := child as Enemy
		if enemy == null || enemy.is_queued_for_deletion():
			continue
		var cell := _cell_of(enemy.feet_position())
		if painted(cell) != Frame.BARS:
			continue
		var front := Node2D.new()
		front.name = "CageFront"
		front.z_as_relative = false # Set to its enemy's own level (_raise_cage_fronts)
		for caged: Vector2i in _cage_of(cell):
			if painted(caged + Vector2i.DOWN) == Frame.BARS:
				continue # Inside the cage: no fence along its bottom
			var fence := Sprite2D.new()
			fence.texture = TEXTURE
			fence.region_enabled = true
			var frame := get_cell_atlas_coords(0, caged).x
			fence.region_rect = Rect2(frame * Room.CELL_SIZE, Room.CELL_SIZE - BARS_FRONT_HEIGHT,
				Room.CELL_SIZE, BARS_FRONT_HEIGHT)
			fence.position = _room.to_local(to_global(map_to_local(caged))) \
				+ Vector2(0, (Room.CELL_SIZE - BARS_FRONT_HEIGHT) / 2.0)
			front.add_child(fence)
		_room.add_child(front)
		_cage_fronts[front] = enemy
	_raise_cage_fronts()

# Keeps each caged enemy's copy of its cage's front fences at the level its sprite is drawn
# at, and drops the copy once the enemy is gone.
func _raise_cage_fronts() -> void:
	for front: Node2D in _cage_fronts.keys():
		var enemy: Enemy = _cage_fronts[front]
		if !is_instance_valid(enemy) || enemy.is_queued_for_deletion():
			_cage_fronts.erase(front)
			front.queue_free()
			continue
		var sprite := enemy.get_node_or_null("AnimatedSprite2D") as CanvasItem
		front.z_index = enemy.z_index + (sprite.z_index if sprite != null else 0)

# The bar cells joined to `cell`: the whole of its cage.
func _cage_of(cell: Vector2i) -> Array[Vector2i]:
	var cage: Array[Vector2i] = [cell]
	var i := 0
	while i < cage.size():
		for side: Vector2i in SIDES:
			var next := cage[i] + side
			if painted(next) == Frame.BARS && !cage.has(next):
				cage.append(next)
		i += 1
	return cage

# A thin body on the bars layer along each side of `cell` with no bars next door: the cage's
# outside. They stop the player and enemies from either side, not shots, and leave the
# cage's inside free to walk in.
func _add_bars_body(cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1 << (Constants.Layer.BARS - 1)
	body.collision_mask = 0
	body.position = map_to_local(cell)
	var half := Room.CELL_SIZE / 2.0
	for side: Vector2i in SIDES:
		if painted(cell + side) == Frame.BARS:
			continue
		var shape := RectangleShape2D.new()
		# Along the side, the full width of the cell; across it, BARS_WALL thick, inside it.
		shape.size = Vector2(absi(side.y), absi(side.x)) * Room.CELL_SIZE \
			+ Vector2(absi(side.x), absi(side.y)) * BARS_WALL
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = Vector2(side) * (half - BARS_WALL / 2.0)
		body.add_child(collision)
	add_child(body)

func _physics_process(delta: float) -> void:
	var player := Game.player
	if player == null || player.current_room != _room.room_id || player.in_transition:
		if _player_here:
			_player_here = false
			_hide_simon_glows()
		return
	if !_player_here:
		_player_here = true
		_start_simon(Tuning.simon_start_delay)
		_launch_left = Tuning.launcher_first_delay
	_time += delta
	_update_simon(delta)
	_update_launchers(delta)
	_raise_cage_fronts()
	_check_clash(player)
	for cell: Vector2i in _tiles:
		_update_tile(cell, delta)
	var seen := {}
	_occupied.clear()
	_held.clear()
	_poisoning.clear()
	if player.visible:
		_affect(player, player.global_position + Player.FEET, delta)
		seen[player.get_instance_id()] = true
	for child in _room.get_children():
		var enemy := child as Enemy
		if _affects(enemy):
			_affect(enemy, enemy.feet_position(), delta)
			seen[enemy.get_instance_id()] = true
	_update_bumpers()
	_show_plates()
	_fx.step(delta)
	# Projectiles live on the room or the overworld; only those over this room's floor count.
	for node in get_tree().get_nodes_in_group(PROJECTILE_GROUP):
		var shot := node as Projectile
		if shot != null && !shot.is_queued_for_deletion() \
				&& _room.floor_rect.has_point(_room.to_local(shot.global_position + PROJECTILE_DROP)):
			_carry_projectile(shot)
			seen[shot.get_instance_id()] = true
	for id: int in _bodies.keys():
		if !seen.has(id):
			_bodies.erase(id)
	_update_glow(player)

# Lights up where the player would be sent from the teleporter they're nearest, if they're
# within Tuning.teleport_glow_range of one.
func _update_glow(player: Player) -> void:
	var near: Variant = teleporter_near(player.global_position + Player.FEET, Tuning.teleport_glow_range) \
		if player.visible else null
	if near == null:
		_glow.visible = false
		return
	var destination: Vector2i = teleport_destination(near)
	_glow.position = map_to_local(destination)
	_glow.scale = Vector2.ONE
	if _squishes.has(destination): # Glows squished along with it
		var squish: Sprite2D = _squishes[destination]
		_glow.position = squish.position
		_glow.scale = squish.scale
	_glow.region_rect = Rect2(painted(destination) * Room.CELL_SIZE, 0, Room.CELL_SIZE, Room.CELL_SIZE)
	var pulse := (sin(_time * GLOW_PULSE) + 1.0) / 2.0
	_glow.modulate = Color(GLOW_BRIGHTNESS, GLOW_BRIGHTNESS, GLOW_BRIGHTNESS,
		lerpf(GLOW_ALPHA.x, GLOW_ALPHA.y, pulse))
	_glow.visible = true

# --- Tile states ---

func _update_tile(cell: Vector2i, delta: float) -> void:
	var tile: Dictionary = _tiles[cell]
	match tile.frame:
		Frame.WIRES: _update_wires(cell, tile, delta)
		Frame.PLATE: _update_plate(cell, tile, delta)
		Frame.CRACKED: _update_cracked(cell, tile, delta)
		Frame.SPIKES: _update_spikes(cell, tile, delta)
	# Their frames change with time (a plate's only while live: otherwise _show_plates).
	if tile.frame in [Frame.WIRES, Frame.CRACKED, Frame.SPIKES, Frame.SLOW, Frame.FAST, Frame.PASTE, Frame.POISON, Frame.QUICKSAND] \
			|| is_conveyor(tile.frame) || (tile.frame == Frame.PLATE && tile.phase == Phase.LIVE):
		var frame := _frame_for(tile)
		if get_cell_atlas_coords(0, cell).x != frame:
			_show_frame(cell, frame)


# A plate is drawn raised whenever nobody's standing on it (even while it re-arms), and
# pressed while somebody is; live, it shows its sparks either way.
func _show_plates() -> void:
	for cell: Vector2i in _tiles:
		var tile: Dictionary = _tiles[cell]
		if tile.frame != Frame.PLATE || tile.phase in [Phase.LIVE, Phase.BROKEN]:
			continue
		_show_frame(cell, Frame.PLATE_DOWN if _occupied.has(cell) else Frame.PLATE)

func _update_wires(cell: Vector2i, tile: Dictionary, delta: float) -> void:
	if tile.phase == Phase.BROKEN:
		return
	if tile.phase == Phase.WARNING && randf() < SPARK_CHANCE * delta:
		Juice.burst(self, _centre(cell), SPARK_COLOR, 3, 40.0, Vector2.ZERO, 1.0, 0.2)
	tile.left -= delta
	if tile.left > 0:
		return
	match tile.phase:
		Phase.RESTING: _set_phase(cell, Phase.WARNING, Tuning.wire_spark_time)
		Phase.WARNING: _go_live(cell)
		Phase.LIVE: _set_phase(cell, Phase.RESTING, Tuning.wire_idle_time)

func _update_plate(cell: Vector2i, tile: Dictionary, delta: float) -> void:
	if tile.phase == Phase.BROKEN:
		return
	if tile.phase == Phase.RESTING:
		# Waits to be stepped on (_affect); after going off it stays down until it re-arms.
		if tile.has("rearm_at") && _time >= tile.rearm_at:
			tile.erase("rearm_at")
		return
	tile.left -= delta
	# Like an enemy's strike, it twinkles a parry window before it goes live, a moment after
	# it clicks (Tuning.plate_twinkle_delay); from then a swing counters it (_counterable).
	if tile.phase == Phase.WARNING && !tile.get("twinkled", false) \
			&& tile.left <= Tuning.floor_parry_window():
		tile.twinkled = true
		_twinkle(cell)
	if tile.left > 0:
		return
	match tile.phase:
		Phase.WARNING: _go_live(cell)
		Phase.LIVE:
			_set_phase(cell, Phase.RESTING)
			tile.rearm_at = _time + Tuning.plate_rearm_time

func _update_cracked(cell: Vector2i, tile: Dictionary, delta: float) -> void:
	if tile.phase == Phase.RESTING:
		return
	tile.left -= delta
	if tile.left > 0:
		return
	if tile.phase == Phase.WARNING:
		_open_hole(cell)
	elif tile.phase == Phase.LIVE:
		_mend_hole(cell)

# Up while anyone's on them (_occupied is still last frame's here), then down a while after.
func _update_spikes(cell: Vector2i, tile: Dictionary, delta: float) -> void:
	if tile.phase == Phase.RESTING:
		return # Waits to be stepped on (_step_on)
	if tile.phase == Phase.LIVE && _occupied.has(cell):
		tile.left = Tuning.spike_up_time
		return
	tile.left -= delta
	if tile.left > 0:
		return
	if tile.phase == Phase.WARNING:
		tile.cycle += 1
		tile.live_at = _time
		_set_phase(cell, Phase.LIVE, Tuning.spike_up_time)
	else:
		_set_phase(cell, Phase.RESTING)

func _go_live(cell: Vector2i) -> void:
	var tile: Dictionary = _tiles[cell]
	tile.cycle += 1
	var live := Tuning.wire_live_time if tile.frame == Frame.WIRES else Tuning.plate_live_time
	_set_phase(cell, Phase.LIVE, live)
	# Wires' clash window opens now, so they get the twinkle an enemy shows as its parry window
	# opens. A plate has already twinkled ahead of this (_update_plate).
	if !tile.get("twinkled", false):
		_twinkle(cell)
	tile.erase("twinkled")
	Juice.burst(self, _centre(cell), SHOCK_COLOR, 8, 60.0, Vector2.ZERO, 1.5, 0.25)
	Juice.play(_sounds.shock, 0.08, SHOCK_PITCH)

func _twinkle(cell: Vector2i) -> void:
	Juice.twinkle(self, map_to_local(cell) + TWINKLE_OFFSET)

# A swing now breaks the tile on `cell`: live wires or a live plate, or a plate that has
# twinkled and is about to go live.
func _counterable(tile: Dictionary) -> bool:
	if !(tile.frame in [Frame.WIRES, Frame.PLATE]):
		return false
	return tile.phase == Phase.LIVE \
		|| (tile.phase == Phase.WARNING && tile.get("twinkled", false))

func _open_hole(cell: Vector2i) -> void:
	_set_phase(cell, Phase.LIVE, Tuning.crack_respawn_time)
	_holes[cell].set_deferred("disabled", false)
	var nav := _room.nav_if_built()
	if nav != null:
		nav.set_blocked(cell, true)
	Juice.burst(self, _centre(cell), DUST, 14, 50.0, Vector2.ZERO, 2.0, 0.5)
	Juice.play(_sounds.crumble, 0.08)
	# Anything standing on it goes down. The player's FeetBox sees the new pit itself.
	for child in _room.get_children():
		var enemy := child as Enemy
		if _affects(enemy) && _cell_of(enemy.feet_position()) == cell:
			enemy.fall()

func _mend_hole(cell: Vector2i) -> void:
	_set_phase(cell, Phase.RESTING)
	_holes[cell].set_deferred("disabled", true)
	var nav := _room.nav_if_built()
	if nav != null:
		nav.set_blocked(cell, false)

# Makes all the cracked floor whole again, holes and floor that's only started to crack alike.
# The room calls it when the player leaves: tiles stand still while they're away, so otherwise
# they'd come back to the floor as they left it.
func mend_cracked_floor() -> void:
	for cell: Vector2i in _tiles:
		if _tiles[cell].frame == Frame.CRACKED && _tiles[cell].phase != Phase.RESTING:
			_mend_hole(cell)

# Moves `cell` to `phase` for `left` seconds and shows it.
func _set_phase(cell: Vector2i, phase: Phase, left := 0.0) -> void:
	var tile: Dictionary = _tiles[cell]
	tile.phase = phase
	tile.left = left
	_show_frame(cell, _frame_for(tile))
	if phase == Phase.BROKEN && tile.frame != Frame.CRACKED:
		var nav := _room.nav_if_built()
		if nav != null:
			nav.set_avoided(cell, false)

# The frame `tile` shows now: by its phase, then by how far into the phase it is.
func _frame_for(tile: Dictionary) -> int:
	var phase: Phase = tile.phase
	var frame: int = tile.frame
	match tile.frame:
		Frame.WIRES:
			frame = [Frame.WIRES, Frame.WIRES_SPARK, Frame.WIRES_LIVE, Frame.WIRES_BROKEN][phase]
		Frame.PLATE:
			frame = [Frame.PLATE, Frame.PLATE_DOWN, Frame.PLATE_LIVE, Frame.PLATE_BROKEN][phase]
		Frame.CRACKED:
			frame = [Frame.CRACKED, Frame.CRACKING, Frame.HOLE, Frame.CRACKED][phase]
			if phase == Phase.WARNING && tile.left < Tuning.crack_time / 2.0:
				frame = Frame.CRACKING_2
		Frame.SPIKES:
			frame = [Frame.SPIKES, Frame.SPIKES_TIPS, Frame.SPIKES_UP, Frame.SPIKES][phase]
			if phase == Phase.LIVE && _time - float(tile.get("live_at", 0.0)) < SPIKE_STAB_TIME:
				frame = Frame.SPIKES_STAB
	if ANIMATIONS.has(frame):
		var loop: Array = ANIMATIONS[frame]
		frame = loop[floori(_time * ANIMATION_FPS) % loop.size()]
	elif is_conveyor(frame):
		frame = conveyor_frame(frame, _time)
	return frame

func _show_frame(cell: Vector2i, frame: int) -> void:
	if frame < 0:
		erase_cell(0, cell)
	else:
		set_cell(0, cell, 0, Vector2i(frame, 0))
	if _plates.has(cell):
		var sprite: Sprite2D = _plates[cell]
		sprite.region_rect = Rect2(_plate_art_index(frame) * PLATE_ART_SIZE, 0, PLATE_ART_SIZE, PLATE_ART_SIZE)

func _add_plate_sprite(cell: Vector2i) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = PLATE_ART
	sprite.region_enabled = true
	sprite.position = map_to_local(cell)
	add_child(sprite) # Drawn after the layer's own cells, so over its neighbours' edges
	_plates[cell] = sprite
	_show_frame(cell, Frame.PLATE)

# Where a plate's `frame` is in PLATE_ART.
static func _plate_art_index(frame: int) -> int:
	match frame:
		Frame.PLATE: return 0
		Frame.PLATE_DOWN: return 1
		Frame.PLATE_LIVE: return 2
		Frame.PLATE_BROKEN: return 10
	return 3 + frame - Frame.PLATE_LIVE_2 # The rest of the live loop

# --- What happens to whoever stands on them ---

# A body's own state: the cell its feet were on, when its spikes next hurt, the spikes
# cycle (cell -> times they've come up) that last hurt it, the wire or
# plate cycle that last shocked it, the paste holding it, the teleporter it arrived on
# (it has to step off before that one works again), seconds to its next poison bubble, and
# how far quicksand has drawn it under.
func _record(body: Node2D) -> Dictionary:
	var id := body.get_instance_id()
	if !_bodies.has(id):
		_bodies[id] = {cell = Vector2i(-1, -1), spike_next = 0.0, spiked = {}, shocked = {}, stuck = null,
			paste_free_until = 0.0, arrived = null,
			stretching = false, snapped = false, snaps = 0, rolls = 0, was_rolling = false,
			strain = 0.0, hauling = false, edges = 0, on_simon = null, poison_sound = 0.0, sunk = 0.0,
			in_quicksand = false, bumping = {}, centring = null, belt_way = Vector2.ZERO}
	return _bodies[id]

# --- Paste, asked about from outside (Player, Enemy and tests) ---
# Each instance method answers for this layer; the static *_in versions take the room a body
# is in, which may have no layer. Neither shows other scripts the per-body records.

# Where the feet of `body` may go while paste holds it (global pixels: the paste's square
# grown by Tuning.paste_reach), or null if nothing holds it. Enemies stop walking at its
# edge (Enemy.ground_motion).
func paste_bounds(body: Node) -> Variant:
	var stuck: Variant = _bodies.get(body.get_instance_id(), {}).get("stuck")
	if stuck == null:
		return null
	var square := Rect2(to_global(Vector2(stuck as Vector2i) * Room.CELL_SIZE), Vector2.ONE * Room.CELL_SIZE)
	return square.grow(Tuning.paste_reach)

# True while paste hauls `body` (an enemy) back to its middle, after it strained at the edge
# for Tuning.paste_enemy_strain_time. It can't walk meanwhile (Enemy.ground_motion).
func is_hauling(body: Node) -> bool:
	return _bodies.get(body.get_instance_id(), {}).get("hauling", false)

# How much the paste holding `body` still holds it: the share of the rolls (player) or trips
# to the edge (enemy) it needs to escape that it has yet to make, 1 just caught down towards
# 0, or 0 if nothing holds it. Its status bar shows this (Player, Enemy).
func paste_left(body: Node) -> float:
	var record: Dictionary = _bodies.get(body.get_instance_id(), {})
	if record.get("stuck") == null:
		return 0.0
	# The player escapes by rolling, an enemy by reaching the edge often enough.
	var needed := maxi(Tuning.paste_rolls_to_escape if body is Player else Tuning.paste_enemy_escape_edges, 1)
	var done: int = record.rolls if body is Player else record.edges
	return clampf(float(needed - done) / needed, 0.0, 1.0)

static func paste_bounds_in(room: Node, body: Node) -> Variant:
	var layer := _layer_in(room)
	return layer.paste_bounds(body) if layer != null else null

static func is_hauled_in(room: Node, body: Node) -> bool:
	var layer := _layer_in(room)
	return layer != null && layer.is_hauling(body)

static func paste_left_in(room: Node, body: Node) -> float:
	var layer := _layer_in(room)
	return layer.paste_left(body) if layer != null else 0.0

# True while paste holds `body` in `room`. Only the tests use it; game code asks
# paste_bounds_in, which says where the body may go as well.
static func is_stuck_in(room: Node, body: Node) -> bool:
	return paste_bounds_in(room, body) != null

# The room's SpecialTiles layer, or null if it has none (or there's no room).
static func _layer_in(room: Node) -> SpecialTiles:
	return room.get_node_or_null(NODE_NAME) as SpecialTiles if room != null else null

func _affect(body: CharacterBody2D, feet: Vector2, delta: float) -> void:
	var record := _record(body)
	var cell := _cell_of(feet)
	var entered: bool = cell != record.cell
	record.cell = cell
	_occupied[cell] = true
	var teleporter: Variant = teleporter_at(feet)
	if record.arrived != null && record.arrived != teleporter:
		record.arrived = null # Stepped off the square it arrived on
	if teleporter != null && record.arrived == null && _teleport(body, record, teleporter, feet):
		return
	var player := body as Player
	var rolling := player != null && player.rolling.time_left > 0
	if player != null:
		_press_simon(player, record, cell, rolling)
		_drain_poison(player, record, cell, delta)
		if _sink_in_quicksand(player, record, cell, feet, rolling, delta):
			return
	if body is Enemy:
		(body as Enemy).animator.speed_scale = (body as Enemy).ground_factor() # With any server speed boost
		_drift_on_ice(body as Enemy, feet, delta)

	if _tiles.has(cell):
		_step_on(body, record, cell, feet, entered, rolling)
	_hold_in_paste(body, record, feet, delta)
	_carry_on_conveyor(body, record, cell, feet, delta)

# Poison under the player's feet drains their clock (see the top of the script), rolling or
# not. The first bubble comes as they step on, then one every POISON_SOUND_GAP.
func _drain_poison(player: Player, record: Dictionary, cell: Vector2i, delta: float) -> void:
	if !is_poison(painted(cell)):
		record.poison_sound = 0.0
		return
	_poisoning[cell] = true
	player.drain_time(Tuning.poison_drain * delta)
	record.poison_sound -= delta
	if record.poison_sound > 0:
		return
	record.poison_sound = POISON_SOUND_GAP
	Juice.play(_sounds.poison, 0.15, POISON_PITCH)
	Juice.burst(self, player.global_position + Player.FEET, POISON_COLOR, 3, 18.0, Vector2.UP, 1.0, 0.5)

# A conveyor under `body`'s feet moves it Tuning.conveyor_speed its way, walls stopping it as
# they would a walk. Paste holds it in place instead, and a frozen enemy is out of the
# physics world. A belt that carries the player's feet onto a pit drops them down it
# (Player.drop_into_pit) unless they're rolling: a pit's collision starts below its lip, so
# a belt running into a one-row pit would otherwise carry them across its middle.
func _carry_on_conveyor(body: CharacterBody2D, record: Dictionary, cell: Vector2i, feet: Vector2,
		delta: float) -> void:
	cell = _belt_cell(cell, feet)
	var direction := conveyor_direction(painted(cell))
	var came_from: Vector2 = record.belt_way
	record.belt_way = direction
	if direction == Vector2.ZERO || record.stuck != null || !body.can_process():
		return
	# A belt lines up whoever it carries onto a turn by itself, not someone walking there. Caught
	# on a corner, it slides even someone walking, unless they're walking against the slide.
	var walking := body.velocity.length() > WALK_THRESHOLD
	if came_from != Vector2.ZERO && came_from != direction && !walking:
		record.centring = cell # Carried onto a turn
	elif record.centring != cell:
		record.centring = null # Off the square it was centring on
	if record.centring != null && body.velocity.dot(_across_belt(direction, cell, feet)) < 0:
		record.centring = null
	var step := Tuning.conveyor_speed * delta
	if record.centring != null:
		step = _centre_on_belt(body, record, direction, cell, feet, step)
	if step > 0:
		var collision := body.move_and_collide(direction * step)
		if collision != null && collision.get_normal().dot(direction) < -HEAD_ON:
			record.centring = cell # Caught on a corner: off the middle line, it slides there next
		elif collision != null:
			# Grazing a wall it runs alongside (pressed against it, or walking into it): slide on.
			body.move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	var player := body as Player
	if player != null && player.rolling.time_left == 0 \
			&& _room.is_inside_floor(player.global_position + Player.FEET) \
			&& !_room.is_floor_at(player.global_position + Player.FEET):
		player.drop_into_pit() # Not past the floor's edge, in the room's wall (_belt_cell): no pit there

# Where a belt turns, feet reach the turning square while the body's collision box still hangs
# over the corner of any wall beside it, so going the new way at once would push it into that
# corner. So, carried onto a turn (or caught on a corner), the body first goes on across the
# belt onto its middle line, at the belt's speed, and only then the belt's way: one clean
# right angle in the middle of the turning square, clear of the walls round it.
# Returns how much of `step` is left to move the belt's way this frame: none while still
# crossing, the rest once on the middle line (or as far across as a wall lets it go).
func _centre_on_belt(body: CharacterBody2D, record: Dictionary, direction: Vector2,
		cell: Vector2i, feet: Vector2, step: float) -> float:
	var across := _across_belt(direction, cell, feet)
	if across.length() > BELT_CENTRED:
		var crossing := across.limit_length(step)
		if body.move_and_collide(crossing) == null && crossing.length() < across.length():
			return 0.0
		step -= crossing.length()
	record.centring = null
	return maxf(step, 0.0)

# From `feet` straight across the belt on `cell` to its middle line.
func _across_belt(direction: Vector2, cell: Vector2i, feet: Vector2) -> Vector2:
	var across := _centre(cell) - feet
	return across - direction * across.dot(direction)

# The belt square `body` rides, its feet on `cell` (see _edge_cell), so a belt along a wall
# still moves whoever's against it.
func _belt_cell(cell: Vector2i, feet: Vector2) -> Vector2i:
	return _edge_cell(cell, feet, is_conveyor)

# The square whose tile `feet`, on `cell`, count as on. Pressed against something solid (the
# room's wall, an inner wall, a stalagmite, bars or a bumper), feet can sit a pixel or two
# inside its square, since walls' collision starts a little past their square's edge (and
# feet are a little below the player's collision box); the square they're over the edge of
# (by up to EDGE_REACH) whose frame passes `wanted` counts then. Otherwise it's `cell`.
func _edge_cell(cell: Vector2i, feet: Vector2, wanted: Callable) -> Vector2i:
	if wanted.call(painted(cell)) || !_is_solid_at(cell, feet):
		return cell
	var best := cell
	var best_gap := EDGE_REACH
	var half := Room.CELL_SIZE / 2.0
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if !wanted.call(painted(cell + step)):
			continue
		var off := (feet - _centre(cell + step)).abs()
		var gap := maxf(off.x, off.y) - half # How far outside that square the feet are
		if gap <= best_gap:
			best = cell + step
			best_gap = gap
	return best

# Whether `feet`, on `cell`, are inside something nobody stands on: past the floor's edge
# into the room's wall, or on an inner wall, a stalagmite, bars or a bumper.
func _is_solid_at(cell: Vector2i, feet: Vector2) -> bool:
	if !_room.is_inside_floor(feet) || is_bars(painted(cell)) || is_bumper(painted(cell)):
		return true
	for layer_name: String in ["InnerWalls", "Stalagmites"]:
		var layer := _room.get_node_or_null(layer_name) as TileMap
		if layer != null && layer.get_cell_source_id(0, layer.local_to_map(layer.to_local(feet))) != -1:
			return true
	return false

# What the tile on `cell` does to `body`, whose feet are on it (just `entered`, or still).
# A roll keeps the player from spikes, shocks and paste.
func _step_on(body: CharacterBody2D, record: Dictionary, cell: Vector2i, feet: Vector2,
		entered: bool, rolling: bool) -> void:
	var tile: Dictionary = _tiles[cell]
	match tile.frame:
		Frame.SPIKES:
			# A roll passes over flat spikes without setting them off.
			if tile.phase == Phase.RESTING && !rolling:
				_set_phase(cell, Phase.WARNING, Tuning.spike_warning_time)
			elif tile.phase == Phase.LIVE && !rolling && (entered || _time >= record.spike_next \
					|| record.spiked.get(cell, -1) != tile.cycle):
				record.spiked[cell] = tile.cycle
				record.spike_next = _time + Tuning.spike_interval
				_hurt(body, Tuning.spike_damage)
		Frame.WIRES, Frame.PLATE:
			if tile.frame == Frame.PLATE && tile.phase == Phase.RESTING && !tile.has("rearm_at"):
				_set_phase(cell, Phase.WARNING, Tuning.plate_twinkle_delay + Tuning.floor_parry_window()) # Click
				Juice.burst(self, _centre(cell), DUST, 4, 20.0, Vector2.ZERO, 1.0, 0.2)
			if tile.phase == Phase.LIVE && !rolling && record.shocked.get(cell, -1) != tile.cycle:
				record.shocked[cell] = tile.cycle
				_shock(body)
		Frame.CRACKED:
			if tile.phase == Phase.RESTING:
				_set_phase(cell, Phase.WARNING, Tuning.crack_time)
		Frame.PASTE:
			if record.stuck == null && !rolling && _time >= record.paste_free_until:
				_catch_in_paste(record, cell, feet)

# The paste on `cell` catches whoever `record` is for, starting their escape afresh.
func _catch_in_paste(record: Dictionary, cell: Vector2i, feet: Vector2) -> void:
	record.stuck = cell
	record.stretching = false
	record.snapped = false
	record.strain = 0.0
	record.hauling = false
	record.edges = 0
	record.rolls = 0
	record.was_rolling = false
	Juice.burst(self, feet, PASTE_COLOR, 6, 25.0, Vector2.ZERO, 1.5, 0.3)
	Juice.play(_sounds.stick, 0.08)

# A projectile over a teleporter goes through it like anything else, flying on the same way
# out of the far square. It flies at chest height, so it's drawn PROJECTILE_DROP above the
# floor it's over; it counts as over a teleporter if any of that span is, so a shot that
# looks like it crosses the square does.
func _carry_projectile(shot: Projectile) -> void:
	var record := _record(shot)
	var floor_point := shot.global_position + PROJECTILE_DROP
	var teleporter: Variant = null
	for step in PROJECTILE_SPAN_STEPS + 1:
		var point := shot.global_position + PROJECTILE_DROP * step / PROJECTILE_SPAN_STEPS
		teleporter = teleporter_at(point, Vector2.ONE * PROJECTILE_GRACE)
		if teleporter != null:
			break
	if record.arrived != null && record.arrived != teleporter:
		record.arrived = null
	if teleporter != null && record.arrived == null:
		_teleport(shot, record, teleporter, floor_point)

func _hurt(body: Node2D, amount: float) -> void:
	if body is Player:
		(body as Player).take_damage(amount, "", false)
	elif body is Enemy:
		(body as Enemy).hurt_by_floor(amount)

func _shock(body: Node2D) -> void:
	Juice.burst(self, body.global_position, SHOCK_COLOR, 10, 70.0, Vector2.ZERO, 1.5, 0.3)
	_hurt(body, Tuning.shock_damage)
	var player := body as Player
	if player != null && Tuning.shock_daze > 0:
		player.daze(Tuning.shock_daze)

# Swinging into live wires or a live plate breaks it: a clank, sparks, and it's dead for good.
# So does swinging at a plate in the parry window before it goes live, which is how a player
# standing on one counters it without being shocked.
func _check_clash(player: Player) -> void:
	if !player.is_slashing() || player.swing_started_frame == _clashed_swing:
		return
	var feet := player.global_position + Player.FEET
	var ahead := Direction.to_vector(player.direction)
	for reach in SWORD_REACH:
		var cell := _cell_of(feet + ahead * reach)
		if !_tiles.has(cell):
			continue
		var tile: Dictionary = _tiles[cell]
		if _counterable(tile):
			_clashed_swing = player.swing_started_frame
			_set_phase(cell, Phase.BROKEN)
			var at := _centre(cell)
			Juice.burst(self, at, Enemy.PARRY_SPARK, 14, 110.0, Vector2.ZERO, 2.0, 0.3)
			Juice.burst(self, at, SHOCK_COLOR, 10, 80.0, Vector2.ZERO, 1.5, 0.3)
			Juice.clank()
			Juice.hitstop(Enemy.PARRY_HITSTOP)
			Juice.shake(Juice.SHAKE_MEDIUM)
			return

# --- Bumpers ---

# Bounces whoever has just come up against a bumper. A body pressed against one stays
# touching it, so it bounces only on the frame it first touches (its record's `bumping`
# holds the bumpers it touched last frame); once clear, the next touch bounces it again.
func _update_bumpers() -> void:
	if _bumpers.is_empty():
		return
	var touching := {} # Instance id -> {bumper cell: true}
	for cell in _bumpers:
		for body in _bodies_against(cell):
			var record := _record(body)
			if !record.bumping.has(cell):
				_bump(body, cell)
			var cells: Dictionary = touching.get_or_add(body.get_instance_id(), {})
			cells[cell] = true
	for id: int in _bodies:
		_bodies[id].bumping = touching.get(id, {})
		_note_step(id)

# Keeps how far each body's feet moved this frame (its record's `step`), so a bump next
# frame knows which way it was going before the bumper stopped it.
func _note_step(id: int) -> void:
	var record: Dictionary = _bodies[id]
	var body := instance_from_id(id) as CharacterBody2D
	if body == null || body is Projectile:
		return
	var feet := body.global_position + Player.FEET if body is Player else (body as Enemy).feet_position()
	record.step = feet - (record.get("feet_was", feet) as Vector2)
	record.feet_was = feet

# The player (unless hidden, as after a fall) and the walking enemies touching the bumper on
# `cell`. Flying enemies pass over it, as over every floor tile (_affects).
func _bodies_against(cell: Vector2i) -> Array[CharacterBody2D]:
	var bodies: Array[CharacterBody2D] = []
	_bump_query.transform = Transform2D(0, _centre(cell))
	for hit in get_world_2d().direct_space_state.intersect_shape(_bump_query, BUMPER_MAX_BODIES):
		var player := hit.collider as Player
		if (player != null && player.visible) || _affects(hit.collider as Enemy):
			bodies.append(hit.collider)
	return bodies

# Knocks `body` back the opposite way to the one it was going as it hit the bumper on `cell`
# (both its x and its y turned round), through its own knockback (so the player isn't hurt,
# doesn't flinch and isn't made invincible), and the bumper springs. One that wasn't moving
# (pushed into it, say) is knocked straight out from the bumper's middle instead.
func _bump(body: CharacterBody2D, cell: Vector2i) -> void:
	var player := body as Player
	var step: Vector2 = _record(body).get("step", Vector2.ZERO)
	var away := -step.normalized()
	if step.length() < BUMP_MIN_STEP:
		var feet := body.global_position + Player.FEET if player != null else (body as Enemy).feet_position()
		away = (feet - _centre(cell)).normalized()
	if away == Vector2.ZERO: # Dead centre, which a solid bumper shouldn't allow: out the front
		away = Vector2.DOWN
	if player != null:
		player.knockback = away * Tuning.bumper_knockback
		player.knockback_into_pits = true # A bumper can bounce them into a pit
	else:
		(body as Enemy).knockback = away * Tuning.bumper_enemy_knockback
	_squish(cell, -away, true)
	var lit: Sprite2D = _squishes[cell]
	lit.region_enabled = false
	lit.texture = BUMPER_LIT_ART
	lit.create_tween().tween_callback(_unlight.bind(lit)).set_delay(BUMPER_LIT_TIME)
	Juice.burst(self, _centre(cell) + away * BUMPER_RADIUS, BUMPER_SPARK, 6, 50.0, away, 1.0, 0.25)
	Juice.play(_sounds.bump, 0.1)

# A bumper's springing sprite goes back to its resting art.
func _unlight(sprite: Sprite2D) -> void:
	sprite.texture = TEXTURE # _squish left its region on the resting frame
	sprite.region_enabled = true

# The bumpers' cells, for the tests.
func bumper_cells() -> Array[Vector2i]:
	return _bumpers.duplicate()

# Moves `body` so that `feet` (the point of it that stands on tiles) lands in the middle of
# where `cell` sends things. False if `cell` has no partner, so nothing happened.
func _teleport(body: Node2D, record: Dictionary, cell: Vector2i, feet: Vector2) -> bool:
	var destination: Variant = teleport_destination(cell)
	if destination == null:
		return false
	var colour := teleport_colour(painted(cell))
	Juice.burst(self, feet, colour, 12, 60.0, Vector2.ZERO, 1.5, 0.35)
	var travel := _travel_direction(body, cell, feet)
	_squish(cell, travel, true)
	_squish(destination, travel, false)
	body.global_position += _centre(destination) - feet
	record.cell = destination
	record.arrived = destination
	record.stuck = null
	var player := body as Player
	if player != null:
		player.knockback = Vector2.ZERO
	Juice.burst(self, _centre(destination), colour, 12, 60.0, Vector2.ZERO, 1.5, 0.35)
	Juice.play(_sounds.teleport, 0.08)
	return true

# Which way something was going as it went into a teleporter: a projectile the way it
# flies, a body from where its feet came onto the square towards the middle (or the way it
# was moving, if it's dead centre).
func _travel_direction(body: Node2D, cell: Vector2i, feet: Vector2) -> Vector2:
	var shot := body as Projectile
	if shot != null:
		return Direction.to_vector(shot.direction)
	var inward := _centre(cell) - feet
	if inward.length() >= 1.0:
		return inward.normalized()
	var mover := body as CharacterBody2D
	return mover.velocity.normalized() if mover != null else Vector2.ZERO

# The teleporter on `cell` squashes along `travel`, pushed the way it was entered, and
# springs back; the square it sends to (`entered` false) stretches out the same way, as
# if pushed out of. Shown on a sprite over the cell, which isn't drawn meanwhile.
# Bumpers spring the same way (_bump).
func _squish(cell: Vector2i, travel: Vector2, entered: bool) -> void:
	if _squishes.has(cell): # Still springing back from the last one
		var old: Sprite2D = _squishes[cell]
		old.queue_free()
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.region_enabled = true
	sprite.region_rect = Rect2(painted(cell) * Room.CELL_SIZE, 0, Room.CELL_SIZE, Room.CELL_SIZE)
	var home := map_to_local(cell)
	sprite.position = home
	add_child(sprite)
	_squishes[cell] = sprite
	erase_cell(0, cell)
	var horizontal := absf(travel.x) >= absf(travel.y)
	var along := SQUISH_ALONG if entered else STRETCH_ALONG
	var across := SQUISH_ACROSS if entered else STRETCH_ACROSS
	var squashed := Vector2(along, across) if horizontal else Vector2(across, along)
	if travel == Vector2.ZERO:
		squashed = Vector2.ONE * SQUISH_ALONG # Straight down onto it: squashed all round
	var pushed := home + travel * (SQUISH_SHIFT if entered else STRETCH_SHIFT)
	# Into the squash quickly, a moment held there, then a wobbly spring back.
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "scale", squashed, SQUISH_IN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite, "position", pushed, SQUISH_IN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(SQUISH_HOLD)
	tween.tween_property(sprite, "scale", Vector2.ONE, SQUISH_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite, "position", home, SQUISH_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_end_squish.bind(cell, sprite))

func _end_squish(cell: Vector2i, sprite: Sprite2D) -> void:
	if _squishes.get(cell) == sprite:
		_squishes.erase(cell)
		_show_frame(cell, painted(cell))
	sprite.queue_free()

static func teleport_colour(frame: int) -> Color:
	var colours := [Color("e85050"), Color("4f8fff"), Color("4fd060"), Color("f0d040")]
	return colours[clampi(frame - Frame.TELEPORT_1, 0, TELEPORT_PAIRS - 1)]

# Caught in paste: kept within Tuning.paste_reach of the paste's edge, and pulled back to
# the middle whenever it stops moving. The player gets out with Tuning.paste_rolls_to_escape
# rolls (the ones before only strain against it); otherwise it holds for good.
# Enemies walk as usual inside it, run on the spot at its edge (Enemy.ground_motion), and
# are hauled back to the middle after Tuning.paste_enemy_strain_time there.
func _hold_in_paste(body: CharacterBody2D, record: Dictionary, feet: Vector2, delta: float) -> void:
	if record.stuck == null:
		return
	var cell: Vector2i = record.stuck
	var player := body as Player
	_held[cell] = true
	if player != null && _rolled_free(player, record, feet):
		return
	var offset := feet - _centre(cell)
	var half := Room.CELL_SIZE / 2.0 + Tuning.paste_reach
	var held := offset.clamp(-Vector2.ONE * half, Vector2.ONE * half)
	# Enemies stop just short of the edge (their next step would cross it), hence the slack.
	var at_limit := held != offset || maxf(absf(offset.x), absf(offset.y)) >= half - PASTE_EDGE_SLACK
	var pull := _player_pulled(player, record, at_limit) if player != null \
		else _enemy_pulled(record, at_limit, offset, feet, delta)
	if record.stuck == null: # The enemy tore free
		return
	if pull:
		var speed := Tuning.paste_pull if player != null else Tuning.paste_enemy_pull
		held = _pull_back(record, held, offset, speed * delta)
	if offset.length() <= PASTE_REARM_DISTANCE:
		_back_in_the_middle(record)
	if held != offset:
		body.move_and_collide(held - offset)

# Counts the player's rolls against the paste: the ones before the last strain against it
# (a creak, higher each time); the last tears them free. True if they're free.
func _rolled_free(player: Player, record: Dictionary, feet: Vector2) -> bool:
	var rolling := player.rolling.time_left > 0
	var new_roll: bool = rolling && !record.was_rolling
	record.was_rolling = rolling
	if !new_roll:
		return false
	record.rolls += 1
	var heading := Direction.to_vector(player.direction)
	if record.rolls >= Tuning.paste_rolls_to_escape:
		_free_from_paste(record, feet, heading, Tuning.roll_duration + 0.2) # Not caught again mid-roll
		return true
	Juice.burst(self, feet, PASTE_COLOR, 6, 40.0, heading, 1.5, 0.3)
	Juice.play(_sounds.stretch, 0.08, 1.0 + 0.15 * record.rolls) # Higher as it gives
	return false

# The player creaks at the paste's limit and is pulled back whenever they stop walking.
# True if the paste pulls them this frame.
func _player_pulled(player: Player, record: Dictionary, at_limit: bool) -> bool:
	var walking := player.velocity.length() > MOVING_SPEED
	if at_limit && walking && !record.stretching:
		record.stretching = true
		Juice.play(_sounds.stretch, 0.08)
	if walking:
		return false
	record.stretching = false
	return true

# An enemy runs on the spot at the edge (Enemy.ground_motion) for
# Tuning.paste_enemy_strain_time, then is slowly hauled back to the middle
# (Tuning.paste_enemy_pull), where it can set off again; it can't walk while hauled
# (is_hauling). The Tuning.paste_enemy_escape_edges-th time it reaches the edge, it tears
# free. True if the paste pulls it this frame.
func _enemy_pulled(record: Dictionary, at_limit: bool, offset: Vector2, feet: Vector2, delta: float) -> bool:
	if record.hauling:
		return true
	if !at_limit:
		record.stretching = false
		record.strain = 0.0
		return false
	if !record.stretching: # Just reached the edge
		record.stretching = true
		record.edges += 1
		if record.edges >= Tuning.paste_enemy_escape_edges:
			_free_from_paste(record, feet, offset.normalized())
			return false
		Juice.play(_sounds.stretch, 0.08)
	record.strain += delta
	if record.strain < Tuning.paste_enemy_strain_time:
		return false
	record.hauling = true
	return true

# Moves the held offset `step` pixels back towards the paste's middle. One snap as the pull
# back starts; it's heard again only once they've been back in the middle, so a pull back
# that stops and starts makes just the one.
func _pull_back(record: Dictionary, held: Vector2, offset: Vector2, step: float) -> Vector2:
	if !record.snapped && offset.length() >= PASTE_SNAP_DISTANCE:
		Juice.play(_sounds.snap, 0.08)
		record.snapped = true
		record.snaps += 1
	return held.move_toward(Vector2.ZERO, step)

# Back in the paste's middle: the next pull back may snap, and a hauled enemy may set off again.
func _back_in_the_middle(record: Dictionary) -> void:
	record.snapped = false
	if record.hauling:
		record.hauling = false
		record.stretching = false
		record.strain = 0.0

# Lets go of whoever `record` is for, tearing free towards `direction`; the same paste can't
# catch them again for `immune_for` seconds, so they get clear of it.
func _free_from_paste(record: Dictionary, feet: Vector2, direction: Vector2,
		immune_for := ENEMY_PASTE_IMMUNITY) -> void:
	record.stuck = null
	record.hauling = false
	record.stretching = false
	record.paste_free_until = _time + immune_for
	Juice.burst(self, feet, PASTE_COLOR, 14, 70.0, direction, 2.0, 0.4)
	Juice.play(_sounds.snap, 0.08, 1.3)

# An enemy that didn't walk this frame keeps sliding on ice, slowing as it goes.
func _drift_on_ice(enemy: Enemy, feet: Vector2, delta: float) -> void:
	if !is_slick(frame_at(_room, feet)):
		enemy.slide = Vector2.ZERO
		return
	# A frozen enemy (Tuning.freeze_enemies) is out of the physics world and can't move.
	if enemy.walked_this_frame() || enemy.slide == Vector2.ZERO || !enemy.can_process():
		return
	enemy.slide = enemy.slide.move_toward(Vector2.ZERO, Tuning.enemy_slick_grip * delta)
	var collision := enemy.move_and_collide(enemy.slide * delta)
	if collision != null: # Slid into something: carry on along it, losing what went into it
		enemy.slide = enemy.slide.slide(collision.get_normal())
		enemy.move_and_collide(collision.get_remainder().slide(collision.get_normal()))

# Tiles work on every enemy but the boss (whose room has none anyway) and those that fly
# over them (Enemy.flies).
func _affects(node: Node) -> bool:
	var enemy := node as Enemy
	return enemy != null && enemy.scene_file_path != Room.BOSS_SCENE && !enemy.flies() \
		&& !enemy.is_queued_for_deletion()

# --- Quicksand ---

# How far quicksand has drawn `body` under: 0 not at all (or not the player) to 1 gone under.
# The player is drawn lowered into the sand this far, and its status bar counts down what's
# left (Player).
func sunk(body: Node) -> float:
	return _bodies.get(body.get_instance_id(), {}).get("sunk", 0.0)

static func sunk_in(room: Node, body: Node) -> float:
	var layer := _layer_in(room)
	return layer.sunk(body) if layer != null else 0.0

# The player sinks while on quicksand (not rolling) and pops back up the moment they're off
# it; all the way under, they fall as down a pitfall. True if they went under this frame.
func _sink_in_quicksand(player: Player, record: Dictionary, cell: Vector2i, feet: Vector2,
		rolling: bool, delta: float) -> bool:
	var on := is_quicksand(painted(cell))
	if on && !record.in_quicksand:
		Juice.burst(self, feet, SAND_COLOR, 6, 25.0, Vector2.ZERO, 1.5, 0.3)
		Juice.play(_sounds.stick, 0.08, QUICKSAND_STEP_PITCH)
	record.in_quicksand = on
	if !on:
		record.sunk = 0.0 # Out of it, they pop straight back up
		return false
	if rolling:
		return false
	record.sunk += delta / maxf(Tuning.quicksand_sink_time, 0.01)
	if randf() < SAND_CHANCE * delta:
		Juice.burst(self, feet, SAND_COLOR, 3, 20.0, Vector2.UP, 1.0, 0.3)
	if record.sunk < 1.0:
		return false
	record.sunk = 0.0
	record.in_quicksand = false
	Juice.burst(self, feet, SAND_COLOR, 12, 40.0, Vector2.UP, 2.0, 0.5)
	player.sink_under()
	return true

# --- Simon says ---

# True once the Simon says tiles have all been stepped on in order, or if there are none
# (so a room cleared by switches with neither opens as before). Room.is_cleared asks it.
func is_simon_solved() -> bool:
	return _simon_order.is_empty() || _simon == Simon.SOLVED

# The tiles in the order they're to be stepped on. Only the tests use it.
func simon_order() -> Array[Vector2i]:
	return _simon_order.duplicate()

# Where the sequence is up to (a Simon). Only the tests use it.
func simon_state() -> int:
	return _simon

# Shows the order from the start, after `lead_in` seconds, if the tiles are in play.
func _start_simon(lead_in: float) -> void:
	if _simon_order.is_empty() || _simon == Simon.SOLVED || _room.completion_criteria != "switches":
		return
	_simon = Simon.SHOWING
	_simon_done = 0
	_simon_clock = -lead_in
	_simon_shown = -1
	_simon_idle = 0.0

func _update_simon(delta: float) -> void:
	if _simon == Simon.OFF:
		return
	_simon_wrong_left -= delta
	if _simon_wrong_left <= 0:
		_simon_wrong = null
	if _simon == Simon.SHOWING:
		_simon_clock += delta
		var step := Tuning.simon_flash_time + Tuning.simon_gap
		var place := floori(_simon_clock / step) if _simon_clock >= 0 else -1
		if place >= _simon_order.size():
			_simon = Simon.WAITING
		elif place >= 0 && place != _simon_shown && _simon_clock - place * step < Tuning.simon_flash_time:
			_simon_shown = place
			_play_note(_simon_order[place])
	elif _simon == Simon.WAITING && _simon_done == 0:
		# Waited without a step: show it again as a reminder.
		_simon_idle += delta
		if _simon_idle >= Tuning.simon_replay_delay:
			_start_simon(0.0)
	for i in _simon_order.size():
		var cell := _simon_order[i]
		var frame := _simon_frame(cell, i)
		if get_cell_atlas_coords(0, cell).x != frame:
			_show_frame(cell, frame)
		# While the order is shown, the lit tile is drawn above the darkness so it can't be
		# missed. Only then: drawn up there it would cover the feet of a player standing on it.
		var glow: Sprite2D = _simon_glows[cell]
		glow.visible = _simon == Simon.SHOWING && frame == Frame.SIMON_LIT
		glow.position = map_to_local(cell)

# The tiles stop updating when the player leaves, and a glow is drawn above the darkness that
# hides the room they left, so one still lit then would hang in the void beside the next room.
func _hide_simon_glows() -> void:
	for glow: Sprite2D in _simon_glows.values():
		glow.visible = false

# What the Simon says tile `cell`, `i`th in the order, shows now.
func _simon_frame(cell: Vector2i, i: int) -> int:
	match _simon:
		Simon.SOLVED:
			return Frame.SIMON_DONE
		Simon.SHOWING:
			if _simon_wrong == cell:
				return Frame.SIMON_WRONG
			var step := Tuning.simon_flash_time + Tuning.simon_gap
			var into := _simon_clock - i * step
			return Frame.SIMON_LIT if into >= 0 && into < Tuning.simon_flash_time else Frame.SIMON
		Simon.WAITING:
			if _simon_wrong == cell:
				return Frame.SIMON_WRONG
			return Frame.SIMON_LIT if i < _simon_done else Frame.SIMON
	return Frame.SIMON

# The player's feet are on `cell`: stepping onto a Simon says tile presses it, once, unless
# they're rolling over it. A press while the order is being shown cuts the show short and
# counts as the first step; one on a tile already stepped on right does nothing.
func _press_simon(player: Player, record: Dictionary, cell: Vector2i, rolling: bool) -> void:
	if painted(cell) != Frame.SIMON:
		record.on_simon = null
		return
	if rolling || record.on_simon == cell:
		return
	record.on_simon = cell
	# A tile already stepped on right this time through is lit, and stepping on it again
	# (crossing back over it) counts for nothing.
	if _simon == Simon.SHOWING:
		_simon = Simon.WAITING
		_simon_done = 0
	if _simon != Simon.WAITING || _simon_order.slice(0, _simon_done).has(cell):
		return
	if _simon_order[_simon_done] != cell:
		_simon_mistake(player, cell)
		return
	_simon_done += 1
	_play_note(cell)
	Juice.burst(self, _centre(cell), SIMON_LIT_COLOR, 6, 30.0, Vector2.ZERO, 1.0, 0.25)
	if _simon_done == _simon_order.size():
		_simon = Simon.SOLVED
		for other: Vector2i in _simon_order:
			Juice.burst(self, _centre(other), Color.WHITE, 8, 40.0, Vector2.ZERO, 1.5, 0.3)
		Juice.play(_sounds.simon_done, 0.05)
		simon_done.emit()

# Stepped on the wrong tile: it hurts, shows red, and the order is shown again from the start.
func _simon_mistake(player: Player, cell: Vector2i) -> void:
	_hurt(player, Tuning.simon_damage)
	Juice.burst(self, _centre(cell), SIMON_WRONG_COLOR, 10, 50.0, Vector2.ZERO, 1.5, 0.3)
	Juice.play(_sounds.simon_wrong, 0.05)
	_simon_wrong = cell
	_simon_wrong_left = Tuning.simon_retry_delay
	_start_simon(Tuning.simon_retry_delay)

# Each tile has its own note, higher the later it comes in reading order.
func _play_note(cell: Vector2i) -> void:
	var cells := _simon_order.duplicate()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y || (a.y == b.y && a.x < b.x))
	Juice.play(_sounds.simon, 0.0, SIMON_LOWEST_PITCH + SIMON_PITCH_STEP * cells.find(cell))

# --- Arrow launchers ---

# Counts down to the next volley; every launcher in the room shoots at once.
func _update_launchers(delta: float) -> void:
	if _launchers.is_empty():
		return
	_launch_left -= delta
	if _launch_left > 0:
		return
	# A very short interval mustn't shoot every frame.
	_launch_left = maxf(_launch_left + Tuning.launcher_interval, delta)
	for cell: Vector2i in _launchers:
		_launch(cell)
	Juice.play(_sounds.launch, 0.05, LAUNCH_PITCH)

# Shoots an arrow out of the wall behind `cell`, the way its launcher faces.
func _launch(cell: Vector2i) -> void:
	var direction: String = LAUNCHERS[painted(cell)]
	var ahead := Direction.to_vector(direction)
	var arrow: Projectile = (load(TRAP_ARROW) as PackedScene).instantiate()
	arrow.direction = direction
	arrow.damage = Tuning.launcher_damage
	arrow.speed = Tuning.launcher_arrow_speed
	var start := _centre(cell) - ahead * (Room.CELL_SIZE / 2.0 - LAUNCH_INSET)
	if ahead.y == 0:
		start.y -= LAUNCH_LIFT
	arrow.position = _room.to_local(start)
	_room.add_child(arrow)
	Juice.burst(self, start, DUST, 3, 20.0, ahead, 1.0, 0.2)

# The cells with launchers, for the tests.
func launcher_cells() -> Array[Vector2i]:
	return _launchers.duplicate()

# --- Geometry ---

func _cell_of(global_point: Vector2) -> Vector2i:
	return local_to_map(to_local(global_point))

func _centre(cell: Vector2i) -> Vector2:
	return to_global(map_to_local(cell))
