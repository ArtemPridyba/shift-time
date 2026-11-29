extends RefCounted
## Tests of level 11 «Wave» (card docs/levels/09_wave.md, scheme
## docs/levels/09_wave.png, D238): a playtest variant of level 02 «Dive»
## (scene level_09) in the free slot 09 that develops its idea. The water is
## one; both levers stand at the entrance; the bridge FM is crossed in the
## past, the bridge FN and the lift F come in the future she records with V2
## (M into N) and V3 (N into T).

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


func test_level_11_is_one_screen_with_three_tanks() -> void:
	var room := await _load(LEVEL_PATH)
	var dive := await _load(LEVEL_09_PATH)
	check(_room_size(room) == _room_size(dive), "level 11 is one screen like level 09")
	await _free(dive)
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var p2: WaterPump = room.get_node("Pump2")
	var p3: WaterPump = room.get_node("Pump3")
	check(p2.powered and p2.route_id == "v2" and p2.target_id == "tank_n", "P2 runs from the start: M down the drain, or into N with V2")
	check(not p3.powered and p3.target_id == "tank_t" and (room.get_node("LeverV3") as Lever).target_id == "pump_3", "V3 runs P3, N into T")
	var m: Water = room.get_node("TankM")
	var left_of_m := m.global_position.x - m.size.x / 2.0
	for lever_name in ["LeverV2", "LeverV3"]:
		check((room.get_node(lever_name) as Node2D).global_position.x < left_of_m, "%s stands at the entrance, left of M" % lever_name)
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


## The heights and gaps the solution stands on.
func test_level_11_geometry() -> void:
	var room := await _load(LEVEL_PATH)
	var m: Water = room.get_node("TankM")
	var n: Water = room.get_node("TankN")
	var t: Water = room.get_node("TankT")
	var jump_up := _jump_up()
	var brim := _brim()
	for tank: Water in [m, n]:
		var name := str(tank.name)
		var full := _float_rect(tank, tank.floats()[0].name, Water.LEVEL_MAX)
		var empty := _float_rect(tank, tank.floats()[0].name, 0)
		var left := tank.global_position.x - tank.size.x / 2.0
		check(absf(full.position.y - brim) < 1.0, "%s full: its bridge is flush with the brim" % name)
		check(empty.position.y - brim > jump_up, "%s empty: its bridge lies beyond a jump below the brim" % name)
		check(absf(full.position.x - left - 1.5 * CELL) < 0.5 and absf(tank.global_position.x + tank.size.x / 2.0 - full.end.x - 1.5 * CELL) < 0.5,
			"%s: 1.5 cells between the bridge and each wall" % name)
	check(is_equal_approx(_column_top(room, 12), brim) and is_equal_approx(_column_top(room, 21), brim), "the pier and the ledge stand at the brim")
	var threshold := _column_top(room, 26)
	var lift_full := _float_rect(t, "Lift", Water.LEVEL_MAX)
	check(lift_full.position.y - threshold < jump_up - 20.0, "from F on a full T the threshold is a jump up")
	check(_float_rect(t, "Lift", Water.LEVEL_MAX / 2).position.y - threshold > jump_up + CELL, "half full, F is far below the threshold")
	check(t.size.y - jump_up > 4.0 * CELL, "T is too deep to climb out of")
	var data := Content.player()
	var v := float(data["jump_velocity"])
	var g := float(data["gravity"])
	var rise := brim - threshold
	var reach := float(data["walk_speed"]) * (v + sqrt(v * v - 2.0 * g * rise)) / g + 44.0
	check(t.size.x > reach + 16.0, "from the ledge the tower is out of a jump over T")
	await _free(room)


## The effect at the entrance: M drains down the drain (V2 off), then the
## room stands still.
func test_level_11_m_drains_in_front_of_her() -> void:
	var room := await _load(LEVEL_PATH)
	var m: Water = room.get_node("TankM")
	var n: Water = room.get_node("TankN")
	var p2: WaterPump = room.get_node("Pump2")
	check(m.level > 0 and m.level < Water.LEVEL_MAX * 0.6 and p2.to_drain() and n.level == 0, "when the room appears M drains down the drain (%d)" % m.level)
	await _ticks(AFTER_DRAIN)
	check(m.level == 0 and p2.drained == Water.LEVEL_MAX, "M runs dry, all of it down the drain")
	var time: RoomTime = room.get_node("RoomTime")
	var frames := time.world.timeline.size()
	await _ticks(120)
	check(time.world.timeline.size() == frames, "once M is dry the history stops growing")
	await _free(room)


