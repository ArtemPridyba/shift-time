extends RefCounted
## Tests of level 09 «Dive» (card docs/levels/02.md, D225): the new
## one-screen flow level. Tank R drains down the drain in front of her; valve
## V1 on R's bottom turns «to M» only usefully in the past, under water (the
## dive). The water is one (`WaterPump`): it is either the bridge (float FM in
## M) or the lift (float F in T), never both; she crosses the bridge in the
## past and lever V2 sends the water to T behind her by the record. The
## heights and gaps the solution stands on, the breath window, the late turn
## that leaves F short, and the level's data.

const LEVEL_PATH := "res://levels/level_09.tscn"
const LEVEL_01_PATH := "res://levels/level_01.tscn"
## R has run dry well before this many ticks after the room loads.
const AFTER_DRAIN := 140
## M fills from R in 5 world seconds (240 ticks), M runs into T in 2.5 (120).
const AFTER_FILL := 260
const AFTER_TRANSFER := 140
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_09_is_one_screen_in_the_night_shop() -> void:
	var room := await _load(LEVEL_PATH)
	var size := _room_size(room)
	check(size == Vector2i(30, 17) * int(CELL), "level 09 is %s px: 30×17 cells, one screen (the old level 06 was the same)" % [size])
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit like levels 01 and 03")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var order := (room.get_node("RoomTime") as RoomTime).temporal_objects()
	var last_tank := -1
	var first_pump := order.size()
	for i in order.size():
		if order[i] is Water:
			last_tank = i
		elif order[i] is WaterPump:
			first_pump = mini(first_pump, i)
	check(last_tank < first_pump, "the pumps tick after the tanks (a tank's tick starts its flow at 0)")
	await _free(room)


## The effect at the entrance: R drains down the drain, not into M, and then
## the whole room stands still: nothing grows the history while she thinks.
func test_level_09_r_drains_in_front_of_her_and_the_room_stands_still() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var p1: WaterPump = room.get_node("Pump1")
	check(r.level > Water.LEVEL_MAX * 0.3 and r.level < Water.LEVEL_MAX * 0.5,
		"when the room appears R still holds about 40 %% (%d)" % r.level)
	check(m.level == 0 and t.level == 0, "M and T are empty")
	check(p1.powered and p1.to_drain() and not (room.get_node("ValveV1") as Lever).on, "P1 runs by itself, V1 stands «to the drain»")
	await _ticks(10)
	check(r.flow < 0 and m.flow == 0, "R falls and M stays empty: the water goes down the drain")
	await _ticks(AFTER_DRAIN)
	check(r.level == 0 and p1.drained == Water.LEVEL_MAX, "R runs dry, all of it down the drain")
	var time: RoomTime = room.get_node("RoomTime")
	var frames := time.world.timeline.size()
	await _ticks(120)
	check(time.world.timeline.size() == frames, "once R is dry the history stops growing (Timeline.hold)")
	await _free(room)


## Aha 1, the dive: turning V1 on the dry R changes nothing; turned at frame 0
## under Shift, while R is still full, it sends R into M instead of the drain.
func test_level_09_the_dive_turns_v1_in_the_past() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var v1: Lever = room.get_node("ValveV1")
	var time: RoomTime = room.get_node("RoomTime")
	time.player_interact(v1.global_position)
	await _ticks(60)
	check(v1.on and r.level == 0 and m.level == 0, "turned now, on the dry R, V1 moves no water")
	await _rewind_to_start(time)
	check(not v1.on and r.level == Water.LEVEL_MAX, "in the past V1 stands «to the drain» again and R is full (rule A)")
	time.player_interact(v1.global_position)
	check(v1.on and time.world.timeline.head() == time.cursor(), "turned at frame 0, V1 cuts the future: a new branch")
	Input.action_release("rewind")
	await _ticks(AFTER_FILL)
	check(r.level == 0 and m.level == Water.LEVEL_MAX, "the replay of the new branch fills M from R (R %d, M %d)" % [r.level, m.level])
	check(absf(_float_top(m, "Bridge") - _brim()) < 1.0, "full M lifts the bridge flush with the brim")
	await _free(room)


