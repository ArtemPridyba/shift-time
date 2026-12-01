extends RefCounted
## Tests of level 04 «Plates» (card docs/levels/04.md, D118, D168): a time
## plate takes the direction of time. A step in normal time closes its
## shutters; a step with Shift held sends the closing into the past, so they
## open once time runs forward. Only the step counts, never standing on it.
## Then the minecart that is out of time: it rolls on under Shift while the
## world rewinds, takes the way its switches show at that moment, bumps at a
## dead end and the hoist brings it back. Its wheels press plate B at the
## buffer of dead end 3 like a step: under Shift, switch 3 goes over to the
## main line once Shift is let go (D219). The solutions in
## tests/solutions/level_04*.json play the level.

const LEVEL_PATH := "res://levels/level_04.tscn"


class FakeRoom:
	extends RefCounted
	var calls: Array = []

	func apply_change(id: String, state: Dictionary) -> bool:
		calls.append({"id": id, "state": state})
		return true


var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_shutter_moves_to_its_target_without_jumps() -> void:
	var shutter := Shutter.new()
	shutter.apply_settings({"start": "open"})
	check(shutter.is_open(), "a shutter set to start open is open")
	check(shutter.capture_state() == {"closed": 0, "target": 0}, "an open shutter records closed 0 and target 0")
	shutter.target = Shutter.CLOSED_MAX
	var max_step := int(Content.time()["max_state_step"])
	var last := shutter.closed
	for i in 5 * 60:
		shutter.simulate_tick(i)
		check(absi(shutter.closed - last) <= max_step, "a shutter moves at most max_state_step per tick")
		last = shutter.closed
	check(shutter.closed == Shutter.CLOSED_MAX, "a shutter reaches its target, is at %d" % shutter.closed)
	shutter.simulate_tick(0)
	check(shutter.closed == Shutter.CLOSED_MAX, "a shutter at its target stays")
	shutter.apply_settings({})
	check(shutter.closed == Shutter.CLOSED_MAX and shutter.target == Shutter.CLOSED_MAX, "a shutter starts closed by default")
	shutter.free()


func test_shutter_waits_rather_than_crushes() -> void:
	var shutter := Shutter.new()
	shutter.size = Vector2(32, 128)
	shutter.travel = Vector2(0, -128)
	shutter.position = Vector2(100, 64)
	shutter.apply_settings({"start": "open"})
	var under := Rect2(Vector2(84, 36), Vector2(44, 92))
	check(shutter.blocks_player_at({"closed": Shutter.CLOSED_MAX, "target": Shutter.CLOSED_MAX}, under),
		"a closed wall overlaps the heroine standing in its doorway")
	check(not shutter.blocks_player_at({"closed": 0, "target": 0}, under), "an open wall does not")
	shutter.free()


func test_plate_takes_the_direction_of_time() -> void:
	var plate := TimePlate.new()
	plate.object_id = "plate_x"
	plate.target_ids = PackedStringArray(["wall", "hatch"])
	var forward := plate.step_changes(1)
	check(forward.size() == 3, "a step changes the plate and each of its shutters")
	check(forward[0] == {"id": "plate_x", "state": {"mark": TimePlate.MARK_CLOSE}}, "a step in normal time shows the flag down")
	check(forward[1] == {"id": "wall", "state": {"target": Shutter.CLOSED_MAX}}, "a step in normal time closes the shutter")
	var back := plate.step_changes(-1)
	check(back[0] == {"id": "plate_x", "state": {"mark": TimePlate.MARK_OPEN}}, "a step under Shift shows the flag up")
	check(back[2] == {"id": "hatch", "state": {"target": 0}}, "a step under Shift opens the shutter")
	plate.free()


func test_plate_counts_only_the_step() -> void:
	var plate := TimePlate.new()
	plate.object_id = "plate_x"
	plate.target_ids = PackedStringArray(["wall"])
	plate.width = 192.0
	plate.position = Vector2(200, 448)
	var room := FakeRoom.new()
	var on := Rect2(Vector2(180, 448 - 92), Vector2(44, 92))
	var off := Rect2(Vector2(400, 448 - 92), Vector2(44, 92))
	var above := Rect2(Vector2(180, 300 - 92), Vector2(44, 92))
	check(plate.touches(on) and not plate.touches(off) and not plate.touches(above), "the plate feels feet on it, not beside or above it")
	plate.sense(room, 1, on)
	check(room.calls.size() == 2, "stepping on in normal time changes the plate and its shutter")
	plate.sense(room, -1, on)
	plate.sense(room, -1, on)
	check(room.calls.size() == 2, "standing on the plate and pressing Shift does nothing")
	plate.sense(room, -1, off)
	plate.sense(room, -1, on)
	check(room.calls.size() == 4 and room.calls[3]["state"] == {"target": 0}, "a new step under Shift opens the shutter")
	plate.forget_step()
	plate.sense(room, 1, on)
	check(room.calls.size() == 6, "after a reset the plate feels the next step")
	plate.free()


