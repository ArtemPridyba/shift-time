extends RefCounted
## Tests of level 10 «Partner» v3 «Пуск» (card docs/levels/05_new.md, D244),
## built in the scene `level_12` until it replaces v2. Session 1 of task С8:
## the two floors, the history of the whole level, the heights and gaps that
## keep the floors apart and the door's platform out of reach («Как
## проверить», «Раскладка»), and the step off a moving platform without its
## speed, in the whole game. Session 2: the current and the water. Session 3:
## the recorded carts (V, G, W2), their rails, stops, switch H, D2, barrier B.

const LEVEL_PATH := "res://levels/level_12.tscn"
const LEVEL_ID := "level_12"
const CELL := 64.0
## The floors: the hall's rows end over row 15, the boiler room's over row 31.
const HALL_LAST_ROW := 14
const BOILER_FIRST_ROW := 17
## Columns of the shafts through the floor between (the crane's, the pan's).
const CRANE_SHAFT := Vector2i(12, 15)
const PAN_SHAFT := Vector2i(39, 42)

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_12_is_two_floors_in_the_list() -> void:
	var entry := _entry()
	check(not entry.is_empty(), "level_12 has its entry in levels.json")
	check(entry.get("listed", true) == true and Content.listed_levels().back()["id"] == "level_12", "v3 is the last level of the list (D271)")
	check(is_equal_approx(float(entry.get("fatal_fall_cells", 0.0)), 5.0), "a fall of more than 5 cells kills (card)")
	var room := await _load()
	var blocks: TileMapLayer = room.get_node("Blocks")
	check(blocks.get_used_rect().size == Vector2i(52, 34), "the level is 52x34 cells (%s)" % blocks.get_used_rect().size)
	var spawn: Marker2D = room.get_node("SpawnPoint")
	check(spawn.position.y > BOILER_FIRST_ROW * CELL, "she starts down in the boiler room, in cage L")
	var exit: ExitZone = room.get_node("Exit")
	check(exit.position.y < HALL_LAST_ROW * CELL + CELL and exit.position.x > 48.0 * CELL, "the exit is up on the platform over the cage's shaft")
	await _free(room)


## «История на весь уровень»: the level's own `history_seconds`.
func test_level_12_history_holds_the_whole_level() -> void:
	var entry := _entry()
	var seconds := float(entry.get("history_seconds", 0.0))
	check(seconds >= 300.0, "the history holds at least five minutes (%.0f s)" % seconds)
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var expected := Timeline.capacity_for(Content.time_for_level(entry))
	check(room_time.world.timeline.capacity() == expected, "the room's timeline holds the level's history (%d of %d frames)" % [room_time.world.timeline.capacity(), expected])
	check(expected > Timeline.capacity_for(Content.time()), "longer than the usual history")
	var bad := entry.duplicate(true)
	bad["history_seconds"] = -1
	check(not Content.validate_levels([bad], 20.0).is_empty(), "a negative history_seconds is caught")
	bad["history_seconds"] = Content.MAX_LEVEL_HISTORY_SECONDS + 1
	check(not Content.validate_levels([bad], 20.0).is_empty(), "a history over the limit is caught")
	bad["history_seconds"] = 300
	bad["prelude_seconds"] = 100
	check(Content.validate_levels([bad], 20.0).is_empty(), "a prelude longer than time.json's history fits the level's own")
	await _free(room)


## «Раскладка»: from below there is no way up but the machines; from the
## hall (also standing on the pan or the cradle up top) the door's platform
## is out of reach; on each floor every part she works is reachable.
func test_level_12_floors_and_platform_are_apart() -> void:
	var map := _map()
	var start := Vector2i(46, 30)
	var below := _reach_from(map, [start], {})
	var top_reached := false
	for at: Vector2i in below:
		if at.y <= HALL_LAST_ROW + 2:
			top_reached = true
	check(not top_reached, "from the boiler room no jump reaches the hall")
	for at: Vector2i in [Vector2i(17, 30), Vector2i(38, 30), Vector2i(43, 30), Vector2i(8, 30), Vector2i(34, 30)]:
		check(below.has(at), "down below she reaches cell %s" % at)
	# Up top with the pan and the cradle up: the hall is one floor, the
	# platform stays apart.
	var machines := {}
	for x in range(CRANE_SHAFT.x, CRANE_SHAFT.y + 1):
		machines[Vector2i(x, 15)] = true
	for x in range(PAN_SHAFT.x, PAN_SHAFT.y + 1):
		machines[Vector2i(x, 15)] = true
	var hall := _reach_from(map, [Vector2i(13, 14)], machines)
	for at: Vector2i in [Vector2i(3, 14), Vector2i(17, 14), Vector2i(19, 14), Vector2i(25, 14), Vector2i(37, 14), Vector2i(40, 14)]:
		check(hall.has(at), "up top she reaches cell %s" % at)
	var on_platform: Array[Vector2i] = []
	for at: Vector2i in hall:
		if at.x >= 45 and at.y <= HALL_LAST_ROW:
			on_platform.append(at)
	check(on_platform.is_empty(), "from the hall she never gets past the wall to the platform (%s)" % [on_platform])
	await _tree.process_frame


