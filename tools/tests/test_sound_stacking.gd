extends "res://tools/tests/test_case.gd"

# The same sound started by several sources at once (rocket slimes launching together, one
# swing hitting a crowd) plays once, not stacked louder (Juice._would_stack).

const STREAM := preload("res://assets/sfx/missile_blast.wav")
const OTHER_STREAM := preload("res://assets/sfx/missile_whistle.wav")

var _made: Array[Node] = []

func voice(stream: AudioStream = STREAM) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	tree.root.add_child(player)
	_made.append(player)
	return player

func clean_up() -> void:
	for node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()

func test_the_same_sound_from_two_sources_at_once_plays_once() -> void:
	var juice := autoload("Juice")
	var first := voice()
	var second := voice()
	expect(juice.play(first), "the first plays")
	expect(first.playing, "and is playing")
	expect(!juice.play(second), "the second, right after, is skipped")
	expect(!second.playing, "so it isn't playing")
	clean_up()

func test_different_sounds_or_pitches_still_overlap() -> void:
	var juice := autoload("Juice")
	expect(juice.play(voice()), "one sound")
	expect(juice.play(voice(OTHER_STREAM)), "a different sound at the same moment plays")
	expect(juice.play(voice(), 0.0, 0.7), "the same sound at another pitch plays")
	clean_up()

func test_a_source_replaying_its_own_sound_is_never_skipped() -> void:
	var juice := autoload("Juice")
	var blip := voice()
	expect(juice.play(blip), "the first time")
	expect(juice.play(blip), "and straight away again: it cuts itself off, it doesn't stack")
	clean_up()

# The runner plays frames faster than real time, and the window is in real time (sounds
# keep real time through hit-stop), so the copies already playing are aged by hand.
func age_voices(juice: Node, ms: int) -> void:
	for entry: Array in juice._voices.get(STREAM, []):
		entry[2] = int(entry[2]) - ms

func test_copies_after_the_window_play_up_to_the_cap() -> void:
	var juice := autoload("Juice")
	var tuning := autoload("Tuning")
	tuning.sound_stack_max = 2
	var past_window := int(tuning.sound_stack_window * 1000.0) + 10
	expect(juice.play(voice()), "the first copy")
	age_voices(juice, past_window)
	expect(juice.play(voice()), "a second, a little later, plays over it")
	age_voices(juice, past_window)
	expect(!juice.play(voice()), "a third, with two still playing, is skipped")
	clean_up()

func test_a_skipped_one_shot_does_not_linger() -> void:
	var juice := autoload("Juice")
	var before := juice.get_child_count()
	juice.one_shot(STREAM)
	juice.one_shot(STREAM)
	await tree.process_frame
	expect_equal(juice.get_child_count(), before + 1, "only the one that plays is left")
	for child in juice.get_children().slice(before):
		child.free()
