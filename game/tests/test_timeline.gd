extends RefCounted
## Tests of `Timeline` and `TemporalRecorder`: record, rewind to the start and
## replay give the same frames (determinism), the start of the history holds,
## the ring drops the oldest frames, a branch cuts the future. Run by
## test_runner.gd.

var failures: Array[String] = []


func _init(_tree: SceneTree) -> void:
	pass


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


## A fake temporal object: only what the recorder needs.
class FakeObject extends RefCounted:
	var object_id := ""
	var value := 0

	func _init(id: String, start: int) -> void:
		object_id = id
		value = start

	func capture_state() -> Dictionary:
		return {"value": value}

	func restore_state(state: Dictionary) -> void:
		value = int(state["value"])


## An object with an id but without the methods.
class HalfObject extends RefCounted:
	var object_id := "half"


func _frame(i: int) -> Dictionary:
	return {"door": {"open": i * 3, "locked": i % 2 == 0}, "platform": {"position": Vector2(i, 2 * i), "phase": i}}


func _filled(count: int, capacity: int = 1200) -> Timeline:
	var timeline := Timeline.new(capacity)
	for i in count:
		timeline.record(_frame(i))
	return timeline


func test_capacity_comes_from_time_json() -> void:
	var timeline := Timeline.from_config(Content.time())
	check(timeline.capacity() == 1200, "20 s at 60 ticks must hold 1200 frames, got %d" % timeline.capacity())
	check(Timeline.capacity_for({"history_seconds": 20, "physics_ticks_per_second": 60, "snapshot_every_ticks": 4}) == 300,
		"every 4th tick must hold 300 frames")
	check(Timeline.capacity_for({"history_seconds": 30, "physics_ticks_per_second": 60, "snapshot_every_ticks": 1}) == 1800,
		"changing history_seconds must change the capacity")
	check(Timeline.capacity_for({}) >= Timeline.MIN_CAPACITY, "empty data must still give a usable capacity")


func test_record_rewind_replay_is_deterministic() -> void:
	var count := 300
	var timeline := _filled(count)
	check(timeline.size() == count and timeline.at_head(), "after %d records the cursor must be at the head" % count)
	for round_number in 2:
		var back: Array[Dictionary] = [timeline.current()]
		while timeline.step_back():
			back.append(timeline.current())
		check(back.size() == count, "round %d: rewinding must visit %d frames, got %d" % [round_number, count, back.size()])
		check(timeline.at_start(), "round %d: after rewinding the cursor must be at the start" % round_number)
		for i in back.size():
			var expected := _frame(count - 1 - i)
			if back[i] != expected:
				failures.append("round %d: rewound frame %d differs from the recorded one" % [round_number, count - 1 - i])
				break
		var forward: Array[Dictionary] = [timeline.current()]
		while timeline.step_forward():
			forward.append(timeline.current())
		check(forward.size() == count, "round %d: replay must visit %d frames, got %d" % [round_number, count, forward.size()])
		check(timeline.at_head(), "round %d: after replay the cursor must be at the head" % round_number)
		for i in forward.size():
			if forward[i] != _frame(i):
				failures.append("round %d: replayed frame %d differs from the recorded one" % [round_number, i])
				break


func test_start_of_history_holds_the_first_frame() -> void:
	var empty := Timeline.new(10)
	check(not empty.step_back(), "step_back on an empty history must return false")
	check(not empty.step_forward(), "step_forward on an empty history must return false")
	check(empty.current() == {}, "an empty history must give an empty frame")
	check(empty.at_head() and empty.at_start() and empty.is_empty(), "an empty history is at its head and its start")
	var timeline := _filled(5)
	while timeline.step_back():
		pass
	for i in 10:
		check(not timeline.step_back(), "step_back at the start must return false")
	check(timeline.cursor() == timeline.first(), "the cursor must stay on the first frame")
	check(timeline.current() == _frame(0), "the world must stay on the first frame past the start")


