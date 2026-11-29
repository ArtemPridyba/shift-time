extends RefCounted
## Tests of level 11 «Wheel» (card docs/levels/09_rise.md, D237): a playtest
## variant of level 02 «Dive» (scene level_09) in the free slot 09. The key is
## a thing time does not take: one removable handwheel (`ValveWheel`) for two
## bare stems. The bridge in M drains down the drain in front of her; in the
## past it is up, so she crosses, puts the wheel on S2 («to T»), and M alone
## lifts F only half way (T holds two tanks). The wheel stays in her hands
## under Shift: she carries it back to S1 at frame 0; R runs through M into T,
## the bridge holds while it flows, and F reaches the threshold.

const LEVEL_PATH := "res://levels/level_11.tscn"
const LEVEL_09_PATH := "res://levels/level_09.tscn"
## M has run dry well before this many ticks after the room loads.
const AFTER_DRAIN := 200
## A whole tank moves in 4 world seconds (192 ticks).
const AFTER_TANK := 210
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_11_is_level_09_with_one_wheel() -> void:
	var room := await _load(LEVEL_PATH)
	var dive := await _load(LEVEL_09_PATH)
	check(_room_size(room) == _room_size(dive), "level 11 is one screen like level 09")
	await _free(dive)
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var s1: Lever = room.get_node("StemS1")
	var s2: Lever = room.get_node("StemS2")
	var wheel: ValveWheel = room.get_node("Wheel")
	check(s1.needs_wheel and s2.needs_wheel and not s1.on and not s2.on, "both valves are bare stems, both off")
	check(Array(wheel.stem_ids) == ["s1", "s2"] and wheel.stem == "", "one wheel fits both stems; it lies loose")
	check((room.get_node("Pump2") as WaterPump).source_per_target == 2 and (room.get_node("Pump2") as WaterPump).route_id == "s2",
		"P2 sends M into T (twice as large) or, with S2 off, down the drain")
	check((room.get_node("Pump1") as WaterPump).route_id == "" and not (room.get_node("Pump1") as WaterPump).powered, "P1 waits for S1")
	var order := (room.get_node("RoomTime") as RoomTime).temporal_objects()
	var last_tank := -1
	var first_pump := order.size()
	for i in order.size():
		if order[i] is Water:
			last_tank = i
		elif order[i] is WaterPump:
			first_pump = mini(first_pump, i)
	check(last_tank < first_pump, "the pumps tick after the tanks")
	await _free(room)


## The effect at the entrance: the bridge sinks, M drains down the drain; R
## stands full; then the room stands still; the wheel lies on the ledge.
func test_level_11_the_bridge_drains_in_front_of_her() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var p2: WaterPump = room.get_node("Pump2")
	check(m.level > 0 and m.level < Water.LEVEL_MAX * 0.6 and p2.to_drain(), "when the room appears M is draining down the drain (%d)" % m.level)
	check(r.level == Water.LEVEL_MAX, "R stands full")
	var wheel: ValveWheel = room.get_node("Wheel")
	var at := wheel.global_position
	await _ticks(AFTER_DRAIN)
	check(m.level == 0 and p2.drained == Water.LEVEL_MAX, "M runs dry, all of it down the drain")
	check(wheel.global_position.distance_to(at) < 1.0, "the wheel lies where it was, on the ledge (%s -> %s)" % [at, wheel.global_position])
	check(wheel.global_position.x > 21.0 * CELL and wheel.global_position.x < 23.0 * CELL, "the wheel is on the ledge past M")
	var time: RoomTime = room.get_node("RoomTime")
	var frames := time.world.timeline.size()
	await _ticks(120)
	check(time.world.timeline.size() == frames, "once M is dry the history stops growing")
	await _free(room)


