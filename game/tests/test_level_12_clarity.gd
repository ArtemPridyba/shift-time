extends RefCounted
## Tests of level 10 «Partner» v3 «Пуск» (`level_12`) after Artem's play, 1.12,
## session 2 of 2 (D279): what drives what and what the shop lacks must read
## without words but four. The links from every lever and plate to its
## machine, the colours of the purposes, the board's words, states, needs and
## blinks, the scatter of her erased old self, the glow of the plate under
## her recorded self, the chosen way of switch H, the cells in the cab and the
## E over every control. Only the look: none of it is recorded.

const LEVEL_PATH := "res://levels/level_12.tscn"
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_clarity_data() -> void:
	var time_data := Content.time()
	check(Content.validate_objects(Content.objects(), time_data).is_empty(), "objects.json is valid with the roles, words and links")
	var data: Dictionary = Content.objects().duplicate(true)
	data["partner_look"]["roles"]["stop"] = "red"
	check(not Content.validate_objects(data, time_data).is_empty(), "a role without a colour is caught")
	data = Content.objects().duplicate(true)
	(data["partner_look"]["board_words"] as Dictionary).erase("door")
	check(not Content.validate_objects(data, time_data).is_empty(), "a missing word of the board is caught")
	data = Content.objects().duplicate(true)
	data["partner_look"]["link_alpha"] = 2.0
	check(not Content.validate_objects(data, time_data).is_empty(), "a link brighter than 1 is caught")
	# Six purposes, six colours, none of them the time colour (D60, D239).
	var seen: Array[Color] = []
	for role: String in Content.PARTNER_ROLES:
		var colour := PartnerLook.colour(role)
		for other in seen:
			check(_far(colour, other), "role %s has a colour of its own" % role)
		check(_far(colour, Content.time_colour()), "role %s is not the time colour" % role)
		seen.append(colour)


## Every lever and plate of the level has its link, starting by the control;
## the links, the board and the cab add nothing to the room's frames.
func test_links_reach_every_control() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var links: PartnerLinks = room.get_node("PartnerLinks")
	check(not links.is_in_group("temporal"), "the links are not recorded")
	check(room_time.world.timeline.current().size() == room_time.temporal_objects().size(), "a frame holds the recorded parts only")
	for id: String in ["crane", "H", "D2", "U", "D1", "S", "D3"]:
		check(id in links.controls(), "control %s has a link to its machine" % id)
	var crane: HoistCrane = room.get_node("Crane")
	var places := {"crane": crane.lever_point, "H": _pos(room, "LeverH"), "U": _pos(room, "LeverU"), "S": _pos(room, "LeverS"),
		"D1": _pos(room, "PlateD1"), "D2": _pos(room, "PlateD2"), "D3": _pos(room, "PlateD3")}
	for entry: Dictionary in links.links:
		var id := str(entry["id"])
		var points: PackedVector2Array = entry["points"]
		check(points.size() >= 2, "the link of %s is a line" % id)
		if points.size() >= 2 and places.has(id):
			check(points[0].distance_to(places[id]) < 2.0 * CELL, "the link of %s starts by it (%s, it at %s)" % [id, points[0], places[id]])
	# U's link runs down beside its rod to the stop by D1; D1's to the valve.
	var stop_u: Node2D = room.get_node("StopU")
	for entry: Dictionary in links.links:
		var points: PackedVector2Array = entry["points"]
		if str(entry["id"]) == "U":
			check(points[points.size() - 1].distance_to(stop_u.position) < 1.5 * CELL, "U's link ends at stop U (%s)" % points[points.size() - 1])
		if str(entry["id"]) == "D1":
			var plant: Plant = room.get_node("Plant")
			var valve := plant.standpipe[1].lerp(plant.standpipe[2], 0.5)
			check(points[points.size() - 1].distance_to(valve) < CELL, "D1's link ends at the standpipe's valve")
	await _free(room)


