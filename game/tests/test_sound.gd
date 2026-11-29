extends RefCounted
## Tests of the sound (task Д8, D183): the data check, which edge of a recorded
## field makes which sound, the choice of the reversed twin by the direction of
## time, the arithmetic that lands a reversed hit on its frame, and a real room
## where a door sounds forward and then reversed under Shift.
## Run by test_runner.gd.

const ROOM_PATH := "res://tests/rooms/test_room.tscn"
const BUTTONS_PATH := "res://tests/rooms/test_room_buttons.tscn"
const ACTIONS: Array[String] = [
	"move_left", "move_right", "jump", "interact", "rewind", "reset_level", "pause",
]

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


# --- data ------------------------------------------------------------------------

func test_audio_data_is_valid_and_every_file_exists() -> void:
	var data := SoundRules.config()
	for problem in SoundRules.validate(data):
		check(false, problem)
	for class_key: String in data["objects"]:
		for rule: Dictionary in data["objects"][class_key]:
			for sound_name in SoundRules.rule_sounds(rule):
				check(ResourceLoader.exists(SoundRules.path(data, sound_name, true)),
					"%s: '%s' plays under Shift, so it needs its reversed twin" % [class_key, sound_name])


func test_audio_data_check_catches_broken_data() -> void:
	var good := SoundRules.config()
	check(not SoundRules.validate("text").is_empty(), "a non-object audio.json must be reported")
	for key in ["sounds", "folder", "still_ticks", "positional", "objects", "time", "heroine", "ambience", "ui", "sparks", "minecart"]:
		var broken := good.duplicate(true)
		broken.erase(key)
		check(not SoundRules.validate(broken, false).is_empty(), "missing '%s' in audio.json must be reported" % key)
	var cases := {
		"an unknown sound in a rule": func(d: Dictionary) -> void: d["objects"]["Door"][0]["stop"] = "no_such_sound",
		"a loop where a one-shot is needed": func(d: Dictionary) -> void: d["objects"]["Door"][0]["stop"] = "door_move",
		"a one-shot where a loop is needed": func(d: Dictionary) -> void: d["objects"]["Door"][0]["loop"] = "door_stop",
		"an unknown kind": func(d: Dictionary) -> void: d["objects"]["Door"][0]["kind"] = "wobble",
		"a rule without a field": func(d: Dictionary) -> void: d["objects"]["Door"][0].erase("field"),
		"a while without a condition": func(d: Dictionary) -> void: d["objects"]["Sprinkler"][0].erase("above"),
		"a volume out of range": func(d: Dictionary) -> void: d["sounds"]["door_stop"]["db"] = 40,
		"a negative climax": func(d: Dictionary) -> void: d["sounds"]["lever"]["climax"] = -1,
		"a rule's db that is not a number": func(d: Dictionary) -> void: d["objects"]["Press"][0]["db"] = "loud",
		"no steps": func(d: Dictionary) -> void: d["heroine"]["steps"] = [],
		"a rewind loop that does not loop": func(d: Dictionary) -> void: d["time"]["loop"] = "door_stop",
		"no gap between menu moves": func(d: Dictionary) -> void: d["ui"].erase("move_gap_seconds"),
		"a gust layer that does not loop": func(d: Dictionary) -> void: d["time"]["gust"] = "door_stop",
		"a negative push of the gust": func(d: Dictionary) -> void: d["time"]["gust_kick"] = -1,
		"no pitch_follow of Shift": func(d: Dictionary) -> void: d["time"].erase("pitch_follow"),
	}
	for what: String in cases:
		var broken := good.duplicate(true)
		(cases[what] as Callable).call(broken)
		check(not SoundRules.validate(broken, false).is_empty(), what + " must be reported")
	var missing := good.duplicate(true)
	missing["sounds"]["ghost"] = {"db": 0}
	check(not SoundRules.validate(missing).is_empty(), "a sound without its file must be reported")


# --- rules ---------------------------------------------------------------------------

