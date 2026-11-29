extends RefCounted
## Tests of level 11 «Rise» (card docs/levels/09_rise.md, D236): level 02
## «Dive» (scene level_09) without the dive, a playtest variant in the free
## slot 09. Valve V1 hangs over R and is reached only from the float FR at the
## top: under Shift the returning water lifts her to it (idea 1). Valve V2
## hangs over the bridge FM and is reached only from the bridge at the top; M
## has no stairs, so turning it sinks her with the bridge, and under Shift the
## bridge brings her up again: she crosses while it is up and the replay turns
## V2 behind her (idea 2). The water is one, as in level 09.

const LEVEL_PATH := "res://levels/level_11.tscn"
const LEVEL_09_PATH := "res://levels/level_09.tscn"
## R has run dry well before this many ticks after the room loads.
const AFTER_DRAIN := 260
## M fills from R in 6 world seconds (288 ticks), M runs into T in 1.6 (77).
const AFTER_FILL := 310
const AFTER_TRANSFER := 100
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_11_is_level_09_with_hanging_valves() -> void:
	var room := await _load(LEVEL_PATH)
	var dive := await _load(LEVEL_09_PATH)
	check(_room_size(room) == _room_size(dive), "level 11 is one screen like level 09")
	await _free(dive)
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	check((room.get_node("TankR") as Water).get_node_or_null("Riser") is WaterFloat, "R has the float FR")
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


## The effect at the entrance, as in level 09: R drains down the drain with FR
## on it, and then the room stands still.
func test_level_11_r_drains_with_its_float() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var p1: WaterPump = room.get_node("Pump1")
	check(r.level > Water.LEVEL_MAX * 0.3 and r.level < Water.LEVEL_MAX * 0.7, "when the room appears R still holds part of its water (%d)" % r.level)
	check(p1.powered and p1.to_drain() and not (room.get_node("ValveV1") as Lever).on, "P1 runs by itself, V1 stands «to the drain»")
	await _ticks(AFTER_DRAIN)
	check(r.level == 0 and p1.drained == Water.LEVEL_MAX, "R runs dry, all of it down the drain")
	check(absf(_float_rect(r, "Riser", 0).position.y - _float_rect(r, "Riser", r.level).position.y) < 1.0, "FR lies on R's bottom")
	var time: RoomTime = room.get_node("RoomTime")
	var frames := time.world.timeline.size()
	await _ticks(120)
	check(time.world.timeline.size() == frames, "once R is dry the history stops growing")
	await _free(room)


## Who reaches the valves from where: V1 only from FR at the top, V2 only from
## the bridge near the top; never from a floor, a tank's bottom or a jump.
func test_level_11_valves_are_reached_only_from_the_floats_at_the_top() -> void:
	var room := await _load(LEVEL_PATH)
	var time: RoomTime = room.get_node("RoomTime")
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var candidates := time.interaction_candidates()
	var jump_up := _jump_up()
	var v1 := (room.get_node("ValveV1") as Node2D).global_position
	var v2 := (room.get_node("ValveV2") as Node2D).global_position
	var fr_top := _float_rect(r, "Riser", Water.LEVEL_MAX)
	check(InteractionSystem.get_nearest(Vector2(v1.x, fr_top.position.y), candidates) == "v1", "on FR at the top she turns V1")
	var fr_low := _float_rect(r, "Riser", 0)
	for x in [fr_low.position.x + 22.0, v1.x, fr_low.end.x - 22.0]:
		for lift in [0.0, jump_up]:
			var feet := Vector2(x, fr_low.position.y - lift)
			check(InteractionSystem.get_nearest(feet, candidates) != "v1", "from FR on R's bottom V1 is out of reach, even jumping (%s)" % feet)
	for feet: Vector2 in [Vector2(4.0 * CELL - 22.0, _brim()), Vector2(4.0 * CELL - 22.0, _brim() - jump_up), Vector2(11.0 * CELL + 22.0, _brim()), Vector2(11.0 * CELL + 22.0, _brim() - jump_up)]:
		check(InteractionSystem.get_nearest(feet, candidates) != "v1", "from the floors by R V1 is out of reach (%s)" % feet)
	var fm_top := _float_rect(m, "Bridge", Water.LEVEL_MAX)
	check(InteractionSystem.get_nearest(Vector2(v2.x, fm_top.position.y), candidates) == "v2", "on the bridge at the top she turns V2")
	check(fm_top.position.x < v2.x - 22.0, "V2 hangs over the bridge, not over the gap")
	var walkway_edge := float((m.global_position.x - m.size.x / 2.0)) - 22.0
	for lift in [0.0, jump_up]:
		check(InteractionSystem.get_nearest(Vector2(walkway_edge, _brim() - lift), candidates) != "v2", "from the walkway V2 is out of reach, even jumping")
	var fm_low := _float_rect(m, "Bridge", Water.LEVEL_MAX * 3 / 4)
	check(InteractionSystem.get_nearest(Vector2(v2.x, fm_low.position.y), candidates) != "v2", "from the bridge a quarter down V2 is out of reach: it turns only from a full M")
	await _free(room)