## A link runs while its control acts: U on, D2 under her, the crane on its
## way; switch S feeds the pump or the door, only with current.
func test_links_run_while_the_control_acts() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var links: PartnerLinks = room.get_node("PartnerLinks")
	var plant: Plant = room.get_node("Plant")
	check(not links.acts("U") and not links.acts("D2") and not links.acts("crane"), "after the prologue U, D2 and the crane are idle")
	check(not plant.has_power() and not links.acts("S"), "without current S feeds nothing")
	await _ticks(1)
	for id: String in ["U", "D2", "crane", "S"]:
		check(not id in links.shown(), "idle %s: its line is not drawn, only its badges (Artem 1.12)" % id)
	room_time.apply_change("U", {"on": true})
	await _ticks(2)
	check(links.acts("U") and "U" in links.shown(), "lever U on: its link runs to the stop")
	await _stand_on(room, "PlateD2", 4)
	check(links.acts("D2"), "she on D2: its link runs to the stop at UP")
	_put_player_away(room)
	var crane: HoistCrane = room.get_node("Crane")
	room_time.apply_change("crane", crane.get_interaction_change([])[0]["state"])
	await _ticks(10)
	check(links.acts("crane"), "the crane on its way: T's link runs")
	await _free(room)


## The levers and plates wear the colour of their purpose (D279, over D65).
func test_controls_wear_their_purpose() -> void:
	var room := await _load()
	var roles := {"LeverU": "stop", "LeverH": "switch", "LeverS": "power", "PlateD1": "pump", "PlateD2": "stop", "PlateD3": "stop"}
	for name: String in roles:
		check(str(room.get_node(name).get("role")) == roles[name], "%s is %s" % [name, roles[name]])
	check((room.get_node("LeverH") as Lever).glow, "switch H's knob glows")
	check((room.get_node("Crane") as HoistCrane).lever_role == "crane", "lever T is the crane's colour")
	# The cab shows tank C's cells, as many as the board.
	var cab: ControlCab = room.get_node("Cab")
	var plant: Plant = room.get_node("Plant")
	await _ticks(1)
	check(cab.shown_cells() == plant.divisions(), "the cab shows C's divisions (%d)" % cab.shown_cells())
	await _free(room)


## The board names its rows and shows what works, what each lacks (the icon
## and the colour of the element to use) and when all is ready.
func test_board_states_and_needs() -> void:
	var room := await _load()
	var plant: Plant = room.get_node("Plant")
	var board: ShopBoard = room.get_node("BoardHall")
	var words: Dictionary = PartnerLook.data()["board_words"]
	check(words.values() == ["PUMP", "CRANE", "LIGHT", "DOOR"], "the board's four words (%s)" % [words.values()])
	# After the prologue the furnace is out: no current.
	check(not board.works("light") and not board.works("pump") and not board.works("door"), "after the prologue pump, light and door are out")
	check(board.needs("pump") == ["power", "power"] and board.needs("door") == ["power", "power"], "pump and door lack current (%s, %s)" % [board.needs("pump"), board.needs("door")])
	check(not board.needs("light").is_empty(), "the light shows what the furnace lacks (%s)" % [board.needs("light")])
	check(board.works("crane") == (plant.divisions() > 0), "the crane works while C has pressure")
	# The furnace burns, S on the pump, the valve shut: the pump lacks plate D1.
	var burning := {"fire": true, "fuel": 9000, "soak": 0, "s_door": false, "pipe": true, "burst": false, "over": 0}
	var state := plant.capture_state()
	state.merge(burning, true)
	plant.restore_state(state)
	check(board.works("light") and board.needs("pump") == ["plate", "pump"], "with current the pump lacks D1 (%s)" % [board.needs("pump")])
	check(board.needs("door") == ["lever", "power"], "with current the door lacks switch S (%s)" % [board.needs("door")])
	state["s_door"] = true
	state["door"] = PlantRules.DOOR_MAX
	plant.restore_state(state)
	check(board.works("door") and board.all_set(), "S on the door and the door open: all is ready")
	check(board.needs("pump") == ["lever", "power"], "with S on the door the pump lacks S")
	state["c"] = 0
	plant.restore_state(state)
	check(not board.works("crane") and board.needs("crane") == ["pump", "pump"], "C empty: the crane lacks the pump")
	await _free(room)


