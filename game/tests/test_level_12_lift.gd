extends RefCounted
## Tests of level 10 «Partner» v3 «Пуск» (card docs/levels/05_new.md, D244),
## scene `level_12`, session 4 of task С8: the crane between UP and DOWN (T,
## the pressure of tank C, the dropped load, the wood poured into the hopper,
## the prologue's run), the carts on the hook, pan P and cage L with lock D3,
## the cage's grate and door E on the current.

const LEVEL_PATH := "res://levels/level_12.tscn"
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_hoist_rules() -> void:
	var data := {"trip_seconds": 4, "trip_divisions": 1, "auto_seconds": 5, "stand_off_px": 80}
	var rules := HoistRules.from_data(data, Content.time(), 1024.0)
	var per_second := Content.world_ticks_per_second(Content.time())
	var s := HoistRules.start_state()
	check(rules.stands(s) and rules.station_at(0.0) == HoistRules.UP, "the hook starts standing at UP")
	var out := rules.step(s, {"tick": rules.auto_tick - 1, "here": "W2", "pressure": 99999})
	check(is_zero_approx(float(out["y"])) and bool(out["auto"]), "before the prologue's run the hook waits")
	out = rules.step(s, {"tick": rules.auto_tick, "here": "W2", "pressure": 99999})
	check(not bool(out["auto"]) and int(out["to"]) == HoistRules.DOWN and str(out["cart"]) == "W2" and str(out["picked"]) == "W2", "at τ 5 it sets off down with the cart standing at UP")
	check(absf(float(rules.auto_tick) / per_second - 5.0) < 0.05, "the run starts at τ 5")
	check(int(out["spend"]) == rules.cost(false) and float(out["y"]) > 0.0, "a tick of the way takes pressure")
	var trip := 0
	var spent := 0
	var state := out
	while str(state["landed"]) == "" and trip < 1000:
		state = rules.step(state, {"tick": 999, "pressure": 99999})
		spent += int(state["spend"])
		trip += 1
	check(str(state["landed"]) == "W2" and str(state["cart"]) == "" and is_equal_approx(float(state["y"]), 1024.0), "at DOWN it lets the cart go")
	check(absf(float(trip + 1) / per_second - 4.0) < 0.1, "the trip takes 4 s (%.2f)" % (float(trip + 1) / per_second))
	var division := float(PlantRules.DIVISION)
	check(absf(float(spent + rules.cost(false)) - division) < 0.02 * division, "a light trip takes one division of C (%d)" % (spent + rules.cost(false)))
	check(rules.cost(true) == 2 * rules.cost(false), "a heavy cart takes two")
	check(rules.stands(state) and HoistRules.call_change(state) == {"to": HoistRules.UP, "auto": false}, "T sends it back up")
	var idle := rules.step(state, {"tick": 999, "here": "V", "pressure": 99999})
	check(is_equal_approx(float(idle["y"]), 1024.0) and str(idle["cart"]) == "", "standing, it takes nothing")
	var up := state.merged({"to": HoistRules.UP}, true)
	var starved := rules.step(up, {"tick": 999, "here": "V", "heavy": true, "pressure": rules.cost(true) - 1})
	check(str(starved["dropped"]) == "V" and str(starved["cart"]) == "" and is_equal_approx(float(starved["y"]), 1024.0), "without the pressure for a tick it drops its cart")
	var empty := rules.step(up.merged({"y": 500.0}, true), {"tick": 999, "pressure": 0})
	check(is_equal_approx(float(empty["y"]), 500.0) and int(empty["spend"]) == 0, "an empty hook without pressure stands in the shaft")
	var busy := {"y": 1024.0 - 81.0, "to": HoistRules.DOWN, "cart": "W2", "auto": false}
	var waited := rules.step(busy, {"tick": 999, "pressure": 99999, "busy": true})
	check(float(waited["y"]) <= 1024.0 - 80.0 + 0.01 and str(waited["landed"]) == "", "a loaded hook never comes into a station where a cart stands")


