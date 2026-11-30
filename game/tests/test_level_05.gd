extends RefCounted
## Tests of level 05 «Crane» (card docs/levels/05.md, scheme В2 «the climb»,
## D259, reworked D263): the burst that floods the hall and throws the walkway
## down unless the valve on the middle tier was shut before it, the float, the
## rain over the fuse that holds the crane, and the explosion that opens the
## exit door. Also the rules
## of the ropes, the valve and the shutter, and of `CollapsePlan` and
## `Collapse` (on data of their own).
## The solutions in tests/solutions/level_05*.json play the level and its
## wrong tries.

const LEVEL_PATH := "res://levels/level_05.tscn"
const CELL := 64.0
## The heroine's height (D112).
const HEIGHT := 92.0
## The heroine's jump (D112): about her height up, about 2.3 cells across;
## with a margin for a human hand.
const JUMP_UP := 1.4 * CELL
const JUMP_ACROSS := 2.0 * CELL
## Beyond her reach for sure: more than her best jump, with a margin.
const OUT_UP := 1.8 * CELL
const OUT_ACROSS := 2.6 * CELL
## Physics ticks per real second: every window to act is at least 3 s.
const TICKS_PER_SECOND := 60

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_collapse_plan_act_1_falls_one_by_one_each_platform_then_its_lamp() -> void:
	# Act 1 is not in the level any more (D215); its rules stay for later
	# levels. One tick per second, so the seconds are ticks.
	var plan := CollapsePlan.from_data({"quake_seconds": 2, "pieces": [
		{"act": 1, "second": 1, "fall_seconds": 2}, {"act": 1, "second": 5, "fall_seconds": 2},
		{"act": 1, "second": 9, "fall_seconds": 2, "breaks": true, "crumble_seconds": 3}],
		"lamps": [{"lamp": 0, "act": 1, "second": 3, "to_row": 10}, {"lamp": 1, "act": 1, "second": 7, "to_row": 10}]},
		1.0, {"shatter_seconds": 1}, {"shake_seconds": 1})
	var starts: Array[int] = []
	for k in 3:
		var start := plan.quake_tick + int(plan.pieces[k]["at"])
		starts.append(start)
		check(plan.drop(k, start - 1, -1) == 0.0, "platform %d hangs before its turn" % k)
		check(plan.drop(k, start + int(plan.pieces[k]["fall"]), -1) == 1.0, "platform %d lies after its fall" % k)
		check(k == 0 or starts[k] > starts[k - 1], "platform %d falls after the one before" % k)
	for k in 2:
		var lamp := plan.quake_tick + int(plan.lamps[k]["at"])
		check(lamp > starts[k] and lamp < starts[k + 1], "lamp %d falls between its platform and the next" % k)
		var dark := plan.lamp_fall(k, plan.clock_end, -1)
		check(float(dark["light"]) == 0.0 and float(dark["shatter"]) == 1.0, "lamp %d lies dark and broken" % k)
	check(plan.broken(2, plan.clock_end, -1) == 1.0 and plan.broken(0, plan.clock_end, -1) == 0.0,
		"only the third platform breaks")
	var landed := starts[2] + int(plan.pieces[2]["fall"])
	check(plan.crumble(2, landed + 1, -1) == 0.0 and plan.crumble(2, plan.clock_end, -1) == 1.0,
		"it lies a moment, then crumbles")
	check(plan.shake(plan.quake_tick, -1) == 1.0 and plan.shake(plan.quake_tick - 1, -1) == 0.0,
		"the hall shakes from the first quake on")


func test_collapse_plan_slow_clock_eases_down_holds_and_eases_back() -> void:
	# One tick per second, so the seconds are ticks.
	var plan := CollapsePlan.from_data({"slow": {"from_seconds": 10, "ease_seconds": 4, "hold_seconds": 20, "tempo": 0.25}},
		1.0, {}, {})
	check(is_equal_approx(plan.slow_ticks(10.0), 10.0), "before the slow part the world keeps time")
	var last := 0.0
	for r in 60:
		var now := plan.slow_ticks(float(r))
		check(now - last <= 1.0001 and now >= last, "the slow clock never jumps or runs back at %d" % r)
		last = now
	check(is_equal_approx(plan.slow_ticks(20.0) - plan.slow_ticks(19.0), 0.25), "it holds the slow tempo")
	check(is_equal_approx(plan.slow_ticks(50.0) - plan.slow_ticks(49.0), 1.0), "and keeps time again after it")
	var expected := 10.0 + 4.0 * (1.0 + 0.25) / 2.0 + 20.0 * 0.25 + 4.0 * (1.0 + 0.25) / 2.0 + 2.0
	check(is_equal_approx(plan.slow_ticks(40.0), expected), "the eases are even ramps, %.3f" % plan.slow_ticks(40.0))