## Card, «Во всей игре» (Борис, вопрос 28): stepping off a moving platform
## keeps none of its speed.
func test_step_off_a_moving_platform_keeps_no_speed() -> void:
	var player: CharacterBody2D = (load("res://objects/player.tscn") as PackedScene).instantiate()
	_tree.root.add_child(player)
	await _tree.process_frame
	check(player.platform_on_leave == CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING, "the heroine leaves a platform without its velocity")
	player.queue_free()
	await _tree.process_frame


## The cells she can stand in, from `starts`: walk, a step of one cell, a
## jump of at most one cell up and four across, any fall. Generous on
## purpose, so «out of reach» holds for the real jump too. `extra` adds solid
## cells (machines standing in a shaft).

## Session 2: the shop's current and water (card «Части», «Пролог», «Как
## проверить», «Правила»). The rules of `PlantRules` without a room first.
func test_plant_rules_current_pump_and_water() -> void:
	var rules := PlantRules.from_data(Content.objects()["plant"], Content.time())
	var start := rules.start_state()
	var flow := {"valve": true, "lower": 10000}
	check(PlantRules.shown_divisions(int(start["c"])) == 2, "C starts with two divisions (card «Пролог», τ 0)")
	# Current only from the burning furnace.
	var cold := start.merged({"fire": false}, true)
	var out := rules.step(cold, flow)
	check(not bool(out["up"]) and int(out["run"]) == 0 and int(out["light"]) < PlantRules.LIGHT_MAX, "no fire: no current, the pump stands, the lamps fade")
	out = rules.step(start, flow)
	check(bool(out["up"]) and int(out["run"]) == 1 and int(out["c"]) > int(start["c"]) and int(out["pour"]) < 0, "fire, S on the pump, D1 pressed: water goes up into C and leaves the sump")
	# S splits the current.
	out = rules.step(start.merged({"s_door": true}, true), flow)
	check(not bool(out["up"]) and int(out["run"]) == 0, "S on the door: the pump stands")
	check(PlantRules.door_powered(start.merged({"s_door": true}, true)) and not PlantRules.door_powered(start) and not PlantRules.door_powered(start.merged({"s_door": true, "fire": false}, true)), "the door has current only from the burning furnace and S on the door")
	# The valve under D1.
	out = rules.step(start, {"valve": false, "lower": 10000})
	check(not bool(out["up"]) and int(out["c"]) == int(start["c"]) and int(out["run"]) == 1, "D1 empty: the valve is shut, the pump runs idle, C gets nothing")
	# The stone on the joint breaks the standpipe; the jet soaks the furnace.
	var state := rules.step(start, {"valve": true, "lower": 10000, "joint_hit": true})
	check(not bool(state["pipe"]) and bool(state["jet"]) and not bool(state["up"]), "K on the joint: the standpipe breaks, the pump throws a jet")
	var ticks := 0
	while bool(state["fire"]) and ticks < rules.soak_ticks + 5:
		state = rules.step(state, flow)
		ticks += 1
	check(not bool(state["fire"]) and ticks >= rules.soak_ticks, "the jet puts the furnace out after jet_seconds (%d ticks)" % ticks)
	check(not rules.can_light(state, false), "wet from the jet: a torch does not light it")
	var dry := state.merged({"soak": 0}, true)
	check(rules.can_light(dry, false) and not rules.can_light(dry, true) and not rules.can_light(dry.merged({"fuel": 0}, true), false), "dry again, a torch lights it with fuel and no flood")
	var wet := int(state["soak"])
	state = rules.step(state, flow)
	check(wet > 0 and int(state["soak"]) == wet - 1, "out of the jet it dries 1 tick a tick")
	# The flood and the fuel.
	out = rules.step(start, {"valve": true, "lower": 10000, "flooded": true})
	check(not bool(out["fire"]), "a flood over the grate puts the furnace out")
	out = rules.step(start.merged({"fuel": 0}, true), flow)
	check(not bool(out["fire"]), "no fuel: the furnace goes out")
	# C full and the pump still pushes: the pressure grows to the burst (D278).
	var full := start.merged({"c": rules.c_max()}, true)
	out = rules.step(full, flow)
	check(not bool(out["up"]) and int(out["pour"]) == 0 and int(out["over"]) == 1 and rules.pressure(out) > 0.0, "C full: no more water goes up, the pressure rises")
	var pushed := 1
	while not bool(out["burst"]) and pushed < rules.burst_ticks + 10:
		out = rules.step(out, flow)
		pushed += 1
	var per_second := Content.world_ticks_per_second(Content.time())
	check(bool(out["burst"]) and pushed == rules.burst_ticks, "the riser bursts after burst_seconds of pushing (%d ticks)" % pushed)
	check(float(pushed) / per_second >= Content.MIN_WINDOW_SECONDS, "the window before the burst is at least %d s" % Content.MIN_WINDOW_SECONDS)
	check(int(out["pour"]) > 0 and int(out["c"]) < rules.c_max(), "burst: the water floods the boiler room and C runs dry")
	out = rules.step(out, {"valve": false, "lower": 10000})
	check(bool(out["burst"]) and int(out["pour"]) > 0, "burst stays burst: shutting the valve does not mend it")
	var eased := full.merged({"over": rules.burst_ticks - 1}, true)
	var relief := 0
	while int(eased["over"]) > 0 and relief < rules.burst_ticks:
		eased = rules.step(eased, {"valve": false, "lower": 10000})
		relief += 1
	check(not bool(eased["burst"]) and absf(float(relief) / per_second - float(Content.objects()["plant"]["relief_seconds"])) < 0.5, "the valve shut in time: the pressure falls back in relief_seconds (%.1f s)" % (float(relief) / per_second))
	out = rules.step(full.merged({"s_door": true}, true), flow)
	check(int(out["over"]) == 0 and not bool(out["burst"]), "S on the door: the pump does not push, no pressure")
	var one := start.merged({"c": PlantRules.DIVISION}, true)
	var division_ticks := 0
	while PlantRules.shown_divisions(int(one["c"])) < 2 and division_ticks < 5000:
		one = rules.step(one, flow)
		division_ticks += 1
	var seconds := float(division_ticks) / Content.world_ticks_per_second(Content.time())
	check(absf(seconds - float(Content.objects()["plant"]["division_seconds"])) < 0.5, "one division of C fills in division_seconds (%.1f s)" % seconds)


