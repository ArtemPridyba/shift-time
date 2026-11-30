extends SceneTree
## Builds level 05 `levels/level_05.tscn` «Crane» (card docs/levels/05.md,
## scheme В4 «one water, two histories», D268): 30x28 cells in the Night
## shop; the camera follows her. Every mechanic of the earlier levels has a
## part, and the water is one:
##
## - Before she comes in the cistern under the roof at the left has burst:
##   pump S has poured it into the tank hall under the entrance ledge (never
##   up to the ledge), the float stands at the middle tier out of a jump, and
##   the shake has thrown the walkway over the chasm into the pit (01).
## - On the middle tier: the gas burner with the torch (03), then a gate on a
##   rope, and behind it the yellow two-way valve of pump S: open, the
##   cistern runs into the hall; turned, into the bucket of the counterweight
##   crane on the east tier, whose cage then rises to the exit shelf.
##
## The way: hold Shift, the hall runs dry; drop in, step onto the float, let
## go: the replay lifts her to the middle tier (02). Take the torch, burn the
## gate's rope, walk to the valve: turned now it moves nothing, the cistern is
## empty. Hold Shift back to before the burst, standing by the valve (the gate
## falls back behind her): turn the valve to the bucket, cross the walkway,
## step into the cage, let go. The cistern bursts, the walkway falls, the
## water runs into the bucket and the cage lifts her to the exit: the water
## that lifted her once lifts her again in another history.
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
	"#####....................#####",
	"#............................#",
	"#............................#",
	"#............................#",
	"#S...........................#",
	"#####........................#",
	"#####.......######.......#####",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"#####.......######....########",
	"##################....########",
	"##################....########",
	"##################....########",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 12, 1, 2)