func test_collapse_plan_crane_rides_strikes_lamps_in_order_then_act_3() -> void:
	var plan := CollapsePlan.from_data({"crane": {"delay_seconds": 2, "speed": 10, "lamps": [0, 1, 2], "lamp_lead_px": 5},
		"slow": {"from_seconds": 0, "ease_seconds": 1, "hold_seconds": 0, "tempo": 1}}, 1.0, {}, {})
	plan.aim(0.0, Vector2(100.0, 20.0), [30.0, 60.0, 500.0])
	check(plan.ride_ticks == 11, "it rides the length of its way at its speed, %d ticks" % plan.ride_ticks)
	var hits := plan.crane_hits
	check(hits[0] >= plan.ride_delay and hits[1] > hits[0], "the lamps over the rail fall in order as it passes")
	check(hits[2] == -1, "a lamp beyond the end of the rail never falls")
	check(plan.crane_pose(0, Vector2(100.0, 20.0), 0.0)["at"] == Vector2.ZERO, "it waits at the start")
	check((plan.crane_pose(plan.arrival(), Vector2(100.0, 20.0), 0.0)["at"] as Vector2).is_equal_approx(Vector2(100.0, 20.0)),
		"it stops at the end of the rail")
	check(plan.act3(plan.arrival() - 1) < 0.0 and plan.act3(plan.arrival()) == 0.0, "act 3 begins on its arrival")
	check(plan.shake(0, 0) == 1.0, "her step shakes the hall")
	check(plan.shake(0, plan.arrival()) == 1.0, "the arrival shakes it again")


## A plan whose act 3 begins halfway down a level rail (D176): one tick per
## second, so the seconds are ticks.
func _mid_ride_plan() -> CollapsePlan:
	var plan := CollapsePlan.from_data({"crane": {"delay_seconds": 2, "speed": 10, "blast_way": 0.5,
		"sag_seconds": 2, "sag_px": 10, "fall_second": 3, "fall_seconds": 2},
		"pieces": [{"act": 3, "second": 2, "fall_seconds": 5, "kind": "sink"}],
		"slow": {"from_seconds": 0, "ease_seconds": 1, "hold_seconds": 40, "tempo": 0.25}}, 1.0, {}, {})
	plan.aim(0.0, Vector2(100.0, 0.0), [])
	return plan


func test_collapse_plan_act_3_can_begin_halfway_down_the_rail() -> void:
	var plan := _mid_ride_plan()
	var end := plan.ride_delay + plan.ride_ticks
	check(plan.act3_at > plan.ride_delay and plan.act3_at < end, "act 3 begins on the way, tick %d" % plan.act3_at)
	check(plan.crane_way(plan.act3_at) >= 0.5 and plan.crane_way(plan.act3_at - 1) < 0.5,
		"it begins where the crane is halfway down its rail")
	check(plan.act3(plan.act3_at - 1) < 0.0 and plan.act3(plan.act3_at) == 0.0, "act 3's clock starts there")
	check(plan.shake(0, plan.act3_at) == 1.0, "the third quake shakes the hall there")
	var a := plan.act3_at + 5
	var before := plan.crane_way(plan.act3_at - 1) - plan.crane_way(plan.act3_at - 2)
	check(plan.crane_way(a + 1) - plan.crane_way(a) < before * 0.5, "the crane rides on slower in the slow world")
	check(plan.arrival() > end, "so it reaches the end later, tick %d" % plan.arrival())
	var at_end := plan.crane_pose(plan.arrival(), Vector2(100.0, 0.0), 0.0)["at"] as Vector2
	check(is_equal_approx(at_end.x, 100.0) and at_end.y < 2.0, "it stops at the end of the rail, %s" % at_end)
	check((plan.crane_pose(plan.arrival() - 1, Vector2(100.0, 0.0), 0.0)["at"] as Vector2).y == 0.0,
		"it sags only once it is at the end")
	check(not plan.crane_down(plan.arrival()) and plan.crane_down(plan.ride_end), "and falls into the pit after that")
	var last := 0.0
	for r in plan.ride_end:
		var now := plan.crane_way(r)
		check(now >= last, "the crane never jumps back on its way at %d" % r)
		last = now