func test_plant_data_is_checked() -> void:
	var time_data := Content.time()
	check(Content.validate_objects(Content.objects(), time_data).is_empty(), "objects.json is valid with the plant and the stone")
	for bad: Dictionary in [{"light_seconds": 0.01}, {"c_start_divisions": 4}, {"division_sump": 0.5}, {"drown_fraction": 2}, {"fuel_seconds": 0}, {"burst_seconds": 2}, {"flood_seconds": 0.01}, {"relief_seconds": 0}]:
		var data := Content.objects().duplicate(true)
		(data["plant"] as Dictionary).merge(bad, true)
		check(not Content.validate_objects(data, time_data).is_empty(), "a broken plant number is caught: %s" % bad)
	var no_stone := Content.objects().duplicate(true)
	no_stone.erase("stone")
	check(not Content.validate_objects(no_stone, time_data).is_empty(), "a missing stone is caught")


## «Пролог»: the shop runs, the spark lights R, K breaks the standpipe, the
## jet puts the furnace out, the lamps die; the same every time.
func test_level_12_prologue_kills_the_shop() -> void:
	var entry := _entry()
	check(is_equal_approx(float(entry.get("prelude_seconds", 0.0)), 12.0), "the prologue is 12 s (card)")
	var room := await _load()
	var plant: Plant = room.get_node("Plant")
	var stone: HangingStone = room.get_node("StoneK")
	var rope: FireRope = room.get_node("RopeR")
	check(not plant.fire and not plant.pipe and stone.on_joint() and rope.is_broken(), "after the prologue: the furnace is out, K lies on the broken standpipe")
	check(plant.light == 0 and plant.lamp_factor(0) == 0.0, "the lamps are dark")
	check(plant.fuel > 0, "the wood is still in the hopper (the furnace is wet, not burnt out)")
	check(plant.divisions() == 1, "C: two divisions, the crane's run took one; D1 is empty, the valve is shut")
	var w2: RailCart = room.get_node("CartW2")
	check(w2.stands_at_end("boiler") and not w2.wood and w2.lift == "", "the crane set W2 down on DOWN, its wood is in the hopper")
	check(float(plant.fuel) / Content.world_ticks_per_second(Content.time()) > 300.0, "the wood of W2 is enough to the end (%d ticks)" % plant.fuel)
	var light: WorldLight = room.get_node("WorldLight")
	check(light.shine(0) < 0.01, "the room's lamps are out")
	var timeline: Timeline = (room.get_node("RoomTime") as RoomTime).world.timeline
	var first: Dictionary = timeline.frame_at(timeline.first())
	check(bool(first["plant"]["fire"]) and int(first["plant"]["light"]) == PlantRules.LIGHT_MAX and int(first["K"]["drop"]) == 0, "at the start of the history the shop is alive and K hangs")
	var per_second := Content.world_ticks_per_second(Content.time())
	var lit := -1
	var fell := -1
	var dark := -1
	for n in range(timeline.first(), timeline.head() + 1):
		var frame: Dictionary = timeline.frame_at(n)
		if lit < 0 and int(frame["R"]["burn"]) >= 0:
			lit = n
		if fell < 0 and int(frame["K"]["drop"]) > 0:
			fell = n
		if dark < 0 and not bool(frame["plant"]["fire"]):
			dark = n
	check(absf(float(lit) / per_second - 3.0) < 0.1, "R catches fire at τ 3 (%.2f)" % (float(lit) / per_second))
	check(fell > lit and float(fell) / per_second < 9.0, "K falls after R burns (τ %.2f)" % (float(fell) / per_second))
	check(dark > fell and float(dark) / per_second < 10.0, "the furnace dies after K hits the joint (τ %.2f)" % (float(dark) / per_second))
	var states := _states(room)
	await _free(room)
	room = await _load()
	check(_states(room) == states, "the prologue ends the same every time")
	await _free(room)


