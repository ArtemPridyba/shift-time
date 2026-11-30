extends RefCounted
## Tests of level 11 «Gear» (card docs/levels/09_gear.md, D248): a playtest
## variant of level 02 «Dive» (scene level_09) in the free slot 09. Shift has
## three jobs: show the cause (the gear flies back into the pump), bring the
## water back to lift her off the drained tank's bottom, carry the gear into
## the past, where she puts it in firmly before the pressure knocks it out.

const LEVEL_PATH := "res://levels/level_11.tscn"
const LEVEL_09_PATH := "res://levels/level_09.tscn"
## The prelude's water is back in R and the gear lies well before this.
const SETTLE := 120
## R drains in 2.5 world seconds (120 ticks); P fills T in 3 (144).
const AFTER_DRAIN := 140
const AFTER_FILL := 170
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_11_is_one_screen_with_a_pump_and_its_gear() -> void:
	var room := await _load(LEVEL_PATH)
	var dive := await _load(LEVEL_09_PATH)
	check(_room_size(room) == _room_size(dive), "level 11 is one screen like level 09")
	await _free(dive)
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var lift_pump: WaterPump = room.get_node("PumpMain")
	check(lift_pump.gear_id == "gear" and lift_pump.powered and lift_pump.target_id == "tank_t", "P drives R into T with its gear")
	check((room.get_node("LeverV1") as Lever).target_id == "pump_drain" and (room.get_node("PumpDrain") as WaterPump).target_id == "", "V1 drains R")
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


## The geometry: FR leaves only a slot she cannot fall into; drained, its
## bottom is beyond a jump of the brim; F full is a jump below the threshold.
func test_level_11_geometry() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var t: Water = room.get_node("TankT")
	var player: Player = room.get_node("Player")
	var her := player.body_rect().size.x
	var full := _float_rect(r, "Riser", Water.LEVEL_MAX)
	var left := r.global_position.x - r.size.x / 2.0
	var right := r.global_position.x + r.size.x / 2.0
	var slot := full.position.x - left
	check(slot < her and slot > 36.0, "the slot at R's left wall (%.0f px) takes the gear, not her (%.0f px)" % [slot, her])
	check(right - full.end.x < her, "no gap she fits into at R's right wall")
	check(absf(full.position.y - _brim()) < 1.0, "full R: FR flush with the brim")
	check(_float_rect(r, "Riser", 0).position.y - _brim() > _jump_up(), "drained R: FR lies beyond a jump below the brim")
	var threshold := _column_top(room, 27)
	check(_float_rect(t, "Lift", Water.LEVEL_MAX).position.y - threshold < _jump_up() - 20.0, "from F on a full T the threshold is a jump up")
	check(t.size.y - _jump_up() > 4.0 * CELL, "T is too deep to climb out of")
	await _free(room)


## The effect: P drives R into T, the pressure knocks the loose gear out, it
## flies into the slot, and without it the water runs back into R; then the
## room stands still. Under Shift it flies back into the socket.
func test_level_11_the_gear_flies_out_and_the_water_runs_back() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var t: Water = room.get_node("TankT")
	var gear: PumpGear = room.get_node("Gear")
	check(not gear.seated, "when the room appears the gear is out of the pump")
	await _ticks(SETTLE)
	check(r.level == Water.LEVEL_MAX and t.level == 0, "without the gear the water runs back into R (R %d, T %d)" % [r.level, t.level])
	check(gear.flight == -1 and gear.global_position.distance_to(gear.path[gear.path.size() - 1]) < 1.0, "the gear lies on R's bottom in the slot")
	var time: RoomTime = room.get_node("RoomTime")
	var frames := time.world.timeline.size()
	await _ticks(60)
	check(time.world.timeline.size() == frames, "then the room stands still")
	await _rewind_to_start(time)
	check(gear.seated and gear.global_position.distance_to(gear.socket) < 1.0 and not gear.firm, "at frame 0 the loose gear sits in the pump")
	check(InteractionSystem.get_nearest(gear.socket, time.interaction_candidates()) != "gear", "a gear in a running pump is not taken by hand")
	Input.action_release("rewind")
	await _free(room)