func test_collapse_plan_the_brake_holds_the_crane_where_it_was() -> void:
	var plan := _mid_ride_plan()
	var at := plan.act3_at + 4
	check(plan.can_brake(at), "the riding crane can be put on its brake")
	check(not plan.can_brake(plan.ride_delay - 1), "a waiting one cannot")
	var way := plan.crane_way(at)
	plan.brake = at
	check(not plan.can_brake(at + 1), "once on the brake it stays on it")
	check(plan.crane_way(plan.ride_end) == way, "on the brake it stays where it was")
	check(not plan.crane_down(plan.ride_end), "and never falls")
	check(plan.crane_way(at - 3) < way, "before the brake it rode as recorded")
	check(plan.act3(plan.ride_end) > plan.act3(at), "the world runs on around it")
	plan.brake = -1
	check(plan.crane_down(plan.ride_end), "without the brake it ends in the pit")
	check(not plan.can_brake(plan.ride_end), "and a falling crane cannot be held")


class FakeRoom:
	var changes: Array[Dictionary] = []

	func apply_change(_id: String, partial: Dictionary) -> bool:
		changes.append(partial)
		return true


## Her rect standing with her feet on `floor` (a rect), in its middle.
static func _standing_on(floor: Rect2) -> Rect2:
	return Rect2(Vector2(floor.get_center().x - 16.0, floor.position.y - HEIGHT), Vector2(32.0, HEIGHT))


func test_collapse_pedal_brakes_the_crane_she_jumped_into_from_a_piece_under_shift() -> void:
	var collapse := Collapse.new()
	collapse.plan = _mid_ride_plan()
	collapse.pieces = [Rect2(0, -200, 64, 16)]
	collapse.rests = [Rect2(0, 400, 64, 16)]
	collapse.crane_rect = Rect2(100, 0, 96, 16)
	collapse.crane_travel = Vector2(100.0, 0.0)
	_tree.root.add_child(collapse)
	var ride := collapse.plan.act3_at + 3
	collapse.restore_state({"clock": 0, "ride": ride, "calm": -1, "brake": -1})
	var room := FakeRoom.new()
	var crane := _standing_on(collapse.crane_load_rect())
	collapse.sense(room, -1, crane)
	collapse.sense(room, 1, crane)
	check(room.changes.is_empty() and not collapse.pedal_armed(), "standing on the crane all along does nothing")
	collapse.sense(room, -1, _standing_on(collapse.piece_rect(0)))
	collapse.sense(room, 1, crane)
	check(room.changes.is_empty(), "jumping into it in normal time does nothing")
	collapse.sense(room, -1, _standing_on(collapse.piece_rect(0)))
	collapse.sense(room, -1, crane)
	check(collapse.pedal_armed() and room.changes.is_empty(), "jumping into it under Shift makes the pedal hers")
	collapse.sense(room, -1, Rect2(crane.position - Vector2(0, 40), crane.size))
	collapse.sense(room, -1, crane)
	check(collapse.pedal_armed(), "a jump on its floor keeps it hers")
	collapse.sense(room, 1, crane)
	check(room.changes.size() == 1 and int(room.changes[0].get("brake", -2)) == ride,
		"letting go of Shift puts the crane on its brake there: %s" % [room.changes])
	collapse.free()


func test_collapse_without_a_pedal_a_jump_under_shift_does_not_make_the_crane_hers() -> void:
	var collapse := Collapse.new()
	collapse.plan = _mid_ride_plan()
	collapse.plan.pedal = false
	collapse.pieces = [Rect2(0, -200, 64, 16)]
	collapse.rests = [Rect2(0, 400, 64, 16)]
	collapse.crane_rect = Rect2(100, 0, 96, 16)
	collapse.crane_travel = Vector2(100.0, 0.0)
	_tree.root.add_child(collapse)
	collapse.restore_state({"clock": 0, "ride": collapse.plan.act3_at + 3, "calm": -1, "brake": -1})
	var room := FakeRoom.new()
	var crane := _standing_on(collapse.crane_load_rect())
	collapse.sense(room, -1, _standing_on(collapse.piece_rect(0)))
	collapse.sense(room, -1, crane)
	collapse.sense(room, 1, crane)
	check(not collapse.pedal_armed() and room.changes.is_empty(), "no pedal: letting go of Shift in the crane changes nothing")
	collapse.free()


