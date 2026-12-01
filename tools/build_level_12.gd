extends SceneTree
## Builds level 10 «Partner» v3 «Пуск» `levels/level_12.tscn` (card
## docs/levels/05_new.md, D244). v3 has replaced v2 (D258: the files of v2
## are gone); the scene keeps the name `level_12` and stays out of the level
## list (`"listed": false`) until it is played through by hand.
##
## Two floors of one time, 52x34 cells: up top the crane's hall (rows 2-14),
## down below the boiler room (rows 17-30); between them only the shafts of
## the crane, the pan and the cage. The layout is data shared with the scheme,
## tools/level_12_layout.json.
##
## Session 1 of task С8 builds the walls and floors, the start in cage L, the
## exit on the platform and grey labelled markers where the parts will stand.
## Session 2 puts in the current and the water (`_add_current_and_water`):
## sump A and the flood over the floor, plate D1, rope R and stone K, switch
## S, the plant (furnace F, pump M, standpipe, tank C) and the torch by the
## cage. Session 3 puts in the recorded carts (`_add_carts`): the rails, carts
## V, G and W2, stop U with its rod and lever, switch H, plate D2, barrier B.
## Session 4 the crane, the pan and cage, the door. Session 6 how the partner
## shows (`_add_partner_look`) and the dawn at the exit. After Artem's play
## (1.12, D277, D278): the cab with T, H and D2 hangs by the cradle UP, fork Y
## and fire pipe Z are gone, the riser bursts when tank C is overfilled.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_12.gd

const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_12.tscn"
const LEVEL_ID := "level_12"
## The layout, next to this script (outside the Godot project).
const LAYOUT_FILE := "../tools/level_12_layout.json"

## Parts that are built (session 2: the current and the water), no markers.
const BUILT := {
	"hall": ["C", "cab", "G", "D2", "H", "U", "B", "T", "D3", "P", "pulley", "E", "board"],
	"boiler": ["A", "M", "F", "joint", "D1", "R", "K", "torch", "S", "W2", "stop_U", "V", "L", "board"],
}
## How high the torch's stand holds it over the floor (as in level 03).
const TORCH_STAND_PX := 28.0

## Marker look: a grey box with its letter, never solid.
const MARKER_FILL := Color(0.55, 0.57, 0.6, 0.35)
const MARKER_EDGE := Color(0.8, 0.82, 0.86, 0.8)
const LINE_COLOURS := {
	"rails": Color(0.75, 0.7, 0.6, 0.8),
	"standpipe": Color(0.35, 0.55, 0.75, 0.8),
	"pipe_to_c": Color(0.35, 0.55, 0.75, 0.8),
	"cable": Color(0.85, 0.7, 0.2, 0.8),
	"rod_u": Color(0.6, 0.6, 0.6, 0.8),
}


