extends RefCounted
## Level 10 «Partner» v3 in `level_12` (task С8 session 5, card
## docs/levels/05_new.md): the wrong attempts of the card's table, recorded in
## `tests/solutions/level_12_*.json` by `tools/solve_level_12.gd`. The solution
## suite checks that none of them reaches the exit; here every one is played
## again and its end is checked for the reason the card gives, so a wrong file
## cannot fail for a reason of its own. Together they are «без находки N не
## выйти»:
##
## - finding 1 (K into V in the prologue): `no_shift`, `v_late`, `relight_now`,
##   `sprinkler_only`;
## - finding 2 (up on the past in W2): `door_now` — down below there is no way up;
## - finding 3 (clear the way, keep the water): `no_torch`, `u_early`,
##   `empty_on_pan`, `flood`;
## - finding 4 (a weight in the past on D3): `d3_alone`, `fall`;
## - finding 5 (down on the pan, S last): `s_first`, `s_before_full`.

const Solutions := preload("res://tests/test_solutions.gd")
const CELL := 64.0
const SETTLE_TICKS := 2
## The hall's floor (row 15) and the boiler room's ceiling (row 17), px.
const HALL_FLOOR_Y := 15.0 * CELL
const BOILER_TOP_Y := 17.0 * CELL

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_12_wrong_attempts_fail_for_their_reason() -> void:
	var expected := ["no_shift", "relight_now", "door_now", "v_late", "sprinkler_only", "flood", "no_torch", "u_early", "empty_on_pan", "d3_alone", "fall", "s_first", "s_before_full"]
	for path in Solutions.solution_files():
		var file := path.get_file()
		if file.begins_with("level_12_") and str(Content.load_json(path).get("expect", "")) == Solutions.EXPECT_NO_EXIT:
			check(file.trim_prefix("level_12_").trim_suffix(".json") in expected, "%s: the solution suite leaves it to this one, add its check here" % path)
	for name: String in expected:
		var path := "%s/level_12_%s.json" % [Solutions.SOLUTIONS_DIR, name]
		var data: Variant = Content.load_json(path)
		check(data is Dictionary and Solutions.solution_problems(data).is_empty() and str(data["expect"]) == Solutions.EXPECT_NO_EXIT, "%s: a wrong attempt that must not reach the exit" % path)
		if not data is Dictionary or not Solutions.solution_problems(data).is_empty():
			continue
		var seen := {}
		var room := await _play(data, seen)
		check(not bool(room.get("is_completed")), "%s: reached the exit" % name)
		call("_check_" + name, room, seen)
		await _free(room)


func _check_no_shift(room: Node, _seen: Dictionary) -> void:
	var stone: HangingStone = room.get_node("StoneK")
	var plant: Plant = room.get_node("Plant")
	check(stone.on_joint() and not plant.pipe and not plant.fire, "no_shift: K lies on the broken standpipe, the shop is dead")
	check(_her(room).position.y > BOILER_TOP_Y, "no_shift: she is still down below")