## «Зажечь печь факелом сейчас»: the furnace burns, the pump drives water into
## the broken standpipe, the jet puts it out again; the burning furnace lights
## a torch in the hands.
func test_level_12_relit_furnace_is_put_out_by_the_jet() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var plant: Plant = room.get_node("Plant")
	check(plant.soak == 0 and plant.torch_change() == {"fire": true}, "a torch can light the furnace once it is dry")
	room_time.apply_change("plant", plant.torch_change())
	check(plant.fire, "the torch lights it")
	await _ticks(2)
	check(plant.fire and plant.jet and plant.pump_runs(), "it burns, the pump runs and throws the jet")
	await _ticks(int(Content.world_ticks_per_second(Content.time()) * 1.5))
	check(not plant.fire, "the jet puts it out again: the circle is not started in the present")
	await _free(room)


## «Перелил бак — затопило» (D278), «утонуть можно», «вода гасит печь»:
## with C full and D1 held the needle goes into the red and the pipes shake
## for burst_seconds, then the riser bursts and the boiler room floods.
func test_level_12_overfilled_tank_bursts_and_floods() -> void:
	var room := await _load_with_catcher()
	var room_time: RoomTime = room.get_node("RoomTime")
	var plant: Plant = room.get_node("Plant")
	var flood: Water = room.get_node("WaterFlood")
	var sump: Water = room.get_node("WaterA")
	check(plant.fire and plant.pipe, "with K caught the standpipe holds and the furnace burns")
	check(room.get_node_or_null("LeverY") == null and room.get_node_or_null("ZBoiler") == null and room.get_node_or_null("ZHall") == null, "fork Y and fire pipe Z are gone: the water goes only into C")
	room_time.apply_change("plant", {"c": plant.rules.c_max()})
	var red := 0
	while not plant.burst and red < plant.rules.burst_ticks * 2:
		await _hold_on_d1(room, 1)
		if plant.pressure() > 0.0 and not plant.burst:
			red += 1
	var seconds := float(red) / 60.0
	check(plant.burst, "C full and the pump pushing: the riser bursts")
	check(seconds >= float(Content.objects()["plant"]["burst_seconds"]) * 0.75 and seconds >= Content.MIN_WINDOW_SECONDS, "the needle stands in the red %.1f s before the burst: a visible window" % seconds)
	var ticks := 0
	while plant.fire and ticks < 1200:
		await _hold_on_d1(room, 1)
		ticks += 1
	check(sump.level == Water.LEVEL_MAX and flood.level >= plant.rules.drown_level, "the sump overflows and the floor floods")
	check(not plant.fire, "the flood puts the furnace out")
	# Artem 1.12: the whole lower floor floods, the cage's shaft too.
	var water := flood.tank_global_rect()
	var spawn: Vector2 = (room.get_node("SpawnPoint") as Node2D).position
	check(water.position.x <= 1.0 * CELL + 1.0 and water.end.x >= 51.0 * CELL - 1.0, "the flood runs wall to wall: %s" % water)
	check(water.has_point(Vector2(spawn.x, spawn.y - 8.0)), "the water stands in the cage's shaft")
	# She stands in cage L down in the shaft while it fills: the water closes
	# over her head there too.
	var drowned := [false]
	room_time.was_reset.connect(func() -> void: drowned[0] = true)
	var player: CharacterBody2D = room.get_node("Player")
	ticks = 0
	while not drowned[0] and ticks < 60 * 20:
		player.position = spawn
		player.velocity = Vector2.ZERO
		await _tree.physics_frame
		ticks += 1
	check(drowned[0], "she drowns in the cage in the flooded boiler room (%d ticks)" % ticks)
	await _free(room)