func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join(LAYOUT_FILE)))
	var cell := int(layout["cell"])
	var map: Array = layout["map"]
	var root := Node2D.new()
	root.name = "Level12"
	root.set_script(load("res://levels/level_room.gd"))

	var blocks := TileMapLayer.new()
	blocks.name = "Blocks"
	blocks.tile_set = load(TILESET_RES)
	_own(root, blocks)
	var spawn := Marker2D.new()
	spawn.name = "SpawnPoint"
	_own(root, spawn)
	var exit_cells := Rect2i()
	for y in map.size():
		var row: String = map[y]
		assert(row.length() == 52, "row %d is %d cells" % [y, row.length()])
		for x in row.length():
			var at := Vector2i(x, y)
			match row[x]:
				"#":
					blocks.set_cell(at, 0, Vector2i.ZERO)
				"S":
					spawn.position = Vector2((x + 0.5) * cell, (y + 1) * cell)
				"E":
					exit_cells = Rect2i(at, Vector2i.ONE) if exit_cells.size == Vector2i.ZERO else exit_cells.expand(at + Vector2i.ONE)
	# The Night shop world: the blockout tiles stay the collision and are
	# hidden; the look is data, `world` of the entry in levels.json.
	blocks.visible = false
	var back := WorldBack.new()
	back.name = "WorldBack"
	back.level_id = LEVEL_ID
	_own(root, back)
	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)
	var light := WorldLight.new()
	light.name = "WorldLight"
	light.level_id = LEVEL_ID
	_own(root, light)

	# Where the parts will stand: lines (rails, pipes, cable, rod) under the
	# boxes, every box with its letter.
	var parts_data: Dictionary = layout["parts"]
	var markers := Node2D.new()
	markers.name = "Markers"
	_own(root, markers)
	for floor_name: String in ["hall", "boiler"]:
		var floor_parts: Dictionary = parts_data[floor_name]
		for key: String in floor_parts:
			if key.begins_with("_") or key in BUILT[floor_name]:
				continue
			var part: Dictionary = floor_parts[key]
			_marker(root, markers, "%s_%s" % [floor_name.capitalize(), key], key, part["rect"], cell)

	_add_current_and_water(root, parts_data, cell)
	_add_links(root, parts_data, cell)
	_add_partner_look(root, parts_data, cell, spawn.position)

	# The way out: the door in the back wall of the platform over the cage's
	# shaft, open while current goes to it (`Plant.door_fraction`).
	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = Vector2(exit_cells.size * cell)
	exit.position = (Vector2(exit_cells.position) + Vector2(exit_cells.size) / 2.0) * cell
	_own(root, exit)
	var door := ExitDoor.new()
	door.name = "ExitDoor"
	door.position = Vector2(0.0, exit.size.y / 2.0)
	door.follow_path = NodePath("../../Plant")
	exit.add_child(door)
	door.owner = root
	# The end: the shop comes alive and dawn comes in at the door.
	var dawn := Dawn.new()
	dawn.name = "Dawn"
	dawn.glow_at = exit.position
	_own(root, dawn)

	var player: Node2D = (load("res://objects/player.tscn") as PackedScene).instantiate()
	_own(root, player)
	var room_time := RoomTime.new()
	room_time.name = "RoomTime"
	room_time.player_path = NodePath("../Player")
	_own(root, room_time)
	var packed := PackedScene.new()
	assert(packed.pack(root) == OK)
	assert(ResourceSaver.save(packed, SCENE_PATH) == OK)
	root.free()
	print("wrote ", SCENE_PATH)
	quit()