func test_data_check_knows_shutter_starts() -> void:
	check(Content._object_settings_problems({"wall": {"start": "open"}}, "x").is_empty(), "'start': 'open' is valid level data")
	check(not Content._object_settings_problems({"wall": {"start": "half"}}, "x").is_empty(), "an unknown shutter start is broken level data")


## A small track: a ramp to switch "s", main to a station, side to a dead end.
static func _track() -> RailTrack:
	return RailTrack.from_data([
		{"id": "ramp", "points": [Vector2(1000, 500), Vector2(900, 500), Vector2(800, 600)],
			"end": {"kind": "switch", "switch": "s", "main": "main", "side": "side"}},
		{"id": "main", "points": [Vector2(800, 600), Vector2(200, 600)], "end": {"kind": "stop", "stop": "station"}},
		{"id": "side", "points": [Vector2(800, 600), Vector2(700, 700), Vector2(600, 700)], "end": {"kind": "stop", "stop": "dead_end"}},
	])


static func _ride(leads_main: bool) -> Dictionary:
	return {"ride": CartRide.new(_track(), Content.objects()["minecart"], "ramp", 400.0), "main": leads_main}


## Ticks the ride at 60 a second until `done` says so or `limit` ticks pass;
## returns the ticks it took.
static func _run(ride: CartRide, leads_main: bool, done: Callable, limit: int) -> int:
	for i in limit:
		ride.step(1.0 / 60.0, func(_id: String) -> bool: return leads_main)
		if done.call():
			return i + 1
	return limit


func test_track_knows_its_segments_and_reports_broken_ones() -> void:
	var track := _track()
	check(track.problems().is_empty(), "a good track has no problems: %s" % ", ".join(track.problems()))
	check(is_equal_approx(track.length("main"), 600.0), "a segment's length is the length of its polyline")
	check(track.point_at("ramp", 50.0).is_equal_approx(Vector2(950, 500)), "a point along the first piece")
	check(track.direction_at("ramp", 150.0).is_equal_approx(Vector2(-1, 1).normalized()), "the direction along the second piece")
	var broken := RailTrack.from_data([
		{"id": "a", "points": [Vector2(0, 0), Vector2(10, 0)], "end": {"kind": "next", "to": "nowhere"}},
		{"id": "b", "points": [Vector2(0, 0)], "end": {"kind": "stop", "stop": "dead_end"}},
		{"id": "c", "points": [Vector2(0, 0), Vector2(5, 0)], "end": {"kind": "stop", "stop": "cliff"}},
	])
	check(broken.problems().size() == 3, "an unknown segment, too few points and an unknown stop are reported, got %s" % ", ".join(broken.problems()))


func test_cart_waits_parked_until_she_boards() -> void:
	var ride: CartRide = _ride(true)["ride"]
	_run(ride, true, func() -> bool: return false, 120)
	check(ride.mode == CartRide.Mode.PARKED and ride.distance == 0.0, "a parked cart stays at the park")
	check(ride.can_get_off(), "at the park she may get off")
	check(ride.board(), "a parked cart takes her")
	check(not ride.board(), "a cart already launched does not board again")
	check(not ride.can_get_off(), "once launched she can not get off")
	_run(ride, true, func() -> bool: return ride.mode == CartRide.Mode.ROLLING, 120)
	check(ride.mode == CartRide.Mode.ROLLING, "after the stopper drops the cart rolls")


func test_switch_picks_the_way_at_the_moment_the_cart_reaches_it() -> void:
	for main: bool in [true, false]:
		var ride: CartRide = _ride(main)["ride"]
		ride.board()
		_run(ride, main, func() -> bool: return ride.segment != "ramp", 600)
		check(ride.segment == ("main" if main else "side"), "with the blade %s the cart takes %s, took %s" % ["to main" if main else "to the side", "main" if main else "side", ride.segment])


func test_cart_stops_at_the_station_and_lets_her_off() -> void:
	var ride: CartRide = _ride(true)["ride"]
	ride.board()
	var ticks := _run(ride, true, func() -> bool: return ride.mode == CartRide.Mode.STOPPED, 1200)
	check(ride.mode == CartRide.Mode.STOPPED, "the cart comes to rest at the station")
	check(ride.position().is_equal_approx(Vector2(200, 600)), "it rests at the end of the line, at %s" % ride.position())
	check(ride.can_get_off() and ride.stop_kind() == RailTrack.STOP_STATION, "at the station she may get off")
	var seconds := float(ticks) / 60.0
	var speed := float(Content.objects()["minecart"]["speed_px"])
	check(seconds < (ride.track.length("ramp") + 600.0) / speed + 3.0, "the ride brakes into the station without crawling for long: %.1f s" % seconds)


