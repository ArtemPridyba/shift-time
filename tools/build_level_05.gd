extends SceneTree
## Builds level 05 `levels/level_05.tscn` «Crane» (card docs/levels/05.md,
## scheme В2 «the climb», D259, reworked after Artem's playtest, D263): 30x28 cells in the Night shop, about one and
## a half screens high; the camera follows her. A climb from the bottom left
## to the exit door high at the right.
##
## As she comes in the main under the roof bursts: the hall shakes, the old
## walkway over the tank hall (four cracked pieces, a stair from the middle
## tier up to the crane) falls into the hall, and the water roars in from the
## left wall up to the middle tier, never up to the entrance ledge; the float
## in its right half rises with it. The yellow valve on the main stands on the
## middle tier: open, it feeds the hall and the rain over the fuse; shut before
## the burst, the main never bursts and the walkway keeps hanging. On the
## middle tier: the valve, the burner with the torch, the fuse's cleat under
## the fire sensor and the rain. The crane waits on its brake at the top left;
## its rail runs across the whole room to the exit ledge at the top right,
## where the pressure door is shut by a shutter on a rope.
##
## The way: hold Shift, the water runs back and the walkway flies up; drop
## into the emptied hall, step onto the float, let go: the replay lifts her to
## the middle tier. Hold Shift again back to before the burst and shut the
## valve: the main never bursts, the walkway hangs, no water, no rain. Take the
## torch, light the fuse; the crane sets off without her. Hold Shift: it rolls
## back onto its brake; climb the walkway onto the crane's load and let go.
## The replay burns the fuse through and the crane takes her across; at the
## end of the rail it strikes the buffer, the explosion burns the shutter's
## rope, the shutter flies up and the door opens. She steps onto the ledge
## before the crane falls.
##
## The pit by the exit ledge is open to the bottom: a fall is death. Timing:
## `collapse` and `objects` of the level's entry in data/levels.json.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_05.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance).

const CELL := 64
const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_05.tscn"
const LEVEL_ID := "level_05"

const MAP := [
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#........................#####",
	"#........................#####",
	"#........................#####",
	"#........................#####",
	"#........................#####",
	"#S.......................#####",
	"#####..........#.........#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"#####.........########...#####",
	"######################...#####",
	"######################...#####",
	"######################...#####"
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 12, 1, 2)
## The gas burner with the torch on the middle tier (cells: x, the floor's
## row), out of the rain: she comes to it only off the float, so a torch is
## never in her hands as she goes into the water.
const BURNER := Vector2(17.2, 15.0)
const STAND_PX := 28.0
## The tank hall (cells): its columns, its brim (the middle tier's floor) and
## its floor. It fills from the burst main on its left wall. Full, the float
## (centre column, width) is flush with the brim; on the floor it is her lift.
## The entrance ledge (columns 1-4, top on row 14) stands over the full hall,
## so the water never comes up to the entrance; the full float passes four
## cells away from it, out of a jump.
const TANK_COLUMNS := Vector2i(1, 14)
const TANK_BRIM_ROW := 15
const TANK_BOTTOM_ROW := 25
## A float rides this far over its surface (as in level 09).
const FLOAT_RIDE_PX := 24.0
const FLOAT_CELLS := Vector2(11.5, 5.0)
## The valve on the main stands on the middle tier by its brim, where the
## float brings her: she reaches it only after a ride in the past.
const VALVE := Vector2(14.5, 15.0)
## The pieces of the old walkway in the order of `collapse.pieces` (cells: x
## and row where each hangs, width, height; x and row where it lies on the
## hall's floor under the water). Hanging they make a stair from the housing
## on the middle tier up to the crane's load, each step 1.2 cells up; the
## burst throws them all into the left half of the hall, clear of the float
## she rides from the floor.
const PIECES: Array[Dictionary] = [
	{"x": 12.1, "row": 12.8, "width": 1.5, "height": 0.5, "rest_x": 5.0, "rest_row": 24.5, "lost": true},
	{"x": 10.2, "row": 11.6, "width": 1.5, "height": 0.5, "rest_x": 5.8, "rest_row": 24.1, "lost": true},
	{"x": 8.0, "row": 10.4, "width": 1.5, "height": 0.5, "rest_x": 6.6, "rest_row": 24.5, "lost": true},
	{"x": 5.8, "row": 9.2, "width": 1.5, "height": 0.5, "rest_x": 5.3, "rest_row": 24.1, "lost": true},
]
## The crane's load where it waits on its brake at the top left (cells: x, top
## row, width, height), how far it rides along its rail to the buffer by the
## exit ledge, the sling up to the trolley, how far it falls into the pit.
const CRANE := Rect2(2.0, 8.0, 3.0, 0.4)
const CRANE_TRAVEL := Vector2(20.0, 0.0)
const SLING_CELLS := 2.0
const CRANE_FALL_CELLS := 22.0
## The exit zone on the ledge (cells) with the pressure door and its beacon
## (as in levels 02 and 03), and the shutter on the back wall over the door:
## how far it flies up into the roof once its rope has burnt.
const EXIT := Rect2(26.4, 5.0, 2.0, 3.0)
const BEACON_FROM_DOOR := Vector2(-40.0, -118.0)
const SHUTTER := Rect2(26.2, 5.5, 2.4, 2.5)
const SHUTTER_RISE := 2.7
## The fuse from the yellow cleat on its post at the right end of the middle
## tier (at the height of a torch in her hands, as in level 03) up, along
## under the roof to the left and down to the crane's brake; the rain falls on
## its first part. The shutter's rope from the cleat by the buffer, where the
## explosion flares up, to the shutter's foot.
const FUSE: Array[Vector2] = [Vector2(20.5, 14.0), Vector2(20.5, 5.6), Vector2(3.5, 5.6), Vector2(3.5, 8.0)]
const SHUTTER_ROPE: Array[Vector2] = [Vector2(25.4, 8.0), Vector2(26.6, 7.9)]
## The sprinkler over the fuse: the pipe's middle (cells), its length; the
## rain falls from under the roof to the middle tier's floor, over the whole
## rise of the fuse, so it catches the fire before it turns along the roof.
const SPRINKLER := Vector2(20.5, 5.35)
const SPRINKLER_LENGTH := 3.0
const RAIN_TO_ROW := 15.0
## The main from the valve (cells) up to the roof and along it to the
## sprinkler (the part to the burst on the left wall is the back wall's pipe in
## the level's world); the fire sensor and what it watches.
const MAIN: Array[Vector2] = [Vector2(14.5, 14.6), Vector2(14.5, 5.3), Vector2(20.5, 5.3)]
const SENSOR := Vector2(19.2, 13.2)
const SENSOR_WATCH: Array[Vector2] = [Vector2(20.5, 14.0), Vector2(20.5, 12.6)]