## Aha 2 and 3: the water is one. V2 sends M into T: the bridge sinks, the
## lift rises. In the past the bridge is up again; the replay sends the water
## to T by the record. R + M + T + drained stays one tank on every tick.
func test_level_09_the_water_is_the_bridge_or_the_lift() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var p1: WaterPump = room.get_node("Pump1")
	var time: RoomTime = room.get_node("RoomTime")
	await _rewind_to_start(time)
	time.player_interact((room.get_node("ValveV1") as Node2D).global_position)
	Input.action_release("rewind")
	await _ticks(AFTER_FILL)
	time.player_interact((room.get_node("LeverV2") as Node2D).global_position)
	var one := true
	var bridge_and_lift := false
	for i in AFTER_TRANSFER:
		await _ticks(1)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		bridge_and_lift = bridge_and_lift or (_bridge_up(m) and _lift_up(room, t))
	check(m.level == 0 and t.level == Water.LEVEL_MAX, "V2 sends M into T (M %d, T %d)" % [m.level, t.level])
	check(_lift_up(room, t) and not _bridge_up(m), "the lift is up and the bridge down")
	Input.action_press("rewind")
	var bridge_back := false
	for i in 200:
		await _ticks(1)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		bridge_back = bridge_back or _bridge_up(m)
		bridge_and_lift = bridge_and_lift or (_bridge_up(m) and _lift_up(room, t))
	check(bridge_back, "under Shift the bridge comes up again: it is in the past")
	check(m.level < Water.LEVEL_MAX / 2 and t.level == 0, "rewound into the fill, M is low again and T empty")
	Input.action_release("rewind")
	for i in 400:
		await _ticks(1)
		one = one and r.level + m.level + t.level + p1.drained == Water.LEVEL_MAX
		bridge_and_lift = bridge_and_lift or (_bridge_up(m) and _lift_up(room, t))
	check(t.level == Water.LEVEL_MAX and m.level == 0, "the replay fills M and sends it to T again by the record (rule A)")
	check(one, "R + M + T + drained stays one tank of water on every tick")
	check(not bridge_and_lift, "the bridge and the lift are never up at once")
	await _free(room)


## D232 (Boris's playtest): at the usual close zoom the lift in T was off the
## screen and V2 read as «it sinks my bridge». The level shows the whole room
## all the time, whatever zoom was chosen on earlier levels: V1, both pumps,
## T with F at its bottom and the exit at once.
func test_level_09_camera_shows_the_whole_room_all_the_time() -> void:
	PlayerCamera.forget_zoom()
	var before := await _load(LEVEL_01_PATH)
	(before.get_node("Player/Camera2D") as PlayerCamera).zoom_by(3.0)
	await _free(before)
	var room := await _load(LEVEL_PATH)
	var camera: PlayerCamera = room.get_node("Player/Camera2D")
	var params := Content.camera()
	await _ticks(int((float(params["overview_start_seconds"]) + float(params["overview_blend_seconds"])) * 60.0) + 30)
	var zoom := float(Content.level_for_scene(LEVEL_PATH)["camera_zoom"])
	check(camera.overview_amount() == 0.0 and is_equal_approx(camera.close_zoom(), zoom),
		"after the start the close view is the level's zoom %.2f, not the one chosen before (%.2f)" % [zoom, camera.close_zoom()])
	var screen := room.get_viewport().get_visible_rect().size
	var seen := Rect2(camera.get_screen_center_position() - screen / camera.zoom / 2.0, screen / camera.zoom).grow(1.0)
	var t: Water = room.get_node("TankT")
	for node: Node2D in [room.get_node("ValveV1"), room.get_node("LeverV2"), room.get_node("Exit"), t.get_node("Lift")]:
		check(seen.has_point(node.global_position), "%s at %s is on the screen %s" % [node.name, node.global_position, seen])
	check(seen.has_point(t.tank_global_rect().end - Vector2(1, 1)), "T's bottom is on the screen")
	await _free(room)
	PlayerCamera.forget_zoom()


## D232 (Boris's playtest): the moment the water closes over her head the
## edges go dark around her, not a second later and not around the middle of
## the screen, where she is not at R's bottom.
func test_level_09_going_under_darkens_around_her_at_once() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var player: Player = room.get_node("Player")
	var vignette: BreathVignette = player.get_node("BreathVignette")
	player.respawn((room.get_node("ValveV1") as Node2D).global_position)
	await _ticks(10)
	check(vignette.strength() == 0.0, "on the dry bottom the screen is clear")
	Input.action_press("rewind")
	var guard := 0
	while not player.is_head_under_water() and guard < 600:
		await _tree.physics_frame
		guard += 1
	await _tree.process_frame
	check(player.is_head_under_water(), "under Shift the water closes over her head")
	check(player.breath_fraction() > 0.95 and vignette.amount() >= float(Content.player()["breath_vignette_onset"]) - 0.01,
		"the dark shows at once (%.2f) while the breath is still full (%.2f)" % [vignette.amount(), player.breath_fraction()])
	var screen := room.get_viewport().get_visible_rect().size
	var her := player.get_canvas_transform() * (player.global_position - Vector2(0, 46))
	check(vignette.centre().distance_to(her / screen) < 0.02, "the clear circle is on her (%s), not the screen's middle (her %s)" % [vignette.centre(), her / screen])
	Input.action_release("rewind")
	await _free(room)