func _check_relight_now(room: Node, seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	check(bool(seen.get("fire", false)), "relight_now: the torch lights the furnace")
	check(not plant.fire and not plant.pipe, "relight_now: the jet from the broken standpipe puts it out again")


func _check_door_now(room: Node, _seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	check(plant.s_door and plant.door_fraction() == 0.0, "door_now: S on the door without current: the door stays shut")
	check(_her(room).position.y > BOILER_TOP_Y, "door_now: there is no way up from below without the machines")


func _check_v_late(room: Node, _seen: Dictionary) -> void:
	var stone: HangingStone = room.get_node("StoneK")
	var v: RailCart = room.get_node("CartV")
	check(stone.on_joint() and not (room.get_node("Plant") as Plant).pipe, "v_late: K has broken the standpipe")
	check(not v.is_heavy(), "v_late: V stays empty and light")


func _check_sprinkler_only(room: Node, _seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	var stone: HangingStone = room.get_node("StoneK")
	check(plant.y_z, "sprinkler_only: Y stands on Z")
	check(stone.on_joint() and not plant.pipe and not plant.fire, "sprinkler_only: no weight on D1, no water for Z: R burns, K breaks the standpipe as before")
	check(not (room.get_node("CartV") as RailCart).is_heavy(), "sprinkler_only: V stays empty")


func _check_flood(room: Node, _seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	var flood: Water = room.get_node("WaterFlood")
	var sump: Water = room.get_node("WaterA")
	check(sump.level == Water.LEVEL_MAX and flood.level >= plant.rules.drown_level, "flood: the sump overflows and floods the boiler room")
	check(not plant.fire, "flood: the water puts the furnace out")


func _check_no_torch(room: Node, _seen: Dictionary) -> void:
	var barrier: WoodZone = room.get_node("BarrierB")
	var v: RailCart = room.get_node("CartV")
	var pan: PanLift = room.get_node("PanLift")
	check(not (room.get_node("Torch") as Torch).held, "no_torch: she went up without the torch")
	check(barrier.burn.phase == WoodBurn.Phase.WHOLE, "no_torch: B stays whole")
	check(v.segment == "hall_to_pan" and v.is_heavy() and pan.cart_on_pan() == null, "no_torch: heavy V stands before B, the pan is empty")


func _check_u_early(room: Node, seen: Dictionary) -> void:
	var v: RailCart = room.get_node("CartV")
	var crane: HoistCrane = room.get_node("Crane")
	check(bool(seen.get("crane_v", false)), "u_early: the hook takes heavy V")
	check(crane.y > 0.0 and crane.y < crane.rules.travel and crane.cart == "", "u_early: the hook stands in the shaft without V (y %.0f)" % crane.y)
	check(v.stands_at_end("boiler") and v.is_heavy(), "u_early: V has fallen back onto DOWN with K")


func _check_empty_on_pan(room: Node, _seen: Dictionary) -> void:
	var pan: PanLift = room.get_node("PanLift")
	var w2: RailCart = room.get_node("CartW2")
	check(pan.cart_on_pan() == w2 and not w2.is_heavy(), "empty_on_pan: the empty W2 took the pan")
	check(is_zero_approx(pan.pos) and _her(room).position.y <= HALL_FLOOR_Y, "empty_on_pan: on D3 the light cart does not take the pan down")


func _check_d3_alone(room: Node, _seen: Dictionary) -> void:
	var pan: PanLift = room.get_node("PanLift")
	var her := _her(room)
	check(pan.cage_up(), "d3_alone: on D3 the cage comes up")
	check(her.position.y <= HALL_FLOOR_Y and her.position.x < (room.get_node("PlateD3") as WeightPlate).position.x + CELL, "d3_alone: empty: she is on D3 in the store")


func _check_fall(_room: Node, seen: Dictionary) -> void:
	check(int(seen.get("resets", 0)) >= 1, "fall: the fall down the open shaft of the pan kills her, the room starts again")


func _check_s_first(room: Node, seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	var pan: PanLift = room.get_node("PanLift")
	check(bool(seen.get("s_door", false)), "s_first: she threw S on the door first")
	check(not plant.s_door and plant.door_fraction() == 0.0, "s_first: T earlier in the world erased S: the door is shut")
	check(pan.cage_up() and absf(_her(room).position.y - HALL_FLOOR_Y) < 16.0 and _her(room).position.x > 45.0 * CELL, "s_first: she rides the cage up to the shut door")


func _check_s_before_full(room: Node, seen: Dictionary) -> void:
	var plant: Plant = room.get_node("Plant")
	var v: RailCart = room.get_node("CartV")
	check(plant.s_door, "s_before_full: S stays on the door")
	check(plant.c < PlantRules.DIVISION, "s_before_full: the pump stopped, C has run dry (%.2f)" % (float(plant.c) / PlantRules.DIVISION))
	check(not bool(seen.get("crane_v", false)) and v.segment == "boiler", "s_before_full: the hook never takes V up")


## Plays a solution file and leaves the room for the checks; `seen` collects
## what happened on the way.
func _play(data: Dictionary, seen: Dictionary) -> Node:
	var actions := Solutions._all_actions(data)
	for action: Variant in actions:
		Input.action_release(action)
	_reset_time()
	var room: Node = (load(Solutions._level_scene(str(data["level"]))) as PackedScene).instantiate()
	_tree.root.add_child(room)
	for i in SETTLE_TICKS:
		await _tree.physics_frame
	var plant: Plant = room.get_node("Plant")
	var crane: HoistCrane = room.get_node("Crane")
	(room.get_node("RoomTime") as RoomTime).was_reset.connect(func() -> void: seen["resets"] = int(seen.get("resets", 0)) + 1)
	for segment: Variant in data["segments"]:
		for action: Variant in actions:
			if action in (segment["actions"] as Array):
				Input.action_press(action)
			else:
				Input.action_release(action)
		for i in int(segment["ticks"]):
			await _tree.physics_frame
			if plant.fire:
				seen["fire"] = true
			if plant.s_door:
				seen["s_door"] = true
			if crane.cart == "V":
				seen["crane_v"] = true
	for action: Variant in actions:
		Input.action_release(action)
	return room


func _her(room: Node) -> CharacterBody2D:
	return room.get_node("Player")


func _free(room: Node) -> void:
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