## The valve under D1 feeds tank C only while a weight presses the plate.
func test_level_12_valve_feeds_tank_c_only_with_d1_pressed() -> void:
	var room := await _load_with_catcher()
	var plant: Plant = room.get_node("Plant")
	var sump: Water = room.get_node("WaterA")
	var c := plant.c
	await _ticks(30)
	check(plant.c == c and not plant.to_c, "D1 empty: C gets nothing")
	var level := sump.level
	await _hold_on_d1(room, 60)
	var plate: WeightPlate = room.get_node("PlateD1")
	check(plate.pressed and plant.to_c and plant.c > c and sump.level < level, "she stands on D1: the valve opens, C fills from the sump")
	await _free(room)


## «R → K в вагонетку»: a catcher under K takes it, the standpipe holds, the
## furnace keeps burning, and it lights a torch in the hands.
func test_level_12_stone_falls_into_a_catcher() -> void:
	var room := await _load_with_catcher()
	var plant: Plant = room.get_node("Plant")
	var stone: HangingStone = room.get_node("StoneK")
	check(stone.in_catcher("V") and not stone.on_joint(), "K lies in the catcher")
	check(plant.fire and plant.pipe and plant.light == PlantRules.LIGHT_MAX, "the shop lives after the prologue")
	var torch: Torch = room.get_node("Torch")
	torch.held = true
	torch.mounted = false
	torch.lit = false
	torch.position = plant.fire_rect().get_center()
	torch.sense(room.get_node("RoomTime"), 1, Rect2())
	check(torch.lit, "the burning furnace lights the torch in the hands again")
	torch.held = false
	await _free(room)


## A weight plate: pressed at the head while she stands on it; stepping on it
## where the history shows it empty is a touch of the past (apply_change).
func test_weight_plate_takes_her_step() -> void:
	var plate := WeightPlate.new()
	plate.position = Vector2(500, 1000)
	plate.width = 160
	var log := _stub("extends RefCounted\nvar calls: Array = []\nfunc apply_change(id: String, partial: Dictionary) -> bool:\n\tcalls.append([id, partial])\n\treturn true\n")
	var on := Rect2(480, 1000 - 92, 44, 92)
	var off := Rect2(800, 1000 - 92, 44, 92)
	check(plate.stands_on(on) and not plate.stands_on(off) and not plate.stands_on(Rect2(480, 700, 44, 92)), "she stands on it only with her feet on it")
	plate.sense(log, 1, on)
	check(log.get("calls").size() == 1, "her step on an empty plate is a change of the room")
	plate.pressed = true
	plate.sense(log, -1, on)
	check(log.get("calls").size() == 1, "standing on a plate the history shows pressed changes nothing")
	plate.simulate_tick(0)
	check(plate.pressed, "at the head it stays pressed while she stands on it")
	plate.sense(log, 1, off)
	plate.simulate_tick(1)
	check(not plate.pressed, "she steps off at the head: it rises")
	plate.free()


## `CartRoll`: downhill a cart speeds up to its top speed, on the flat it
## slows; it stops dead at a limit and at its buffer; braked it stands; at the
## cradle it takes the switch's segment.
func test_cart_roll_rules() -> void:
	var track := RailTrack.from_data([
		{"id": "down", "points": [[1000, 0], [500, 50], [0, 50]], "end": {"kind": "stop", "stop": "station"}},
		{"id": "left", "points": [[2000, 0], [1500, 10]], "end": {"kind": "stop", "stop": "dead_end"}},
		{"id": "right", "points": [[2000, 0], [2500, 10]], "end": {"kind": "stop", "stop": "station"}},
	])
	check(track.problems().is_empty(), "the test track is valid: %s" % [track.problems()])
	var state := {"seg": "down", "d": 0.0, "v": 0.0, "braked": true}
	check(CartRoll.step(track, state, 1.0, 5.0, 0.5, INF)["d"] == 0.0, "a braked cart stands")
	state["braked"] = false
	var speeds: Array = []
	for i in 10:
		state = CartRoll.step(track, state, 1.0, 5.0, 0.5, INF)
		speeds.append(state["v"])
	check(speeds[0] == 1.0 and speeds[9] == 5.0, "downhill it speeds up to its top speed (%s)" % [speeds])
	state["d"] = 600.0
	var v := float(state["v"])
	state = CartRoll.step(track, state, 1.0, 5.0, 0.5, INF)
	check(float(state["v"]) < v, "on the flat it slows")
	state = {"seg": "down", "d": 100.0, "v": 5.0, "braked": false}
	state = CartRoll.step(track, state, 1.0, 5.0, 0.5, 103.0)
	check(state["d"] == 103.0 and state["v"] == 0.0, "it stops dead at a limit")
	state = CartRoll.step(track, state, 1.0, 5.0, 0.5, CartRoll.nearest_limit(103.0, [103.0, 400.0]))
	check(state["d"] == 103.0, "and stays held while the limit stays")
	check(CartRoll.nearest_limit(103.0, [50.0, 400.0]) == 400.0, "a limit behind it does not hold it")
	state = {"seg": "down", "d": track.length("down") - 1.0, "v": 5.0, "braked": false}
	state = CartRoll.step(track, state, 1.0, 5.0, 0.5, INF)
	check(is_equal_approx(float(state["d"]), track.length("down")) and state["v"] == 0.0, "it stops at its buffer")
	var up := {"seg": "right", "d": 0.0, "v": 0.0, "braked": false}
	check(CartRoll.at_fork(up, "right", "left", true)["seg"] == "left", "a thrown switch tips the cradle into the side segment")
	check(CartRoll.at_fork(up, "right", "left", false)["seg"] == "right", "otherwise into the main one")
	up["d"] = 30.0
	check(CartRoll.at_fork(up, "right", "left", true)["seg"] == "right", "a cart past the cradle keeps its segment")


