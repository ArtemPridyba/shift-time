extends SceneTree
## Builds level 11 «Wheel» `levels/level_11.tscn` (card docs/levels/09_rise.md,
## D237): a playtest variant of level 02 «Dive» (scene level_09) in the free
## slot 09, from another side: the key is a thing that time does not take.
##
## She walks out of a doorway onto the walkway. Left of her tank R stands full
## behind the bare stem S1 (pump P1, R into M). Right of her the full tank M
## with the bridge FM drains down the drain in front of her: valve S2 on the
## narrow ledge past M stands «to the drain». By S2 lies the one handwheel of
## the level: both valves are bare stems and turn only by it, and putting it
## on turns the valve. T is twice as large as R or M (`source_per_target` 2):
## M alone lifts the lift F only half way; R's water must come through M too.
## The solution: the bridge in the past (Shift to frame 0), S2 «to T» with the
## wheel, the wheel back across in her hands (time never takes it), S1 at
## frame 0; R runs through M into T and the bridge holds while it flows.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_11.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 's' the cells of the stairs (`Stairs`, top on the right), 'E' the exit zone
## (centred on its cells). Tanks, floats, pumps and valves are placed by the
## constants below; the numbers (how fast the pumps run) are in
## data/levels.json.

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
	"#..........S..............####",
	"####...ssss###.......##...####",
	"####...ssss###.......##...####",
	"####...ssss###.......##...####",
	"#######################...####",
	"#######################...####",
	"#######################...####",
	"#######################...####",
	"##############################",
	"##############################",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(11, 6, 1, 2)
