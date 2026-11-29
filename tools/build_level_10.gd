extends SceneTree
## Builds level 10 «Partner» `levels/level_10.tscn` (card
## docs/levels/05_new.md, D230): two screens, 30x34 cells, the shop below
## (rows 17-33) and the shaft over it (rows 0-16), one time for both.
##
## She works the crane from the desk by the entrance: lever H lifts the
## yellow beam up through the slot in the shop's ceiling, lever T drives the
## trolley into the shut gate Z: the strike starts the collapse. Stone K
## falls off its console into the pool and opens the exit door high on the
## right (the door follows K); stone S falls off its ledge over the door down
## the drain, or onto the beam if it stands by the door. Plate P by the
## entrance holds Z; stepped on under Shift while K falls below the beam, it
## opens Z in the past and the trolley carries the beam to the door. She
## dives to K, Shift carries her up on it, she steps off onto the beam by the
## gate, lets go, and the crane replays her work and carries her to the door.
##
## All the moving parts are one recorded object, `PartnerCrane` (rules in
## core/partner_plan.gd); the numbers of time are `partner` of the level's
## entry in data/levels.json.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_10.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 'E' the exit zone (the doorway in the right wall).

const CELL := 64
const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_10.tscn"
const LEVEL_ID := "level_10"

const MAP := [
	"##############################",
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................E",
	"#............................E",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#########....####....#####...#",
	"#########....####....#####...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#........................#...#",
	"#S.......................#...#",
	"################.....#####...#",
	"################.....#####...#",
	"################.....#####...#",
	"################.....#####...#",
	"##########################...#",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 27, 1, 2)
## The rail under the roof (its top), its ends; the trolley's size (cells).
const RAIL_Y := 2.25
const RAIL_X := Vector2(9.0, 29.0)
const TROLLEY := Vector2(2.0, 0.6)
## Trolley centre at the start, and at the spring stop by the door.
const TROLLEY_START := 11.0
const TROLLEY_END := 26.5
## The gate Z on the rail (cells: left, width); it hangs from the roof down
## past the trolley.
const GATE_X := Vector2(16.0, 0.4)
## The beam (cells), its top with the hook up and down, the slot's top.
const BEAM := Vector2(4.0, 0.5)
const HOOK_UP_ROW := 9.0
const HOOK_DOWN_ROW := 25.0
const SLOT_TOP_ROW := 15.0
## K on its console (left, top, width, height) and its top on the bottom.
const K_RECT := Rect2(17.5, 6.0, 2.5, 1.5)
const K_BOTTOM_ROW := 31.5
## S on its ledge (left, top, width, height): its top 0.75 cells under the
## sill once it lies on the beam by the door.
const S_RECT := Rect2(27.0, 3.75, 1.5, 1.25)
## The exit door's slab in the doorway (cells).
const DOOR := Rect2(29.0, 5.0, 1.0, 2.0)
## The pool (columns [16, 21)), its bottom row and its surface.
const POOL_COLUMNS := Vector2i(16, 21)
const POOL_BOTTOM_ROW := 33.0
const POOL_SURFACE_ROW := 29.2
## Plate P (centre column, width), levers H and T, the desk lamp, the gauge.
const PLATE := Vector2(4.0, 2.0)
const FLOOR_ROW := 29.0
const LEVER_H := Vector2(6.5, 29.0)
const LEVER_T := Vector2(7.5, 29.0)
const DESK_LAMP := Vector2(7.0, 27.4)
const GAUGE := Rect2(1.15, 22.6, 1.7, 1.7)