## Idea 1: standing on FR on the dry bottom, Shift brings the water back and
## FR lifts her to V1; turned at frame 0 it sends R into M, and FR takes her
## down again as R empties.
func test_level_11_the_water_of_the_past_lifts_her_to_v1() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var v1: Lever = room.get_node("ValveV1")
	var player: Player = room.get_node("Player")
	var time: RoomTime = room.get_node("RoomTime")
	player.respawn(Vector2(v1.global_position.x, _float_rect(r, "Riser", 0).position.y))
	await _ticks(20)
	var low := player.global_position.y
	await _rewind_to_start(time)
	check(r.level == Water.LEVEL_MAX and low - player.global_position.y > 2.0 * CELL, "under Shift FR rises with her (%.0f -> %.0f)" % [low, player.global_position.y])
	check(not player.is_head_under_water(), "on FR her head stays over the water")
	time.player_interact(player.global_position)
	check(v1.on and time.world.timeline.head() == time.cursor(), "from FR at frame 0 she turns V1: a new branch")
	Input.action_release("rewind")
	await _ticks(AFTER_FILL)
	check(r.level == 0 and m.level == Water.LEVEL_MAX, "the replay fills M from R (R %d, M %d)" % [r.level, m.level])
	check(player.global_position.y - _float_rect(r, "Riser", 0).position.y > -2.0, "FR took her down to R's bottom")
	await _free(room)


## Idea 2: V2 turned from the bridge sinks the bridge with her into M (no
## stairs there); under Shift the bridge carries her up again; the water is
## one: the bridge and the lift are never up at once.
func test_level_11_the_bridge_sinks_with_her_and_shift_brings_her_up() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var p1: WaterPump = room.get_node("Pump1")
	var player: Player = room.get_node("Player")
	var time: RoomTime = room.get_node("RoomTime")
	await _rewind_to_start(time)
	time.player_interact((room.get_node("ValveV1") as Node2D).global_position + Vector2(0.0, 32.0))
	Input.action_release("rewind")
	await _ticks(AFTER_FILL)
	var v2 := (room.get_node("ValveV2") as Node2D).global_position
	player.respawn(Vector2(v2.x, _float_rect(m, "Bridge", m.level).position.y))
	await _ticks(10)
	time.player_interact(player.global_position)
	check((room.get_node("ValveV2") as Lever).on, "on the bridge she turns V2")
	var one := true
	var both := false
	for i in AFTER_TRANSFER:
		await _ticks(1)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		both = both or (_bridge_up(m) and _lift_up(room, t))
	check(m.level == 0 and t.level == Water.LEVEL_MAX, "V2 sends M into T (M %d, T %d)" % [m.level, t.level])
	var bottom := _float_rect(m, "Bridge", 0).position.y
	check(absf(player.global_position.y - bottom) < 2.0, "the bridge took her down to M's bottom (%.0f, bridge %.0f)" % [player.global_position.y, bottom])
	check(bottom - _brim() > _jump_up(), "from the sunk bridge the brim is out of a jump: Shift is the way up")
	Input.action_press("rewind")
	var highest := player.global_position.y
	for i in 120:
		await _ticks(1)
		highest = minf(highest, player.global_position.y)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		both = both or (_bridge_up(m) and _lift_up(room, t))
	check(highest - _brim() < 4.0, "under Shift the bridge carries her back up to the brim (%.0f)" % highest)
	Input.action_release("rewind")
	for i in 400:
		await _ticks(1)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		both = both or (_bridge_up(m) and _lift_up(room, t))
	check(t.level == Water.LEVEL_MAX and absf(player.global_position.y - bottom) < 2.0, "standing on the bridge, the replay turns V2 and sinks her again (rule A)")
	check(one, "R + M + T + drained stays one tank of water on every tick")
	check(not both, "the bridge and the lift are never up at once")
	await _free(room)