## The floors' top: R, M and the ledge have their brim here, T too.
const BRIM_ROW := 8
## Tank R: columns [4, 11), full to the brim, its floor on row 11 (three cells:
## the heroine's head is under water while R is more than half full).
const TANK_R_COLUMNS := Vector2i(4, 11)
const TANK_R_FLOOR_ROW := 11
## Tank M: columns [14, 21), floor on row 11; tank T: columns [23, 26), floor
## on row 15. Full, each float's top is flush with the brim: the water then
## stands `FLOAT_RIDE_PX` under it (a float rides 24 px over its surface).
const TANK_M_COLUMNS := Vector2i(14, 21)
const TANK_M_FLOOR_ROW := 11
const TANK_T_COLUMNS := Vector2i(23, 26)
const TANK_T_FLOOR_ROW := 15
const FLOAT_RIDE_PX := 24.0
## T full stands this much lower still, so F full is 8 px under the ledge and
## 72 px under the tower's threshold: a turn of V1 later than about 0.35 world
## seconds (R lost to the drain) leaves F short of the jump (card: «~0.3 s»).
const T_LOWER_PX := 8.0
## The floats: FM four cells wide in the middle of M (1.5 cells to each wall),
## F three cells, the whole width of T.
const FLOAT_M_CELLS := Vector2(17.5, 4.0)
const FLOAT_T_CELLS := Vector2(24.5, 3.0)
## The grate of R by its left wall (V1 beside it), the pipes into M and T at
## their left walls.
const R_OUTLET_INSET := 40.0
const M_OUTLET_INSET := 24.0
const T_OUTLET_INSET := 20.0
## The bare stems: S1 on the walkway at R's edge, S2 on the ledge; the wheel
## lies on the ledge right of S2 (all in room px, on the floor).
const S1_AT := Vector2(720.0, 512.0)
const S2_AT := Vector2(1376.0, 512.0)
const WHEEL_AT := Vector2(1448.0, 512.0)
## Pumps in room px: P1 under R, P2 under the ledge.
const P1_AT := Vector2(360.0, 832.0)
const P2_AT := Vector2(1376.0, 880.0)
## M's outlet by its right wall, the riser to T inside the ledge.
const M_RIGHT_INSET := 24.0
const RISER_X := 1440.0
## The pipes run inside the ground; y of the stubs over M and T (the tank's
## look draws a stub 18 px over its full surface).
const BOTTOM_Y := 1088.0
const DRAIN_LINE_Y := 992.0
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
	var stair_cells := Rect2i()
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
				"s":
					stair_cells = Rect2i(cell, Vector2i.ONE) if stair_cells.size == Vector2i.ZERO else stair_cells.expand(cell + Vector2i.ONE)
				"E":
					exit_cells = Rect2i(cell, Vector2i.ONE) if exit_cells.size == Vector2i.ZERO else exit_cells.expand(cell + Vector2i.ONE)

	# The Night shop world as in levels 01, 03 and 06: the blockout tiles stay
	# the collision and are hidden; the look is data, `world` in levels.json.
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

	# The flight out of R: from its bottom up to the walkway, top on the right.
	var stairs := Stairs.new()
	stairs.name = "Stairs"
	stairs.cells = stair_cells
	stairs.descends_right = false
	_own(root, stairs)

	# R and M start full, T empty: P2 drains M down the drain in front of her
	# (S2 «to the drain»); the pumps move the water (they stand after the
	# tanks, see WaterPump).
	var brim := float(BRIM_ROW * CELL)
	var tank_r := _add_water(root, "tank_r", TANK_R_COLUMNS, brim, TANK_R_FLOOR_ROW, Water.LEVEL_MAX, -1, -1)
	var tank_m := _add_water(root, "tank_m", TANK_M_COLUMNS, brim + FLOAT_RIDE_PX, TANK_M_FLOOR_ROW, Water.LEVEL_MAX, 1, -1)
	_add_float(root, tank_m, "Bridge", FLOAT_M_CELLS)
	var tank_t := _add_water(root, "tank_t", TANK_T_COLUMNS, brim + FLOAT_RIDE_PX + T_LOWER_PX, TANK_T_FLOOR_ROW, 0, 1, -1)
	_add_float(root, tank_t, "Lift", FLOAT_T_CELLS)

	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)

	# The pipes are drawn over the ground, the only signs of the level.
	var r_grate := Vector2(TANK_R_COLUMNS.x * CELL + R_OUTLET_INSET, tank_r.position.y)
	var m_stub := Vector2(TANK_M_COLUMNS.x * CELL + M_OUTLET_INSET, tank_m.position.y - tank_m.size.y - 9.0)
	var m_bottom := Vector2(float(TANK_M_COLUMNS.y * CELL) - M_RIGHT_INSET, tank_m.position.y)
	var t_stub := Vector2(TANK_T_COLUMNS.x * CELL + T_OUTLET_INSET, tank_t.position.y - tank_t.size.y - 9.0)
	var walkway_x := float(TANK_M_COLUMNS.x * CELL) - 16.0
	# P1 waits for S1: R into M. P2 runs from the start: M down the drain
	# while S2 stands off, into T once the wheel turned it.
	var pump_1 := _add_pump(root, "pump_1", "Pump1", P1_AT, "tank_r", "tank_m", "", false,
		[r_grate, Vector2(r_grate.x, P1_AT.y), P1_AT],
		[P1_AT, Vector2(walkway_x, P1_AT.y), Vector2(walkway_x, m_stub.y), m_stub],
		[],
		Vector2(0.0, -60.0))
	var pump_2 := _add_pump(root, "pump_2", "Pump2", P2_AT, "tank_m", "tank_t", "s2", true,
		[m_bottom, Vector2(m_bottom.x, P2_AT.y), P2_AT],
		[P2_AT, Vector2(RISER_X, P2_AT.y), Vector2(RISER_X, t_stub.y), t_stub],
		[P2_AT, Vector2(P2_AT.x, BOTTOM_Y)],
		Vector2(0.0, -60.0))
	pump_2.source_per_target = 2
	assert(pump_1 != null)

	var s1 := _add_lever(root, "s1", "StemS1", S1_AT, 1, "pump_1")
	s1.needs_wheel = true
	var s2 := _add_lever(root, "s2", "StemS2", S2_AT, 1, "")
	s2.needs_wheel = true
	var wheel: ValveWheel = (load("res://objects/valve_wheel.tscn") as PackedScene).instantiate()
	wheel.name = "Wheel"
	wheel.object_id = "wheel"
	wheel.stem_ids = PackedStringArray(["s1", "s2"])
	wheel.position = WHEEL_AT
	_own(root, wheel)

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