## Session 2: the current and the water, in the order the room ticks them:
## the tanks before the plant (it pours into them), the plant before the
## rains of Z (it powers them), the rope before the stone (it reads it).
func _add_current_and_water(root: Node, parts: Dictionary, cell: int) -> void:
	var hall: Dictionary = parts["hall"]
	var boiler: Dictionary = parts["boiler"]
	# Neither lifts her: she drowns in them (`lifts_player` in levels.json).
	_water(root, "A", parts["sump"]["rect"], cell, 8000)
	_water(root, "flood", parts["flood"]["rect"], cell, 0)
	# The cab before the controls in it: they are drawn over it.
	var cab := ControlCab.new()
	cab.name = "Cab"
	cab.box = _rect(hall["cab"]["rect"], cell)
	cab.hangers_to = float(parts["cab"]["hangers_to"]) * cell
	_own(root, cab)
	_add_carts(root, parts, cell)

	var plate := WeightPlate.new()
	plate.name = "PlateD1"
	plate.object_id = "D1"
	var d1: Array = boiler["D1"]["rect"]
	plate.position = Vector2((float(d1[0]) + float(d1[2]) / 2.0) * cell, (float(d1[1]) + float(d1[3])) * cell)
	plate.width = float(d1[2]) * cell
	plate.role = "pump"
	_own(root, plate)

	var rope_data: Dictionary = parts["rope_r"]
	var rope := FireRope.new()
	rope.name = "RopeR"
	rope.object_id = "R"
	rope.points = _points(rope_data["points"], cell)
	rope.post_bottom_y = float(rope_data["post_bottom"]) * cell
	rope.ember_from = _point(rope_data["ember_from"], cell)
	_own(root, rope)
	var stone := HangingStone.new()
	stone.name = "StoneK"
	stone.object_id = "K"
	stone.rope_id = "R"
	var k: Array = boiler["K"]["rect"]
	stone.size = Vector2(float(k[2]), float(k[3])) * cell * Vector2(0.9, 0.9)
	stone.position = Vector2(float(k[0]) + float(k[2]) / 2.0, float(k[1]) + float(k[3]) / 2.0) * cell
	var joint: Array = boiler["joint"]["rect"]
	stone.land_y = float(joint[1]) * cell - stone.size.y / 2.0
	_own(root, stone)

	var levers: Dictionary = parts["levers"]
	var lever_s: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	lever_s.name = "LeverS"
	lever_s.object_id = "S"
	lever_s.target_id = "plant"
	lever_s.power_key = "s_door"
	lever_s.on = false
	lever_s.role = "power"
	lever_s.position = _point(levers["S"], cell)
	_own(root, lever_s)

	var plant := Plant.new()
	plant.name = "Plant"
	plant.object_id = "plant"
	plant.plate_id = "D1"
	plant.stone_id = "K"
	plant.sump_id = "A"
	plant.flood_id = "flood"
	plant.furnace_rect = _rect(boiler["F"]["rect"], cell)
	plant.pump_rect = _rect(boiler["M"]["rect"], cell)
	plant.tank_rect = _rect(hall["C"]["rect"], cell)
	plant.joint_rect = _rect(joint, cell)
	plant.standpipe = _points(parts["standpipe"], cell)
	plant.pipe_to_c = _points(parts["pipe_to_c"], cell)
	plant.cable = _points(parts["cable"], cell)
	plant.gauge_at = _point(parts["pressure"]["gauge"], cell)
	plant.burst_at = _point(parts["pressure"]["burst"], cell)
	_own(root, plant)

	_add_crane_and_pan(root, parts, cell)

	var torch := Torch.new()
	torch.name = "Torch"
	torch.object_id = "torch"
	torch.mounted = true
	torch.lit = true
	var stand: Array = boiler["torch"]["rect"]
	torch.position = Vector2((float(stand[0]) + float(stand[2]) / 2.0) * cell, (float(stand[1]) + float(stand[3])) * cell - TORCH_STAND_PX)
	torch.floor_offset_px = TORCH_STAND_PX
	_own(root, torch)


