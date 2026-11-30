extends SceneTree
## Builds level 11 «Gear» `levels/level_11.tscn` (card docs/levels/09_gear.md,
## D252): a playtest variant of level 02 «Dive» (scene level_09) in the free
## slot 09. Shift has three jobs: show the cause, bring the water back to lift
## her off the bottom, carry a thing into the past.
##
## She walks out of a doorway on the left. Before her the full tank R with a
## float FR over its whole width (she never falls into the water); under the
## entrance floor nothing: a narrow slot by R's left wall. A long floor with the drain
## lever V1 (pump P1, R down the drain) and the lift pump P (R into T); the
## deep tank T with the lift F; the exit high in the tower on the right.
## In the prelude P drives R into T and F rises; the loose gear of P is
## knocked out by the pressure, flies into R and sinks into the slot; without
## it the water runs back and F sinks. She drains R and rides FR down to the
## bottom, takes the gear from the slot, and under Shift the water lifts her up again with
## the gear in her hands; at frame 0 she puts it in firmly and rides F up.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_11.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 'E' the exit zone (centred on its cells). Tanks, floats, pumps, the lever
## and the gear are placed by the constants below; the numbers (how fast the
## pumps run, when the gear flies out) are in data/levels.json.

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
	"#S........................####",
	"####.......############...####",
	"####.......############...####",
	"####.......############...####",
	"#######################...####",
	"#######################...####",
	"#######################...####",
	"#######################...####",
	"##############################",
	"##############################",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 6, 1, 2)
## The floors' top: the tanks have their brim here.
const BRIM_ROW := 8
## Tank R: columns [4, 11), floor on row 11 (three cells: FR on the bottom
## lies beyond a jump below the brim). Tank T [23, 26), floor on row 15.
const TANK_R_COLUMNS := Vector2i(4, 11)
const TANK_R_FLOOR_ROW := 11
const TANK_T_COLUMNS := Vector2i(23, 26)
const TANK_T_FLOOR_ROW := 15
const FLOAT_RIDE_PX := 24.0
## T full stands this much lower still: F full is 8 px under the floor and
## 72 px under the tower's threshold, a jump up (as in level 09).
const T_LOWER_PX := 8.0
## FR covers R but for a slot of 40 px at its left wall and 8 px at its
## right one: she (44 px) cannot fall into the water, the gear (36 px) sinks
## into the slot. Drained, she reaches it from FR; full, it is too deep.
const FLOAT_R_WIDTH := 400.0
const FLOAT_R_SHIFT := 16.0
const FLOAT_T_CELLS := Vector2(24.5, 3.0)
## The drain lever on the floor right of R.
const V1_AT := Vector2(736.0, 512.0)
## Pumps in room px: P1 (the drain) under R, P (the lift pump) on the floor
## by T, its hub at the gear's centre.
const P1_AT := Vector2(360.0, 832.0)
const P_AT := Vector2(1392.0, 488.0)
## The socket: the gear's foot when it sits in P (its centre on P's hub).
const SOCKET := Vector2(1392.0, 506.0)
## The arc of the knock-out: up out of P, over the floor and R, down into
## the slot at R's left wall, onto its bottom.
const GEAR_PATH := [Vector2(1392.0, 506.0), Vector2(1310.0, 380.0), Vector2(1080.0, 300.0), Vector2(760.0, 330.0),
	Vector2(480.0, 400.0), Vector2(300.0, 470.0), Vector2(276.0, 540.0), Vector2(276.0, 704.0)]
const R_OUTLET_INSET := 40.0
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

	# The Night shop world: the blockout tiles stay the collision and are
	# hidden; the look is data, `world` in levels.json.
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

	# R starts full, T empty; the pumps move the water (they stand after the
	# tanks, see WaterPump).
	var brim := float(BRIM_ROW * CELL)
	var tank_r := _add_water(root, "tank_r", TANK_R_COLUMNS, brim + FLOAT_RIDE_PX, TANK_R_FLOOR_ROW, Water.LEVEL_MAX, -1, -1)
	var riser: WaterFloat = (load("res://objects/water_float.tscn") as PackedScene).instantiate()
	riser.name = "Riser"
	riser.width = FLOAT_R_WIDTH
	riser.position = Vector2(FLOAT_R_SHIFT, 0.0)
	tank_r.add_child(riser)
	riser.owner = root
	var tank_t := _add_water(root, "tank_t", TANK_T_COLUMNS, brim + FLOAT_RIDE_PX + T_LOWER_PX, TANK_T_FLOOR_ROW, 0, 1, -1)
	_add_float(root, tank_t, "Lift", FLOAT_T_CELLS)

	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)

	# The pipes are drawn over the ground, the only signs of the level.
	var r_grate := Vector2(TANK_R_COLUMNS.x * CELL + R_OUTLET_INSET, tank_r.position.y)
	var r_out := Vector2(float(TANK_R_COLUMNS.y * CELL) - 24.0, tank_r.position.y)
	var t_in := Vector2(TANK_T_COLUMNS.x * CELL + T_INLET_INSET, tank_t.position.y - tank_t.size.y - 9.0)
	_add_pump(root, "pump_drain", "PumpDrain", P1_AT, "tank_r", "", "", false,
		[r_grate, Vector2(r_grate.x, P1_AT.y), P1_AT],
		[],
		[P1_AT, Vector2(P1_AT.x, BOTTOM_Y)],
		Vector2(0.0, -60.0))
	var lift_pump := _add_pump(root, "pump_main", "PumpMain", P_AT, "tank_r", "tank_t", "", true,
		[r_out, Vector2(r_out.x, 800.0), Vector2(P_AT.x, 800.0), P_AT],
		[P_AT, Vector2(1450.0, P_AT.y), Vector2(1450.0, t_in.y), t_in],
		[],
		Vector2(0.0, -64.0))
	lift_pump.gear_id = "gear"

	_add_lever(root, "v1", "LeverV1", V1_AT, 0, "pump_drain")

	var gear: PumpGear = (load("res://objects/pump_gear.tscn") as PackedScene).instantiate()
	gear.name = "Gear"
	gear.object_id = "gear"
	gear.pump_id = "pump_main"
	gear.socket = SOCKET
	gear.path = PackedVector2Array(GEAR_PATH)
	gear.position = SOCKET
	_own(root, gear)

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
