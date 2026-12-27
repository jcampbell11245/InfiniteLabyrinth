extends "res://tools/tests/test_case.gd"

# The wizard's staff swipe (RangedEnemy) reads like other enemies' melee: it winds up with
# the staff raised, twinkles in that pose, and only swings once the parry window closes.

const RAISED_FRAME := 1 # Cast frame with the staff raised, just before it swings
const SWING_FRAME := 2 # Cast frame where the swing starts
const PLAYER_OFFSET := Vector2(-24, 0) # From the wizard, inside Tuning.wizard_melee_range
const TIMEOUT_MS := 5000

func wizard() -> Enemy:
	var design := RoomDesign.new()
	design.set_object(Vector2i(6, 6), "wizard")
	Overworld.test_design = design
	await boot_floor()
	Overworld.test_design = null # So later tests get real floors
	var room: Room = autoload("Game").room_by_id(Overworld.TEST_ROOM_ID)
	for child in room.get_children():
		if child is Enemy:
			return child
	return null

func test_twinkles_with_staff_raised_then_swings() -> void:
	var w: Enemy = await wizard()
	expect(w != null, "the room has a wizard")
	if w == null:
		return
	var player: Player = autoload("Game").player
	player.global_position = w.global_position + PLAYER_OFFSET
	var frames := w.animator.sprite_frames
	var twinkled := false
	var struck := false
	var followed_through := false
	var deadline := Time.get_ticks_msec() + TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		if !w._animation_is("slash"):
			if struck:
				break
			continue
		var cast := "shoot_" + w.direction
		var shown := w.animator.sprite_frames.get_frame_texture(w.animator.animation, w.animator.frame)
		if !w._parry_timer.is_stopped():
			twinkled = true
			expect(shown == frames.get_frame_texture(cast, RAISED_FRAME), "the staff is raised through the parry window")
			expect(w._hitbox.disabled, "nothing hits during the parry window")
		elif w.animator.frame == w.attack_frame:
			struck = true
			expect(twinkled, "the twinkle comes before the swing")
			expect(shown == frames.get_frame_texture(cast, SWING_FRAME), "it strikes as the swing starts")
			expect(!w._hitbox.disabled, "the swing can hit")
		elif w.animator.frame > w.attack_frame:
			followed_through = true
			expect(w._hitbox.disabled, "the follow-through can't hit")
	expect(twinkled, "it twinkled")
	expect(struck, "it struck")
	expect(followed_through, "the swing plays out")
	expect(!w._animation_is("slash"), "the swipe ends")