func test_collapse_data_is_checked() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	var lamps: Array = (entry["world"] as Dictionary)["lamps"]
	var level: Dictionary = entry["collapse"]
	check(CollapsePlan.problems(level, "x", lamps.size()).is_empty(), "the level's collapse data has no problems: %s"
		% CollapsePlan.problems(level, "x", lamps.size()))
	# Level 05 has no pieces and no gate any more (D238): the rules get some.
	var good := level.duplicate(true)
	good["pieces"] = [{"act": 3, "second": 0.5, "fall_seconds": 1.0, "kind": "sink"}]
	good["gate"] = {"second": 0.2, "swing_seconds": 0.8}
	check(CollapsePlan.problems(good, "x", lamps.size()).is_empty(), "a collapse with a piece and a gate has no problems")
	var broken := good.duplicate(true)
	broken["pieces"] = "none"
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "pieces that are no list are reported")
	broken = good.duplicate(true)
	(broken["pieces"][0] as Dictionary)["act"] = 4
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a piece of act 4 is reported")
	broken = good.duplicate(true)
	(broken["pieces"][0] as Dictionary)["spin"] = "fast"
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a spin that is not a number is reported")
	broken = good.duplicate(true)
	(broken["pieces"][0] as Dictionary)["kind"] = "roll"
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "an unknown kind of fall is reported")
	broken = good.duplicate(true)
	(broken["pieces"][0] as Dictionary)["kind"] = "follow"
	(broken["pieces"][0] as Dictionary)["follow"] = 0
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a piece hung against itself is reported")
	broken = good.duplicate(true)
	(broken["slow"] as Dictionary)["tempo"] = 0
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a tempo of 0 is reported")
	broken = good.duplicate(true)
	(broken["crane"] as Dictionary)["lamps"] = [lamps.size()]
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a lamp the world does not have is reported")
	broken = good.duplicate(true)
	(broken["gate"] as Dictionary)["swing_seconds"] = 0
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a gate that swings in no time is reported")
	broken = good.duplicate(true)
	(broken["crane"] as Dictionary)["falls"] = "never"
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a crane 'falls' that is no yes or no is reported")
	broken = good.duplicate(true)
	broken["gate"] = "open"
	check(not CollapsePlan.problems(broken, "x", lamps.size()).is_empty(), "a gate that is no object is reported")
	check(not CollapsePlan.problems(null, "x", 1).is_empty(), "no collapse object is reported")


## Level 05 В2 (D259): a piece of act 2 hangs until the crane sets off and
## breaks off `second` after that; before her step (or the fuse) it hangs.
func test_collapse_plan_act_2_pieces_fall_when_the_crane_sets_off() -> void:
	var plan := CollapsePlan.from_data({"quake_seconds": 0.0,
		"pieces": [{"act": 2, "second": 0.5, "fall_seconds": 1.0}],
		"crane": {"delay_seconds": 1.0, "speed": 60, "falls": false}}, 60.0, {}, {})
	plan.aim(0.0, Vector2(600, 0), [])
	check(plan.drop(0, 9999, -1) == 0.0, "before the crane is let go the piece hangs")
	check(plan.drop(0, 9999, 60 + 29) == 0.0, "it hangs until `second` after the crane sets off")
	check(plan.drop(0, 9999, 60 + 30 + 30) > 0.4, "then it falls")
	check(plan.drop(0, 9999, 60 + 30 + 60) == 1.0, "and lies once it has fallen")
	check(plan.ride_end >= 60 + 30 + 60, "the ride counter runs until the piece is down")


func test_world_darkness_and_lamp_radius_are_checked() -> void:
	var good := {"darkness": "#17171e", "lamps": [{"x": 1, "drop": 1, "radius_px": 400}]}
	check(WorldData.validate_layout(good, "x").is_empty(), "a darker room and a lamp's own radius are fine")
	check(not WorldData.validate_layout({"darkness": "dark"}, "x").is_empty(), "a darkness that is no colour is reported")
	check(not WorldData.validate_layout({"lamps": [{"x": 1, "drop": 1, "radius_px": 0}]}, "x").is_empty(),
		"a lamp radius of 0 is reported")