## Session 3: the recorded carts, before plate D1 and stone K (they read the
## carts) and after the levers, plates and barrier the carts read.
func _add_carts(root: Node, parts: Dictionary, cell: int) -> void:
	var hall: Dictionary = parts["hall"]
	var boiler: Dictionary = parts["boiler"]
	var carts: Dictionary = parts["carts"]
	for key: String in ["U", "H"]:
		var lever: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
		lever.name = "Lever" + key
		lever.object_id = key
		lever.on = false
		lever.position = _point(carts[key], cell)
		# Off sends the cart right to the pan, on left into the dead end.
		lever.handle_flip = key == "H"
		# D279: the colour of its purpose; switch H's knob glows.
		lever.role = "switch" if key == "H" else "stop"
		lever.glow = key == "H"
		_own(root, lever)
	var d2 := WeightPlate.new()
	d2.name = "PlateD2"
	d2.object_id = "D2"
	var d2_rect: Array = hall["D2"]["rect"]
	d2.position = Vector2((float(d2_rect[0]) + float(d2_rect[2]) / 2.0) * cell, (float(d2_rect[1]) + float(d2_rect[3])) * cell)
	d2.width = float(d2_rect[2]) * cell
	d2.role = "stop"
	_own(root, d2)
	var b_rect := _rect(hall["B"]["rect"], cell)
	var barrier: WoodZone = (load("res://objects/wood_zone.tscn") as PackedScene).instantiate()
	barrier.name = "BarrierB"
	barrier.object_id = "B"
	barrier.size = b_rect.size
	barrier.position = b_rect.get_center()
	barrier.torch_lit = true
	_own(root, barrier)

	var segments: Array = []
	var rails: Dictionary = parts["rails"]
	var ends := {"hall_dead_end": RailTrack.STOP_DEAD_END, "hall_to_pan": RailTrack.STOP_STATION, "boiler": RailTrack.STOP_STATION}
	for key: String in rails:
		segments.append({"id": key, "points": _points(rails[key], cell), "end": {"kind": RailTrack.END_STOP, "stop": ends[key]}})
	var track := RailTrack.from_data(segments)
	assert(track.problems().is_empty())
	var cart_rails := CartRails.new()
	cart_rails.name = "Rails"
	cart_rails.object_id = "rails"
	cart_rails.segments = segments
	cart_rails.fork = {"main": "hall_to_pan", "side": "hall_dead_end", "switch": "H"}
	_own(root, cart_rails)

	var half := float((Content.objects()["rail_cart"] as Dictionary)["length_px"]) / 2.0
	var stop_x := float((boiler["stop_U"]["rect"] as Array)[0]) * cell
	var stop_u := RailStop.new()
	stop_u.name = "StopU"
	stop_u.object_id = "stop_U"
	stop_u.segments = PackedStringArray(["boiler"])
	stop_u.distance = _d_at_x(track, "boiler", stop_x + half)
	stop_u.follow_id = "U"
	stop_u.follows = RailStop.FOLLOW_ON
	stop_u.position = Vector2(stop_x, track.point_at("boiler", _d_at_x(track, "boiler", stop_x)).y)
	var rod := PackedVector2Array()
	for p: Vector2 in _points(parts["rod_u"], cell):
		rod.append(p - stop_u.position)
	stop_u.rod = rod
	_own(root, stop_u)
	var stop_up := RailStop.new()
	stop_up.name = "StopUP"
	stop_up.object_id = "stop_UP"
	stop_up.segments = PackedStringArray(["hall_to_pan", "hall_dead_end"])
	stop_up.distance = 0.0
	stop_up.follow_id = "D2"
	stop_up.follows = RailStop.FOLLOW_PRESSED
	stop_up.drawn = false
	stop_up.position = track.point_at("hall_to_pan", 0.0)
	_own(root, stop_up)
	var stop_b := RailStop.new()
	stop_b.name = "StopB"
	stop_b.object_id = "stop_B"
	stop_b.segments = PackedStringArray(["hall_to_pan"])
	stop_b.distance = _d_at_x(track, "hall_to_pan", b_rect.position.x - half)
	stop_b.follow_id = "B"
	stop_b.follows = RailStop.FOLLOW_BURNT
	stop_b.drawn = false
	stop_b.position = Vector2(b_rect.position.x, b_rect.end.y)
	_own(root, stop_b)

	var places := {
		"V": ["boiler", _d_at_x(track, "boiler", _rect(boiler["V"]["rect"], cell).get_center().x), true],
		"G": ["hall_dead_end", track.length("hall_dead_end"), false],
		"W2": ["hall_to_pan", 0.0, false],
	}
	for key: String in places:
		var place: Array = places[key]
		var cart := RailCart.new()
		cart.name = "Cart" + key
		cart.object_id = key
		cart.label = key
		cart.segment = place[0]
		cart.distance = place[1]
		cart.braked = place[2]
		cart.wood = key == "W2"
		cart.drop_segment = "boiler"
		cart.position = track.point_at(cart.segment, cart.distance)
		_own(root, cart)


