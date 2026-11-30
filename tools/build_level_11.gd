extends SceneTree
## Builds level 11 «Wave» `levels/level_11.tscn` (card docs/levels/09_wave.md,
## scheme docs/levels/09_wave.png, D247): a playtest variant of level 02
## «Dive» (scene level_09) in the free slot 09 that develops its idea: the
## water is one, and she records the future it takes, then follows it.
##
## She walks out of a doorway on the left floor, where both levers stand: V2
## routes tank M (pump P2) down the drain or into tank N, V3 runs pump P3 from
## N into the deep tank T. M starts full with its bridge FM up and drains down
## the drain in front of her (V2 off). A pier between M and N, a narrow ledge
## between N and T; T holds the lift F; the exit high in the tower on the
## right. The bridge FM is crossed in the past (frame 0, the world stands);
## the bridge FN and the lift come in the future she recorded with V2 and V3.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_11.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 'E' the exit zone (centred on its cells). Tanks, floats, pumps and levers
## are placed by the constants below; the numbers (how fast the pumps run)
## are in data/levels.json.

const CELL := 64
const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_11.tscn"
const LEVEL_ID := "level_11"

const MAP := [
	"##############################",
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#..........................EE#",
	"#..........................EE#",
	"#S.......................#####",
	"######......##......##...#####",
	"######......##......##...#####",
	"######......##......##...#####",
	"######################...#####",
	"######################...#####",
	"######################...#####",
	"######################...#####",
	"##############################",
	"##############################",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 6, 1, 2)
## The floors' top: the tanks have their brim here.
const BRIM_ROW := 8
## Tanks: M columns [6, 12) and N [14, 20), floors on row 11 (three cells);
## T [22, 25), floor on row 15. Full, each float's top is flush with the brim:
## the water then stands `FLOAT_RIDE_PX` under it.
const TANK_M_COLUMNS := Vector2i(6, 12)
const TANK_N_COLUMNS := Vector2i(14, 20)
const TANK_T_COLUMNS := Vector2i(22, 25)
const SHALLOW_FLOOR_ROW := 11
const TANK_T_FLOOR_ROW := 15
const FLOAT_RIDE_PX := 24.0
## T full stands this much lower still: F full is 8 px under the ledge and
## 72 px under the tower's threshold, a jump up (as in level 09).
const T_LOWER_PX := 8.0
## The floats: FM and FN three cells in the middle of their tanks (1.5 cells
## to each wall), F three cells, the whole width of T.
const FLOAT_M_CELLS := Vector2(9.0, 3.0)
const FLOAT_N_CELLS := Vector2(17.0, 3.0)
const FLOAT_T_CELLS := Vector2(23.5, 3.0)
## The levers on the entrance floor (room px, on the floor).
const V2_AT := Vector2(232.0, 512.0)
const V3_AT := Vector2(336.0, 512.0)
## Pumps in room px: P2 under the pier, P3 under the ledge.
const P2_AT := Vector2(832.0, 848.0)
const P3_AT := Vector2(1344.0, 880.0)
## Outlets by the tanks' right walls, inlets over their left walls.
const OUTLET_INSET := 24.0
const INLET_INSET := 24.0
const T_INLET_INSET := 20.0
const BOTTOM_Y := 1088.0
## The beacon over the exit door, from the door's foot (as in level 06).
const BEACON_FROM_DOOR := Vector2(-66.0, -118.0)