func test_collapse_plan_blast_flares_up_at_the_third_quake_and_dies() -> void:
	var plan := _mid_ride_plan()
	plan.blast_ticks = 20
	var a := plan.act3_at
	check(plan.blast_light(a - 1) == 0.0 and plan.blast_age(a - 1) < 0.0, "no explosion before the third quake")
	var peak := 0.0
	for r in range(a, plan.ride_end):
		peak = maxf(peak, plan.blast_light(r))
	check(peak > 0.95, "it flashes at full light, %.2f" % peak)
	check(plan.blast_light(a + 100000) == 0.0, "and dies out")


func test_collapse_plan_the_gate_swings_aside_after_the_third_quake() -> void:
	var plan := CollapsePlan.from_data({"crane": {"delay_seconds": 2, "speed": 10, "blast_way": 0.5},
		"gate": {"second": 2, "swing_seconds": 3}}, 1.0, {}, {})
	plan.aim(0.0, Vector2(100.0, 0.0), [])
	var tears := plan.act3_at + 2
	check(plan.gate_open(-1) == 0.0 and plan.gate_open(tears) == 0.0, "the slab hangs on both chains until its chain tears")
	check(plan.gate_open(tears + 1) > 0.0 and plan.gate_open(tears + 2) < 1.0, "then swings aside")
	check(plan.gate_open(tears + 3) == 1.0, "and stays aside")
	check(plan.gate_open(plan.ride_end) == 1.0, "for good")
	plan.brake = plan.ride_delay + 1
	check(plan.gate_open(tears + 3) == 1.0, "the crane's brake does not stop the world: the chain tears all the same")
	check(CollapsePlan.from_data({}, 1.0, {}, {}).gate_open(1000) == 0.0, "without a gate nothing swings")


func test_level_05_is_a_climb_one_and_a_half_screens_high() -> void:
	# В2 (D259): one screen wide, 28 rows high; the camera follows her.
	var room := await _load()
	var blocks := room.get_node("Blocks") as TileMapLayer
	check(blocks.get_used_rect().size == Vector2i(30, 28), "level 05 is 30x28 cells: %s" % blocks.get_used_rect())
	var exit := room.get_node("Exit") as Node2D
	var player := room.get_node("Player") as Node2D
	check(exit.global_position.x > player.global_position.x + 20.0 * CELL, "the exit is far to the right of the entrance")
	check(exit.global_position.y < player.global_position.y - 6.0 * CELL, "and far above it")
	await _free(room)


func test_level_05_the_effect_plays_before_her_eyes() -> void:
	# As she comes in the main bursts, the walkway falls and the hall fills;
	# the crane waits until the fuse lets it go.
	var room := await _load()
	var tank := room.get_node("Tank") as Water
	var collapse := room.get_node("Collapse") as Collapse
	check(tank.level < Water.LEVEL_MAX / 10, "the hall is all but empty when she comes in: %d" % tank.level)
	await _ticks(5 * TICKS_PER_SECOND)
	check(tank.level == Water.LEVEL_MAX, "five seconds later the hall is full")
	for k in collapse.pieces.size():
		check(collapse.piece_lies(k), "piece %d of the walkway has fallen in the burst" % k)
	check(collapse.ride < 0, "the crane waits on its brake")
	check(not (room.get_node("Shutter") as RopeSlab).is_open(), "the shutter bars the door")
	await _free(room)