## A bare stem is no interaction point; the wheel is picked up, put on turns
## the valve, taken off leaves it turned. Under Shift it stays in her hands.
func test_level_11_the_wheel_turns_a_stem_and_stays_in_her_hands() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var time: RoomTime = room.get_node("RoomTime")
	var player: Player = room.get_node("Player")
	var s1: Lever = room.get_node("StemS1")
	var s2: Lever = room.get_node("StemS2")
	var wheel: ValveWheel = room.get_node("Wheel")
	var candidates := time.interaction_candidates()
	check(InteractionSystem.get_nearest(s1.global_position, candidates) != "s1", "a bare stem cannot be turned by hand")
	player.respawn(wheel.global_position)
	await _ticks(5)
	time.player_interact(player.global_position)
	check(wheel.held, "E by the wheel picks it up")
	player.respawn(s2.global_position + Vector2(24.0, 0.0))
	await _ticks(5)
	time.player_interact(player.global_position)
	check(not wheel.held and wheel.stem == "s2" and s2.on, "E by the stem puts the wheel on and turns S2 on")
	time.player_interact(player.global_position)
	check(wheel.held and s2.on, "E takes it off again; S2 stays on")
	await _ticks(10)
	Input.action_press("rewind")
	await _ticks(90)
	check(wheel.held and wheel.global_position.distance_to(player.global_position) < 80.0, "under Shift the wheel stays in her hands")
	Input.action_release("rewind")
	await _free(room)


## «Almost»: S2 turned at frame 0 sends M alone into T, which holds two tanks:
## F rises only half way, beyond a jump of the threshold.
func test_level_11_m_alone_lifts_f_half_way() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var time: RoomTime = room.get_node("RoomTime")
	var t: Water = room.get_node("TankT")
	var s2: Lever = room.get_node("StemS2")
	var wheel: ValveWheel = room.get_node("Wheel")
	await _rewind_to_start(time)
	_put_on(room, wheel, s2)
	Input.action_release("rewind")
	await _ticks(AFTER_TANK)
	check(absi(t.level - Water.LEVEL_MAX / 2) <= 10, "M fills T half way (%d)" % t.level)
	check(_float_rect(t, "Lift", t.level).position.y - _column_top(room, 26) > _jump_up() + 2.0 * CELL, "half way, F is far beyond a jump of the threshold")
	await _free(room)


## The solution's heart: both stems turned at frame 0; R runs through M into
## T, the bridge holds while it flows (3 s or more), then M follows; T full
## lifts F to a jump of the threshold. The water is one on every tick.
func test_level_11_r_runs_through_m_and_the_bridge_holds() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var time: RoomTime = room.get_node("RoomTime")
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var p1: WaterPump = room.get_node("Pump1")
	var p2: WaterPump = room.get_node("Pump2")
	var wheel: ValveWheel = room.get_node("Wheel")
	await _rewind_to_start(time)
	_put_on(room, wheel, room.get_node("StemS2") as Lever)
	time.player_interact((room.get_node("Player") as Node2D).global_position)
	check(wheel.held, "taken off S2 at frame 0")
	_put_on(room, wheel, room.get_node("StemS1") as Lever)
	check(p1.powered and (room.get_node("StemS2") as Lever).on, "both valves on at frame 0")
	Input.action_release("rewind")
	var total := r.level + m.level + 2 * t.level + p1.drained + p2.drained + p2.carry
	var one := true
	var bridge_ticks := 0
	for i in AFTER_TANK * 2 + 20:
		await _ticks(1)
		one = one and r.level + m.level + 2 * t.level + p1.drained + p2.drained + p2.carry == total
		if _float_rect(m, "Bridge", m.level).position.y - _brim() <= 4.0:
			bridge_ticks += 1
	check(one, "R + M + 2·T + drained + carry stays the same on every tick")
	check(float(bridge_ticks) / 60.0 >= 3.0, "the bridge stays flush while R runs through M: %.1f s" % (float(bridge_ticks) / 60.0))
	check(r.level == 0 and m.level == 0 and t.level == Water.LEVEL_MAX, "R and M end in T (R %d, M %d, T %d)" % [r.level, m.level, t.level])
	var lift := _float_rect(t, "Lift", t.level).position.y
	check(lift - _column_top(room, 26) < _jump_up() - 20.0 and absf(lift - _brim()) < 12.0, "full T lifts F to the ledge, a jump below the threshold")
	await _free(room)