func test_dead_end_bumps_and_the_hoist_takes_it_back_to_the_park() -> void:
	var ride: CartRide = _ride(false)["ride"]
	ride.board()
	_run(ride, false, func() -> bool: return ride.mode == CartRide.Mode.BUMPED, 1200)
	check(ride.mode == CartRide.Mode.BUMPED and ride.stop_kind() == RailTrack.STOP_DEAD_END, "at a dead end the cart hits the buffer")
	check(not ride.can_get_off(), "at a dead end she can not get off")
	var at_buffer := ride.position()
	ride.step(1.0 / 60.0, Callable())
	check(ride.shake_px() > 0.0, "it shakes after the hit")
	var max_jump := 0.0
	var last := ride.position()
	var hoisted := false
	var bounced := 0.0
	for i in 60 * 20:
		ride.step(1.0 / 60.0, Callable())
		max_jump = maxf(max_jump, ride.position().distance_to(last))
		last = ride.position()
		if ride.mode == CartRide.Mode.BUMPED:
			bounced = maxf(bounced, ride.position().x - at_buffer.x)
		hoisted = hoisted or ride.mode == CartRide.Mode.HOISTED
		if hoisted and ride.mode == CartRide.Mode.PARKED:
			break
	check(bounced > float(Content.objects()["minecart"]["bounce_px"]) * 0.5, "it bounced back from the buffer, %.0f px" % bounced)
	check(hoisted, "the hoist hooks the cart after the bump")
	check(ride.mode == CartRide.Mode.PARKED and ride.position().is_equal_approx(Vector2(1000, 500)), "the hoist brings it back to the park, at %s" % ride.position())
	check(max_jump <= 10.0, "it never jumps: the largest move in a tick was %.1f px" % max_jump)


func test_cart_is_out_of_time() -> void:
	# The ride has no direction of time at all: the same ticks give the same
	# ride whether Shift is held or not. In the level it is never recorded.
	var cart := Minecart.new()
	check(not cart.is_in_group("temporal"), "the cart is not a temporal object")
	check(not cart.has_method("capture_state"), "the cart keeps no history")
	cart.free()


func test_wheels_press_a_plate_like_a_step() -> void:
	var plate := TimePlate.new()
	plate.object_id = "plate_k"
	plate.target_ids = PackedStringArray(["z"])
	plate.width = 128.0
	plate.position = Vector2(500, 832)
	var room := FakeRoom.new()
	var away := Rect2()
	var wheels := Rect2(Vector2(440, 820), Vector2(140, 12))
	plate.sense(room, 1, away, [wheels])
	check(room.calls.size() == 2 and room.calls[1]["state"] == {"target": Shutter.CLOSED_MAX}, "wheels rolling onto the plate in normal time close its shutter")
	plate.sense(room, -1, away, [wheels])
	check(room.calls.size() == 2, "wheels standing on it count once")
	plate.sense(room, -1, away, [])
	plate.sense(room, -1, away, [wheels])
	check(room.calls.size() == 4 and room.calls[3]["state"] == {"target": 0}, "wheels rolling on under Shift send the closing into the past")
	plate.free()


func test_rail_switch_moves_its_blade_and_leads_by_it() -> void:
	var switch := RailSwitch.new()
	switch.main_when = RailSwitch.START_UP
	switch.apply_settings({"start": "down"})
	check(switch.capture_state() == {"blade": RailSwitch.DOWN, "target": RailSwitch.DOWN}, "a switch set to start down records it")
	check(not switch.leads_main(), "down leads to the side when main is up")
	switch.target = 0
	var max_step := int(Content.time()["max_state_step"])
	var last := switch.blade
	for i in 120:
		switch.simulate_tick(i)
		check(absi(switch.blade - last) <= max_step, "the blade moves at most max_state_step per tick")
		last = switch.blade
	check(switch.blade == 0 and switch.leads_main(), "the blade goes up and leads to the main line")
	switch.free()