func test_level_05_the_valve_feeds_the_hall_and_the_rain_and_the_water_stays_off_the_entrance() -> void:
	var room := await _load()
	var tank := room.get_node("Tank") as Water
	var valve := room.get_node("Valve") as Lever
	var sprinkler := room.get_node("Sprinkler") as Sprinkler
	check(valve.on and sprinkler.has_water(), "the valve is open: the rain has water")
	check(valve.target_id == tank.object_id, "the valve feeds the hall")
	# Artem's playtest (D263): the full hall never comes up to the entrance
	# ledge and its door, and the full float is out of a jump from it.
	var ledge_y := 14.0 * CELL
	tank.level = Water.LEVEL_MAX
	check(tank.surface_global_y() > ledge_y, "the full hall stays under the entrance ledge: %.0f" % tank.surface_global_y())
	var float_body: WaterFloat = tank.floats()[0]
	var full := tank.float_rect_at(float_body, Water.LEVEL_MAX)
	check(full.position.x - 5.0 * CELL > JUMP_ACROSS + CELL, "from the ledge the float is out of a jump")
	check(absf(full.position.y - 15.0 * CELL) < 0.5 * CELL, "full, the float is flush with the middle tier")
	# The valve stands on the middle tier, where only the float brings her.
	check(absf(valve.position.y - 15.0 * CELL) < 1.0 and valve.position.x >= 14.0 * CELL, "the valve stands on the middle tier")
	await _free(room)


func test_level_05_the_walkway_is_a_stair_to_the_crane_and_falls_in_the_burst() -> void:
	var room := await _load()
	var collapse := room.get_node("Collapse") as Collapse
	var tank := room.get_node("Tank") as Water
	# From the housing on the middle tier up the four pieces to the crane's load.
	var housing := Rect2(15.0 * CELL, 14.0 * CELL, CELL, CELL)
	var steps: Array[Rect2] = [housing]
	for rect in collapse.pieces:
		steps.append(rect)
	steps.append(collapse.crane_load_rect())
	for k in range(1, steps.size()):
		var low: Rect2 = steps[k - 1]
		var high: Rect2 = steps[k]
		check(low.position.y - high.position.y <= JUMP_UP and low.position.x - high.end.x <= JUMP_ACROSS,
			"step %d of the stair is one easy jump" % k)
		if k >= 2:
			check(steps[k - 2].position.y - high.position.y > OUT_UP, "step %d cannot be skipped" % k)
	check(15.0 * CELL - collapse.pieces[0].position.y > OUT_UP, "from the floor the first piece is out of reach: the housing is the way")
	check(collapse.pieces[3].position.y - 14.0 * CELL < -OUT_UP, "from the entrance ledge the walkway is out of reach")
	# Riding the full float under the walkway she keeps her head; fallen, the
	# pieces lie in the left half of the hall, clear of the float.
	var float_body: WaterFloat = tank.floats()[0]
	var full := tank.float_rect_at(float_body, Water.LEVEL_MAX)
	for rect in collapse.pieces:
		if rect.end.x > full.position.x and rect.position.x < full.end.x:
			check(full.position.y - rect.end.y >= HEIGHT, "the full float passes under a piece with room for her")
	for k in collapse.pieces.size():
		check(collapse.lost.has(k), "piece %d is lost in the water once fallen" % k)
		check(collapse.rests[k].end.x <= full.position.x, "piece %d lies clear of the float" % k)
	await _ticks(2 * TICKS_PER_SECOND)
	for k in collapse.pieces.size():
		check(collapse.piece_lies(k), "piece %d has fallen in the burst" % k)
	await _free(room)


func test_level_05_the_valve_shut_before_the_burst_keeps_the_walkway_up() -> void:
	# D263: the main bursts from the open valve; shut before, the quake never
	# comes, the walkway hangs and the hall stays dry. Opened, it bursts.
	var room := await _load()
	var collapse := room.get_node("Collapse") as Collapse
	var valve := room.get_node("Valve") as Lever
	var tank := room.get_node("Tank") as Water
	# The prelude has brought the room to the quake: back to its start, as
	# Shift held to frame 0 does, and shut the valve there.
	collapse.restore_state({"clock": 0, "ride": -1})
	tank.level = 0
	valve.on = false
	tank.powered = false
	await _ticks(3 * TICKS_PER_SECOND)
	check(collapse.clock < collapse.plan.quake_tick, "the clock stands before the quake: %d" % collapse.clock)
	for k in collapse.pieces.size():
		check(collapse.piece_hangs(k), "piece %d keeps hanging" % k)
	check(tank.level == 0, "the hall stays dry")
	valve.on = true
	await _ticks(2 * TICKS_PER_SECOND)
	for k in collapse.pieces.size():
		check(collapse.piece_lies(k), "opened, the main bursts: piece %d falls" % k)
	await _free(room)