## The geometry the solution and the wrong attempts stand on.
func test_level_11_geometry() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var jump_up := _jump_up()
	var fr_top := _float_rect(r, "Riser", Water.LEVEL_MAX)
	check(absf(fr_top.position.y - _brim()) < 1.0, "full R's FR is flush with the brim")
	check(fr_top.position.x - 4.0 * CELL >= CELL - 0.5, "FR lies a cell clear of the entrance floor")
	var stairs: Stairs = room.get_node("Stairs")
	check(stairs.rect_px().position.x >= fr_top.end.x - 0.5, "the stairs start where FR ends: they never meet")
	check(_float_rect(m, "Bridge", 0).position.y - _brim() > jump_up, "empty M's bridge lies beyond a jump below the brim")
	check(_float_rect(r, "Riser", 0).position.y - _brim() > jump_up, "FR on R's bottom lies beyond a jump below the brim")
	await _free(room)


func test_level_11_data() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(str(entry.get("id", "")) == "level_11" and str(entry.get("title", "")) == "09 Rise", "levels.json has level_11 «09 Rise»")
	var ids: Array = []
	for level: Variant in Content.listed_levels():
		ids.append(str((level as Dictionary).get("id", "")))
	check(ids.find("level_11") == ids.find("level_08") + 1 and ids.find("level_09") == 1, "Rise is listed after 08, Dive stays second: %s" % [ids])
	var objects: Dictionary = entry["objects"]
	var tempo := float(Content.time()["world_tempo"])
	var fill := float(objects["pump_1"]["full_seconds"])
	var transfer := float(objects["pump_2"]["full_seconds"])
	check(transfer < fill, "P2 is faster than P1: turned while R still feeds M, V2 drains M all the same")
	check((fill + transfer) / 2.0 / tempo >= 3.0 - 0.001, "the bridge in the past lasts 3 s or more (%.2f s)" % ((fill + transfer) / 2.0 / tempo))
	check(float(entry["prelude_seconds"]) < fill, "the prelude ends while R still drains: the effect is on screen")
	for id in ["tank_r", "tank_m", "tank_t"]:
		check(not bool(objects[id].get("lifts_player", true)), "%s never carries her, only a float does" % id)
	check(float(objects["v2"]["interact_radius_px"]) < float(Content.objects()["lever"]["interact_radius_px"]), "V2 turns only from close by")
	var problems := Content.validate_levels(Content.levels(), float(Content.time()["history_seconds"]))
	check(problems.is_empty(), "levels.json is valid with level 11: %s" % [problems])
	for radius: Variant in [0, -5, "near"]:
		var bad := {"id": "x", "scene": LEVEL_PATH, "prelude_seconds": 1, "title": "x", "objects": {"v2": {"interact_radius_px": radius}}}
		check(not Content.validate_levels([bad], 20.0).is_empty(), "a broken interact_radius_px must be reported: %s" % [radius])


func _jump_up() -> float:
	var data := Content.player()
	return pow(float(data["jump_velocity"]), 2.0) / (2.0 * float(data["gravity"]))


func _bridge_up(m: Water) -> bool:
	return _float_rect(m, "Bridge", m.level).position.y - _brim() <= 1.5 * CELL


func _lift_up(room: Node, t: Water) -> bool:
	return _float_rect(t, "Lift", t.level).position.y - _column_top(room, 26) < 90.0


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
