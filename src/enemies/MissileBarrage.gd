class_name MissileBarrage
extends Node

# Spreads out a room's rocket missiles when several slimes fire at once, so more slimes means
# more ground to dodge rather than more hits stacked on the player.
#
# One slime at a time is the lead: its volleys aim at the player, as a lone slime's do. A
# volley started while the lead's is still out (launching or coming down) is a spread volley:
# each of its missiles tracks a point on a ring round the player instead
# (Tuning.rocket_spread_ring blast radii out), so its reticles close in round them rather
# than on them. The ring always leaves an open lane, Tuning.rocket_spread_gap degrees wide,
# heading roughly towards the middle of the room (away from the walls), so there is always
# somewhere to step out of the lead's circle to. The lane holds still while any spread missile
# is out, so the player can read it; it's picked afresh for the next barrage.
#
# Tank slimes' volleys take part too (TankSlime extends RocketSlime); their cannon doesn't.
#
# Lives as a child of its Room, made by the first slime that asks (for_room).

const NODE_NAME := "MissileBarrage"
const MAX_SLOTS := 12 # However small the circles, no more headings than this round the ring
const CENTRED := 4.0 # Pixels: a player this close to the room's middle gets a lane at random

var _lead: Variant # RocketSlime, or null; may have been freed
var _lane := 0.0 # Radians: heading of the open lane in the barrage under way
var _slots: Array[float] = [] # Radians: ring headings not yet used in this round
var _spread_out: Array = [] # Spread missiles still out (RocketMissile); untyped, as freed ones linger

# The barrage for `room`, made on first use.
static func for_room(room: Node) -> MissileBarrage:
	var existing := room.get_node_or_null(NODE_NAME) as MissileBarrage
	if existing != null:
		return existing
	var made := MissileBarrage.new()
	made.name = NODE_NAME
	room.add_child(made)
	return made

# `slime` is starting a volley: true if it leads (aims at the player), false if it spreads.
func starts_volley(slime: RocketSlime) -> bool:
	if !_lead_attacking() || slime == _lead:
		_lead = slime
		return true
	if spread_missiles().is_empty(): # A new barrage: a new lane
		_lane = _open_heading(slime.room)
		_slots.clear()
	return false

func lead() -> RocketSlime:
	return _lead if _lead_attacking() else null

func lane() -> float:
	return _lane

# Sends `missile` of a spread volley to the next free heading round the ring.
func spread(missile: RocketMissile) -> void:
	if _slots.is_empty():
		_slots = slot_headings(_lane, deg_to_rad(Tuning.rocket_spread_gap),
			Tuning.rocket_spread_ring * Tuning.rocket_blast_radius, Tuning.rocket_blast_radius)
		_slots.shuffle()
	var heading: float = _slots.pop_back()
	missile.aim_offset = Vector2.from_angle(heading) * Tuning.rocket_spread_ring * Tuning.rocket_blast_radius
	_spread_out.append(missile)

# Spread missiles still on their way.
func spread_missiles() -> Array[RocketMissile]:
	var live: Array[RocketMissile] = []
	for missile: Variant in _spread_out: # Untyped: some may have been freed
		if is_instance_valid(missile) && !(missile as Node).is_queued_for_deletion():
			live.append(missile)
	_spread_out = live
	return live

func _lead_attacking() -> bool:
	if !is_instance_valid(_lead) || (_lead as Node).is_queued_for_deletion():
		return false
	var slime: RocketSlime = _lead
	return slime.volley_left() > 0 || !slime.live_missiles().is_empty()

# Radians: towards the middle of the room from the player, give or take
# Tuning.rocket_spread_lane_jitter degrees, so the lane leads into open floor, not a wall.
func _open_heading(room: Room) -> float:
	var to_middle := room.centre - room.to_local(Game.player.global_position)
	var heading := to_middle.angle() if to_middle.length() > CENTRED else randf() * TAU
	var jitter := deg_to_rad(Tuning.rocket_spread_lane_jitter)
	return heading + randf_range(-jitter, jitter)

# Ring headings (radians) for spread reticles of `radius` set `distance` from the player,
# keeping a lane `gap` radians wide, centred on heading `lane`, clear. A circle reaches
# asin(radius / distance) either side of its heading, so the headings stop that far short of
# the lane, and are spaced for neighbouring circles to touch or overlap a little: the lane is
# the only way out.
static func slot_headings(lane_heading: float, gap: float, distance: float, radius: float) -> Array[float]:
	var reach := asin(clampf(radius / maxf(distance, 0.01), 0.0, 1.0))
	var span := TAU - gap - 2.0 * reach # Room for headings outside the lane
	if span <= 0.0: # The lane takes the whole ring: one circle, opposite it
		return [lane_heading + PI]
	var count := mini(ceili(span / maxf(2.0 * reach, 0.01)) + 1, MAX_SLOTS)
	var first := lane_heading + gap / 2.0 + reach
	var out: Array[float] = []
	for i in count:
		out.append(first + span * (0.5 if count == 1 else float(i) / (count - 1)))
	return out