## The cistern under the roof at the left (cells: x, top, width, its bottom
## row): full as she comes in; pump S empties it into the hall.
const CISTERN := Rect2(1.0, 5.6, 3.8, 9.0)
## The tank hall under the entrance ledge (cells): columns, brim (the middle
## tier's floor) and floor. Full, the float is flush with the brim; the
## entrance ledge (top on row 14) stays dry over it.
const HALL_COLUMNS := Vector2i(5, 12)
const HALL_BRIM_ROW := 15
const HALL_BOTTOM_ROW := 25
const FLOAT_RIDE_PX := 24.0
## The float (centre column, width): its left edge out of a jump from the ledge.
const FLOAT_CELLS := Vector2(10.3, 3.4)
## The gas burner with the torch on the middle tier (cells: x, the floor's row).
const BURNER := Vector2(13.0, 15.0)
const STAND_PX := 28.0
## The walkway over the chasm (cells: x, row of its top, width, height; the
## row where it lies in the pit): flush with both tiers, it falls straight
## down in the burst.
const PIECES: Array[Dictionary] = [
	{"x": 18.0, "row": 15.0, "width": 1.35, "height": 0.4, "rest_row": 26.6},
	{"x": 19.35, "row": 15.0, "width": 1.35, "height": 0.4, "rest_row": 26.6},
	{"x": 20.7, "row": 15.0, "width": 1.3, "height": 0.4, "rest_row": 26.6},
]
## The crane: the cage's floor sunk flush into the east tier (cells), how far it
## rises to the exit shelf with a full bucket, its frame; the pulleys under the
## roof; the bucket hanging empty over the chasm and how far it sinks full.
const CAGE := Rect2(22.0, 15.0, 3.0, 0.25)
const CAGE_LIFT := 7.0
const CAGE_HEIGHT := 1.9
const CAGE_PULLEY := Vector2(23.5, 5.45)
const BUCKET_PULLEY := Vector2(19.5, 5.45)
const BUCKET := Rect2(18.6, 6.4, 1.8, 1.5)
const BUCKET_DROP := 3.0
## The bucket's tank (hidden: the crane draws it), anywhere out of the way.
const BUCKET_TANK := Rect2(18.6, 6.4, 1.8, 1.5)
## The gate on its rope that bars the way to the valve, and the rope from its
## cleat by the burner up and over to the gate's top; how far it flies up.
const GATE := Rect2(14.6, 12.0, 0.6, 3.0)
const GATE_RISE := 2.0
const GATE_ROPE: Array[Vector2] = [Vector2(14.1, 14.0), Vector2(14.1, 11.6), Vector2(14.9, 11.6), Vector2(14.9, 12.0)]
## The yellow two-way valve of pump S on the middle tier behind the gate, and
## the pump by it (cells): from the cistern along under the roof; open, down
## into the hall; turned, up and along under the roof into the bucket.
const VALVE := Vector2(16.4, 15.0)
const PUMP_S := Vector2(17.1, 14.6)
const PUMP_S_IN: Array[Vector2] = [Vector2(4.8, 8.6), Vector2(5.6, 8.6), Vector2(5.6, 5.4), Vector2(16.9, 5.4), Vector2(16.9, 14.6), Vector2(17.1, 14.6)]
const PUMP_S_OUT: Array[Vector2] = [Vector2(17.1, 14.6), Vector2(17.1, 14.8), Vector2(12.2, 14.8), Vector2(11.7, 15.3)]
const PUMP_S_DRAIN: Array[Vector2] = [Vector2(17.1, 14.6), Vector2(17.5, 14.6), Vector2(17.5, 5.7), Vector2(20.2, 5.7), Vector2(20.2, 6.3)]
## The exit zone on the shelf (cells) with the pressure door and its beacon.
const EXIT := Rect2(26.4, 5.0, 2.0, 3.0)
const BEACON_FROM_DOOR := Vector2(-40.0, -118.0)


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

	# The tanks go before the pumps (a pump pours after its tanks' own tick).
	var cistern := _tank(root, "Cistern", "cistern", CISTERN.position.x + CISTERN.size.x / 2.0,
		CISTERN.size.y, CISTERN.size.x, CISTERN.size.y - CISTERN.position.y)
	cistern.level = Water.LEVEL_MAX
	var brim := float(HALL_BRIM_ROW * CELL) + FLOAT_RIDE_PX
	var bottom := float(HALL_BOTTOM_ROW * CELL)
	var hall := _tank(root, "Hall", "hall", (HALL_COLUMNS.x + HALL_COLUMNS.y) / 2.0,
		HALL_BOTTOM_ROW, HALL_COLUMNS.y - HALL_COLUMNS.x, (bottom - brim) / CELL)
	var float_body: WaterFloat = (load("res://objects/water_float.tscn") as PackedScene).instantiate()
	float_body.name = "Float"
	float_body.width = FLOAT_CELLS.y * CELL
	float_body.position = Vector2(FLOAT_CELLS.x * CELL - hall.position.x, 0.0)
	hall.add_child(float_body)
	float_body.owner = root
	var bucket := _tank(root, "Bucket", "bucket", BUCKET_TANK.get_center().x, BUCKET_TANK.end.y,
		BUCKET_TANK.size.x, BUCKET_TANK.size.y)
	bucket.visible = false

	var pump_s := _pump(root, "PumpS", "pump_s", PUMP_S, "cistern", "hall", PUMP_S_IN, PUMP_S_OUT)
	pump_s.powered = true
	pump_s.route_id = "valve"
	pump_s.drain_id = "bucket"
	pump_s.drain = _local(PUMP_S_DRAIN, PUMP_S)

	var collapse := Collapse.new()
	collapse.name = "Collapse"
	collapse.has_crane = false
	var hangs: Array[Rect2] = []
	var rests: Array[Rect2] = []
	var lost := PackedInt32Array()
	for k in PIECES.size():
		var p: Dictionary = PIECES[k]
		var size := Vector2(float(p["width"]), float(p["height"])) * CELL
		hangs.append(Rect2(Vector2(float(p["x"]), float(p["row"])) * CELL, size))
		rests.append(Rect2(Vector2(float(p["x"]), float(p["rest_row"])) * CELL, size))
		lost.append(k)
	collapse.pieces = hangs
	collapse.rests = rests
	collapse.lost = lost
	_own(root, collapse)

	var crane := BallastCrane.new()
	crane.name = "Crane"
	crane.tank_id = "bucket"
	crane.cage_rect = Rect2(CAGE.position * CELL, CAGE.size * CELL)
	crane.lift_px = CAGE_LIFT * CELL
	crane.cage_height = CAGE_HEIGHT * CELL
	crane.cage_pulley = CAGE_PULLEY * CELL
	crane.bucket_pulley = BUCKET_PULLEY * CELL
	crane.bucket_rect = Rect2(BUCKET.position * CELL, BUCKET.size * CELL)
	crane.bucket_drop_px = BUCKET_DROP * CELL
	_own(root, crane)

	var rope := FireRope.new()
	rope.name = "GateRope"
	rope.object_id = "gate_rope"
	rope.points = _px(GATE_ROPE)
	rope.post_bottom_y = float(HALL_BRIM_ROW * CELL)
	_own(root, rope)
	var gate := RopeSlab.new()
	gate.name = "Gate"
	gate.object_id = "gate"
	gate.rope_id = rope.object_id
	gate.solid = true
	gate.gate_rect = Rect2(GATE.position * CELL, GATE.size * CELL)
	gate.rise_px = GATE_RISE * CELL
	_own(root, gate)

	var valve: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	valve.name = "Valve"
	valve.object_id = "valve"
	valve.look = 1
	valve.target_id = ""
	valve.on = true
	valve.position = VALVE * CELL
	_own(root, valve)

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


## A tank: its bottom's middle at (x, bottom row) in cells, width and height
## in cells; empty.
func _tank(root: Node, node_name: String, id: String, x: float, bottom_row: float, width: float, height: float) -> Water:
	var tank: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	tank.name = node_name
	tank.object_id = id
	tank.position = Vector2(x * CELL, bottom_row * CELL)
	tank.size = Vector2(width * CELL, height * CELL)
	tank.level = 0
	_own(root, tank)
	return tank


func _pump(root: Node, node_name: String, id: String, at: Vector2, source: String, target: String,
		intake: Array[Vector2], outlet: Array[Vector2]) -> WaterPump:
	var pump := WaterPump.new()
	pump.name = node_name
	pump.object_id = id
	pump.position = at * CELL
	pump.source_id = source
	pump.target_id = target
	pump.intake = _local(intake, at)
	pump.outlet = _local(outlet, at)
	_own(root, pump)
	return pump


func _local(cells: Array[Vector2], at: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for c: Vector2 in cells:
		points.append((c - at) * CELL)
	return points


func _px(cells: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for c: Vector2 in cells:
		points.append(c * CELL)
	return points


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