## Session 4: the crane between UP and DOWN with lever T in the cab by UP, plate
## D3, pan P and cage L on one rope; after the carts and the plant (the crane
## moves a cart and takes pressure from C last in a tick, the pan moves its
## cart).
func _add_crane_and_pan(root: Node, parts: Dictionary, cell: int) -> void:
	var hall: Dictionary = parts["hall"]
	var boiler: Dictionary = parts["boiler"]
	var rails: Dictionary = parts["rails"]
	var crane := HoistCrane.new()
	crane.name = "Crane"
	crane.object_id = "crane"
	crane.rails_id = "rails"
	crane.plant_id = "plant"
	crane.up_segments = PackedStringArray(["hall_to_pan", "hall_dead_end"])
	crane.down_segment = "boiler"
	crane.up_point = _point(rails["hall_to_pan"][0], cell)
	var boiler_rails: Array = rails["boiler"]
	crane.down_point = _point(boiler_rails[boiler_rails.size() - 1], cell)
	crane.top_y = 2.6 * cell
	var t: Array = hall["T"]["rect"]
	crane.lever_point = Vector2((float(t[0]) + float(t[2]) / 2.0) * cell, (float(t[1]) + float(t[3])) * cell)
	crane.cradle_width = float(hall["UP"]["rect"][2]) * cell
	crane.lever_role = "crane"
	_own(root, crane)
	# The wood of W2 pours from its tub at DOWN into the hopper.
	(root.get_node("Plant") as Plant).pour_from = crane.down_point + Vector2(0.0, -40.0)

	var d3 := WeightPlate.new()
	d3.name = "PlateD3"
	d3.object_id = "D3"
	var d3_rect: Array = hall["D3"]["rect"]
	d3.position = Vector2((float(d3_rect[0]) + float(d3_rect[2]) / 2.0) * cell, (float(d3_rect[1]) + float(d3_rect[3])) * cell)
	d3.width = float(d3_rect[2]) * cell
	d3.role = "stop"
	_own(root, d3)

	var pan := PanLift.new()
	pan.name = "PanLift"
	pan.object_id = "P"
	pan.plate_id = "D3"
	pan.rails_id = "rails"
	pan.pan_segment = "hall_to_pan"
	var p_rect: Array = hall["P"]["rect"]
	pan.pan_rect = Rect2(float(p_rect[0]) * cell, float(p_rect[1]) * cell, float(p_rect[2]) * cell, 0.0)
	var l_rect: Array = boiler["L"]["rect"]
	var cage_floor := float(l_rect[1]) + float(l_rect[3])
	pan.cage_rect = Rect2(float(l_rect[0]) * cell, cage_floor * cell, float(l_rect[2]) * cell, 0.0)
	pan.travel_px = (cage_floor - float(p_rect[1])) * cell
	pan.pulley_rect = _rect(hall["pulley"]["rect"], cell)
	_own(root, pan)


## After Artem's play (D279): what drives what. From each lever and plate a
## running dash and dot line to its machine, in the colour of its purpose, a
## badge by the control and one on the machine; the machines the board names
## wear its icon. The ways are drawn around the parts (`links` in the
## layout: points in cells). After the parts: it reads them, and draws over.
func _add_links(root: Node, parts: Dictionary, cell: int) -> void:
	var data: Dictionary = parts["links"]
	var links := PartnerLinks.new()
	links.name = "PartnerLinks"
	var list: Array = []
	for entry: Dictionary in data["lines"]:
		var one := entry.duplicate(true)
		one["points"] = _points(entry["points"], cell)
		list.append(one)
	links.links = list
	var badges: Array = []
	for entry: Dictionary in data["badges"]:
		badges.append({"icon": entry["icon"], "role": entry["role"], "at": _point(entry["at"], cell), "radius": float(entry.get("radius", 18))})
	links.badges = badges
	_own(root, links)