func test_edges_of_each_kind() -> void:
	var flag := {"kind": "flag", "field": "pressed", "on": "button", "off": "button_up"}
	check(SoundRules.edge_sounds(flag, false, true) == ["button"], "a flag turning on plays 'on'")
	check(SoundRules.edge_sounds(flag, true, false) == ["button_up"], "a flag turning off plays 'off'")
	check(SoundRules.edge_sounds(flag, true, true).is_empty(), "a flag that stays plays nothing")
	var set_rule := {"kind": "set", "field": "burn", "sound": "ignite"}
	check(SoundRules.edge_sounds(set_rule, -1, 120) == ["ignite"], "-1 turning into a tick plays the sound")
	check(SoundRules.edge_sounds(set_rule, 120, 121).is_empty(), "a running tick plays nothing")
	var change := {"kind": "change", "field": "phase", "to": 1, "sound": "ignite"}
	check(SoundRules.edge_sounds(change, 0, 1.0) == ["ignite"], "a change to 'to' plays (int and float meet)")
	check(SoundRules.edge_sounds(change, 1, 2).is_empty(), "a change to another value plays nothing")
	var any_change := {"kind": "change", "field": "index", "sound": "quake"}
	check(SoundRules.edge_sounds(any_change, -1, 0) == ["quake"], "a change without 'to' plays on any change")
	check(SoundRules.edge_sounds(any_change, Vector2(1, 2), Vector2(1, 2)).is_empty(), "equal vectors are no change")
	check(SoundRules.holds({"kind": "while", "equals": 1}, 1.0), "while equals holds on the value")
	check(not SoundRules.holds({"kind": "while", "above": 0}, 0), "while above does not hold at the limit")
	var move := {"kind": "move", "field": "open", "loop": "door_move", "start": "lever", "stop": "door_stop"}
	check(SoundRules.motion_sounds(move, false) == ["door_stop"] and SoundRules.motion_sounds(move, true) == ["lever"],
		"a move plays 'start' and 'stop' at the ends of its motion")
	check(SoundRules.one_shots(move) == ["lever", "door_stop"], "the loop is not a one-shot")


func test_frames_show_where_a_move_starts_and_stops() -> void:
	# The field stands, moves for three frames and stands again.
	var values := [0, 0, 0, 1, 2, 3, 3, 3, 3]
	var value_at := func(n: int) -> Variant: return values[n] if n >= 0 and n < values.size() else null
	var move := {"kind": "move", "field": "open", "loop": "door_move", "start": "lever", "stop": "door_stop"}
	var found := {}
	for k in range(1, values.size()):
		for sound_name in SoundRules.frame_edge_sounds(move, value_at, k, 2):
			found[sound_name] = k
	check(found.get("lever") == 3, "the start is the frame of the first change, got %s" % found.get("lever"))
	check(found.get("door_stop") == 5, "the stop is the frame of the last change, got %s" % found.get("door_stop"))
	var flag := {"kind": "flag", "field": "on", "on": "lever"}
	var flags := [false, false, true, true]
	var flag_at := func(n: int) -> Variant: return flags[n] if n >= 0 and n < flags.size() else null
	check(SoundRules.frame_edge_sounds(flag, flag_at, 2, 2) == ["lever"], "a flag's edge is the frame where it turns")


func test_reach_waits_for_the_objects_own_number() -> void:
	var reach := {"kind": "reach", "field": "ride", "at": "plan.act3_at", "sound": "quake"}
	check(SoundRules.edge_sounds(reach, 236, 238, [238.0]) == ["quake"], "passing the number plays the sound")
	check(SoundRules.edge_sounds(reach, 238, 239, [238.0]).is_empty(), "after the number nothing plays")
	check(SoundRules.edge_sounds(reach, 10, 11, [5.0, 11.0]) == ["quake"], "any of a list of numbers counts")
	check(SoundRules.edge_sounds(reach, 10, 11).is_empty(), "without its numbers a reach stays quiet")
	var broken := SoundRules.config().duplicate(true)
	broken["objects"]["Collapse"][0].erase("at")
	check(not SoundRules.validate(broken, false).is_empty(), "a reach without 'at' must be reported")


func test_lead_grows_as_the_rewind_speeds_up() -> void:
	var rewind := RewindSpeed.new()
	rewind.delay_ticks = 30
	rewind.ramp_ticks = 90
	rewind.max_speed = 3.0
	check(SoundRules.frames_ahead(0.5, 0, rewind, 60.0) == 30, "before the speed-up a frame a tick")
	check(SoundRules.frames_ahead(1.0, 200, rewind, 60.0) == 180, "at full speed three frames a tick")
	var ramp := SoundRules.frames_ahead(1.5, 30, rewind, 60.0)
	check(ramp == 180, "over the ramp the speed rises from 1 to 3: 90 ticks, 180 frames, got %d" % ramp)
	var steps := 0
	var speed := RewindSpeed.new()
	speed.delay_ticks = 30
	speed.ramp_ticks = 90
	speed.max_speed = 3.0
	for i in 150:
		steps += speed.frames_for(-1)
	var predicted := SoundRules.frames_ahead(150.0 / 60.0, 0, rewind, 60.0)
	check(absi(steps - predicted) <= 2, "the lead must follow RewindSpeed: %d frames, predicted %d" % [steps, predicted])


func test_reversed_twin_plays_only_when_the_past_runs_back() -> void:
	check(not SoundRules.plays_reversed(1, false), "forward time plays the sound as recorded")
	check(not SoundRules.plays_reversed(1, true), "recording at the head plays forward")
	check(SoundRules.plays_reversed(-1, false), "under Shift the past plays reversed")
	check(not SoundRules.plays_reversed(-1, true), "an action under Shift is a new present: forward")