## Drained, FR takes her down to the gear; under Shift the water lifts her
## back up and the gear stays in her hands; at frame 0 she puts it in firmly:
## a new branch, P drives all of R into T, F rises to the threshold.
func test_level_11_she_carries_the_gear_into_the_past() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(SETTLE)
	var r: Water = room.get_node("TankR")
	var t: Water = room.get_node("TankT")
	var gear: PumpGear = room.get_node("Gear")
	var player: Player = room.get_node("Player")
	var time: RoomTime = room.get_node("RoomTime")
	var lying := gear.global_position
	player.respawn(Vector2(lying.x + 60.0, _float_rect(r, "Riser", r.level).position.y))
	await _ticks(5)
	check(InteractionSystem.get_nearest(player.global_position, time.interaction_candidates()) != "gear", "from FR on a full R the gear is out of reach")
	time.player_interact((room.get_node("LeverV1") as Node2D).global_position)
	await _ticks(AFTER_DRAIN)
	check(r.level == 0, "V1 drains R")
	check(absf(player.global_position.y - _float_rect(r, "Riser", 0).position.y) < 2.0, "FR took her down")
	time.player_interact(player.global_position)
	check(gear.held, "from FR on the bottom she takes the gear")
	var low := player.global_position.y
	await _rewind_to_start(time)
	check(low - player.global_position.y > 2.0 * CELL and gear.held, "under Shift the water lifts her up, the gear in her hands (%.0f -> %.0f)" % [low, player.global_position.y])
	player.respawn(gear.socket + Vector2(-40.0, 6.0))
	await _ticks(3)
	time.player_interact(player.global_position)
	check(gear.seated and gear.firm and time.world.timeline.head() == time.cursor(), "at frame 0 she puts it in firmly: a new branch")
	Input.action_release("rewind")
	var drain: WaterPump = room.get_node("PumpDrain")
	var one := true
	for i in AFTER_FILL:
		await _ticks(1)
		one = one and r.level + t.level + drain.drained == Water.LEVEL_MAX
	check(gear.seated, "firm, the pressure never knocks it out")
	check(r.level == 0 and t.level == Water.LEVEL_MAX, "P drives all of R into T (R %d, T %d)" % [r.level, t.level])
	check(one and drain.drained == 0, "the drain of the cut future is gone: R + T stays one tank")
	check(_float_rect(t, "Lift", t.level).position.y - _column_top(room, 27) < _jump_up() - 20.0, "F rises to a jump of the threshold")
	await _free(room)


func test_level_11_data() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(str(entry.get("id", "")) == "level_11" and str(entry.get("title", "")) == "09 Gear", "levels.json has level_11 «09 Gear»")
	var ids: Array = []
	for level: Variant in Content.listed_levels():
		ids.append(str((level as Dictionary).get("id", "")))
	check(ids.find("level_11") == ids.find("level_08") + 1 and ids.find("level_09") == 1, "Gear is listed after 08, Dive stays second: %s" % [ids])
	var objects: Dictionary = entry["objects"]
	check(int(objects["gear"]["knock_level"]) > 0 and int(objects["gear"]["knock_level"]) < Water.LEVEL_MAX, "the gear flies out before T is full")
	for id in ["tank_r", "tank_t"]:
		check(not bool(objects[id].get("lifts_player", true)), "%s never carries her, only a float does" % id)
	var problems := Content.validate_levels(Content.levels(), float(Content.time()["history_seconds"]))
	check(problems.is_empty(), "levels.json is valid with level 11: %s" % [problems])
	for broken: Dictionary in [{"knock_level": -1}, {"flight_seconds": 0}]:
		var bad := {"id": "x", "scene": LEVEL_PATH, "prelude_seconds": 1, "title": "x", "objects": {"gear": broken}}
		check(not Content.validate_levels([bad], 20.0).is_empty(), "a broken gear setting must be reported: %s" % [broken])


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