func _initialize() -> void:
	var root := Node2D.new()
	root.name = "Level10"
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

	# The Night shop world as in levels 01 and 09: the blockout tiles stay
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

	var crane := PartnerCrane.new()
	crane.name = "Crane"
	crane.object_id = "crane"
	var half := TROLLEY.x * CELL / 2.0
	var gate_left := GATE_X.x * CELL
	var gate_right := (GATE_X.x + GATE_X.y) * CELL
	crane.geometry = {
		"x_start": int(TROLLEY_START * CELL),
		"x_gate": int(gate_left - half),
		"x_gate_right": int(gate_right + half),
		"x_end": int(TROLLEY_END * CELL),
		"trolley_half": int(half),
		"gate_left": gate_left,
		"gate_right": gate_right,
		"beam_size": BEAM * CELL,
		"hy_up": int(HOOK_UP_ROW * CELL),
		"hy_down": int(HOOK_DOWN_ROW * CELL),
		"slot_top": int(SLOT_TOP_ROW * CELL),
		"k_size": K_RECT.size * CELL,
		"k_at_console": K_RECT.position * CELL,
		"k_bottom": int(K_BOTTOM_ROW * CELL),
		"s_size": S_RECT.size * CELL,
		"s_at_ledge": S_RECT.position * CELL,
		"s_lost_y": int(MAP.size() * CELL),
	}
	crane.rail_y = RAIL_Y * CELL
	crane.rail_x = RAIL_X * CELL
	crane.trolley_size = TROLLEY * CELL
	crane.gate_rect = Rect2(gate_left, 2.0 * CELL, GATE_X.y * CELL, (RAIL_Y + TROLLEY.y - 2.0) * CELL + 8.0)
	crane.door_rect = Rect2(DOOR.position * CELL, DOOR.size * CELL)
	crane.console_rect = Rect2((K_RECT.position + Vector2(-0.25, K_RECT.size.y)) * CELL, Vector2(K_RECT.size.x + 0.5, 0.18) * CELL)
	crane.ledge_rect = Rect2(Vector2(S_RECT.position.x - 0.25, S_RECT.end.y) * CELL, Vector2(29.0 - S_RECT.position.x + 0.25, 0.16) * CELL)
	crane.gauge_rect = Rect2(GAUGE.position * CELL, GAUGE.size * CELL)
	crane.desk_lamp = DESK_LAMP * CELL
	crane.exit_path = NodePath("../Exit")
	_own(root, crane)

	# The pool: still water, full; K lies on its bottom, under water.
	var water: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	water.name = "Pool"
	water.object_id = "pool"
	var left := float(POOL_COLUMNS.x * CELL)
	var right := float(POOL_COLUMNS.y * CELL)
	var bottom := POOL_BOTTOM_ROW * CELL
	water.position = Vector2((left + right) / 2.0, bottom)
	water.size = Vector2(right - left, bottom - POOL_SURFACE_ROW * CELL)
	water.level = Water.LEVEL_MAX
	water.powered = false
	water.open_flow = -1
	water.outlet_side = -1
	_own(root, water)

	var plate := TimePlate.new()
	plate.name = "PlateP"
	plate.object_id = "plate_p"
	plate.target_ids = PackedStringArray(["crane"])
	plate.width = PLATE.y * CELL
	plate.label = "Z"
	plate.position = Vector2(PLATE.x * CELL, FLOOR_ROW * CELL)
	_own(root, plate)
	_add_lever(root, "lever_h", "LeverH", LEVER_H, "hook")
	_add_lever(root, "lever_t", "LeverT", LEVER_T, "powered")

	var ground := WorldGround.new()
	ground.name = "WorldGround"
	ground.level_id = LEVEL_ID
	_own(root, ground)
	var light := WorldLight.new()
	light.name = "WorldLight"
	light.level_id = LEVEL_ID
	_own(root, light)

	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = Vector2(exit_cells.size * CELL)
	exit.position = (Vector2(exit_cells.position) + Vector2(exit_cells.size) / 2.0) * CELL
	_own(root, exit)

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


func _add_lever(root: Node, id: String, node_name: String, cell: Vector2, key: String) -> Lever:
	var lever: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	lever.name = node_name
	lever.object_id = id
	lever.target_id = "crane"
	lever.power_key = key
	lever.position = cell * CELL
	_own(root, lever)
	return lever


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