## Held at frame 0 under R's water, she runs out of air: the room starts again.
func test_level_09_held_at_frame_0_under_water_she_drowns() -> void:
	var room := await _load(LEVEL_PATH)
	await _ticks(AFTER_DRAIN)
	var player: Player = room.get_node("Player")
	var drowned := [0]
	player.drowned.connect(func() -> void:
		drowned[0] += 1)
	player.respawn((room.get_node("ValveV1") as Node2D).global_position)
	await _ticks(10)
	await _rewind_to_start(room.get_node("RoomTime"))
	var breath_seconds := float(Content.player()["breath_seconds"])
	await _ticks(int(breath_seconds * 60.0) + 30)
	check(drowned[0] >= 1, "at V1 under the full R she drowns while Shift holds frame 0")
	await _free(room)


## The heights and gaps of the card: no floor is in reach without a float, the
## bridge carries her only in its upper half, F reaches the threshold only
## from a full T.
func test_level_09_geometry() -> void:
	var room := await _load(LEVEL_PATH)
	var r: Water = room.get_node("TankR")
	var m: Water = room.get_node("TankM")
	var t: Water = room.get_node("TankT")
	var player: Player = room.get_node("Player")
	var data := Content.player()
	var jump_up := pow(float(data["jump_velocity"]), 2.0) / (2.0 * float(data["gravity"]))
	var height := player.body_rect().size.y
	var brim := _brim()
	var threshold := _column_top(room, 26)
	check(is_equal_approx(_column_top(room, 3), brim) and is_equal_approx(_column_top(room, 11), brim) and is_equal_approx(_column_top(room, 21), brim),
		"the entrance floor, the walkway and the ledge stand at one brim")
	check(is_equal_approx(r.global_position.y - r.size.y, brim), "full R stands to the brim")
	check(r.size.y - jump_up > 60.0, "R is too deep to jump out of: the stairs lead up")
	check(height / r.size.y <= 0.5 and height / r.size.y > 0.4, "on R's bottom her head is under water while R is more than half full")
	check(_bridge_gap(m) <= 1.5 * CELL + 0.5 and _bridge_gap(m) >= 1.5 * CELL - 0.5, "1.5 cells between the bridge and M's walls (%.1f px, the bridge %s)" % [_bridge_gap(m), _float_rect(m, "Bridge", 0)])
	check(_float_rect(m, "Bridge", 0).position.y - brim > jump_up, "empty M's bridge lies beyond a jump below the brim")
	check(absf(_float_rect(m, "Bridge", Water.LEVEL_MAX).position.y - brim) < 1.0, "full M's bridge is flush with the brim")
	check(m.size.x > 6.0 * CELL, "M is too wide to jump over without the bridge")
	var lift_full := _float_rect(t, "Lift", Water.LEVEL_MAX)
	check(lift_full.position.y - threshold < jump_up - 20.0, "from F on a full T the threshold is a jump up")
	var late := Water.LEVEL_MAX - 30 * (room.get_node("Pump1") as WaterPump).step()
	check(_float_rect(t, "Lift", late).position.y - threshold > jump_up + 5.0, "V1 turned 30 frames late leaves F beyond a jump of the threshold")
	var rise := brim - threshold
	var v := float(data["jump_velocity"])
	var g := float(data["gravity"])
	var reach := float(data["walk_speed"]) * (v + sqrt(v * v - 2.0 * g * rise)) / g + player.body_rect().size.x
	check(t.size.x > reach + 16.0, "from the ledge the tower is out of a jump over T (%.0f px, reach %.0f)" % [t.size.x, reach])
	check(t.size.y - jump_up > 4.0 * CELL, "T is too deep to climb out of")
	var v2 := (room.get_node("LeverV2") as Node2D).global_position
	check(float(21 * CELL) - v2.x >= 9.0 * CELL, "V2 stands at least 9 cells from the ledge: pressing it and running loses the bridge")
	var v1 := (room.get_node("ValveV1") as Node2D).global_position
	check(is_equal_approx(v1.y, r.global_position.y) and r.tank_global_rect().has_point(v1 + Vector2(0.0, -1.0)), "V1 stands on R's bottom")
	await _free(room)