func test_pan_rules() -> void:
	var rules := PanRules.from_data({"ride_seconds": 2, "grate_open_seconds": 11.5, "grate_seconds": 0.5}, Content.time(), 1024.0)
	var s := PanRules.start_state()
	check(is_zero_approx(float(rules.step(s, false, true, 0)["pos"])), "locked (D3 empty), the pan stands even with a heavy cart")
	check(float(rules.step(s, true, true, 0)["pos"]) > 0.0, "D3 pressed and a heavy cart: the pan goes down")
	check(is_zero_approx(float(rules.step(s, true, false, 0)["pos"])), "a light cart does not take it down")
	var down := {"pos": 1024.0, "grate": 0}
	check(float(rules.step(down, true, false, 0)["pos"]) < 1024.0, "unlocked without a heavy cart the cage pulls the pan up")
	check(is_equal_approx(float(rules.step(down, false, false, 0)["pos"]), 1024.0), "locked, it stays down")
	var ride := 0
	var state := s
	while float(state["pos"]) < 1024.0 and ride < 1000:
		state = rules.step(state, true, true, 0)
		ride += 1
	check(absf(float(ride) / Content.world_ticks_per_second(Content.time()) - 2.0) < 0.1, "the ride takes 2 s")
	check(rules.grate_open(rules.step(s, false, false, rules.grate_tick)) == 0.0 and rules.grate_open(rules.step(s, false, false, rules.grate_tick + rules.grate_ticks)) == 1.0, "the grate opens at the end of the prologue")


func test_lift_data_is_checked() -> void:
	var time_data := Content.time()
	check(Content.validate_objects(Content.objects(), time_data).is_empty(), "objects.json is valid with the crane and the pan")
	for bad: Array in [["hoist", {"trip_seconds": 0}], ["hoist", {"trip_divisions": 2}], ["pan_lift", {"ride_seconds": -1}], ["rail_cart", {"fall_max_px": 99999}], ["plant", {"wood_seconds": 0}], ["plant", {"door_seconds": 0}]]:
		var data := Content.objects().duplicate(true)
		(data[bad[0]] as Dictionary).merge(bad[1], true)
		check(not Content.validate_objects(data, time_data).is_empty(), "a broken number is caught: %s %s" % bad)


## T in the cab: the hook takes W2 from DOWN up to UP (one division); without
## pressure the hook drops the cart it takes and the cart falls onto DOWN.
func test_level_12_lever_t_runs_the_crane() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var crane: HoistCrane = room.get_node("Crane")
	var plant: Plant = room.get_node("Plant")
	var w2: RailCart = room.get_node("CartW2")
	check(crane.stands() and is_equal_approx(crane.y, crane.rules.travel), "after the prologue the hook stands at DOWN")
	check(float(crane.interaction_candidate()["radius"]) > 0.0, "T is an interaction point while it stands")
	var c := plant.c
	room_time.apply_change("crane", crane.get_interaction_change([])[0]["state"])
	await _ticks(20)
	check(w2.lift == "crane" and not crane.stands() and float(crane.interaction_candidate()["radius"]) < 0.0, "the hook takes W2 up; T waits for it")
	await _ticks(260)
	check(crane.stands() and is_zero_approx(crane.y) and w2.stands_at_start("hall_to_pan") and w2.lift == "", "W2 stands at UP")
	check(absf(float(c - plant.c) - float(PlantRules.DIVISION)) < 0.05 * PlantRules.DIVISION, "the trip took one division (%d)" % (c - plant.c))
	check(plant.c < crane.rules.cost(false), "C is empty now")
	room_time.apply_change("crane", crane.get_interaction_change([])[0]["state"])
	await _ticks(10)
	check(w2.lift == RailCart.LIFT_FALL or w2.position.y > 1000.0, "no pressure: the hook drops W2 at once")
	await _ticks(120)
	check(w2.stands_at_end("boiler") and w2.lift == "", "W2 has fallen down the shaft onto DOWN")
	check(crane.cart == "" and is_zero_approx(crane.y), "the hook stays up, empty")
	await _free(room)


## «Находка 2 — наверх на прошлом»: she stands in the empty W2 on DOWN; under
## Shift the hook takes W2 back up the shaft and her with it.
func test_level_12_w2_takes_her_up_under_shift() -> void:
	var room := await _load()
	var player: CharacterBody2D = room.get_node("Player")
	var crane: HoistCrane = room.get_node("Crane")
	var w2: RailCart = room.get_node("CartW2")
	await _ticks(60)
	player.position = w2.position + Vector2(0.0, -60.0)
	player.velocity = Vector2.ZERO
	await _ticks(40)
	check(absf(player.position.y - (w2.position.y - 22.0)) < 4.0, "she stands in W2 on DOWN (%.1f)" % player.position.y)
	Input.action_press("rewind")
	var guard := 0
	while crane.y > 0.0 and guard < 900:
		await _tree.physics_frame
		guard += 1
	await _ticks(10)
	Input.action_release("rewind")
	check(is_zero_approx(crane.y) and w2.stands_at_start("hall_to_pan") and w2.wood, "under Shift W2 is back at UP with its wood")
	check(absf(player.position.y - (w2.position.y - 22.0)) < 6.0 and absf(player.position.x - w2.position.x) < 50.0, "she rode up in it (%s, W2 %s)" % [player.position, w2.position])
	await _free(room)


