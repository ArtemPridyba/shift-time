extends RefCounted
## Tests of level 10 «Partner» (card docs/levels/05_new.md, scheme v2, D233):
## the crane, one recorded object (`PartnerCrane`, rules in `PartnerPlan`).
## The room and its kit, the heights and gaps the solution stands on and the
## ones that must stay out of reach, the rules of the crane (the tank follows
## the hook, the hatch, the strike throws her off the beam, the spring stop,
## K on the beam), death from a fall, the windows of the card, and the
## level's data. The solution and the seven wrong tries are played by
## test_solutions.gd (`tests/solutions/level_10*.json`).

const LEVEL_PATH := "res://levels/level_10.tscn"
const SOLUTION := "res://tests/solutions/level_10.json"
const CELL := 64.0
const TICKS := 60
## The card's windows, in seconds of recording.
const P_WINDOW_SECONDS := 3.0
const STEP_OFF_SECONDS := 3.0
## Heights and gaps keep this much spare against the jump, px.
const MARGIN := 16.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_10_is_two_screens_with_the_crane_up_and_the_pumps_down() -> void:
	var room := await _load(LEVEL_PATH)
	check(_room_size(room) == Vector2i(30, 34) * int(CELL), "level 10 is 30x34 cells, it is %s px" % _room_size(room))
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var levels := Content.listed_levels()
	var last: Dictionary = levels[levels.size() - 1]
	check(str(last.get("id")) == "level_10" and str(last.get("title")) == "10 Partner", "level 10 «10 Partner» is the last level of the list")
	var crane: PartnerCrane = room.get_node("Crane")
	var lever_h: Lever = room.get_node("LeverH")
	var lever_t: Lever = room.get_node("LeverT")
	check(lever_h.power_key == "hook" and lever_t.power_key == "powered", "lever H drives the hook, lever T the trolley")
	check(lever_h.position.y > 17.0 * CELL and lever_t.position.y < 15.0 * CELL, "H is down in the pump room, T up in the hall")
	check(Array((room.get_node("PlateP") as TimePlate).target_ids) == ["crane"], "plate P holds the gate Z of the crane")
	check(room.get_node_or_null("Pool") == null, "scheme v2 has no pool, no S and no gauge")
	var tank: Water = room.get_node("Tank")
	var hatch: WaterGate = room.get_node("Hatch")
	check(tank.get_index() < crane.get_index() and crane.get_index() < hatch.get_index(),
		"the crane pours the tank after the tank's own tick, the hatch reads it after the crane")
	check(hatch.watch_id == tank.object_id and tank.floats().size() == 1, "the hatch watches the tank, and the tank has its float")
	var door := room.get_node("Exit/ExitDoor") as ExitDoor
	check(door != null and not door.follow_path.is_empty() and door.get_node(door.follow_path) == crane, "the exit door follows the crane")
	check(not crane.is_open() and not door.is_open(), "the exit door is shut while K is on its console")
	check(float(Content.level_for_scene(LEVEL_PATH).get("fatal_fall_cells", 0)) == 5.0, "a fall of more than 5 cells kills in level 10")
	await _free(room)


## The exit shows on the overview from the start: the door is in the room,
## under its own lamp.
func test_level_10_exit_door_is_lit_from_the_start() -> void:
	var room := await _load(LEVEL_PATH)
	var exit: ExitZone = room.get_node("Exit")
	var at := exit.position / CELL
	var world: Dictionary = Content.level_for_scene(LEVEL_PATH)["world"]
	var lit := false
	for lamp: Variant in world["lamps"]:
		var where := WorldData.lamp_at(lamp, float(world.get("ceiling", 0)))
		if where.distance_to(exit.position) < float(lamp["radius_px"]) * 0.6:
			lit = true
	check(lit, "a lamp lights the exit door at %s" % at)
	check(at.x > 26.0 and at.y < 10.0, "the door is up on the right, on the platform")
	await _free(room)