func test_rail_cart_data_is_checked() -> void:
	var time_data := Content.time()
	check(Content.validate_objects(Content.objects(), time_data).is_empty(), "objects.json is valid with the carts")
	for bad: Dictionary in [{"max_speed_px": 5000}, {"deck_px": 60}, {"accel_px": 0}]:
		var data := Content.objects().duplicate(true)
		(data["rail_cart"] as Dictionary).merge(bad, true)
		check(not Content.validate_objects(data, time_data).is_empty(), "a broken cart number is caught: %s" % bad)


## The carts as the room loads: V braked on the lower rails right of D1, W2 on
## DOWN, G at the dead end of the store; U shut, H to the pan.
func test_level_12_carts_stand_as_the_card_says() -> void:
	var room := await _load()
	var v: RailCart = room.get_node("CartV")
	var g: RailCart = room.get_node("CartG")
	var w2: RailCart = room.get_node("CartW2")
	var d1: WeightPlate = room.get_node("PlateD1")
	check(v.braked and v.segment == "boiler" and v.position.x > d1.position.x + 10.0 * CELL, "V stands braked down on the right")
	check(v.position.y < w2.position.y, "the lower rails run downhill from V to DOWN")
	check(w2.segment == "boiler" and is_equal_approx(w2.distance, (room.get_node("Rails") as CartRails).track.length("boiler")), "W2 stands on DOWN, at the buffer")
	check(g.segment == "hall_dead_end" and g.position.y < HALL_LAST_ROW * CELL + 2.0 * CELL, "G stands at the dead end of the store")
	check(not (room.get_node("LeverU") as Lever).on and not (room.get_node("LeverH") as Lever).on, "U holds, H points to the pan")
	await _ticks(60)
	check(v.distance == float(v.capture_state()["d"]) and not v.is_rolling() and w2.distance == float(w2.capture_state()["d"]), "nothing rolls by itself")
	await _free(room)


## «Находка 1 — камень в вагонетку»: V let go in the prologue while K still
## hangs rolls under R onto D1 and stops at U; K falls into V, the standpipe
## holds, the furnace burns, the valve is open. Let go late, K breaks the
## standpipe first.
func test_level_12_v_let_go_in_the_prologue_catches_k() -> void:
	var per_second := Content.world_ticks_per_second(Content.time())
	for case: Array in [[3.0, true], [4.2, false]]:
		var room := await _load()
		var room_time: RoomTime = room.get_node("RoomTime")
		var v: RailCart = room.get_node("CartV")
		var stone: HangingStone = room.get_node("StoneK")
		var plant: Plant = room.get_node("Plant")
		var head := room_time.cursor()
		while room_time.world.timeline.world_tick() > int(float(case[0]) * per_second):
			room_time.world.tick(TimeWorld.BACKWARD, room_time.temporal_objects())
		check(stone.is_hanging() and v.braked, "τ %.1f: K hangs, V is braked" % case[0])
		var in_reach := v.interaction_candidate()
		check(float(in_reach["radius"]) > 0.0, "a braked V is an interaction point")
		check(v.get_interaction_change([]) == [{"id": "V", "state": {"braked": false}}], "E lets its brake go")
		room_time.apply_change("V", {"braked": false})
		check(room_time.cursor() == room_time.world.timeline.head(), "letting V go in the past cuts the history there")
		var hang_x := stone.position.x
		var drift := 0.0
		for i in head + 60:
			await _tree.physics_frame
			drift = maxf(drift, absf(stone.position.x - hang_x))
		if case[1]:
			check(drift < 1.0, "K falls straight down into V: off the plumb line by %.1f px" % drift)
		if case[1]:
			var d1: WeightPlate = room.get_node("PlateD1")
			check(stone.in_catcher("V") and v.is_heavy(), "τ %.1f: K falls into V" % case[0])
			check(not v.is_rolling() and absf(v.position.x - (room.get_node("StopU") as RailStop).position.x - 56.0) < 2.0, "V stands against stop U")
			check(d1.pressed and plant.pipe and plant.fire and plant.to_c, "heavy V on D1: the valve is open, the standpipe is whole, the furnace burns")
			check(float(v.interaction_candidate()["radius"]) < 0.0, "a free V offers nothing more")
		else:
			check(stone.on_joint() and not plant.pipe, "τ %.1f: too late, K broke the standpipe" % case[0])
		await _free(room)