func test_level_05_the_rain_covers_the_rise_of_the_fuse() -> void:
	var room := await _load()
	var fuse := room.get_node("Fuse") as FireRope
	var shutter_rope := room.get_node("ShutterRope") as FireRope
	var rain := _rain(room.get_node("Sprinkler") as Sprinkler)
	# The fire climbs the post in a fraction of the fuse's burn: the rain must
	# reach it wherever it is while the rain spins up.
	var rise := (fuse.points[0].y - fuse.points[1].y) / (fuse.points[0].distance_to(fuse.points[1])
		+ fuse.points[1].distance_to(fuse.points[2]) + fuse.points[2].distance_to(fuse.points[3]))
	for i in 5:
		var at := rise * float(i) / 4.0 * 0.95
		check(rain.has_point(fuse.to_global(fuse.point_at(at))), "the rain covers the fuse at %.2f of its length" % at)
	check(not rain.has_point(fuse.to_global(fuse.point_at(1.0))), "but not where it holds the crane")
	check(not rain.has_point(shutter_rope.to_global(shutter_rope.point_at(0.5))), "nor the shutter's rope")
	check(not rain.has_point((room.get_node("Torch") as Node2D).global_position), "nor the burner")
	check(shutter_rope.torch_change().is_empty() and not fuse.torch_change().is_empty(),
		"a torch lights the fuse, never the shutter's rope: only the explosion opens the door")
	await _free(room)


func test_level_05_the_fuse_holds_the_crane_and_the_blast_opens_the_door() -> void:
	var room := await _load()
	var fuse := room.get_node("Fuse") as FireRope
	var collapse := room.get_node("Collapse") as Collapse
	var shutter := room.get_node("Shutter") as RopeSlab
	var door := room.get_node("Exit/ExitDoor") as ExitDoor
	await _ticks(TICKS_PER_SECOND)
	var fake := FakeRoom.new()
	collapse.sense(fake, 1, _standing_on(collapse.crane_load_rect()))
	check(fake.changes.is_empty(), "a step onto the crane starts nothing: only the fuse does")
	check(collapse.ride < 0 and not shutter.is_open() and not door.is_open(), "the crane waits, the door is shut")
	fuse.burn = fuse.burn_ticks
	for i in 8 * TICKS_PER_SECOND:
		await _tree.physics_frame
		if door.is_open():
			break
	check(collapse.ride >= 0, "the burnt fuse lets the crane go")
	check(collapse.blast_ticks() >= 0, "the explosion has flared up")
	check((room.get_node("ShutterRope") as FireRope).is_broken(), "its scrap burnt the shutter's rope through")
	check(shutter.is_open() and door.is_open(), "the shutter has flown up and the door opened")
	await _free(room)


func test_tank_with_start_seconds_holds_its_flow_until_then() -> void:
	var tank: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	tank.size = Vector2(128, 256)
	tank.powered = true
	tank.open_flow = 1
	tank.level = 0
	_tree.root.add_child(tank)
	tank.apply_settings({"start_seconds": 1.0, "full_seconds": 2.0})
	check(tank.start_ticks > 0, "the start is counted in world ticks")
	for k in tank.start_ticks:
		tank.simulate_tick(k)
	check(tank.level == 0, "the main is shut until its start")
	tank.simulate_tick(tank.start_ticks)
	check(tank.level > 0, "then the water comes, in every branch on the same frame")
	tank.free()


func test_shutter_on_the_wall_has_no_body_and_leads_the_door() -> void:
	var room := Node2D.new()
	_tree.root.add_child(room)
	var shutter := RopeSlab.new()
	shutter.solid = false
	shutter.gate_rect = Rect2(0, 0, 120, 160)
	shutter.rise_px = 170.0
	room.add_child(shutter)
	var her := Rect2(10, 40, 44, 90)
	check(shutter.find_children("*", "StaticBody2D", true, false).is_empty(), "a shutter on the wall has no body")
	check(not shutter.blocks_player_at({"fall": -1}, her), "and never holds the world back")
	check(shutter.door_fraction() == 0.0, "shut, the door behind it is shut")
	shutter.restore_state({"fall": 1000})
	check(shutter.door_fraction() == 1.0, "flown up, the door is open")
	room.free()