## She touches the past and erases the work of her recorded self: the rows
## that worked in the erased future and not now blink; her old self there
## scatters into sparks.
func test_touch_of_the_past_blinks_and_scatters() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var board: ShopBoard = room.get_node("BoardBoiler")
	var trace: PartnerTrace = room.get_node("PartnerTrace")
	var plant: Plant = room.get_node("Plant")
	var player: CharacterBody2D = room.get_node("Player")
	_put_player_away(room)
	var start := player.position
	# She walks a while in the dead shop, then lights it (at the head).
	for i in 60:
		player.position = start + Vector2(2.0 * float(i), 0.0)
		player.velocity = Vector2.ZERO
		await _tree.physics_frame
	room_time.apply_change("plant", {"fire": true, "fuel": 9000, "soak": 0, "s_door": true})
	for i in 60:
		player.position = start + Vector2(120.0 + 2.0 * float(i), 0.0)
		player.velocity = Vector2.ZERO
		await _tree.physics_frame
	check(board.works("light") and board.blinking().is_empty(), "the light works and nothing blinks (%s)" % [board.blinking()])
	# Back past the moment she lit it, and a pull of S there: a branch.
	Input.action_press("rewind")
	await _ticks(100)
	check(not plant.has_power(), "back before she lit it: dark")
	check(trace.ghost_alpha() > 0.0, "her old self walks there")
	room_time.player_action("S", {"on": not (room.get_node("LeverS") as Lever).on})
	Input.action_release("rewind")
	await _ticks(2)
	check("light" in board.blinking(), "the light she lit later is erased: LIGHT blinks (%s)" % [board.blinking()])
	check(trace.scatter_left() > 0.0, "her old self scatters into sparks")
	await _ticks(240)
	check(board.blinking().is_empty() and is_zero_approx(trace.scatter_left()), "the blink and the sparks end")
	await _free(room)


## The plate under her recorded self glows all the while it stays down in the
## past (the boot print), not while she herself stands on it.
func test_plate_glows_under_her_recorded_self() -> void:
	var room := await _load()
	var marks: PartnerMarks = room.get_node("PartnerMarks")
	await _stand_on(room, "PlateD2", 90)
	_put_player_away(room)
	await _ticks(30)
	Input.action_press("rewind")
	var down := 0
	var shown := 0
	for i in 150:
		await _tree.physics_frame
		if (room.get_node("PlateD2") as WeightPlate).pressed:
			down += 1
			if "D2" in marks.printed():
				shown += 1
	Input.action_release("rewind")
	check(down > 30 and shown == down, "every tick D2 is down in the past it glows (%d of %d)" % [shown, down])
	await _free(room)