## Lever U drops stop U: V with K leaves D1 for DOWN (behind W2 while W2 is
## still there); the valve shuts. Under Shift it all comes back; let go, the replay rolls it
## again (rule «A»).
func test_level_12_lever_u_sends_v_down() -> void:
	var room := await _load_with_k_in_v()
	var room_time: RoomTime = room.get_node("RoomTime")
	var v: RailCart = room.get_node("CartV")
	var w2: RailCart = room.get_node("CartW2")
	var d1: WeightPlate = room.get_node("PlateD1")
	var stone: HangingStone = room.get_node("StoneK")
	var on_d1 := v.position
	room_time.apply_change("U", {"on": true})
	await _ticks(180)
	check(not v.is_rolling() and is_equal_approx(v.distance, w2.distance - 112.0), "W2 still on DOWN: V stops against it (%.1f, %.1f)" % [v.distance, w2.distance])
	check(d1.pressed, "half on D1 behind W2, V still keeps the valve open")
	# The crane takes W2 up (session 4): here it is put on the cradle UP.
	w2.restore_state({"seg": "hall_to_pan", "d": 0.0, "v": 0.0, "braked": false})
	await _ticks(180)
	var length := (room.get_node("Rails") as CartRails).track.length("boiler")
	check(not v.is_rolling() and is_equal_approx(v.distance, length), "DOWN free: V rolls onto it, to the buffer")
	check(not d1.pressed and not (room.get_node("Plant") as Plant).to_c, "D1 rises: the valve shuts")
	check(stone.in_catcher("V") and stone.position.distance_to(v.stone_point()) < 1.0, "K rides in V")
	var stop_u: RailStop = room.get_node("StopU")
	check(stop_u.is_open() and not stop_u.holds("boiler"), "the stop is down")
	var down := v.position
	Input.action_press("rewind")
	var guard := 0
	while v.position.x < on_d1.x - 1.0 and guard < 600:
		await _tree.physics_frame
		guard += 1
	# It stood on D1 a while before U: rewind a little into that.
	await _ticks(10)
	check(v.position.distance_to(on_d1) < 1.0 and d1.pressed and not stop_u.is_open(), "under Shift V rolls back up onto D1 and U rises (%s)" % v.position)
	Input.action_release("rewind")
	await _ticks(600)
	check(v.position.distance_to(down) < 1.0, "let go, the replay takes it down again (rule «A»)")
	await _free(room)


## Switch H and plate D2 at the cradle UP: a cart stands on UP until D2 is
## pressed; then it rolls the way H tips it: to the pan (stopped by whole
## barrier B, through it once burnt) or into the dead end against G.
func test_level_12_switch_h_and_d2_send_a_cart_from_up() -> void:
	for into_dead_end: bool in [false, true]:
		var room := await _load()
		var room_time: RoomTime = room.get_node("RoomTime")
		var w2: RailCart = room.get_node("CartW2")
		var g: RailCart = room.get_node("CartG")
		var barrier: WoodZone = room.get_node("BarrierB")
		var rails: CartRails = room.get_node("Rails")
		w2.restore_state({"seg": "hall_to_pan", "d": 0.0, "v": 0.0, "braked": false})
		if into_dead_end:
			room_time.apply_change("H", {"on": true})
		await _ticks(60)
		check(w2.distance == 0.0, "the cart waits on UP while D2 is empty")
		await _stand_on(room, "PlateD2", 30)
		_put_player_away(room)
		await _ticks(300)
		if into_dead_end:
			check(w2.segment == "hall_dead_end" and is_equal_approx(w2.distance, g.distance - 112.0), "H thrown: into the dead end, against G")
		else:
			var stop_b: RailStop = room.get_node("StopB")
			check(w2.segment == "hall_to_pan" and is_equal_approx(w2.distance, stop_b.distance), "to the pan: the whole barrier B stops it")
			room_time.apply_change("B", {"phase": WoodBurn.Phase.BURNT, "burn": 0, "doused": -1, "burnt": room_time.world_tick()})
			await _ticks(240)
			check(is_equal_approx(w2.distance, rails.track.length("hall_to_pan")) and barrier.burn.phase == WoodBurn.Phase.BURNT, "B burnt: it rolls on onto the pan")
		await _free(room)