func test_level_09_windows_and_data() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(str(entry.get("id", "")) == "level_09" and str(entry.get("title", "")) == "02 Dive", "levels.json has level_09 «02 Dive»")
	var ids: Array = []
	for level: Variant in Content.listed_levels():
		ids.append(str((level as Dictionary).get("id", "")))
	check(ids.find("level_09") == 1, "Dive is the second level of the list (D232): %s" % [ids])
	var all: Array = []
	for level: Variant in Content.levels():
		all.append(str((level as Dictionary).get("id", "")))
	check(not "level_02" in all and not "level_06" in all, "the old 02 and 06 Flow are gone from the game (D285): %s" % [all])
	var objects: Dictionary = entry["objects"]
	var tempo := float(Content.time()["world_tempo"])
	var fill := float(objects["pump_1"]["full_seconds"])
	var transfer := float(objects["pump_2"]["full_seconds"])
	check(transfer < fill, "P2 is faster than P1: pressed while R still feeds M, V2 drains M all the same")
	check((fill + transfer) / 2.0 / tempo >= 3.0 - 0.001, "the bridge in the past (upper half of the fill and of the transfer) lasts 3 s or more (%.1f s)" % ((fill + transfer) / 2.0 / tempo))
	check(float(entry["prelude_seconds"]) < fill, "the prelude ends while R still drains: the effect is on screen")
	for id in ["tank_r", "tank_m", "tank_t"]:
		check(not bool(objects[id].get("lifts_player", true)), "%s never carries her, only a float does" % id)
	var problems := Content.validate_levels(Content.levels(), float(Content.time()["history_seconds"]))
	check(problems.is_empty(), "levels.json is valid with level 09: %s" % [problems])
	for broken: Dictionary in [{"camera_zoom": 0}, {"camera_zoom": "room"}, {"listed": "no"}]:
		var bad := {"id": "x", "scene": LEVEL_PATH, "prelude_seconds": 1, "title": "x"}
		bad.merge(broken)
		check(not Content.validate_levels([bad], 20.0).is_empty(), "a broken level field must be reported: %s" % [broken])
	var quick := {"id": "x", "scene": LEVEL_PATH, "prelude_seconds": 1, "title": "x", "objects": {"pump_2": {"full_seconds": 0.2}}}
	check(not Content.validate_levels([quick], 20.0).is_empty(), "a pump that would move more than max_state_step a tick must be reported")


func _bridge_up(m: Water) -> bool:
	return _float_rect(m, "Bridge", m.level).position.y - _brim() <= 1.5 * CELL


func _lift_up(room: Node, t: Water) -> bool:
	return _float_rect(t, "Lift", t.level).position.y - _column_top(room, 26) < 90.0


func _bridge_gap(m: Water) -> float:
	return _float_rect(m, "Bridge", 0).position.x - (m.global_position.x - m.size.x / 2.0)


func _float_top(water: Water, float_name: String) -> float:
	return _float_rect(water, float_name, water.level).position.y


func _float_rect(water: Water, float_name: String, level: int) -> Rect2:
	return water.float_rect_at(water.get_node(float_name) as WaterFloat, level)


## The brim of the tanks and the floors between them (row 8).
func _brim() -> float:
	return 8.0 * CELL


## The top of the solid cells of a column below the roof, from the tiles.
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
	# Two ticks, as the solution player settles.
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


## 1.12 (Boris): levels 04 and 05 are too big to solve without seeing them
## whole, so they start, and stay, at the farthest zoom: the whole room.
func test_big_levels_start_with_the_whole_room_on_the_screen() -> void:
	for path: String in ["res://levels/level_04.tscn", "res://levels/level_12.tscn"]:
		PlayerCamera.forget_zoom()
		var room := await _load(path)
		var camera: PlayerCamera = room.get_node("Player/Camera2D")
		await _ticks(10)
		check(is_equal_approx(camera.chosen_zoom(), camera.far_zoom()),
			"%s starts at the farthest zoom %.3f, not %.3f" % [path, camera.far_zoom(), camera.chosen_zoom()])
		await _free(room)
	PlayerCamera.forget_zoom()