## Session 6: how the partner shows (card «Напарница видна»): the shop's
## board on both floors, the sparks on levers and plates and the boot prints,
## her silhouette in the replay and the echoes under Shift, the window of the
## other floor. Only the look; the trace is recorded but nothing reads it.
func _add_partner_look(root: Node, parts: Dictionary, cell: int, spawn_at: Vector2) -> void:
	for floor_name: String in ["hall", "boiler"]:
		var board := ShopBoard.new()
		board.name = "Board" + floor_name.capitalize()
		var rect := _rect(parts[floor_name]["board"]["rect"], cell)
		board.position = rect.position
		board.size = rect.size
		_own(root, board)
	var marks := PartnerMarks.new()
	marks.name = "PartnerMarks"
	marks.watch = [
		{"id": "U", "key": "on"}, {"id": "H", "key": "on"}, {"id": "S", "key": "on"},
		{"id": "D1", "key": "pressed"}, {"id": "D2", "key": "pressed"}, {"id": "D3", "key": "pressed"},
		{"id": "crane", "key": "to", "unless": "auto"}, {"id": "V", "key": "braked"},
	]
	_own(root, marks)
	var trace := PartnerTrace.new()
	trace.name = "PartnerTrace"
	trace.home = spawn_at
	_own(root, trace)
	var window := FloorWindow.new()
	window.name = "FloorWindow"
	var floors: Array[Rect2] = [Rect2(0, 0, 52 * cell, 16 * cell), Rect2(0, 16 * cell, 52 * cell, 18 * cell)]
	window.floors = floors
	window.watch = PackedStringArray(["crane", "P", "V", "G", "W2"])
	_own(root, window)


## How far along `segment` its line comes to `x` (the segments run one way
## in x).
func _d_at_x(track: RailTrack, segment: String, x: float) -> float:
	var length := track.length(segment)
	var lo := 0.0
	var hi := length
	var start_x := track.point_at(segment, 0.0).x
	var sign := signf(track.point_at(segment, length).x - start_x)
	for i in 40:
		var mid := (lo + hi) / 2.0
		if (track.point_at(segment, mid).x - x) * sign < 0.0:
			lo = mid
		else:
			hi = mid
	return snappedf((lo + hi) / 2.0, 0.01)


func _water(root: Node, id: String, rect: Array, cell: int, level: int) -> Water:
	var water: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	water.name = "Water" + id.capitalize()
	water.object_id = id
	var box := _rect(rect, cell)
	water.position = Vector2(box.get_center().x, box.end.y)
	water.size = box.size
	water.level = level
	water.powered = false
	water.inlet_stub = false
	_own(root, water)
	return water


func _rect(rect: Array, cell: int) -> Rect2:
	return Rect2(float(rect[0]) * cell, float(rect[1]) * cell, float(rect[2]) * cell, float(rect[3]) * cell)


func _point(point: Array, cell: int) -> Vector2:
	return Vector2(float(point[0]), float(point[1])) * cell


func _points(points: Array, cell: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Array in points:
		out.append(_point(point, cell))
	return out


## A grey box with its letter where a part will stand (cells → room px).
func _marker(root: Node, parent: Node, node_name: String, letter: String, rect: Array, cell: int) -> void:
	var box := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	var marker := Node2D.new()
	marker.name = node_name
	marker.position = box.position * cell
	var fill := Polygon2D.new()
	fill.name = "Fill"
	var size := box.size * cell
	fill.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)])
	fill.color = MARKER_FILL
	marker.add_child(fill)
	var edge := Line2D.new()
	edge.name = "Edge"
	edge.points = fill.polygon
	edge.closed = true
	edge.width = 2.0
	edge.default_color = MARKER_EDGE
	marker.add_child(edge)
	var text := Label.new()
	text.name = "Letter"
	text.text = letter
	text.position = Vector2(4.0, -22.0)
	text.add_theme_color_override("font_color", MARKER_EDGE)
	marker.add_child(text)
	parent.add_child(marker)
	_set_owner(marker, root)


func _line(root: Node, parent: Node, node_name: String, points: Array, cell: int, colour: Color, width: float) -> void:
	var line := Line2D.new()
	line.name = node_name
	var px := PackedVector2Array()
	for point: Array in points:
		px.append(Vector2(float(point[0]), float(point[1])) * cell)
	line.points = px
	line.width = width
	line.default_color = colour
	parent.add_child(line)
	line.owner = root


func _set_owner(node: Node, root: Node) -> void:
	node.owner = root
	for sub in node.get_children():
		_set_owner(sub, root)


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
	for sub in child.get_children():
		if sub.owner == null:
			sub.owner = root