## The cradle UP is a floor over the crane's shaft (С8 session 5): with the
## hook down at DOWN she walks across the store from the cab to the levers.
func test_level_12_cradle_up_is_a_floor() -> void:
	var room := await _load()
	var player: CharacterBody2D = room.get_node("Player")
	var crane: HoistCrane = room.get_node("Crane")
	check(is_equal_approx(crane.y, crane.rules.travel), "the hook is down at DOWN")
	player.position = Vector2(10.5 * CELL, 15.0 * CELL)
	player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await _ticks(90)
	Input.action_release("move_right")
	check(player.position.x > 16.0 * CELL and absf(player.position.y - 15.0 * CELL) < 2.0, "she crossed the shaft on the cradle (%s)" % player.position)
	await _free(room)


## «U раньше, чем C полон»: heavy V on DOWN, the hook takes it up with too
## little pressure, stops and drops it; with C full it brings V to UP (two
## divisions). K stays in V.
func test_level_12_heavy_v_needs_two_divisions() -> void:
	for full: bool in [false, true]:
		var room := await _load_with_v_heavy_on_down()
		var room_time: RoomTime = room.get_node("RoomTime")
		var crane: HoistCrane = room.get_node("Crane")
		var plant: Plant = room.get_node("Plant")
		var v: RailCart = room.get_node("CartV")
		var stone: HangingStone = room.get_node("StoneK")
		check(v.stands_at_end("boiler") and v.is_heavy() and crane.stands() and is_equal_approx(crane.y, crane.rules.travel), "heavy V stands on DOWN under the hook")
		plant.c = 3 * PlantRules.DIVISION if full else PlantRules.DIVISION * 3 / 2
		room_time.apply_change("crane", crane.get_interaction_change([])[0]["state"])
		await _ticks(40)
		check(v.lift == "crane" and stone.position.distance_to(v.stone_point()) < 1.0, "the hook takes V, K rides in it")
		await _ticks(300)
		if full:
			check(v.stands_at_start("hall_to_pan") and is_zero_approx(crane.y), "C full: V reaches UP")
			check(absf(float(3 * PlantRules.DIVISION - plant.c) - 2.0 * PlantRules.DIVISION) < 0.05 * PlantRules.DIVISION, "the heavy trip took two divisions")
		else:
			check(crane.y > 0.0 and crane.y < crane.rules.travel and crane.cart == "", "C short: the hook stops in the shaft (y %.0f)" % crane.y)
			check(v.stands_at_end("boiler") and v.lift == "" and stone.in_catcher("V"), "V has fallen back onto DOWN with K")
		check(stone.position.distance_to(v.stone_point()) < 1.0, "K lies in V")
		await _free(room)


## Pan P with lock D3: heavy V on the pan and weight on D3 take the pan down
## and the cage up; off D3 both stand; in the replay her recorded step on D3
## takes them down again. A light cart on the pan does nothing.
func test_level_12_pan_and_cage_with_lock_d3() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var pan: PanLift = room.get_node("PanLift")
	var v: RailCart = room.get_node("CartV")
	var w2: RailCart = room.get_node("CartW2")
	var rails: CartRails = room.get_node("Rails")
	var end := rails.track.length("hall_to_pan")
	w2.restore_state(w2.capture_state().merged({"seg": "hall_to_pan", "d": end, "v": 0.0, "lift": ""}, true))
	await _stand_on(room, "PlateD3", 60)
	check(is_zero_approx(pan.pos), "empty W2 on the pan: it is light, the pan stays up")
	_put_player_away(room)
	await _ticks(2)
	w2.restore_state(w2.capture_state().merged({"seg": "hall_to_pan", "d": 100.0}, true))
	await _put_heavy_v_on_pan(room)
	check(v.is_heavy() and pan.cart_on_pan() == v, "heavy V stands on the pan")
	await _ticks(30)
	check(is_zero_approx(pan.pos), "nobody on D3: the lock holds")
	await _stand_on(room, "PlateD3", 200)
	check(pan.cage_up() and v.lift == "P", "on D3: the pan goes down with V, the cage comes up")
	check(absf(v.position.y - (rails.track.point_at("hall_to_pan", end).y + pan.travel_px)) < 1.0, "V went down with the pan")
	check(absf(pan.cage_floor_at(pan.pos).position.y - 15.0 * CELL) < 1.0, "the cage's floor is level with the door's platform")
	_put_player_away(room)
	await _ticks(30)
	check(pan.cage_up(), "off D3 the pan stays down")
	var down_at := pan.pos
	Input.action_press("rewind")
	var guard := 0
	while pan.pos > 0.0 and guard < 900:
		await _tree.physics_frame
		guard += 1
	Input.action_release("rewind")
	check(is_zero_approx(pan.pos) and v.lift == "", "under Shift the pan comes up, V back on its rails")
	await _ticks(400)
	check(is_equal_approx(pan.pos, down_at) and room_time.cursor() == room_time.world.timeline.head(), "the replay takes it down again: the partner stands on D3")
	await _free(room)