## «Факел в руках»: a burning torch in the hands sets barrier B burning (a
## touch, also in the past), and burning B lights an out torch again.
func test_level_12_torch_burns_barrier_b() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var barrier: WoodZone = room.get_node("BarrierB")
	var torch: Torch = room.get_node("Torch")
	torch.held = true
	torch.mounted = false
	torch.lit = true
	torch.position = barrier.position + Vector2(-40.0, 20.0)
	torch.sense(room_time, 1, Rect2())
	check(barrier.burn.phase == WoodBurn.Phase.BURNING, "the torch sets B burning")
	torch.lit = false
	torch.sense(room_time, 1, Rect2())
	check(torch.lit, "burning B lights the torch again")
	torch.held = false
	await _free(room)


## After the prologue with V let go at τ 2: K lies in V on D1.
func _load_with_k_in_v() -> Node:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var head := room_time.cursor()
	while room_time.world.timeline.world_tick() > int(2.0 * Content.world_ticks_per_second(Content.time())):
		room_time.world.tick(TimeWorld.BACKWARD, room_time.temporal_objects())
	room_time.apply_change("V", {"braked": false})
	await _ticks(head + 30)
	return room


## She stands still on plate `plate_name` for `count` ticks.
func _stand_on(room: Node, plate_name: String, count: int) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	var plate: WeightPlate = room.get_node(plate_name)
	for i in count:
		player.position = plate.position
		player.velocity = Vector2.ZERO
		await _tree.physics_frame


## Off every plate, back in the cage.
func _put_player_away(room: Node) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	player.position = (room.get_node("SpawnPoint") as Marker2D).position
	player.velocity = Vector2.ZERO


func _load_with_catcher() -> Node:
	var room := await _load()
	var catcher := _stub("extends Node2D\nvar object_id := \"V\"\nfunc _ready() -> void:\n\tadd_to_group(\"stone_catcher\")\nfunc catch_rect() -> Rect2:\n\treturn Rect2(position - Vector2(60, 25), Vector2(120, 50))\nfunc stone_point() -> Vector2:\n\treturn position - Vector2(0, 30)\n") as Node2D
	catcher.position = Vector2(17.5, 30.6) * CELL
	room.add_child(catcher)
	(room.get_node("RoomTime") as RoomTime).reset()
	await _tree.physics_frame
	return room


## She stands still on D1 for `count` ticks.
func _hold_on_d1(room: Node, count: int) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	var plate: WeightPlate = room.get_node("PlateD1")
	for i in count:
		player.position = plate.position
		player.velocity = Vector2.ZERO
		await _tree.physics_frame


func _states(room: Node) -> Dictionary:
	var states := {}
	for node: Node in (room.get_node("RoomTime") as RoomTime).temporal_objects():
		states[str(node.get("object_id"))] = node.call("capture_state")
	return states


func _ticks(count: int) -> void:
	for i in count:
		await _tree.physics_frame


func _stub(source: String) -> Object:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	return script.new()


func _reach_from(map: Array, starts: Array, extra: Dictionary) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for start: Vector2i in starts:
		if _standable(map, start, extra):
			seen[start] = true
			queue.append(start)
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		for dx in range(-4, 5):
			for dy in [-1, 0]:
				var landing := _land(map, at + Vector2i(dx, dy), extra)
				if landing.x >= 0 and not seen.has(landing):
					seen[landing] = true
					queue.append(landing)
	return seen


## Where she ends up from the cell `at` in the air: falling to the first cell
## she can stand in; (-1, -1) inside a block or off the map.
func _land(map: Array, at: Vector2i, extra: Dictionary) -> Vector2i:
	var cell := at
	while cell.y < map.size() - 1:
		if not _empty(map, cell, extra):
			return Vector2i(-1, -1)
		if _standable(map, cell, extra):
			return cell
		cell.y += 1
	return Vector2i(-1, -1)


func _standable(map: Array, at: Vector2i, extra: Dictionary) -> bool:
	return _empty(map, at, extra) and not _empty(map, at + Vector2i.DOWN, extra)


func _empty(map: Array, at: Vector2i, extra: Dictionary) -> bool:
	if at.y < 0 or at.y >= map.size() or at.x < 0 or at.x >= (map[at.y] as String).length():
		return false
	if extra.has(at):
		return false
	return (map[at.y] as String)[at.x] != "#"


## The map of tools/level_12_layout.json, rebuilt from the scene's tiles.
func _map() -> Array:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	var blocks: TileMapLayer = room.get_node("Blocks")
	var rect := blocks.get_used_rect()
	var rows: Array = []
	for y in range(rect.position.y, rect.end.y):
		var row := ""
		for x in range(rect.position.x, rect.end.x):
			row += "#" if blocks.get_cell_source_id(Vector2i(x, y)) >= 0 else "."
		rows.append(row)
	room.free()
	return rows


func _entry() -> Dictionary:
	for entry: Variant in Content.levels():
		if entry is Dictionary and entry.get("id") == LEVEL_ID:
			return entry
	return {}


func _load() -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	for i in 2:
		await _tree.physics_frame
	return room


func _free(room: Node) -> void:
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