func test_data_check_knows_the_minecart() -> void:
	var data: Dictionary = Content.load_json(Content.OBJECTS_PATH).duplicate(true)
	check(Content.validate_objects(data, Content.time()).is_empty(), "the shipped objects.json passes")
	(data["minecart"] as Dictionary).erase("speed_px")
	check(not Content.validate_objects(data, Content.time()).is_empty(), "a minecart without speed_px is broken data")
	data = Content.load_json(Content.OBJECTS_PATH).duplicate(true)
	data["minecart"]["seat_px"] = 200
	check(not Content.validate_objects(data, Content.time()).is_empty(), "a seat past the back of the cart is broken data")
	data = Content.load_json(Content.OBJECTS_PATH).duplicate(true)
	data["minecart"]["sling_px"] = 0
	check(not Content.validate_objects(data, Content.time()).is_empty(), "hoist slings of 0 px are broken data")
	check(Content._object_settings_problems({"switch_1": {"start": "up"}}, "x").is_empty(), "'start': 'up' is valid level data")


func test_level_has_the_plates_the_switches_the_press_and_the_cart() -> void:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var objects := {}
	for node in room.find_children("*", "", true, false):
		if node.get("object_id") != null:
			objects[str(node.get("object_id"))] = node
	check(objects.has("shutter_a") and not (objects["shutter_a"] as Shutter).is_open(), "shutter A starts closed")
	for id: String in ["switch_1", "switch_2", "switch_3"]:
		check(objects.has(id) and not (objects[id] as RailSwitch).leads_main(), "%s starts towards its dead end" % id)
	var plates := room.find_children("*", "TimePlate", true, false)
	check(plates.size() == 4, "level 04 has plates A, 2, 1 and B, has %d" % plates.size())
	for plate: Node in plates:
		for id in (plate as TimePlate).target_ids:
			check(objects.has(id), "%s drives %s, which is in the level" % [(plate as TimePlate).object_id, id])
	check(objects.has("plate_b") and (objects["plate_b"] as TimePlate).position.y == 15.0 * 64.0,
		"plate B lies on the rail of dead end 3, out of her reach")
	check(objects.has("metronome") and objects["metronome"] is Metronome and not (objects["metronome"] as Node2D).visible,
		"the metronome keeps the history moving, unseen")
	check(room.get_node_or_null("Clock") is WallClock, "the factory clock on the wall shows the world time")
	check(not ControlsData.stencils_for(ControlsData.load_data(), "level_04").is_empty(), "a stencil in the corridor tells how a plate works")
	check(room.get_node_or_null("WorldGround") != null and not (room.get_node("Blocks") as TileMapLayer).visible,
		"level 04 is drawn in the Night shop, the blockout tiles are hidden")
	var rails := room.get_node_or_null("Rails") as Rails
	check(rails != null and rails.track().problems().is_empty(), "the rails of level 04 are whole: %s" % ("" if rails == null else ", ".join(rails.track().problems())))
	var cart := room.get_node_or_null("Minecart") as Minecart
	check(cart != null and cart.intro_running(), "the intro ride runs at the start")
	var blocks := room.get_node("Blocks") as TileMapLayer
	check(blocks.get_used_rect().size == Vector2i(30, 17), "level 04 is one screen, 30x17 cells, is %s" % blocks.get_used_rect().size)
	room.queue_free()
	await _tree.process_frame


func test_cart_rolls_on_under_shift_while_the_world_rewinds() -> void:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var cart := room.get_node("Minecart") as Minecart
	var player := room.get_node("Player") as Player
	var room_time := room.get_node("RoomTime") as RoomTime
	for i in 120:
		await _tree.physics_frame
	await _intro_done(cart)
	# She lands in the tub: put her just above her seat.
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	for i in 30:
		await _tree.physics_frame
	check(player.is_riding() and cart.has_rider(), "landing in the tub she rides")
	# Switch 1 is thrown while she rides: the world has a past to rewind.
	var switch := room.get_node("Switch1") as RailSwitch
	room_time.apply_change("switch_1", {"target": RailSwitch.DOWN})
	for i in 60:
		await _tree.physics_frame
	check(switch.blade == RailSwitch.DOWN, "the thrown switch is down")
	var x_before := cart.position.x
	Input.action_press("rewind")
	for i in 60:
		await _tree.physics_frame
	var blade_after := switch.blade
	var x_after := cart.position.x
	Input.action_release("rewind")
	await _tree.physics_frame
	check(blade_after < RailSwitch.DOWN, "Shift turns the switch back (blade %d)" % blade_after)
	check(x_after < x_before - 50.0, "the cart rolls on forward under Shift (x %.0f -> %.0f)" % [x_before, x_after])
	check(player.body_rect().end.y <= cart.position.y and absf(player.position.x - cart.seat_position().x) < 1.0, "she rides in its tub")
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room.queue_free()
	await _tree.process_frame


func test_data_check_knows_the_rewind_cap() -> void:
	var entry := {"id": "level_x", "scene": "res://levels/level_04.tscn", "rewind_speed_max": 0.5}
	var problems := Content.validate_levels([entry], 20.0)
	check(not problems.is_empty(), "a rewind cap below 1 is broken data")