## Finding 5 of the card: under Shift, while her recorded self stands on D3,
## she jumps onto V on the pan. That is no touch of the past: no branch, the
## plate keeps its glow and the silhouette stays on it, and the replay takes
## the pan down with her.
func test_jump_onto_the_pan_is_no_touch() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var pan: PanLift = room.get_node("PanLift")
	var v: RailCart = room.get_node("CartV")
	var marks: PartnerMarks = room.get_node("PartnerMarks")
	var trace: PartnerTrace = room.get_node("PartnerTrace")
	var player: CharacterBody2D = room.get_node("Player")
	var d3: WeightPlate = room.get_node("PlateD3")
	var rails: CartRails = room.get_node("Rails")
	v.restore_state(v.capture_state().merged({"seg": "hall_to_pan", "d": rails.track.length("hall_to_pan"), "v": 0.0, "braked": false, "lift": ""}, true))
	(room.get_node("StoneK") as HangingStone).restore_state({"drop": (room.get_node("StoneK") as HangingStone).fall_ticks, "caught": "V"})
	await _ticks(2)
	await _stand_on(room, "PlateD3", 200)
	check(pan.cage_up(), "on D3 the pan went down")
	_put_player_away(room)
	await _ticks(30)
	var acts: Array[int] = []
	room_time.acted.connect(func(tick: int) -> void: acts.append(tick))
	Input.action_press("rewind")
	var guard := 0
	while pan.pos > pan.travel_px * 0.5 and guard < 900:
		await _tree.physics_frame
		guard += 1
	check(d3.pressed and not d3.stands_on(player.call("body_rect")), "halfway up, her recorded self stands on D3")
	# She jumps onto V on the pan while the world runs back.
	player.position = v.position + Vector2(0.0, -90.0)
	player.velocity = Vector2.ZERO
	await _ticks(30)
	var on_v := absf(player.position.x - v.position.x) < CELL
	check(on_v, "she stands on V on the pan")
	check(acts.is_empty(), "the jump onto the cart is no touch of the past (%s)" % [acts])
	check("D3" in marks.printed(), "D3 glows: her recorded self is still on it")
	check(trace.ghost_alpha() > 0.0 and trace.feet.distance_to(d3.position) < CELL, "her silhouette stays on D3 (%s)" % trace.feet)
	Input.action_release("rewind")
	var start := pan.pos
	var glowed := 0
	for i in 60:
		await _tree.physics_frame
		if "D3" in marks.printed():
			glowed += 1
	check(acts.is_empty() and pan.pos > start, "the replay takes the pan down with her, no branch (%s → %s)" % [start, pan.pos])
	check(glowed > 30, "D3 keeps glowing in the replay (%d of 60)" % glowed)
	await _free(room)


## Switch H: the way it sends a cart from the cradle glows.
func test_chosen_way_glows() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var rails: CartRails = room.get_node("Rails")
	check(rails.chosen_way() == "hall_to_pan", "H off: the way to the pan")
	check(rails.get_node_or_null("SwitchGlow") != null, "the rails have the glow of the switch")
	room_time.apply_change("H", {"on": true})
	await _ticks(1)
	check(rails.chosen_way() == "hall_dead_end", "H on: the dead end")
	await _free(room)


## The E comes up over every control she walks to (levers, T, the brake of
## V), and the floor's window is bigger (D279).
func test_key_over_every_control() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var player: CharacterBody2D = room.get_node("Player")
	var hints: KeyHints = room_time.get_node_or_null("KeyHints")
	check(hints != null, "the room has its key hints")
	var crane: HoistCrane = room.get_node("Crane")
	var cart_v: Node2D = room.get_node("CartV")
	for at: Vector2 in [_pos(room, "LeverU"), _pos(room, "LeverS"), _pos(room, "LeverH"), crane.lever_point, cart_v.position]:
		player.position = at + Vector2(10.0, 0.0)
		player.velocity = Vector2.ZERO
		var seen := false
		for i in 30:
			player.position = at + Vector2(10.0, 0.0)
			player.velocity = Vector2.ZERO
			await _tree.process_frame
			seen = seen or (hints != null and hints.shown_action == "interact")
		check(seen, "E comes up by the control at %s" % at)
	check(PartnerLook.number("window_width_px", 0.0) >= 600.0, "the window of the other floor is bigger")
	await _free(room)


func _far(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.25


func _pos(room: Node, name: String) -> Vector2:
	return (room.get_node(name) as Node2D).position


func _stand_on(room: Node, plate_name: String, ticks: int) -> void:
	var plate: WeightPlate = room.get_node(plate_name)
	var player: CharacterBody2D = room.get_node("Player")
	for i in ticks:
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