## The heights and gaps of the card (the jump is about 99 px up, 2.3 cells
## across, D112): what the solution needs is in reach, every short cut is not.
func test_level_10_heights_and_gaps_hold_the_solution() -> void:
	var room := await _load(LEVEL_PATH)
	var plan := (room.get_node("Crane") as PartnerCrane).plan
	var tank: Water = room.get_node("Tank")
	var wall: StaticBody2D = room.get_node("TankWall")
	var up := _jump_up()
	var width := 44.0
	var pump_floor := 29.0 * CELL
	var hall_floor := 15.0 * CELL
	var gallery := 11.0 * CELL
	var platform := Rect2(27.0 * CELL, 9.0 * CELL, 2.0 * CELL, 6.0 * CELL)
	var down := plan.beam_rect(plan.x_start, plan.hy_down)
	var wall_top := wall.position.y - ((wall.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D).size.y / 2.0
	check(pump_floor - down.position.y > up + MARGIN, "the beam with the hook down is out of reach from the floor (%.0f px)" % (pump_floor - down.position.y))
	check(pump_floor - wall_top > up + MARGIN, "the tank's wall is out of reach from the floor")
	var full_float := tank.float_rect_at(tank.floats()[0], Water.LEVEL_MAX)
	check(full_float.position.y - down.position.y < up - MARGIN and full_float.position.y - down.position.y > 0.0,
		"from the float of the full tank the beam is a step up (%.0f px)" % (full_float.position.y - down.position.y))
	check(full_float.position.x - down.end.x < _reach(-(full_float.position.y - down.position.y)), "and a step across")
	check(full_float.position.x - wall.position.x > width, "she stands inside the tank beside the float")
	# Up in the hall.
	var at_start := plan.beam_rect(plan.x_start, plan.hy_up)
	var at_gate := plan.beam_rect(plan.x_gate, plan.hy_up)
	var at_door := plan.beam_rect(plan.x_end, plan.hy_up)
	check(gallery - at_start.position.y > up + MARGIN and at_start.end.x <= 9.0 * CELL, "from the gallery the beam at the start is out of reach")
	check(at_gate.position.x - 13.0 * CELL > _reach(at_gate.position.y - gallery) + MARGIN, "from the gallery the beam by Z is out of reach")
	check(gallery - at_start.position.y < 5.0 * CELL, "from the beam at the start down to the gallery is no fatal fall")
	var k_console := plan.k_rect(plan.initial())
	var k_floor := Rect2(k_console.position.x, float(plan.k_bottom), k_console.size.x, k_console.size.y)
	check(hall_floor - k_floor.position.y < up - MARGIN, "from the hall's floor she jumps onto the fallen K (%.0f px)" % (hall_floor - k_floor.position.y))
	check(hall_floor - platform.position.y > up + MARGIN, "from the hall's floor the platform is out of reach")
	check(k_console.position.x - at_gate.end.x < width and at_gate.position.y > k_console.position.y,
		"from K on its console she steps down onto the beam by Z")
	check(at_gate.position.y - k_console.position.y < 5.0 * CELL, "the step from K down to the beam is no fatal fall")
	check(platform.position.x - k_console.end.x > _reach(platform.position.y - k_console.position.y) + MARGIN,
		"from K on its console the platform is out of reach (%.0f px across, the jump takes %.0f)" % [platform.position.x - k_console.end.x, _reach(platform.position.y - k_console.position.y)])
	check(at_gate.position.y - k_console.position.y > up, "from the beam by Z she cannot jump back up onto K")
	check(is_equal_approx(at_door.position.y, platform.position.y) and platform.position.x - at_door.end.x < width,
		"from the beam by the door the platform is a step: level with it, the gap narrower than the heroine")
	check(at_door.position.x < k_console.position.x + k_console.size.x and at_door.end.x > k_console.end.x or _crosses_k(plan),
		"on its way to the door the beam passes under K")
	await _free(room)


## The tank is the hook's hydraulics; the hatch opens only once it is nearly
## empty (card, «Как работает кран»).
func test_level_10_tank_follows_the_hook_and_the_hatch_waits_for_it() -> void:
	var room := await _load(LEVEL_PATH)
	var crane: PartnerCrane = room.get_node("Crane")
	var tank: Water = room.get_node("Tank")
	var hatch: WaterGate = room.get_node("Hatch")
	var time: RoomTime = room.get_node("RoomTime")
	check(tank.level == Water.LEVEL_MAX and hatch.open == 0, "at the start the tank is full and its hatch shut")
	time.apply_change("crane", {"hook": true})
	var seen_open_while_full := false
	var followed := true
	for i in 150:
		await _tree.physics_frame
		var want := int(round(crane.plan.tank_share(crane.state) * Water.LEVEL_MAX))
		if absi(tank.level - want) > 1:
			followed = false
		if hatch.open > 0 and tank.level > hatch.open_level:
			seen_open_while_full = true
	check(followed, "the tank's level follows the hook every tick")
	check(int(crane.state["hy"]) == crane.plan.hy_up and tank.level == 0, "the hook up: the tank is empty")
	check(hatch.open == Door.OPEN_MAX, "the empty tank's hatch is open")
	check(not seen_open_while_full, "the hatch never opens while the tank is above its open level")
	await _free(room)


## The strike, the jam, the gate and the spring stop (card, «Как работает кран»).
func test_level_10_trolley_strikes_the_gate_but_not_the_spring() -> void:
	var plan := await _plan()
	var s := plan.initial()
	s["hook"] = true
	s = _run(plan, s, 120)
	check(int(s["hy"]) == plan.hy_up, "after 2 s the beam is up")
	s["powered"] = true
	s = _run(plan, s, 120)
	check(int(s["tx"]) == plan.x_gate and int(s["struck"]) >= 0 and not bool(s["jam"]), "the trolley strikes the shut gate and waits at it")
	# T while the beam is still low: the chain against the gallery's edge.
	var t := plan.initial()
	t["hook"] = true
	t = _run(plan, t, 10)
	t["powered"] = true
	t = _run(plan, t, 2)
	check(bool(t["jam"]) and int(t["struck"]) >= 0, "T before the beam is up jams the trolley and starts the collapse")
	# The gate open before the strike: the spring stop by the door.
	var g := plan.initial()
	g["hook"] = true
	g["target"] = 0
	g = _run(plan, g, 120)
	g["powered"] = true
	g = _run(plan, g, 400)
	check(int(g["tx"]) == plan.x_end and int(g["struck"]) == -1, "the spring stop by the door gives no strike")
	check(int(g["ky"]) == int(plan.k_at_console.y) and not plan.door_open(g), "with no strike K hangs and the door stays shut")


## K falls onto the hall's floor; the door's wheel turns with it and the leaf
## slides once K lies; P while K is above the beam lays K on the beam.
func test_level_10_k_opens_the_door_or_lies_on_the_beam() -> void:
	var plan := await _plan()
	var s := _run(plan, _struck_state(plan), plan.settled_after_strike() + 10)
	check(int(s["ky"]) == plan.k_bottom and not bool(s["kon"]), "K lies on the hall's floor")
	check(plan.door_open(s) and is_equal_approx(plan.door_fraction(s), 1.0), "then the door is open")
	var half := _run(plan, _struck_state(plan), plan.struck_end())
	check(is_equal_approx(plan.door_fraction(half), plan.door_wheel_share) and not plan.door_open(half), "as K lands the wheel has turned, the leaf not yet")
	var then := plan.step(_run(plan, _struck_state(plan), plan.settled_after_strike()))
	check(then == _run(plan, _struck_state(plan), plan.settled_after_strike()), "after the door has opened nothing changes: the head stands (D56)")
	var early := _open_gate_at(plan, 30)
	check(bool(early["kon"]) and not plan.door_open(early), "P while K is on its console: K lies on the beam, the door stays shut")
	check(plan.door_fraction(early) > 0.0 and plan.door_fraction(early) < plan.door_wheel_share, "the door is only ajar")


## The window for the step on P under Shift: from when P lets the beam pass K
## until the head of history stands (the door open), at least 3 s.
func test_level_10_step_on_p_window_is_three_seconds() -> void:
	var plan := await _plan()
	var first := -1
	var last := -1
	for at in range(0, plan.settled_after_strike() + 1, 3):
		var end := _open_gate_at(plan, at)
		if plan.door_open(end) and not bool(end["kon"]) and int(end["tx"]) == plan.x_end:
			if first < 0:
				first = at
			last = at
		else:
			check(first < 0, "P %d ticks after the strike fails though an earlier one worked" % at)
	check(first >= 0, "a step on P after the strike carries the beam to the door")
	check(last >= plan.settled_after_strike() - 3, "a step on P works up to the head of history")
	check(float(last - first) / TICKS >= P_WINDOW_SECONDS, "the window for P is %.2f s, at least %.1f" % [float(last - first) / TICKS, P_WINDOW_SECONDS])


## K stands on its console after the strike for at least 3 s: the window to
## step off it onto the beam by Z.
func test_level_10_k_stays_on_its_console_three_seconds() -> void:
	var plan := await _plan()
	var s := _struck_state(plan)
	var ticks := 0
	while int(s["ky"]) == int(plan.k_at_console.y) and ticks < 20 * TICKS:
		s = plan.step(s)
		ticks += 1
	check(float(ticks) / TICKS >= STEP_OFF_SECONDS, "K stays on its console for %.2f s, at least %.1f" % [float(ticks) / TICKS, STEP_OFF_SECONDS])


## The strike throws her off the beam, and the fall kills her (card: no ride
## through the strike).
func test_level_10_strike_throws_her_off_the_beam() -> void:
	var room := await _load(LEVEL_PATH)
	var crane: PartnerCrane = room.get_node("Crane")
	var player: Player = room.get_node("Player")
	var plan := crane.plan
	var deaths := [0]
	player.crashed.connect(func() -> void: deaths[0] += 1)
	var s := plan.initial()
	s["hook"] = true
	s["aim"] = true
	s["powered"] = true
	s["hy"] = plan.hy_up
	s["tx"] = plan.x_gate - plan.trolley_step * 8
	crane.restore_state(s)
	await _ticks(2)
	player.global_position = Vector2(float(crane.state["tx"]) - 40.0, float(plan.hy_up))
	player.velocity = Vector2.ZERO
	var thrown := false
	for i in 20:
		await _tree.physics_frame
		if int(crane.state["struck"]) >= 0 and player.velocity.x > 300.0:
			thrown = true
			break
	check(int(crane.state["struck"]) >= 0, "the trolley strikes Z with her on the beam")
	check(thrown, "the strike throws her off the beam")
	await _ticks(90)
	check(deaths[0] == 1, "she falls to the hall's floor and dies")
	await _free(room)


## Death from a fall (FallGuard): from the top of the flight, water breaks it.
func test_fall_guard_kills_only_a_fall_over_the_limit() -> void:
	var guard := FallGuard.new(5.0 * CELL)
	guard.step(1000.0, true)
	check(not guard.step(1000.0, false) and not guard.step(1000.0 + 4.9 * CELL, false), "in the air nothing happens")
	check(not guard.step(1000.0 + 4.9 * CELL, true), "a fall of 4.9 cells from the top of a jump is lived through")
	guard.step(1000.0, false)
	guard.step(900.0, false)
	check(guard.step(900.0 + 5.1 * CELL, true), "a fall of 5.1 cells from the top of a jump kills")
	check(not guard.step(900.0, true), "standing after a landing is no fall")
	guard.step(0.0, false)
	check(not guard.step(10.0 * CELL, false) and guard.drop(10.0 * CELL) == 10.0 * CELL, "the drop counts from the top of the flight")
	check(guard.step(10.0 * CELL, true), "landing from 10 cells kills")
	var off := FallGuard.new(0.0)
	off.step(0.0, false)
	check(not off.step(30.0 * CELL, true), "without a limit falls never kill")


## The solution's largest descent stays well under the limit (the step from K
## down to the beam, 3 cells), so the rule only closes the chance ways down.
func test_level_10_solution_falls_stay_under_the_limit() -> void:
	var data: Dictionary = Content.load_json(SOLUTION)
	var room := await _load(LEVEL_PATH)
	var player: Player = room.get_node("Player")
	var deepest := 0.0
	var deaths := [0]
	player.crashed.connect(func() -> void: deaths[0] += 1)
	var all := []
	for segment: Variant in data["segments"]:
		for action: Variant in segment["actions"]:
			if not action in all:
				all.append(action)
	for segment: Variant in data["segments"]:
		for action: Variant in all:
			if action in segment["actions"]:
				Input.action_press(action)
			else:
				Input.action_release(action)
		for i in int(segment["ticks"]):
			await _tree.physics_frame
			deepest = maxf(deepest, player.fall_drop())
			if bool(room.get("is_completed")):
				break
	var limit := float(Content.level_for_scene(LEVEL_PATH)["fatal_fall_cells"])
	check(bool(room.get("is_completed")) and deaths[0] == 0, "the solution reaches the exit alive")
	check(deepest / CELL <= limit - 1.5, "the solution's deepest fall is %.2f cells, the limit %.0f" % [deepest / CELL, limit])
	await _free(room)


func test_level_10_partner_data_is_checked() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(PartnerPlan.validate(entry.get("partner"), "level_10").is_empty(), "the partner data of level 10 is fine: %s" % [PartnerPlan.validate(entry.get("partner"), "level_10")])
	var broken: Dictionary = (entry["partner"] as Dictionary).duplicate()
	broken["k_fall_seconds"] = 0
	broken["door_wheel_share"] = 1
	check(PartnerPlan.validate(broken, "x").size() == 2, "a broken fall time and wheel share must be reported")
	check(not PartnerPlan.validate([], "x").is_empty(), "partner must be an object")
	var level := entry.duplicate(true)
	level["fatal_fall_cells"] = -1
	var problems := Content.validate_levels([level], 20.0)
	var found := false
	for problem in problems:
		if "fatal_fall_cells" in problem:
			found = true
	check(found, "a fatal fall below 0 must be reported")


## A lever's `power_key` names the key it sets on its targets.
func test_lever_power_key_sets_the_named_key() -> void:
	var crane := {"object_id": "crane", "hook": false, "powered": false}
	var target := _Stub.new(crane)
	var changes := InteractionSystem.power_changes(PackedStringArray(["crane"]), [target], true, "hook")
	check(changes.size() == 1 and bool(changes[0]["state"]["hook"]) and not bool(changes[0]["state"]["powered"]), "power_key hook sets hook only")


class _Stub:
	extends RefCounted
	var object_id := ""
	var _state := {}

	func _init(state: Dictionary) -> void:
		object_id = str(state["object_id"])
		_state = state

	func capture_state() -> Dictionary:
		return _state.duplicate()


## The jump's height, px.
func _jump_up() -> float:
	var player: Dictionary = Content.player()
	return pow(float(player["jump_velocity"]), 2.0) / (2.0 * float(player["gravity"]))


## How far across the heroine's front edge gets on a running jump that lands
## `drop` px lower (negative: higher), counting coyote time and her width.
func _reach(drop: float) -> float:
	var p: Dictionary = Content.player()
	var g := float(p["gravity"])
	var v := float(p["jump_velocity"])
	var walk := float(p["walk_speed"])
	var coyote := float(p["coyote_seconds"])
	var peak := v * v / (2.0 * g) - 0.5 * g * coyote * coyote
	var down := maxf(peak + drop, 0.0)
	return 44.0 + walk * (coyote + v / g + sqrt(2.0 * down / g))


## True when the beam on its way from Z to the door covers K's width.
func _crosses_k(plan: PartnerPlan) -> bool:
	var k := plan.k_rect(plan.initial())
	for tx in range(plan.x_gate, plan.x_end + 1, 4):
		if PartnerPlan._covers(plan.beam_rect(tx, plan.hy_up), k):
			return true
	return false


## The plan of the built scene.
func _plan() -> PartnerPlan:
	var room := await _load(LEVEL_PATH)
	var plan := (room.get_node("Crane") as PartnerCrane).plan
	await _free(room)
	return plan


## The state on the tick of the strike: hook up, the trolley at the shut
## gate, lever T on.
func _struck_state(plan: PartnerPlan) -> Dictionary:
	var s := plan.initial()
	s["hook"] = true
	s["aim"] = true
	s["hy"] = plan.hy_up
	s["tx"] = plan.x_gate
	s["powered"] = true
	s["struck"] = 0
	return s


## Where everything ends when P opens the gate `at` ticks after the strike.
func _open_gate_at(plan: PartnerPlan, at: int) -> Dictionary:
	var s := _run(plan, _struck_state(plan), at)
	s["target"] = 0
	return _run(plan, s, 20 * TICKS)


func _run(plan: PartnerPlan, state: Dictionary, ticks: int) -> Dictionary:
	var s := state
	for i in ticks:
		s = plan.step(s)
	return s


func _room_size(room: Node) -> Vector2i:
	var blocks: TileMapLayer = room.get_node("Blocks")
	return blocks.get_used_rect().size * blocks.tile_set.tile_size


func _load(path: String) -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(path) as PackedScene).instantiate()
	_tree.root.add_child(room)
	await _ticks(2)
	return room


func _free(room: Node) -> void:
	for action in ["rewind", "move_right", "move_left", "interact", "jump"]:
		Input.action_release(action)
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