func test_overflow_drops_the_oldest_frames() -> void:
	var timeline := _filled(25, 10)
	check(timeline.size() == 10, "a full ring must hold exactly its capacity, got %d" % timeline.size())
	check(timeline.first() == 15 and timeline.head() == 24, "the ring must keep frames 15..24, got %d..%d" % [timeline.first(), timeline.head()])
	var visited := 1
	var oldest := timeline.current()
	while timeline.step_back():
		visited += 1
		oldest = timeline.current()
	check(visited == 10, "rewinding must visit 10 frames, got %d" % visited)
	check(oldest == _frame(15), "the oldest kept frame must be frame 15")
	check(timeline.cursor() == 15, "the cursor must not go left of the oldest kept frame")
	var newest := _filled(25, 10)
	check(newest.current() == _frame(24), "the newest frame must be frame 24")


func test_record_left_of_the_head_is_refused() -> void:
	var timeline := _filled(10)
	timeline.step_back()
	timeline.step_back()
	var cursor_before := timeline.cursor()
	check(not timeline.record(_frame(99)), "record left of the head must return false")
	check(timeline.cursor() == cursor_before and timeline.head() == 9 and timeline.size() == 10,
		"a refused record must change nothing")
	check(timeline.current() == _frame(7), "the frame at the cursor must stay as recorded")


func test_branch_cuts_the_future() -> void:
	var timeline := _filled(20)
	for i in 5:
		timeline.step_back()
	check(timeline.cursor() == 14, "the cursor must be at frame 14 after five steps back")
	timeline.branch()
	check(timeline.head() == 14 and timeline.at_head(), "branch must make the cursor the head")
	check(timeline.size() == 15, "branch must keep frames 0..14, got %d" % timeline.size())
	check(not timeline.step_forward(), "the cut future must not be replayed")
	check(timeline.record({"door": {"open": -1}}), "recording must continue after a branch")
	check(timeline.head() == 15 and timeline.current() == {"door": {"open": -1}}, "the new frame must follow the cut one")
	timeline.step_back()
	check(timeline.current() == _frame(14), "going back must show the old past")
	timeline.step_forward()
	check(timeline.current() == {"door": {"open": -1}}, "going forward must show the new branch, not the old future")
	timeline.step_back()
	timeline.step_back()
	timeline.step_back()
	for i in 20:
		timeline.step_forward()
	check(timeline.current() == {"door": {"open": -1}}, "the old future must never come back")


func test_branch_at_the_head_and_on_an_empty_history_is_harmless() -> void:
	var timeline := _filled(3)
	timeline.branch()
	check(timeline.size() == 3 and timeline.head() == 2, "branch at the head must change nothing")
	var empty := Timeline.new(5)
	empty.branch()
	check(empty.is_empty(), "branch on an empty history must keep it empty")


func test_frames_are_copies() -> void:
	var timeline := Timeline.new(10)
	var frame := {"door": {"open": 5}}
	timeline.record(frame)
	frame["door"]["open"] = 999
	check(timeline.current() == {"door": {"open": 5}}, "changing the recorded dictionary must not change the history")
	var taken := timeline.current()
	taken["door"]["open"] = 777
	check(timeline.current() == {"door": {"open": 5}}, "changing a returned frame must not change the history")


func test_clear_forgets_everything() -> void:
	var timeline := _filled(8)
	timeline.step_back()
	timeline.clear()
	check(timeline.is_empty() and timeline.head() == -1 and timeline.cursor() == -1, "clear must empty the history")
	check(timeline.record(_frame(0)) and timeline.current() == _frame(0), "recording must work after clear")


func test_recorder_captures_and_restores_a_frame() -> void:
	var recorder := TemporalRecorder.new()
	var door := FakeObject.new("door", 10)
	var platform := FakeObject.new("platform", 20)
	var objects: Array = [door, platform]
	var frame := recorder.capture(objects)
	check(frame == {"door": {"value": 10}, "platform": {"value": 20}}, "capture must key states by object_id, got %s" % [frame])
	door.value = 11
	platform.value = 21
	recorder.restore(frame, objects)
	check(door.value == 10 and platform.value == 20, "restore must bring every object back")
	var late := FakeObject.new("late", 5)
	recorder.restore(frame, [late])
	check(late.value == 5, "an object that is not in the frame must stay as it is")