## The recorded future: V2 at frame 0 sends M into N, V3 once N is full sends
## N into T. The water is one: never two of the bridges and the lift at once.
## Rewound to frame 0, the replay brings FN up and keeps it in its upper half
## for 3 s or more, then lifts F.
func test_level_11_the_recorded_future_carries_the_water_ahead() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var time: RoomTime = room.get_node("RoomTime")
	var m: Water = room.get_node("TankM")
	var n: Water = room.get_node("TankN")
	var t: Water = room.get_node("TankT")
	var p2: WaterPump = room.get_node("Pump2")
	await _rewind_to_start(time)
	time.player_interact((room.get_node("LeverV2") as Node2D).global_position)
	check((room.get_node("LeverV2") as Lever).on and time.world.timeline.head() == time.cursor(), "V2 at frame 0: a new branch")
	Input.action_release("rewind")
	var one := true
	var two_up := false
	for i in AFTER_TANK:
		await _ticks(1)
		one = one and m.level + n.level + t.level + p2.drained == Water.LEVEL_MAX
		two_up = two_up or _up_count(room) > 1
	check(m.level == 0 and n.level == Water.LEVEL_MAX, "V2 sends M into N (M %d, N %d)" % [m.level, n.level])
	time.player_interact((room.get_node("LeverV3") as Node2D).global_position)
	for i in AFTER_TANK:
		await _ticks(1)
		one = one and m.level + n.level + t.level + p2.drained == Water.LEVEL_MAX
		two_up = two_up or _up_count(room) > 1
	check(n.level == 0 and t.level == Water.LEVEL_MAX, "V3 sends N into T (N %d, T %d)" % [n.level, t.level])
	await _rewind_to_start(time)
	check(m.level == Water.LEVEL_MAX and n.level == 0 and t.level == 0, "at frame 0 M is full again: its bridge is in the past")
	Input.action_release("rewind")
	var fn_up := 0
	for i in AFTER_TANK * 2 + 20:
		await _ticks(1)
		one = one and m.level + n.level + t.level + p2.drained == Water.LEVEL_MAX
		two_up = two_up or _up_count(room) > 1
		if _passable(n, "BridgeN"):
			fn_up += 1
	check(t.level == Water.LEVEL_MAX, "the replay sends the water on into T by the record (rule A)")
	check(float(fn_up) / 60.0 >= 3.0, "in the replay FN is passable for 3 s or more (%.2f s)" % (float(fn_up) / 60.0))
	check(one, "M + N + T + drained stays one tank on every tick")
	check(not two_up, "never two of FM, FN (flush) and the lift up at once")
	await _free(room)


func test_level_11_data() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(str(entry.get("id", "")) == "level_11" and str(entry.get("title", "")) == "09 Wave", "levels.json has level_11 «09 Wave»")
	var ids: Array = []
	for level: Variant in Content.listed_levels():
		ids.append(str((level as Dictionary).get("id", "")))
	check(ids.find("level_11") == ids.find("level_08") + 1 and ids.find("level_09") == 1, "Wave is listed after 08, Dive stays second: %s" % [ids])
	var objects: Dictionary = entry["objects"]
	var tempo := float(Content.time()["world_tempo"])
	var p2 := float(objects["pump_2"]["full_seconds"])
	var p3 := float(objects["pump_3"]["full_seconds"])
	check((p2 + p3) / 2.0 / tempo >= 3.0 - 0.001, "FN stays in its upper half 3 s or more (%.2f s)" % ((p2 + p3) / 2.0 / tempo))
	check(float(entry["prelude_seconds"]) < p2, "the prelude ends while M still drains: the effect is on screen")
	for id in ["tank_m", "tank_n", "tank_t"]:
		check(not bool(objects[id].get("lifts_player", true)), "%s never carries her, only a float does" % id)
	var problems := Content.validate_levels(Content.levels(), float(Content.time()["history_seconds"]))
	check(problems.is_empty(), "levels.json is valid with level 11: %s" % [problems])


## How many of FM, FN and F are up: a bridge flush with the brim, the lift
## near the top (half way through a transfer both bridges are half up, as
## the water is half here and half there).
func _up_count(room: Node) -> int:
	var count := 0
	for pair: Array in [["TankM", "Bridge"], ["TankN", "BridgeN"]]:
		var tank: Water = room.get_node(str(pair[0]))
		if _float_rect(tank, str(pair[1]), tank.level).position.y - _brim() <= 4.0:
			count += 1
	var t: Water = room.get_node("TankT")
	if _float_rect(t, "Lift", t.level).position.y - _column_top(room, 26) < 90.0:
		count += 1
	return count


## A bridge she can step on from the brim: no more than 1.5 cells below it.
func _passable(water: Water, float_name: String) -> bool:
	return _float_rect(water, float_name, water.level).position.y - _brim() <= 1.5 * CELL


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