## Rides level 04 after its intro with switches 1 and 2 thrown to the main
## line `ago` ticks before boarding: Shift from `press` to `release` ticks after
## boarding (-1: never). Where the ride ended and the switches after it:
## { mode, segment, switch_1, switch_2, switch_3 (true: leads main) }, read
## `after_end` ticks after it stopped.
func _ride_level(press: int, release: int, after_end := 0, ago := 120) -> Dictionary:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var room_time := room.get_node("RoomTime") as RoomTime
	var cart := room.get_node("Minecart") as Minecart
	await _intro_done(cart)
	room_time.apply_change("switch_1", {"target": RailSwitch.DOWN})
	room_time.apply_change("switch_2", {"target": 0})
	for i in ago:
		await _tree.physics_frame
	var player := room.get_node("Player") as Player
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	var t := 0
	var boarded := -1
	var ended := -1
	var segment := ""
	var end_mode := -1
	while t < 1400 and (ended < 0 or t - ended < after_end):
		await _tree.physics_frame
		t += 1
		if boarded < 0 and cart.has_rider():
			boarded = t
		if boarded >= 0 and press >= 0 and t - boarded == press:
			Input.action_press("rewind")
		if boarded >= 0 and t - boarded == release:
			Input.action_release("rewind")
		if ended < 0 and (cart.ride.mode == CartRide.Mode.STOPPED or cart.ride.mode == CartRide.Mode.BUMPED):
			ended = t
			segment = cart.ride.segment
			end_mode = cart.ride.mode
	Input.action_release("rewind")
	var end := {"mode": end_mode, "segment": segment}
	for id: String in ["switch_1", "switch_2", "switch_3"]:
		end[id] = (room.get_node(id.to_pascal_case()) as RailSwitch).leads_main()
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room.queue_free()
	await _tree.process_frame
	return end


## Waits until the intro ride (from the hoist, level 04) is back at the park.
func _intro_done(cart: Minecart) -> void:
	var guard := 0
	while cart.intro_running() and guard < 1800:
		await _tree.physics_frame
		guard += 1


func test_cart_drops_from_the_hoist_onto_the_rails() -> void:
	var ride := CartRide.new(_track(), Content.objects()["minecart"], "ramp", 400.0)
	check(not ride.drop_from_hoist("nowhere", 0.0), "the hoist drops only onto the rails")
	check(ride.drop_from_hoist("main", 100.0), "a parked cart can go on the hoist")
	check(ride.mode == CartRide.Mode.HOISTED and not ride.on_rails(), "on the hoist its wheels are off the rails")
	var ticks := _run(ride, true, func() -> bool: return ride.mode != CartRide.Mode.HOISTED, 600)
	check(ticks < 600 and ride.mode == CartRide.Mode.ROLLING, "the hook lets it go onto the rails")
	check(ride.segment == "main" and absf(ride.distance - 100.0) < 5.0, "it lands where it was sent")
	_run(ride, true, func() -> bool: return ride.mode == CartRide.Mode.STOPPED, 900)
	check(ride.mode == CartRide.Mode.STOPPED, "from there it rolls on to the station")


func test_intro_rides_from_the_hoist_into_dead_end_3_and_back() -> void:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var cart := room.get_node("Minecart") as Minecart
	var plate_b := room.get_node("PlateB") as TimePlate
	var switch_3 := room.get_node("Switch3") as RailSwitch
	check(cart.intro_running() and cart.gate_closed(), "the intro runs at the start and the barrier stands")
	var hoisted := false
	var bumped_on := ""
	var t := 0
	while cart.intro_running() and t < 1800:
		await _tree.physics_frame
		t += 1
		hoisted = hoisted or cart.ride.mode == CartRide.Mode.HOISTED
		if bumped_on == "" and cart.ride.mode == CartRide.Mode.BUMPED:
			bumped_on = cart.ride.segment
	check(hoisted, "the hoist takes the empty cart past the walkway's switches")
	check(bumped_on == "spur_3", "the empty cart rolls into dead end 3 (bumped on '%s')" % bumped_on)
	check(plate_b.mark == TimePlate.MARK_CLOSE, "its wheels press plate B in normal time: the flag shows down")
	check(not switch_3.leads_main(), "switch 3 still leads to dead end 3")
	check(not cart.intro_running() and cart.ride.mode == CartRide.Mode.PARKED and not cart.gate_closed(),
		"the hoist brings it back to the park and the barrier opens")
	room.queue_free()
	await _tree.process_frame


