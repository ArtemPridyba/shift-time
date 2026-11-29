extends RefCounted
## Tests of level 10 «Partner» (card docs/levels/05_new.md, D230): the new
## crane, one recorded object (`PartnerCrane`, rules in `PartnerPlan`). The
## room and its kit, the heights and gaps the solution stands on, the rules
## of the crane (the strike, the jam, the gate, K and S on the beam), the
## windows of the card, the breath on K, the world waiting under S, and the
## level's data. The solution and the nine wrong tries are played by
## test_solutions.gd (`tests/solutions/level_10*.json`).

const LEVEL_PATH := "res://levels/level_10.tscn"
const SOLUTION := "res://tests/solutions/level_10.json"
const CELL := 64.0
const TICKS := 60
## The card's windows, in seconds of recording.
const P_WINDOW_SECONDS := 3.0
const STEP_OFF_SECONDS := 3.0
const BREATH_SPARE_SECONDS := 2.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_10_is_two_screens_in_the_night_shop_after_09() -> void:
	var room := await _load(LEVEL_PATH)
	check(_room_size(room) == Vector2i(30, 34) * int(CELL), "level 10 is 30x34 cells, it is %s px" % _room_size(room))
	check(room.get_node_or_null("WorldBack") != null and room.get_node_or_null("WorldLight") != null and room.get_node_or_null("WorldGround") != null,
		"the room wears the Night shop kit")
	check(not (room.get_node("Blocks") as TileMapLayer).visible, "the blockout tiles stay the collision and are hidden")
	var levels := Content.levels()
	var last: Dictionary = levels[levels.size() - 1]
	check(str(last.get("id")) == "level_10" and str(last.get("title")) == "10 Partner", "level 10 «10 Partner» is the last entry of levels.json")
	check(str(levels[levels.size() - 2].get("id")) == "level_08", "level 10 comes right after 08 (09 «Dive» is second since D232)")
	var crane: PartnerCrane = room.get_node("Crane")
	check((room.get_node("LeverH") as Lever).power_key == "hook" and (room.get_node("LeverT") as Lever).power_key == "powered",
		"lever H drives the hook, lever T the trolley")
	check(Array((room.get_node("PlateP") as TimePlate).target_ids) == ["crane"], "plate P holds the gate Z of the crane")
	check(not crane.is_open(), "the exit door is shut while K is on its console")
	await _free(room)


## The heights and gaps of the card (the jump is about 99 px up, 2.3 cells
## across, D112).
func test_level_10_heights_and_gaps_hold_the_solution() -> void:
	var room := await _load(LEVEL_PATH)
	var plan := (room.get_node("Crane") as PartnerCrane).plan
	var player: Dictionary = Content.player()
	var up := pow(float(player["jump_velocity"]), 2.0) / (2.0 * float(player["gravity"]))
	var across := 2.3 * CELL
	var width := 44.0
	var floor_y := 29.0 * CELL
	var sill_y := 7.0 * CELL
	var wall_x := 29.0 * CELL
	var down := plan.beam_rect(plan.x_start, plan.hy_down)
	check(floor_y - down.end.y > up + 24.0, "the beam with the hook down is out of reach from the shop floor (%.0f px)" % (floor_y - down.end.y))
	var k := plan.k_rect(plan.initial())
	var at_gate := plan.beam_rect(plan.x_gate, plan.hy_up)
	var at_start := plan.beam_rect(plan.x_start, plan.hy_up)
	var at_door := plan.beam_rect(plan.x_end, plan.hy_up)
	check(k.position.x - at_gate.end.x <= CELL / 2.0 and k.position.y < at_gate.position.y, "from K on its console she steps down onto the beam by the gate")
	check(at_gate.position.y - k.position.y > up, "from the beam by the gate she cannot jump back up onto K")
	check(k.position.x - at_start.end.x > across, "the beam at the start is too far from K")
	check(at_door.position.y - sill_y > up + 16.0, "from the beam by the door the sill is out of reach (%.0f px)" % (at_door.position.y - sill_y))
	var s_top := at_door.position.y - plan.s_size.y
	check(at_door.position.y - s_top < up - 8.0 and s_top - sill_y < up - 8.0 and s_top > sill_y, "S on the beam is the step: beam → S → sill")
	check(wall_x - k.end.x > across * 2.0, "from K on its console the door is far out of reach")
	check(wall_x - at_door.end.x < width, "the gap between the beam by the door and the wall is narrower than the heroine")
	await _free(room)