func test_a_reversed_hit_lands_on_its_frame() -> void:
	check(SoundRules.lead_frames(1.8, 0.0, 1.0, 60.0) == 108, "a 1.8 s clank starts 108 frames ahead")
	check(SoundRules.lead_frames(1.8, 0.0, 2.0, 60.0) == 216, "twice the rewind speed needs twice the frames")
	check(SoundRules.lead_frames(1.28, 0.25, 1.0, 60.0) == 62, "a hit later in the file needs less lead")
	check(is_equal_approx(SoundRules.reversed_offset(1.0, 0.25, 0.05), 0.7), "a late start skips to just before the hit")
	check(SoundRules.reversed_offset(0.1, 0.0, 0.5) == 0.0, "the offset never goes below the start")
	var data := SoundRules.config()
	check(SoundRules.rewind_pitch(data, 1.0) == 1.0, "a slow rewind keeps the pitch")
	check(SoundRules.rewind_pitch(data, 100.0) == float(data["rewind_pitch_max"]), "the pitch has a ceiling")


# --- a real room -------------------------------------------------------------------------

func test_a_door_sounds_forward_then_reversed_under_shift() -> void:
	await _settle()
	var room: Node = (load(ROOM_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _ticks(3)
	var sound := room.get_node_or_null("RoomSound") as RoomSound
	check(sound != null, "the Sound autoload must put a RoomSound into every room")
	if sound == null:
		room.queue_free()
		return
	# Forward: the door of the test room opens and closes by its cycle.
	await _ticks(600)
	check(_heard(sound, "loop:door_move"), "a moving door must play its loop: %s" % [sound.heard])
	check(_heard(sound, "door_stop"), "a door reaching its end must clank: %s" % [sound.heard])
	check(not _heard(sound, "_rev"), "nothing plays reversed before Shift: %s" % [sound.heard])
	# Under Shift the recorded motion runs back: reversed loop, reversed clanks.
	Input.action_press("rewind")
	var most_motion := 0
	var most_gust := 0.0
	var autoload := _tree.root.get_node("Sound")
	for i in 420:
		await _ticks(1)
		most_motion = maxi(most_motion, sound.motion)
		most_gust = maxf(most_gust, float(autoload.get("_gust_level")))
	Input.action_release("rewind")
	check(most_motion > 0, "a door rolling back under Shift is motion the gust of Shift hears (C1)")
	check(most_gust > 0.3, "a long hold with the world rolling back must raise the gust: %.2f (C1)" % most_gust)
	check(_heard(sound, "loop:door_move_rev"), "a door moving back must play the reversed loop: %s" % [sound.heard])
	check(_heard(sound, "door_stop_rev"), "an undone stop must play the reversed clank: %s" % [sound.heard])
	room.queue_free()
	await _settle()


func test_sound_changes_nothing_in_the_world() -> void:
	# Two runs of the same room, with and without its RoomSound, end equal.
	var states: Array = []
	for keep_sound in [true, false]:
		await _settle()
		var room: Node = (load(ROOM_PATH) as PackedScene).instantiate()
		_tree.root.add_child(room)
		await _ticks(2)
		if not keep_sound and room.has_node("RoomSound"):
			room.get_node("RoomSound").queue_free()
		await _ticks(240)
		Input.action_press("rewind")
		await _ticks(120)
		Input.action_release("rewind")
		await _ticks(60)
		var clock := room.find_children("*", "RoomTime", true, false)[0] as RoomTime
		states.append([clock.cursor(), TemporalRecorder.new().capture(clock.temporal_objects())])
		room.queue_free()
	await _settle()
	check(states[0] == states[1], "the sound must only listen: %s vs %s" % states)


func _heard(sound: RoomSound, what: String) -> bool:
	for entry in sound.heard:
		if entry.ends_with(" " + what) or (what.begins_with("_") and entry.ends_with(what)):
			return true
	return false


func _settle() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	await _ticks(3)


func _ticks(count: int) -> void:
	for i in count:
		await _tree.physics_frame


## A reset of the room (R, drowning, burning) puts every object back at once:
## that jump is no event, so no click, clank or loop may sound from it.
func test_a_reset_of_the_room_makes_no_sound() -> void:
	await _settle()
	var room: Node = (load(BUTTONS_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _ticks(3)
	var sound := room.get_node("RoomSound") as RoomSound
	var time: RoomTime = room.get_node("RoomTime")
	var lever: Lever = room.get_node("Lever")
	var player: Player = room.get_node("Player")
	player.respawn(lever.global_position)
	time.player_interact(player.global_position)
	await _ticks(240)
	check(_heard(sound, "lever") and _heard(sound, "door_stop"), "the lever and the opened door must sound: %s" % [sound.heard])
	var before := sound.heard.size()
	time.reset()
	await _ticks(60)
	# The platform of this room rides at its start by itself: after the reset it
	# rides again, and that is heard. The lever and the door only jumped back.
	var jumped: Array[String] = []
	for entry in sound.heard.slice(before):
		if not entry.contains("platform"):
			jumped.append(entry)
	check(jumped.is_empty(), "a reset must make no sound of the lever and the door, heard %s" % [jumped])
	var door_loop := sound.get_node_or_null("Loop_door#0") as AudioStreamPlayer2D
	check(door_loop != null and not door_loop.playing, "the door's loop must exist and be silent after the reset")
	room.queue_free()
	await _settle()


## Every sound is loaded at the start, both ways, so no file loads in the
## middle of play (D207); opening the pause is no move in the menu.
func test_streams_are_loaded_at_the_start_and_the_pause_opens_quietly() -> void:
	var sound := _tree.root.get_node_or_null("Sound")
	check(sound != null, "no Sound autoload")
	if sound == null:
		return
	var names := (SoundRules.config().get("sounds", {}) as Dictionary).size()
	check(int(sound.call("loaded_count")) >= names, "every sound must be loaded at the start: %d of %d" % [sound.call("loaded_count"), names])
	var loader := _tree.root.get_node("LevelLoader")
	loader.emit_signal("pause_opening")
	check(int(sound.get("_quiet_until")) > Time.get_ticks_msec(), "the pause's first focus must not sound as a move")


func test_the_gust_of_shift_grows_with_the_speed_and_the_world() -> void:
	var time_data := SoundRules.config()["time"] as Dictionary
	check(is_zero_approx(SoundRules.gust_target(time_data, 1.0, 3.0, 0)), "a fresh press with a still world has no gust")
	var fast := SoundRules.gust_target(time_data, 3.0, 3.0, 0)
	check(fast > 0.3 and fast > SoundRules.gust_target(time_data, 2.0, 3.0, 0), "the gust grows as the rewind speeds up: %.2f" % fast)
	check(SoundRules.gust_target(time_data, 1.0, 3.0, 1) > 0.0, "a thing rolling back raises the gust")
	check(SoundRules.gust_target(time_data, 3.0, 3.0, 9) <= 1.0, "the gust never goes above full")
	var level := 0.0
	for i in 30:
		level = SoundRules.gust_step(time_data, level, 1.0, 0, 1.0 / 60.0)
	check(level > 0.4 and level < 1.0, "the gust rises smoothly, not at once: %.2f" % level)
	var kicked := SoundRules.gust_step(time_data, 0.0, 0.0, 1, 1.0 / 60.0)
	check(kicked > 0.2, "a reversed event of the world pushes the gust: %.2f" % kicked)
	var calm := level
	for i in 30:
		calm = SoundRules.gust_step(time_data, calm, 0.0, 0, 1.0 / 60.0)
	check(calm < level and calm > 0.0, "the gust calms down smoothly")


func test_a_mouse_sweeping_a_list_ticks_once_per_gap() -> void:
	var gap := float((SoundRules.config()["ui"] as Dictionary)["move_gap_seconds"])
	check(gap > 0.0, "menu moves need a gap, or a sweep of the mouse is a burst of ticks (C1)")
	check(SoundRules.move_sounds(-1000000, 0, gap), "the first move sounds")
	check(not SoundRules.move_sounds(1000, 1000 + int(gap * 500.0), gap), "a move inside the gap is silent")
	check(SoundRules.move_sounds(1000, 1000 + int(gap * 1000.0), gap), "a move after the gap sounds")


## An act of the heroine under Shift is a new present: it sounds forward,
## once, and the rewind passing it again makes no reversed click.
func test_an_act_under_shift_sounds_forward_once() -> void:
	await _settle()
	var room: Node = (load(BUTTONS_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _ticks(3)
	var sound := room.get_node("RoomSound") as RoomSound
	var lever: Lever = room.get_node("Lever")
	var player: Player = room.get_node("Player")
	player.respawn(lever.global_position)
	await _ticks(240)
	var before := sound.heard.size()
	Input.action_press("rewind")
	await _ticks(60)
	Input.action_press("interact")
	await _ticks(1)
	Input.action_release("interact")
	await _ticks(60)
	Input.action_release("rewind")
	var levers: Array[String] = []
	for entry in sound.heard.slice(before):
		if entry.contains(" lever"):
			levers.append(entry)
	check(levers.size() == 1 and not levers[0].ends_with("_rev"), "the lever turned under Shift must click forward once, heard %s" % [levers])
	room.queue_free()
	await _settle()