func test_wheels_on_plate_b_under_shift_send_switch_3_to_the_main_line() -> void:
	var none: Dictionary = await _ride_level(-1, -1, 30)
	check(int(none["mode"]) == CartRide.Mode.BUMPED and str(none["segment"]) == "spur_3",
		"without Shift the cart rolls into dead end 3 (%s)" % none["segment"])
	check(not bool(none["switch_3"]), "in normal time its wheels keep switch 3 on the dead end")
	var held: Dictionary = await _ride_level(250, 520, 240)
	check(int(held["mode"]) == CartRide.Mode.BUMPED and str(held["segment"]) == "spur_3",
		"with Shift it still rolls into dead end 3: under Shift switch 3 shows the past (%s)" % held)
	check(bool(held["switch_3"]), "once Shift is let go, switch 3 goes over to the main line")
	check(bool(held["switch_1"]) and bool(held["switch_2"]), "her steps on plates 1 and 2 stay")


func test_shift_held_too_long_turns_the_walkway_back() -> void:
	# Shift from the launch: under Shift switch 1 shows the past, the dead end.
	var early: Dictionary = await _ride_level(0, 520, 0, 460)
	check(str(early["segment"]) == "spur_1", "Shift from the launch: switch 1 shows the past, dead end 1 (%s)" % early)
	# A little later, past the walkway: the rewind reaches the still time before
	# the launch, skips it at once, and the wheels on plate B under Shift cut
	# the branch before her steps (rule A).
	var erased: Dictionary = await _ride_level(160, 520, 240)
	check(str(erased["segment"]) == "spur_3" and bool(erased["switch_3"]), "the cart reaches plate B and throws switch 3 (%s)" % erased)
	check(not bool(erased["switch_1"]) and not bool(erased["switch_2"]),
		"but the branch cut her steps: the walkway's switches lead to dead ends again")


## Her picture as she sits, in room pixels (the rig's box around every part).
func _seated_box(player: Player) -> Rect2:
	var rig := player.get_node("Heroine") as HeroineRig
	return rig.global_transform * rig.body_rect()


## What her seated picture touches: a wall or floor of the room, or the I-beam
## of the hoist under the walkway; "" for nothing.
func _head_hits(room: Node2D, player: Player, rails: Rails) -> String:
	var box := _seated_box(player).grow(-1.0)
	var beam := Rect2(Vector2(rails.hoist_from_x, rails.hoist_rail_y - 6.0), Vector2(rails.hoist_to_x - rails.hoist_from_x, 12.0))
	if box.intersects(beam):
		return "the hoist's beam"
	var shape := RectangleShape2D.new()
	shape.size = box.size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, box.get_center())
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	for hit in room.get_world_2d().direct_space_state.intersect_shape(query, 4):
		var body := hit["collider"] as Node
		if body != null and body.get_parent() is Minecart:
			continue
		return str(body.name) if body != null else "something"
	return ""


func test_seated_she_never_touches_the_walkway_or_the_walls() -> void:
	# D237: she sits in the tub and looks ahead; her head stays clear of the
	# walkway at the park, on the ramp and on the hoist, on a ride into a dead
	# end and back and on a ride to the station.
	var room: Node2D = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var cart := room.get_node("Minecart") as Minecart
	var player := room.get_node("Player") as Player
	var rails := room.get_node("Rails") as Rails
	var room_time := room.get_node("RoomTime") as RoomTime
	await _intro_done(cart)
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	var hits := PackedStringArray()
	var faced_ahead := true
	var hoisted := false
	var t := 0
	# The first ride: switch 1 leads to dead end 1; the hoist brings her back.
	while t < 1500 and not (hoisted and cart.ride.mode == CartRide.Mode.PARKED):
		await _tree.physics_frame
		t += 1
		hoisted = hoisted or cart.ride.mode == CartRide.Mode.HOISTED
		# While the stopper drops she still sits down, in the open shaft.
		if player.is_riding() and cart.ride.mode != CartRide.Mode.LAUNCHING:
			var hit := _head_hits(room, player, rails)
			if hit != "" and hits.size() < 3:
				hits.append("%s at tick %d (%s)" % [hit, t, _seated_box(player)])
			faced_ahead = faced_ahead and player.facing() == cart.rider_facing()
	check(player.is_riding() and hoisted and cart.ride.mode == CartRide.Mode.PARKED, "she rides into dead end 1 and the hoist brings her back")
	# The second ride: every switch to the main line, back in the tub from the bracket.
	room_time.apply_change("switch_1", {"target": RailSwitch.DOWN})
	room_time.apply_change("switch_2", {"target": 0})
	room_time.apply_change("switch_3", {"target": 0})
	for i in 60:
		await _tree.physics_frame
	# A jump up lands on the bracket; a step left off it drops her back in
	# the tub, which starts the ride.
	Input.action_press("jump")
	for i in 6:
		await _tree.physics_frame
	Input.action_release("jump")
	for i in 50:
		await _tree.physics_frame
	Input.action_press("move_left")
	var guard := 0
	while not player.is_riding() and guard < 120:
		await _tree.physics_frame
		guard += 1
	Input.action_release("move_left")
	t = 0
	while t < 1500 and cart.ride.mode != CartRide.Mode.STOPPED:
		await _tree.physics_frame
		t += 1
		if player.is_riding() and cart.ride.mode != CartRide.Mode.LAUNCHING:
			var hit := _head_hits(room, player, rails)
			if hit != "" and hits.size() < 3:
				hits.append("%s at tick %d of the 2nd ride (%s)" % [hit, t, _seated_box(player)])
			faced_ahead = faced_ahead and player.facing() == cart.rider_facing()
	check(cart.ride.mode == CartRide.Mode.STOPPED and player.is_riding(), "the second ride takes her to the station")
	check(hits.is_empty(), "sitting, she touches nothing: %s" % ", ".join(hits))
	check(faced_ahead, "she always looks to the front of the cart")
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room.queue_free()
	await _tree.process_frame