func test_recorder_with_a_timeline_replays_objects() -> void:
	var recorder := TemporalRecorder.new()
	var timeline := Timeline.new(100)
	var door := FakeObject.new("door", 0)
	var objects: Array = [door]
	for i in 30:
		door.value = i * 2
		timeline.record(recorder.capture(objects))
	for i in 10:
		timeline.step_back()
		recorder.restore(timeline.current(), objects)
	check(door.value == 38, "ten frames back the door must be at 38, got %d" % door.value)
	for i in 10:
		timeline.step_forward()
		recorder.restore(timeline.current(), objects)
	check(door.value == 58, "back at the head the door must be at 58, got %d" % door.value)


func test_recorder_validates_objects() -> void:
	var recorder := TemporalRecorder.new()
	check(recorder.validate([FakeObject.new("a", 0), FakeObject.new("b", 0)]).is_empty(), "good objects must pass")
	check(not recorder.validate([FakeObject.new("a", 0), FakeObject.new("a", 1)]).is_empty(), "a repeated object_id must be reported")
	check(not recorder.validate([FakeObject.new("", 0)]).is_empty(), "an empty object_id must be reported")
	check(not recorder.validate([HalfObject.new()]).is_empty(), "missing methods must be reported")
	var frame := recorder.capture([HalfObject.new(), FakeObject.new("ok", 3)])
	check(frame == {"ok": {"value": 3}}, "capture must skip an invalid object instead of failing, got %s" % [frame])


# --- a still room (D56 «а») ----------------------------------------------------

func test_hold_keeps_one_frame_and_counts_world_ticks() -> void:
	var timeline := _filled(3)
	check(timeline.same_as_head(_frame(2)) and not timeline.same_as_head(_frame(1)),
		"a frame equal to the head must read as the same, another one must not")
	for i in 5000:
		timeline.hold()
	check(timeline.size() == 3 and timeline.first() == 0, "still ticks must write no frames")
	check(timeline.held() == 5000 and timeline.world_tick() == 5002, "the head must count its still ticks")
	timeline.record(_frame(3))
	check(timeline.tick_of(3) == 5003 and timeline.held() == 0,
		"the next frame must come one world tick after the still ones, got %d" % timeline.tick_of(3))


func test_rewind_skips_the_still_ticks_in_one_step() -> void:
	var timeline := _filled(3)
	for i in 100:
		timeline.hold()
	check(not timeline.at_start() and timeline.step_back(), "still ticks are something to rewind")
	check(timeline.cursor() == 2 and timeline.world_tick() == 2, "one step back must skip all still ticks")
	check(timeline.step_back() and timeline.cursor() == 1, "the next step goes to the frame before")
	timeline.step_forward()
	check(timeline.at_head() and timeline.world_tick() == 2, "the skipped still ticks are forgotten on replay")


func test_a_still_start_is_rewound_to_its_first_tick() -> void:
	var timeline := _filled(1)
	for i in 30:
		timeline.hold()
	check(timeline.step_back() and timeline.world_tick() == 0, "the first step back skips the still start")
	check(timeline.at_start() and not timeline.step_back(), "then the history is at its start")


func test_replace_on_a_held_head_writes_a_new_frame() -> void:
	var timeline := _filled(2)
	check(timeline.replace_current(_frame(7)) and timeline.size() == 2,
		"without still ticks the head is rewritten in place")
	for i in 10:
		timeline.hold()
	check(timeline.replace_current(_frame(8)) and timeline.size() == 3, "on a held head the change goes after it")
	check(timeline.frame_at(1) == _frame(7) and timeline.current() == _frame(8),
		"the held frame must keep the state before the change")
	check(timeline.tick_of(2) == 11 and timeline.world_tick() == 11, "the change is on the tick of the present")


func test_branch_at_a_held_head_keeps_the_still_ticks() -> void:
	var timeline := _filled(2)
	for i in 10:
		timeline.hold()
	timeline.branch()
	check(timeline.held() == 10, "a branch at the head cuts nothing and keeps the present")
	timeline.step_back()
	timeline.step_back()
	timeline.branch()
	check(timeline.head() == 0 and timeline.held() == 0 and timeline.world_tick() == 0, "a branch left of the head cuts the still ticks too")