## The strike, the jam and the gate (card, «Как работает кран»).
func test_level_10_trolley_strikes_the_gate_or_jams_in_the_slot() -> void:
	var plan := await _plan()
	# H, then T: the trolley rides into the shut gate and strikes once.
	var s := plan.initial()
	s["hook"] = true
	s = _run(plan, s, 90)
	check(int(s["hy"]) + int(plan.beam_size.y) <= plan.slot_top, "after 1.5 s the beam is out of the slot")
	s["powered"] = true
	s = _run(plan, s, 60)
	check(int(s["tx"]) == plan.x_gate and int(s["struck"]) >= 0 and not bool(s["jam"]), "the trolley strikes the shut gate and waits at it")
	s = _run(plan, s, 60)
	check(int(s["hy"]) == plan.hy_up, "the hook goes on up to the top though the trolley left the start")
	# T first: the chain hits the edge of the slot: strike, jammed for good.
	var t := plan.initial()
	t["powered"] = true
	t = _run(plan, t, 2)
	check(bool(t["jam"]) and int(t["struck"]) >= 0 and int(t["tx"]) == plan.x_start, "T before H jams the trolley in the slot and starts the collapse")
	t["hook"] = true
	t = _run(plan, t, 200)
	check(int(t["hy"]) == plan.hy_up and int(t["tx"]) == plan.x_start, "H after the strike lifts the beam at the start; the trolley stays jammed")
	# The gate open before the strike: the trolley rides softly to the
	# spring stop, no strike, K stays on its console.
	var g := plan.initial()
	g["hook"] = true
	g["target"] = 0
	g = _run(plan, g, 120)
	g["powered"] = true
	g = _run(plan, g, 400)
	check(int(g["tx"]) == plan.x_end and int(g["struck"]) == -1, "the spring stop by the door gives no strike")
	check(int(g["ky"]) == int(plan.k_at_console.y) and not plan.door_open(g), "with no strike K hangs and the door stays shut")


## Plate P in the past opens the gate: the window of the card, and both its
## ends (K on the beam before it, S down the drain after it).
func test_level_10_step_on_p_window_is_three_seconds_and_follows_the_gauge() -> void:
	var plan := await _plan()
	var first := -1
	var last := -1
	var landed_k := false
	var lost_s := false
	for at in range(0, 12 * TICKS, 6):
		var end := _open_gate_at(plan, at)
		if bool(end["son"]) and not bool(end["kon"]):
			if first < 0:
				first = at
			last = at
		elif first < 0 and bool(end["kon"]):
			landed_k = true
		elif first >= 0 and bool(end["lost"]):
			lost_s = true
	check(first >= 0, "a step on P after the strike carries the beam to the door under S")
	check(float(last - first) / TICKS >= P_WINDOW_SECONDS, "the window for P is %.2f s, at least %.1f" % [float(last - first) / TICKS, P_WINDOW_SECONDS])
	check(landed_k, "P while K is still above the beam: K lies on the beam")
	check(lost_s, "P too late: S is already down the drain")
	# The needle passes the mark inside the window: from then on P is safe.
	var mark := -1
	var s := _struck_state(plan)
	for tick in 12 * TICKS:
		if plan.k_share(s) >= plan.mark_share():
			mark = tick
			break
		s = plan.step(s)
	check(mark >= first, "the needle passes the mark (tick %d) after the window opens (%d)" % [mark, first])
	check(float(last - mark) / TICKS >= P_WINDOW_SECONDS, "from the needle on the mark the window lasts %.2f s, at least %.1f" % [float(last - mark) / TICKS, P_WINDOW_SECONDS])
	var k_early := _open_gate_at(plan, 30)
	check(bool(k_early["kon"]) and not plan.door_open(k_early), "K on the beam: the door is only ajar")
	check(int(k_early["since"]) < 0, "K on the beam: S stays on its ledge")