func test_tub_turns_smoothly_at_a_bend() -> void:
	# D237: each wheel follows its own piece of the rails, the tub lies on the
	# chord between them: at a bend it turns a little every tick and both
	# wheels stay on the rails.
	var ride := CartRide.new(_track(), Content.objects()["minecart"], "ramp", 400.0)
	var leads_main := func(_id: String) -> bool: return true
	ride.board()
	var half := float(Content.objects()["minecart"]["wheelbase_px"]) / 2.0
	var last_angle := NAN
	var max_turn := 0.0
	var off_rails := 0.0
	for i in 600:
		ride.step(1.0 / 60.0, leads_main)
		if ride.mode == CartRide.Mode.STOPPED:
			break
		var wheels := ride.wheel_points(leads_main)
		check(is_equal_approx(wheels[0].distance_to(wheels[1]), 2.0 * half) or wheels[0].distance_to(wheels[1]) < 2.0 * half,
			"the wheels never part")
		var angle := (wheels[1] - wheels[0]).angle()
		if not is_nan(last_angle):
			max_turn = maxf(max_turn, absf(angle_difference(last_angle, angle)))
		last_angle = angle
		if ride.segment != "ramp" or ride.distance >= half:
			off_rails = maxf(off_rails, _off_rails(ride.track, wheels[1]))
		if ride.segment != "main" or ride.distance + half <= ride.track.length("main"):
			# Past the station's buffer the front wheel goes on straight.
			off_rails = maxf(off_rails, _off_rails(ride.track, wheels[0]))
	check(ride.mode == CartRide.Mode.STOPPED, "the test ride reaches the station")
	check(max_turn < deg_to_rad(6.0), "the tub turns at most %.1f° a tick (largest %.1f°)" % [6.0, rad_to_deg(max_turn)])
	check(off_rails < 1.0, "both wheels stay on the rails (off by %.1f px)" % off_rails)


## How far a point is from the nearest rail of the track, in pixels.
func _off_rails(track: RailTrack, point: Vector2) -> float:
	var best := INF
	for id: String in track.ids():
		var pts := track.points(id)
		for i in pts.size() - 1:
			best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, pts[i], pts[i + 1])))
	return best


func test_metronome_waits_for_the_launch_then_keeps_the_history_moving() -> void:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var room_time := room.get_node("RoomTime") as RoomTime
	var press := room.get_node("Metronome") as Door
	var cart := room.get_node("Minecart") as Minecart
	check(press.locked, "the metronome stands still until the launch")
	await _intro_done(cart)
	var player := room.get_node("Player") as Player
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	for i in 30:
		await _tree.physics_frame
	check(cart.has_rider() and not press.locked, "the launch starts the metronome by the same pull")
	var before := room_time.world.timeline.size()
	for i in 120:
		await _tree.physics_frame
	var grown := room_time.world.timeline.size() - before
	check(grown >= 100, "the running metronome writes a frame nearly every tick (%d of 120)" % grown)
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room.queue_free()
	await _tree.process_frame


func test_data_check_knows_the_intro_from_the_hoist() -> void:
	var good := {"minecart": {"intro_ride": {"segment": "main_2", "distance_px": 32, "hoist_after_seconds": 0.5}}}
	check(Content._object_settings_problems(good, "x").is_empty(), "the intro from the hoist is valid level data")
	check(Content._object_settings_problems({"minecart": {"intro_ride": true}}, "x").is_empty(), "the intro from the park still is")
	check(not Content._object_settings_problems({"metronome": {"locked": 1}}, "x").is_empty(), "'locked' must be true or false")
	for broken: Dictionary in [{"segment": "", "distance_px": 0, "hoist_after_seconds": 1},
			{"segment": "a", "distance_px": -1, "hoist_after_seconds": 1}, {"segment": "a", "distance_px": 0}]:
		check(not Content._object_settings_problems({"minecart": {"intro_ride": broken}}, "x").is_empty(),
			"a broken intro from the hoist is reported: %s" % broken)