func test_level_11_data() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(str(entry.get("id", "")) == "level_11" and str(entry.get("title", "")) == "09 Wheel", "levels.json has level_11 «09 Wheel»")
	var ids: Array = []
	for level: Variant in Content.listed_levels():
		ids.append(str((level as Dictionary).get("id", "")))
	check(ids.find("level_11") == ids.find("level_08") + 1 and ids.find("level_09") == 1, "Wheel is listed after 08, Dive stays second: %s" % [ids])
	var objects: Dictionary = entry["objects"]
	var tempo := float(Content.time()["world_tempo"])
	var fill := float(objects["pump_1"]["full_seconds"])
	var transfer := float(objects["pump_2"]["full_seconds"])
	check(fill <= transfer, "P1 keeps up with P2: M stays full while R runs through it")
	check(transfer / tempo >= 3.0 - 0.001, "the bridge holds 3 s or more while R runs through (%.2f s)" % (transfer / tempo))
	check(float(entry["prelude_seconds"]) < transfer, "the prelude ends while M still drains: the effect is on screen")
	for id in ["tank_r", "tank_m", "tank_t"]:
		check(not bool(objects[id].get("lifts_player", true)), "%s never carries her, only a float does" % id)
	var problems := Content.validate_levels(Content.levels(), float(Content.time()["history_seconds"]))
	check(problems.is_empty(), "levels.json is valid with level 11: %s" % [problems])


## A pump into a receiver of two tanks: two source units make one, the rest
## waits in `carry`, and nothing is lost.
func test_pump_into_a_larger_tank_keeps_the_water() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var p2: WaterPump = room.get_node("Pump2")
	var s2: Lever = room.get_node("StemS2")
	var time: RoomTime = room.get_node("RoomTime")
	await _rewind_to_start(time)
	_put_on(room, room.get_node("Wheel") as ValveWheel, s2)
	Input.action_release("rewind")
	var odd := false
	for i in 40:
		await _ticks(1)
		odd = odd or p2.carry != 0
		check(m.level + 2 * t.level + p2.carry == Water.LEVEL_MAX, "M + 2·T + carry stays one tank (%d, %d, %d)" % [m.level, t.level, p2.carry])
		if m.level + 2 * t.level + p2.carry != Water.LEVEL_MAX:
			break
	check(odd or p2.step() % 2 == 0, "an odd step leaves a half unit in carry")
	await _free(room)


## Picks the wheel up wherever it is and puts it on `stem`, as she does.
func _put_on(room: Node, wheel: ValveWheel, stem: Lever) -> void:
	var player: Player = room.get_node("Player")
	var time: RoomTime = room.get_node("RoomTime")
	if not wheel.held:
		player.respawn(wheel.global_position)
		time.player_interact(wheel.global_position)
	player.respawn(stem.global_position + Vector2(24.0, 0.0))
	time.player_interact(stem.global_position + Vector2(24.0, 0.0))


func _jump_up() -> float:
	var data := Content.player()
	return pow(float(data["jump_velocity"]), 2.0) / (2.0 * float(data["gravity"]))


func _float_rect(water: Water, float_name: String, level: int) -> Rect2:
	return water.float_rect_at(water.get_node(float_name) as WaterFloat, level)


## The brim of the tanks and the floors between them (row 8).
func _brim() -> float:
	return 8.0 * CELL


func _column_top(room: Node, column: int) -> float:
	var blocks: TileMapLayer = room.get_node("Blocks")
	for y in range(3, 17):
		if blocks.get_cell_source_id(Vector2i(column, y)) >= 0:
			return float(y) * CELL
	return 0.0


func _room_size(room: Node) -> Vector2i:
	var blocks: TileMapLayer = room.get_node("Blocks")
	return blocks.get_used_rect().size * blocks.tile_set.tile_size


func _rewind_to_start(time: RoomTime) -> void:
	Input.action_press("rewind")
	var guard := 0
	while time.cursor() > 0 and guard < 2000:
		await _tree.physics_frame
		guard += 1
	await _ticks(5)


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