## The cage's emergency grate opens at the end of the prologue and shuts
## again under Shift; shut bars never close on her.
func test_level_12_cage_grate_opens_after_the_prologue() -> void:
	var room := await _load()
	var pan: PanLift = room.get_node("PanLift")
	var timeline: Timeline = (room.get_node("RoomTime") as RoomTime).world.timeline
	check(pan.grate_fraction() == 1.0, "after the prologue the grate is open")
	check(int(timeline.frame_at(timeline.first())["P"]["grate"]) == 0, "at the start of the history it is shut")
	var bar: Rect2 = pan.bar_rects_at(0.0)[0]
	var her := Rect2(bar.get_center() - Vector2(22.0, 46.0), Vector2(44.0, 92.0))
	check(pan.blocks_player_at({"pos": 0.0, "grate": 0}, her), "the grate does not shut on her: the world waits")
	check(not pan.blocks_player_at({"pos": 0.0, "grate": pan.rules.grate_ticks}, her), "open, it lets her through")
	var spawn: Vector2 = (room.get_node("SpawnPoint") as Marker2D).position
	var cage := pan.cage_floor_at(0.0)
	check(spawn.x > cage.position.x and spawn.x < cage.end.x and absf(spawn.y - cage.position.y) < 1.0, "she starts in the cage")
	await _free(room)


## Door E on the current: S on the door with the furnace burning opens it, S
## back on the pump shuts it; the exit is locked until the door is open.
func test_level_12_door_e_follows_the_current() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var plant: Plant = room.get_node("Plant")
	var door: ExitDoor = room.get_node("Exit/ExitDoor")
	room_time.apply_change("plant", {"s_door": true})
	await _ticks(150)
	check(plant.door == 0 and not door.is_open(), "S on the door without current: shut")
	room_time.apply_change("plant", {"fire": true, "soak": 0, "pipe": true})
	await _ticks(150)
	check(plant.door_powered() and plant.door_fraction() == 1.0 and door.is_open(), "current to the door: it opens")
	room_time.apply_change("plant", {"s_door": false})
	await _ticks(150)
	check(plant.door == 0 and not door.is_open(), "S back on the pump: the door shuts")
	await _free(room)


## V with K in it at DOWN, W2 rolled away into the store, C at its own.
func _load_with_v_heavy_on_down() -> Node:
	var room := await _load()
	var v: RailCart = room.get_node("CartV")
	var w2: RailCart = room.get_node("CartW2")
	var stone: HangingStone = room.get_node("StoneK")
	var rails: CartRails = room.get_node("Rails")
	w2.restore_state(w2.capture_state().merged({"seg": "hall_to_pan", "d": 100.0, "lift": ""}, true))
	v.restore_state(v.capture_state().merged({"seg": "boiler", "d": rails.track.length("boiler"), "v": 0.0, "braked": false, "lift": ""}, true))
	stone.restore_state({"drop": stone.fall_ticks, "caught": "V"})
	await _ticks(2)
	return room


func _put_heavy_v_on_pan(room: Node) -> void:
	var v: RailCart = room.get_node("CartV")
	var stone: HangingStone = room.get_node("StoneK")
	var rails: CartRails = room.get_node("Rails")
	v.restore_state(v.capture_state().merged({"seg": "hall_to_pan", "d": rails.track.length("hall_to_pan"), "v": 0.0, "braked": false, "lift": ""}, true))
	stone.restore_state({"drop": stone.fall_ticks, "caught": "V"})
	await _ticks(2)


func _stand_on(room: Node, plate_name: String, count: int) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	var plate: WeightPlate = room.get_node(plate_name)
	for i in count:
		player.position = plate.position
		player.velocity = Vector2.ZERO
		await _tree.physics_frame


func _put_player_away(room: Node) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	player.position = (room.get_node("SpawnPoint") as Marker2D).position + Vector2(-6.0 * CELL, 0.0)
	player.velocity = Vector2.ZERO


func _ticks(count: int) -> void:
	for i in count:
		await _tree.physics_frame


func _load() -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	for i in 2:
		await _tree.physics_frame
	return room


func _free(room: Node) -> void:
	Input.action_release("rewind")
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