func test_from_the_parked_cart_the_step_leads_to_the_walkway() -> void:
	# Artem 29.11: back at the park she was stuck in the tub (only R). A jump
	# up lands her on the bracket over the tub, a jump left from it on the
	# walkway.
	var room: Node2D = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var cart := room.get_node("Minecart") as Minecart
	var player := room.get_node("Player") as Player
	var step := cart.get_node("Step") as Node2D
	await _intro_done(cart)
	check(not cart.step_out(), "the step is folded while she is on foot: a jump into the shaft lands in the tub")
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	var hoisted := false
	var t := 0
	while t < 1500 and not (hoisted and cart.ride.mode == CartRide.Mode.PARKED):
		await _tree.physics_frame
		t += 1
		hoisted = hoisted or cart.ride.mode == CartRide.Mode.HOISTED
	check(player.is_riding() and cart.ride.mode == CartRide.Mode.PARKED, "the hoist brings her back to the park in the tub")
	for i in 30:
		await _tree.physics_frame
	check(cart.step_out(), "back at the park the step swings out")
	Input.action_press("jump")
	for i in 6:
		await _tree.physics_frame
	Input.action_release("jump")
	for i in 60:
		await _tree.physics_frame
	var step_top := step.global_position.y - 6.4
	check(not player.is_riding() and absf(player.global_position.y - step_top) < 3.0,
		"a jump up from the parked tub lands on the bracket (feet at %s, its top %.0f)" % [player.global_position, step_top])
	check(cart.ride.mode == CartRide.Mode.PARKED, "and starts no ride")
	Input.action_press("move_left")
	Input.action_press("jump")
	for i in 8:
		await _tree.physics_frame
	Input.action_release("jump")
	for i in 50:
		await _tree.physics_frame
	Input.action_release("move_left")
	for i in 30:
		await _tree.physics_frame
	check(player.is_on_floor() and absf(player.global_position.y - 7.0 * 64.0) < 3.0 and player.global_position.x < 26.0 * 64.0,
		"a jump left from the bracket reaches the walkway (feet at %s)" % player.global_position)
	check(not cart.step_out(), "on the walkway the step folds again")
	room.queue_free()
	await _tree.process_frame


func test_data_check_knows_backdrop_foreground_skew_and_plate_links() -> void:
	var layout := WorldData.layout(WorldData.entry("level_04")).duplicate(true)
	check(WorldData.validate_layout(layout, "level_04").is_empty(), "level 04 backdrop passes the data check")
	var bad_fg := layout.duplicate(true)
	bad_fg["backdrop"]["foreground"] = [[10, 10, 0, 50]]
	check(not WorldData.validate_layout(bad_fg, "x").is_empty(), "a zero-width foreground rect is reported")
	var bad_skew := layout.duplicate(true)
	bad_skew["backdrop"]["painted"]["Exit/ExitDoor"]["skew_y"] = 2.0
	check(not WorldData.validate_layout(bad_skew, "x").is_empty(), "a skew_y outside -0.5..0.5 is reported")
	var bad_offset := layout.duplicate(true)
	bad_offset["backdrop"]["painted"]["ShutterA"]["x_offset"] = "right"
	check(not WorldData.validate_layout(bad_offset, "x").is_empty(), "a non-numeric x_offset is reported")
	var bad_links := (Content.look()["kit_objects"] as Dictionary).duplicate(true)
	bad_links["plate_links"]["switch_1"] = "not-a-color"
	check(not Content.validate_kit_objects(bad_links).is_empty(), "a broken plate_links colour is reported")


func test_seated_heroine_tilts_with_cart_on_slope_and_resets_on_exit() -> void:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _tree.physics_frame
	var cart := room.get_node("Minecart") as Minecart
	var player := room.get_node("Player") as Player
	await _intro_done(cart)
	var deck := cart.seat_rect()
	player.respawn(Vector2(deck.get_center().x, deck.position.y - 2.0))
	var tilted := false
	for i in 240:
		await _tree.physics_frame
		if player.is_riding() and absf(cart.rotation) > 0.2:
			tilted = tilted or is_equal_approx(player.rig().rotation, cart.rotation)
	check(tilted, "on a slope the seated heroine's rig tilts to match the cart's angle")
	player.leave_carrier()
	check(is_equal_approx(player.rig().rotation, 0.0), "leaving the cart resets the rig rotation to 0")
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room.queue_free()
	await _tree.process_frame