func test_rope_lit_by_an_explosion_burns_once_and_stays_black_where_it_burnt() -> void:
	var rope := FireRope.new()
	rope.points = PackedVector2Array([Vector2(0, -900), Vector2(400, -900)])
	rope.apply_settings({"ignite_seconds": 1, "burn_seconds": 2})
	_tree.root.add_child(rope)
	var at := rope.ignite_tick
	rope.simulate_tick(at - 1)
	check(rope.is_whole(), "whole before the scrap lands")
	rope.simulate_tick(at)
	check(rope.is_burning(), "the scrap lights it on its frame")
	for k in 30:
		rope.simulate_tick(at + 1 + k)
	var charred := rope.charred_fraction()
	rope.burn = -1
	check(charred > 0.0 and is_equal_approx(rope.charred_fraction(), charred), "put out, it stays black where it burnt")
	rope.simulate_tick(at + 40)
	check(rope.is_whole(), "it is not lit again later")
	rope.restore_state({"burn": 10})
	check(rope.char_ticks == 10, "an old frame without 'char' is black up to its fire")
	rope.free()


func test_two_way_valve_sends_the_rain_to_one_sprinkler() -> void:
	var room := Node2D.new()
	_tree.root.add_child(room)
	var rope := FireRope.new()
	rope.object_id = "r"
	rope.points = PackedVector2Array([Vector2(0, -900), Vector2(400, -900)])
	room.add_child(rope)
	var valve: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	valve.object_id = "v"
	room.add_child(valve)
	var to_a := Sprinkler.new()
	var to_b := Sprinkler.new()
	for pair: Array in [[to_a, false], [to_b, true]]:
		var spr: Sprinkler = pair[0]
		spr.rope_sensor_ids = PackedStringArray(["r"])
		spr.valve_id = "v"
		spr.valve_on = pair[1]
		spr.size = Vector2(64, 64)
		room.add_child(spr)
	for k in 5:
		to_a.simulate_tick(k)
		to_b.simulate_tick(k)
	check(not to_a.powered and to_a.flow == 0, "no fire, no rain")
	rope.burn = 0
	for k in 120:
		to_a.simulate_tick(k)
		to_b.simulate_tick(k)
	check(to_a.powered and to_b.powered, "the sensor sees the burning rope and powers both")
	check(to_a.flow == Sprinkler.FLOW_MAX and to_b.flow == 0, "the valve sends the water to A only")
	valve.on = true
	for k in 120:
		to_a.simulate_tick(k)
		to_b.simulate_tick(k)
	check(to_a.flow == 0 and to_b.flow == Sprinkler.FLOW_MAX, "turned, it sends the water to B only")
	room.free()


func test_gate_flies_up_once_its_rope_has_burnt_through() -> void:
	var room := Node2D.new()
	_tree.root.add_child(room)
	var rope := FireRope.new()
	rope.object_id = "r"
	rope.points = PackedVector2Array([Vector2(0, 0), Vector2(100, 0)])
	room.add_child(rope)
	var gate := RopeSlab.new()
	gate.rope_id = "r"
	gate.gate_rect = Rect2(0, 0, 40, 180)
	gate.rise_px = 190.0
	room.add_child(gate)
	var opened := [false]
	gate.opened.connect(func() -> void: opened[0] = true)
	gate.simulate_tick(0)
	var her := Rect2(-10, 90, 44, 90)
	check(gate.fall == -1 and not gate.is_open(), "the gate stands while its rope holds")
	rope.burn = rope.burn_ticks
	for k in 200:
		gate.simulate_tick(k)
	check(gate.is_open() and opened[0], "then it flies up and the way is free")
	check(gate.rect_at(gate.fall).end.y < her.position.y, "up under the roof, she walks under it")
	check(gate.blocks_player_at({"fall": -1}, her), "brought down onto her it would crush her: the world waits")
	check(not gate.blocks_player_at({"fall": gate.fall}, her), "up, it does not")
	gate.restore_state({"fall": -1})
	check(not gate.is_open(), "an earlier frame shuts it again")
	room.free()


## Where a sprinkler's rain falls at full flow, global px.
func _rain(sprinkler: Sprinkler) -> Rect2:
	return Rect2(sprinkler.global_position - Vector2(sprinkler.size.x / 2.0, 0.0), sprinkler.size)


func _load() -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	return room


func _free(room: Node) -> void:
	Input.action_release("rewind")
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _ticks(count: int) -> void:
	for i in count:
		await _tree.physics_frame


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