## The step off K onto the beam by the gate in the replay: from the strike
## until K's top passes the beam's top at least 3 s.
func test_level_10_step_off_k_lasts_three_seconds() -> void:
	var plan := await _plan()
	var s := _struck_state(plan)
	var ticks := 0
	while int(s["ky"]) < plan.hy_up and ticks < 20 * TICKS:
		s = plan.step(s)
		ticks += 1
	check(float(ticks) / TICKS >= STEP_OFF_SECONDS, "K is above the beam by the gate for %.2f s, at least %.1f" % [float(ticks) / TICKS, STEP_OFF_SECONDS])


## The solution: the breath on K under water keeps at least 2 s spare, and
## S comes down beside her on the beam, never onto her.
func test_level_10_solution_keeps_breath_to_spare() -> void:
	var data: Dictionary = Content.load_json(SOLUTION)
	var room := await _load(LEVEL_PATH)
	var player: Player = room.get_node("Player")
	var least := 1.0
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
			least = minf(least, player.breath_fraction())
			if bool(room.get("is_completed")):
				break
	var spare := least * float(Content.player()["breath_seconds"])
	check(bool(room.get("is_completed")), "the solution reaches the exit")
	check(spare >= BREATH_SPARE_SECONDS, "the dive keeps %.2f s of breath, at least %.1f" % [spare, BREATH_SPARE_SECONDS])
	await _free(room)


## Nothing crushes her: S coming down onto her head makes the world wait.
func test_level_10_s_never_crushes_her_on_the_beam() -> void:
	var room := await _load(LEVEL_PATH)
	var crane: PartnerCrane = room.get_node("Crane")
	var plan := crane.plan
	var s := plan.initial()
	s["tx"] = plan.x_end
	s["hy"] = plan.hy_up
	s["sy"] = plan.hy_up - int(plan.s_size.y) - 20
	var under := Rect2(Vector2(plan.s_at_ledge.x + 10.0, float(plan.hy_up) - 92.0), Vector2(44.0, 92.0))
	var beside := Rect2(Vector2(plan.s_at_ledge.x - 80.0, float(plan.hy_up) - 92.0), Vector2(44.0, 92.0))
	check(crane.blocks_player_at(s, under), "S would come down onto her: the world waits")
	check(not crane.blocks_player_at(s, beside), "beside S she is free")
	await _free(room)


func test_level_10_partner_data_is_checked() -> void:
	var entry := Content.level_for_scene(LEVEL_PATH)
	check(PartnerPlan.validate(entry.get("partner"), "level_10").is_empty(), "the partner data of level 10 is fine")
	var broken: Dictionary = (entry["partner"] as Dictionary).duplicate()
	broken["k_fall_seconds"] = 0
	broken["door_open_share"] = 2
	check(PartnerPlan.validate(broken, "x").size() == 2, "a broken fall time and door share must be reported")
	check(not PartnerPlan.validate([], "x").is_empty(), "partner must be an object")
	check(not WorldData.validate_layout({"lamps": [{"x": 2, "drop": 1, "ceiling": -1}]}, "x").is_empty(),
		"a lamp's own ceiling below 0 must be reported")
	check(is_equal_approx(WorldData.lamp_at({"x": 2, "drop": 3, "ceiling": 17}, 2.0).y, 20.0 * WorldData.CELL),
		"a lamp with its own ceiling hangs from that row")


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
	var s := _struck_state(plan)
	s = _run(plan, s, at)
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
