extends SceneTree
## Builds level 05 `levels/level_05.tscn` «Crane» (card docs/levels/05.md,
## scheme В1 «her own blaster»): one screen of 30x17 cells in the Night shop,
## a climb from the bottom to the exit door high on the ledge at the left.
##
## As she comes in the hall shakes: the main over the tank bursts and the
## water roars into the deep tank in the middle, three chunks of the ceiling
## fall — two into the pit, one (the lift) onto the floor by the tank. Up on
## the ledge the pressure door is shut by a shutter on a rope; over it waits
## the crane on its brake, held by a fuse that runs from a yellow cleat on the
## ledge up the wall and along the roof. The fire sensor watches the fuse, and
## the rain over it gets its water through the valve at the bottom of the tank.
##
## The way: under Shift the tank runs back into the main and she walks down to
## the valve on its dry bottom and shuts it in the past; she lets go and the
## water lifts her out. At the burner by the entrance she takes the torch. On
## the lift she holds Shift: it rises, the two lost chunks fly up out of the
## pit, and at the start of the history they make a stair to the ledge. On
## the ledge she lets go, walks to the far cleat and lights the fuse: no rain
## now, the fire runs to the crane, the brake lets go, the crane rides down
## its rail, the explosion throws a burning scrap onto the shutter's rope, the
## rope burns through, the counterweight lifts the shutter and the door opens.
##
## The pit is open to the bottom: a fall is death. Timing: `collapse` and
## `objects` of the level's entry in data/levels.json.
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
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#########....................#",
	"#########....................#",
	"#########....................#",
	"#########....................#",
	"#########....................#",
	"#########...............S....#",
	"#########....####......#######",
	"#########....####......#######",
	"#########....####......#######",
	"#########....####......#######",
	"#########....#################"
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(24, 10, 1, 2)
## The gas burner with the torch on the strip of floor between the pit and
## the tank (cells: x, the floor's row): she comes to it only out of the tank,
## so a torch is never in her hands as she goes into the water the first time.
const BURNER := Vector2(16.3, 12.0)
const STAND_PX := 28.0
## The tank (cells): columns, its brim and its bottom; it fills from the burst
## main on its right wall. Full, its float (centre column, width) is flush
## with the brim, so she walks over it; on the bottom it is her lift out.
## The valve in the bottom's right corner feeds the rain.
const TANK_COLUMNS := Vector2i(17, 23)
const TANK_BRIM_ROW := 12
const TANK_BOTTOM_ROW := 16
## A float rides this far over its surface (as in level 09).
const FLOAT_RIDE_PX := 24.0
const FLOAT_CELLS := Vector2(19.25, 3.9)
const VALVE := Vector2(22.2, 16.0)
## The chunks of the ceiling in the order of `collapse.pieces` (cells: x and
## row where each hangs, width, height; row where it lies, below the room for
## the two lost in the pit). Hanging they make a stair from the lift to the
## ledge, each step one cell or a little more up; lying, nothing of it.
const PIECES: Array[Dictionary] = [
	{"x": 9.2, "row": 7.0, "width": 1.4, "height": 0.5, "rest_row": 18.0, "lost": true},
	{"x": 11.2, "row": 8.2, "width": 1.6, "height": 0.5, "rest_row": 18.0, "lost": true},
	{"x": 13.4, "row": 9.4, "width": 1.6, "height": 0.6, "rest_row": 11.4},
]
## The crane's load where it waits on its brake over the ledge (cells: x, top
## row, width, height), how far it rides down its rail, the rail above it.
const CRANE := Rect2(5.6, 3.9, 3.0, 0.4)
const CRANE_TRAVEL := Vector2(12.0, 3.0)
const SLING_CELLS := 1.5
## The exit zone on the ledge (cells) with the pressure door and its beacon
## (as in levels 02 and 03), and the shutter on the back wall over the door:
## how far it flies up into the roof once its rope has burnt.
const EXIT := Rect2(3.5, 3.0, 2.0, 3.0)
const BEACON_FROM_DOOR := Vector2(-40.0, -118.0)
const SHUTTER := Rect2(3.3, 3.5, 2.4, 2.5)
const SHUTTER_RISE := 2.7
## The fuse from the yellow cleat on its post at the far end of the ledge (the
## end the torch lights, at the height of a torch in her hands, as in level 03) up the wall, along under the roof and down to the crane's
## brake; the rain falls on its first part. The shutter's rope from the cleat
## the scrap lands on to the shutter's foot.
const FUSE: Array[Vector2] = [Vector2(1.3, 5.0), Vector2(1.3, 2.7), Vector2(6.0, 2.7), Vector2(6.0, 3.9)]
const SHUTTER_ROPE: Array[Vector2] = [Vector2(6.4, 6.0), Vector2(5.6, 5.9)]
## The sprinkler over the fuse: the pipe's middle (cells), its length; the
## rain falls to the ledge's floor.
const SPRINKLER := Vector2(1.9, 2.9)
const SPRINKLER_LENGTH := 3.0
const RAIN_TO_ROW := 6.0
## The main from the valve (cells) to the sprinkler, the fire sensor and what
## it watches.
const MAIN: Array[Vector2] = [Vector2(22.2, 15.6), Vector2(22.75, 15.6), Vector2(22.75, 2.3), Vector2(3.4, 2.3), Vector2(3.4, 2.9)]
const SENSOR := Vector2(3.0, 4.2)
const SENSOR_WATCH: Array[Vector2] = [Vector2(1.3, 5.0), Vector2(1.3, 3.4)]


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
	fuse.post_bottom_y = 6.0 * CELL

	var collapse := Collapse.new()
	collapse.name = "Collapse"
	var hangs: Array[Rect2] = []
	var rests: Array[Rect2] = []
	var lost := PackedInt32Array()
	for k in PIECES.size():
		var p: Dictionary = PIECES[k]
		var size := Vector2(float(p["width"]), float(p["height"])) * CELL
		hangs.append(Rect2(Vector2(float(p["x"]), float(p["row"])) * CELL, size))
		rests.append(Rect2(Vector2(float(p["x"]), float(p["rest_row"])) * CELL, size))
		if bool(p.get("lost", false)):
			lost.append(k)
	collapse.pieces = hangs
	collapse.rests = rests
	collapse.lost = lost
	collapse.crane_rect = Rect2(CRANE.position * CELL, CRANE.size * CELL)
	collapse.crane_travel = CRANE_TRAVEL * CELL
	collapse.sling_px = SLING_CELLS * CELL
	collapse.start_rope_id = fuse.object_id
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
	# The main bursts in the quake: the flow starts at `start_seconds`.
	tank.powered = true
	tank.open_flow = 1
	tank.outlet_side = 1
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
	valve.position = VALVE * CELL
	_own(root, valve)

	var sprinkler := Sprinkler.new()
	sprinkler.name = "Sprinkler"
	sprinkler.object_id = "sprinkler"
	sprinkler.rope_sensor_ids = PackedStringArray([fuse.object_id])
	sprinkler.valve_id = "valve"
	sprinkler.valve_on = false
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
	mains.branch_off = _px(MAIN.slice(1))
	mains.sprinkler_off_id = "sprinkler"
	mains.sprinkler_on_id = ""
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