func _initialize() -> void:
	var root := Node2D.new()
	root.name = "Level05"
	root.set_script(load("res://levels/level_room.gd"))

	var blocks := TileMapLayer.new()
	blocks.name = "Blocks"
	blocks.tile_set = load(TILESET_RES)
	_own(root, blocks)
	var spawn := Marker2D.new()
	spawn.name = "SpawnPoint"
	_own(root, spawn)

	for y in MAP.size():
		var row: String = MAP[y]
		for x in row.length():
			var cell := Vector2i(x, y)
			match row[x]:
				"#":
					blocks.set_cell(cell, 0, Vector2i.ZERO)
				"S":
					spawn.position = Vector2((x + 0.5) * CELL, (y + 1) * CELL)

	# The Night shop world (task Д3) as in level 01: the blockout tiles stay
	# the collision and are hidden; the look is data, world in levels.json.
	blocks.visible = false
	var back := WorldBack.new()
	back.name = "WorldBack"
	back.level_id = LEVEL_ID
	_own(root, back)

	var entrance := Node2D.new()
	entrance.set_script(load("res://objects/entrance_frame.gd"))
	entrance.name = "Entrance"
	entrance.set("size", Vector2(ENTRANCE_CELLS.size * CELL))
	entrance.position = Vector2(ENTRANCE_CELLS.position * CELL)
	_own(root, entrance)

	# The fuse goes before the collapse, which reads it in the same tick.
	var fuse := _rope(root, "Fuse", "fuse", FUSE)
	fuse.post_bottom_y = float(TANK_BRIM_ROW * CELL)

	var collapse := Collapse.new()
	collapse.name = "Collapse"
	var hangs: Array[Rect2] = []
	var rests: Array[Rect2] = []
	var lost := PackedInt32Array()
	for k in PIECES.size():
		var p: Dictionary = PIECES[k]
		var size := Vector2(float(p["width"]), float(p["height"])) * CELL
		hangs.append(Rect2(Vector2(float(p["x"]), float(p["row"])) * CELL, size))
		rests.append(Rect2(Vector2(float(p.get("rest_x", p["x"])), float(p["rest_row"])) * CELL, size))
		if bool(p.get("lost", false)):
			lost.append(k)
	collapse.pieces = hangs
	collapse.rests = rests
	collapse.lost = lost
	collapse.crane_rect = Rect2(CRANE.position * CELL, CRANE.size * CELL)
	collapse.crane_travel = CRANE_TRAVEL * CELL
	collapse.sling_px = SLING_CELLS * CELL
	collapse.crane_fall_px = CRANE_FALL_CELLS * CELL
	collapse.start_rope_id = fuse.object_id
	collapse.quake_valve_id = "valve"
	_own(root, collapse)

	# The shutter's rope after the collapse (it reads the explosion), the
	# shutter after its rope.
	var shutter_rope := _rope(root, "ShutterRope", "shutter_rope", SHUTTER_ROPE)
	shutter_rope.blast_path = NodePath("../Collapse")
	var shutter := RopeSlab.new()
	shutter.name = "Shutter"
	shutter.object_id = "shutter"
	shutter.rope_id = shutter_rope.object_id
	shutter.solid = false
	shutter.gate_rect = Rect2(SHUTTER.position * CELL, SHUTTER.size * CELL)
	shutter.rise_px = SHUTTER_RISE * CELL
	_own(root, shutter)

	var brim := float(TANK_BRIM_ROW * CELL) + FLOAT_RIDE_PX
	var bottom := float(TANK_BOTTOM_ROW * CELL)
	var tank: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	tank.name = "Tank"
	tank.object_id = "tank"
	tank.position = Vector2((TANK_COLUMNS.x + TANK_COLUMNS.y) / 2.0 * CELL, bottom)
	tank.size = Vector2((TANK_COLUMNS.y - TANK_COLUMNS.x) * CELL, bottom - brim)
	tank.level = 0
	# The main bursts in the quake: the flow starts at `start_seconds` and
	# runs while the valve on the middle tier is open.
	tank.powered = true
	tank.open_flow = 1
	tank.outlet_side = -1
	_own(root, tank)
	var float_body: WaterFloat = (load("res://objects/water_float.tscn") as PackedScene).instantiate()
	float_body.name = "Float"
	float_body.width = FLOAT_CELLS.y * CELL
	float_body.position = Vector2(FLOAT_CELLS.x * CELL - tank.position.x, 0.0)
	tank.add_child(float_body)
	float_body.owner = root

	var valve: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	valve.name = "Valve"
	valve.object_id = "valve"
	valve.look = 1
	valve.on = true
	valve.target_id = "tank"
	valve.position = VALVE * CELL
	_own(root, valve)

	var sprinkler := Sprinkler.new()
	sprinkler.name = "Sprinkler"
	sprinkler.object_id = "sprinkler"
	sprinkler.rope_sensor_ids = PackedStringArray([fuse.object_id])
	sprinkler.valve_id = "valve"
	sprinkler.valve_on = true
	sprinkler.size = Vector2(SPRINKLER_LENGTH, RAIN_TO_ROW - SPRINKLER.y) * CELL
	sprinkler.position = SPRINKLER * CELL
	_own(root, sprinkler)

	var torch := Torch.new()
	torch.name = "Torch"
	torch.object_id = "torch"
	torch.mounted = true
	torch.lit = true
	torch.burner = true
	torch.relights = true
	torch.position = Vector2(BURNER.x * CELL, BURNER.y * CELL - STAND_PX)
	torch.floor_offset_px = STAND_PX
	_own(root, torch)

	var mains := ValvePipes.new()
	mains.name = "Mains"
	mains.riser = _px(MAIN.slice(0, 2))
	mains.branch_on = _px(MAIN.slice(1))
	mains.sprinkler_off_id = ""
	mains.sprinkler_on_id = "sprinkler"
	mains.sensor_at = SENSOR * CELL
	mains.sensor_watch = _px(SENSOR_WATCH)
	_own(root, mains)

	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)
	var light := WorldLight.new()
	light.name = "WorldLight"
	light.level_id = LEVEL_ID
	_own(root, light)

	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = EXIT.size * CELL
	exit.position = EXIT.get_center() * CELL
	_own(root, exit)
	var exit_door := ExitDoor.new()
	exit_door.name = "ExitDoor"
	exit_door.position = Vector2(0.0, exit.size.y / 2.0)
	exit_door.follow_path = NodePath("../../Shutter")
	exit.add_child(exit_door)
	exit_door.owner = root
	var beacon := Beacon.new()
	beacon.name = "Beacon"
	beacon.position = exit_door.position + BEACON_FROM_DOOR
	exit.add_child(beacon)
	beacon.owner = root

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


func _px(cells: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for c: Vector2 in cells:
		points.append(c * CELL)
	return points


func _rope(root: Node, node_name: String, id: String, cells: Array[Vector2]) -> FireRope:
	var rope := FireRope.new()
	rope.name = node_name
	rope.object_id = id
	rope.points = _px(cells)
	_own(root, rope)
	return rope


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