func test_clear_forgets_the_still_ticks() -> void:
	var timeline := _filled(2)
	timeline.hold()
	timeline.clear()
	check(timeline.held() == 0 and timeline.world_tick() == -1 and not timeline.hold(), "clear must forget the still ticks")


## D275: a level may have its still ticks lived again one by one: a rewind
## and a replay walk through them, the held ticks at the head stay the
## recorded future, and a branch inside still time keeps the ticks lived.
func test_still_ticks_replay_one_by_one() -> void:
	var timeline := Timeline.new(20, true)
	for value in 3:
		timeline.record(_frame(value))
	for i in 5:
		timeline.hold()
	timeline.record(_frame(3))
	for i in 3:
		timeline.hold()
	check(timeline.replays_still() and timeline.head() == 3 and timeline.world_tick() == 11, "frames at ticks 0, 1, 2, 8 and three still ticks after: tick %d" % timeline.world_tick())
	check(timeline.still_after(2) == 5 and timeline.still_after(3) == 3, "the still ticks after each frame")
	var ticks: Array[int] = []
	var frames: Array[int] = []
	while timeline.step_back():
		ticks.append(timeline.world_tick())
		frames.append(timeline.cursor())
	check(ticks == [10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0], "the rewind goes back tick by tick: %s" % [ticks])
	check(frames == [3, 3, 3, 2, 2, 2, 2, 2, 2, 1, 0], "each still tick shows the frame before it: %s" % [frames])
	check(timeline.at_start() and timeline.still_after(3) == 3, "at the start; the still ticks at the head are not lost")
	ticks.clear()
	while timeline.step_forward():
		ticks.append(timeline.world_tick())
	check(ticks == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11] and timeline.at_head(), "the replay lives every still tick again: %s" % [ticks])
	for i in 6:
		timeline.step_back()
	check(timeline.cursor() == 2 and timeline.world_tick() == 5 and timeline.frame_back() == 2 and not timeline.at_head(), "inside the still time after frame 2")
	timeline.branch()
	check(timeline.head() == 2 and timeline.at_head() and timeline.held() == 3 and timeline.world_tick() == 5, "a branch there keeps the still ticks lived")
	check(timeline.replace_current(_frame(9)) and timeline.head() == 3 and timeline.tick_of(3) == 5, "the change is a new frame on the tick of the present")


## D267: a part whose state did not change shares it with the frame before;
## a rewrite of the past never leaks into the frames that share it.
func test_unchanged_states_are_shared_and_rewrites_stay_apart() -> void:
	var timeline := Timeline.new(10)
	timeline.record({"door": {"y": 0.0}, "lamp": {"on": true}})
	timeline.record({"door": {"y": 4.0}, "lamp": {"on": true}})
	timeline.record({"door": {"y": 8.0}, "lamp": {"on": true}})
	var slots: Array = timeline.get("_slots")
	check(is_same(slots[0]["lamp"], slots[1]["lamp"]) and is_same(slots[1]["lamp"], slots[2]["lamp"]), "the unchanged lamp is one state in three frames")
	check(not is_same(slots[0]["door"], slots[1]["door"]), "the moving door has a state a frame")
	timeline.step_back()
	timeline.rewrite_past("lamp", {"on": false})
	check(timeline.frame_at(0)["lamp"]["on"] == false and timeline.frame_at(2)["lamp"]["on"] == true, "rewriting the lamp's past leaves its future as it was")
	timeline.write_at(2, "lamp", {"on": false})
	check(timeline.frame_at(1)["lamp"]["on"] == true, "writing one frame leaves the frame before it")
	var copy := timeline.frame_at(1)
	copy["lamp"]["on"] = false
	check(timeline.frame_at(1)["lamp"]["on"] == true, "a frame read out is a copy")
	timeline.branch()
	check(timeline.replace_current({"door": {"y": 4.0}, "lamp": {"on": true}}), "an interference writes the present")
	check(timeline.frame_at(1) == {"door": {"y": 4.0}, "lamp": {"on": true}}, "the present holds what was written")