func _initialize() -> void:
	var root := Node2D.new()
	root.name = "Level11"
	root.set_script(load("res://levels/level_room.gd"))

	var blocks := TileMapLayer.new()
	blocks.name = "Blocks"
	blocks.tile_set = load(TILESET_RES)
	_own(root, blocks)
	var spawn := Marker2D.new()
	spawn.name = "SpawnPoint"
	_own(root, spawn)

	var exit_cells := Rect2i()
	for y in MAP.size():
		var row: String = MAP[y]
		assert(row.length() == 30, "row %d is %d cells" % [y, row.length()])
		for x in row.length():
			var cell := Vector2i(x, y)
			match row[x]:
				"#":
					blocks.set_cell(cell, 0, Vector2i.ZERO)
				"S":
					spawn.position = Vector2((x + 0.5) * CELL, (y + 1) * CELL)
				"E":
					exit_cells = Rect2i(cell, Vector2i.ONE) if exit_cells.size == Vector2i.ZERO else exit_cells.expand(cell + Vector2i.ONE)

	# The Night shop world as in levels 01, 03, 06 and 09: the blockout tiles
	# stay the collision and are hidden; the look is data, `world` in levels.json.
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

	# M starts full, N and T empty; the pumps move the water (they stand
	# after the tanks, see WaterPump).
	var brim := float(BRIM_ROW * CELL)
	var tank_m := _add_water(root, "tank_m", TANK_M_COLUMNS, brim + FLOAT_RIDE_PX, SHALLOW_FLOOR_ROW, Water.LEVEL_MAX, -1, 1)
	_add_float(root, tank_m, "Bridge", FLOAT_M_CELLS)
	var tank_n := _add_water(root, "tank_n", TANK_N_COLUMNS, brim + FLOAT_RIDE_PX, SHALLOW_FLOOR_ROW, 0, 1, -1)
	_add_float(root, tank_n, "BridgeN", FLOAT_N_CELLS)
	var tank_t := _add_water(root, "tank_t", TANK_T_COLUMNS, brim + FLOAT_RIDE_PX + T_LOWER_PX, TANK_T_FLOOR_ROW, 0, 1, -1)
	_add_float(root, tank_t, "Lift", FLOAT_T_CELLS)

	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)

	# The pipes are drawn over the ground, the only signs of the level.
	var m_out := Vector2(float(TANK_M_COLUMNS.y * CELL) - OUTLET_INSET, tank_m.position.y)
	var n_in := Vector2(float(TANK_N_COLUMNS.x * CELL) + INLET_INSET, tank_n.position.y - tank_n.size.y - 9.0)
	var n_out := Vector2(float(TANK_N_COLUMNS.y * CELL) - OUTLET_INSET, tank_n.position.y)
	var t_in := Vector2(float(TANK_T_COLUMNS.x * CELL) + T_INLET_INSET, tank_t.position.y - tank_t.size.y - 9.0)
	var pier_x := float(TANK_N_COLUMNS.x * CELL) - 16.0
	var ledge_x := float(TANK_T_COLUMNS.x * CELL) - 16.0
	# P2 runs from the start: M drains in front of her (V2 «to the drain»).
	_add_pump(root, "pump_2", "Pump2", P2_AT, "tank_m", "tank_n", "v2", true,
		[m_out, Vector2(m_out.x, P2_AT.y), P2_AT],
		[P2_AT, Vector2(pier_x, P2_AT.y), Vector2(pier_x, n_in.y), n_in],
		[P2_AT, Vector2(P2_AT.x, BOTTOM_Y)],
		Vector2(0.0, -60.0))
	_add_pump(root, "pump_3", "Pump3", P3_AT, "tank_n", "tank_t", "", false,
		[n_out, Vector2(n_out.x, P3_AT.y), P3_AT],
		[P3_AT, Vector2(ledge_x, P3_AT.y), Vector2(ledge_x, t_in.y), t_in],
		[],
		Vector2(0.0, -60.0))

	var v2 := _add_lever(root, "v2", "LeverV2", V2_AT, 0, "")
	v2.on = false
	_add_lever(root, "v3", "LeverV3", V3_AT, 0, "pump_3")

	var light := WorldLight.new()
	light.name = "WorldLight"
	light.level_id = LEVEL_ID
	_own(root, light)

	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = Vector2(exit_cells.size * CELL)
	exit.position = (Vector2(exit_cells.position) + Vector2(exit_cells.size) / 2.0) * CELL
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


## A tank over the columns `[from, to)` from its full surface `top` (px) down
## to `floor_row`, at `level`; `flow` and `outlet_side` choose its look (a
## grate at the bottom for -1, a pipe stub over it for +1). Never powered: the
## pumps move its water.
func _add_water(root: Node, id: String, columns: Vector2i, top: float, floor_row: int, level: int, flow: int, outlet_side: int) -> Water:
	var water: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	water.name = id.to_pascal_case()
	water.object_id = id
	var left := float(columns.x * CELL)
	var right := float(columns.y * CELL)
	var bottom := float(floor_row * CELL)
	water.position = Vector2((left + right) / 2.0, bottom)
	water.size = Vector2(right - left, bottom - top)
	water.level = level
	water.powered = false
	water.open_flow = flow
	water.outlet_side = outlet_side
	_own(root, water)
	return water


## A float of `cells.y` cells wide centred on column `cells.x` (its `width`:
## the float makes a shape of its own, the scene's shape stays shared).
func _add_float(root: Node, water: Water, float_name: String, cells: Vector2) -> void:
	var float_body: WaterFloat = (load("res://objects/water_float.tscn") as PackedScene).instantiate()
	float_body.name = float_name
	float_body.width = cells.y * CELL
	float_body.position = Vector2(cells.x * CELL - water.position.x, 0.0)
	water.add_child(float_body)
	float_body.owner = root


## A pump at `at` (room px); its pipes are given in room px and kept in its
## own coordinates.
func _add_pump(root: Node, id: String, node_name: String, at: Vector2, source: String, target: String, route: String, on: bool, intake: Array, outlet: Array, drain: Array, arrow_at: Vector2) -> WaterPump:
	var pump := WaterPump.new()
	pump.name = node_name
	pump.object_id = id
	pump.position = at
	pump.source_id = source
	pump.target_id = target
	pump.route_id = route
	pump.powered = on
	pump.intake = _local(intake, at)
	pump.outlet = _local(outlet, at)
	pump.drain = _local(drain, at)
	pump.arrow_at = arrow_at
	_own(root, pump)
	return pump


func _add_lever(root: Node, id: String, node_name: String, at: Vector2, look: int, target: String) -> Lever:
	var lever: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	lever.name = node_name
	lever.object_id = id
	lever.look = look
	lever.target_id = target
	lever.position = at
	_own(root, lever)
	return lever


func _local(points: Array, origin: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in points:
		result.append(point - origin)
	return result


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
