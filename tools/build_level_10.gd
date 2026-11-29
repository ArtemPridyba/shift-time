extends SceneTree
## Builds level 10 «Partner» `levels/level_10.tscn` (card
## docs/levels/05_new.md, scheme v2, D233): two screens, 30x34 cells, one
## time for both. Up top the crane's hall (rows 2-14), down below the pump
## room (rows 17-28); only the beam rises through the slot between them, and
## the water goes up the pipe on the wall.
##
## Down in the pump room lever H lifts the yellow beam up through the slot;
## the tank beside it is the hook's hydraulics: its water goes up the pipe
## into the crane, its float sinks to the bottom and its hatch opens. In the
## empty tank under Shift the water comes back and the float lifts her to
## the beam; on frame 0 she steps on, lets go, and H pulls itself: the beam
## takes her up. On the gallery lever T drives the empty beam into the shut
## gate Z: the strike shakes stone K off its console onto the hall's floor,
## and the exit door on the platform opens after it. Plate P under Shift
## after K has gone below the beam opens Z in the past, so the beam rides on
## to the door; on the fallen K under Shift she rises back to the console,
## steps onto the beam by Z, lets go, and the crane replays her work and
## takes her to the door. A fall of more than `fatal_fall_cells` kills.
##
## All the moving parts of the crane are one recorded object, `PartnerCrane`
## (rules in core/partner_plan.gd); the numbers of time are `partner` of the
## level's entry in data/levels.json.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_10.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 's' the flight of stairs from the gallery down to the hall's floor, 'E' the
## exit zone (in front of the door on the platform).

const CELL := 64
const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_10.tscn"
const LEVEL_ID := "level_10"

const MAP := [
	"##############################",
	"##############################",
	"#####........................#",
	"#####........................#",
	"#####........................#",
	"#####........................#",
	"#####........................#",
	"#####......................EE#",
	"#####......................EE#",
	"#####......................###",
	"#####......................###",
	"#####....####ssss..........###",
	"#####....####ssss..........###",
	"#####....####ssss..........###",
	"#####....####ssss..........###",
	"#####....#####################",
	"#####....#####################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#............#################",
	"#S...........#################",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 27, 1, 2)
## The rail under the roof (its top), its ends; the trolley's size (cells).
const RAIL_Y := 2.25
const RAIL_X := Vector2(5.0, 27.5)
const TROLLEY := Vector2(2.0, 0.6)
## Trolley centre at the start (over the slot), and at the spring stop by the
## door; against the gate it stops with its right side on the gate.
const TROLLEY_START := 7.0
const TROLLEY_END := 24.5
## The gate Z on the rail (cells: left, width); it hangs from the roof down
## past the trolley.
const GATE_X := Vector2(19.0, 0.4)
## The beam (cells), its top with the hook up and down; the gallery's top:
## the beam must be above it to ride.
const BEAM := Vector2(4.0, 0.5)
const HOOK_UP_ROW := 9.0
const HOOK_DOWN_ROW := 23.0
const GALLERY_ROW := 11.0
## K on its console (left, top, width, height): its right side stays far
## enough from the platform that no jump from it reaches it (D233 notes).
const K_RECT := Rect2(20.5, 6.0, 2.0, 1.25)
## The hall's floor (its top), the pump room's floor.
const HALL_FLOOR_ROW := 15.0
const PUMP_FLOOR_ROW := 29.0
## The tank by the slot: its left wall (left x, width, top row), the hatch at
## its foot (top row), its inside to the room's wall (columns), the water's
## full surface, and the float (centre column, width).
const TANK_WALL := Vector3(9.6, 0.3, 24.0)
const HATCH_TOP_ROW := 27.4
const TANK_INSIDE := Vector2(9.9, 13.0)
const TANK_FULL_ROW := 24.4
const FLOAT_CELLS := Vector2(11.85, 2.2)
## Levers H (pump room) and T (gallery), plate P (centre column, width).
const LEVER_H := Vector2(3.5, 29.0)
const LEVER_T := Vector2(11.5, 11.0)
const PLATE := Vector2(18.0, 2.0)
## The crane's glass tank on the back wall over the gallery (look only), and
## the pipe from the tank below up to it (cells).
const CISTERN := Rect2(10.0, 3.5, 2.5, 3.0)
const PIPE := [Vector2(12.7, 24.4), Vector2(12.7, 13.6), Vector2(13.6, 13.6), Vector2(13.6, 8.0), Vector2(12.0, 8.0), Vector2(12.0, 6.5)]
## Where the rod from K's console meets the door's wheel (cells).
const DOOR_POINT := Vector2(28.0, 7.4)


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

	# The flight from the gallery down to the hall's floor, top on the left.
	var stairs := Stairs.new()
	stairs.name = "Stairs"
	stairs.cells = stair_cells
	stairs.descends_right = true
	_own(root, stairs)

	# The tank: still water, full; the crane drives its level from the hook.
	var tank: Water = (load("res://objects/water.tscn") as PackedScene).instantiate()
	tank.name = "Tank"
	tank.object_id = "tank"
	var left := TANK_INSIDE.x * CELL
	var right := TANK_INSIDE.y * CELL
	var bottom := PUMP_FLOOR_ROW * CELL
	tank.position = Vector2((left + right) / 2.0, bottom)
	tank.size = Vector2(right - left, bottom - TANK_FULL_ROW * CELL)
	tank.level = Water.LEVEL_MAX
	tank.powered = false
	tank.open_flow = -1
	tank.outlet_side = 1
	_own(root, tank)
	var float_body: WaterFloat = (load("res://objects/water_float.tscn") as PackedScene).instantiate()
	float_body.name = "Float"
	float_body.width = FLOAT_CELLS.y * CELL
	float_body.position = Vector2(FLOAT_CELLS.x * CELL - tank.position.x, 0.0)
	tank.add_child(float_body)
	float_body.owner = root
	var wall := _wall(Rect2(TANK_WALL.x * CELL, TANK_WALL.z * CELL, TANK_WALL.y * CELL, (HATCH_TOP_ROW - TANK_WALL.z) * CELL))
	wall.name = "TankWall"
	_own(root, wall)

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
		"clear_y": int(GALLERY_ROW * CELL),
		"k_size": K_RECT.size * CELL,
		"k_at_console": K_RECT.position * CELL,
		"k_bottom": int(HALL_FLOOR_ROW * CELL - K_RECT.size.y * CELL),
	}
	crane.rail_y = RAIL_Y * CELL
	crane.rail_x = RAIL_X * CELL
	crane.trolley_size = TROLLEY * CELL
	crane.gate_rect = Rect2(gate_left, 2.0 * CELL, GATE_X.y * CELL, (RAIL_Y + TROLLEY.y - 2.0) * CELL + 8.0)
	crane.console_rect = Rect2((K_RECT.position + Vector2(-0.25, K_RECT.size.y)) * CELL, Vector2(K_RECT.size.x + 0.5, 0.18) * CELL)
	crane.tank_id = "tank"
	crane.cistern_rect = Rect2(CISTERN.position * CELL, CISTERN.size * CELL)
	var pipe := PackedVector2Array()
	for point: Vector2 in PIPE:
		pipe.append(point * CELL)
	crane.pipe = pipe
	crane.door_point = DOOR_POINT * CELL
	_own(root, crane)

	# The hatch at the tank's foot: open while the tank is nearly empty (it
	# watches the tank, after the crane has poured it). It slides up into the
	# wall over it, so closing it comes down from above and the world waits
	# while she stands in the doorway (a blade rising from the floor would
	# push her up into the wall).
	var hatch: WaterGate = (load("res://objects/water_gate.tscn") as PackedScene).instantiate()
	hatch.name = "Hatch"
	hatch.object_id = "hatch"
	hatch.watch_id = "tank"
	var hatch_h := (PUMP_FLOOR_ROW - HATCH_TOP_ROW) * CELL
	hatch.height = hatch_h
	hatch.width = TANK_WALL.y * CELL
	hatch.travel = hatch_h
	hatch.position = Vector2((TANK_WALL.x + TANK_WALL.y / 2.0) * CELL, PUMP_FLOOR_ROW * CELL - hatch_h / 2.0)
	_own(root, hatch)

	var plate := TimePlate.new()
	plate.name = "PlateP"
	plate.object_id = "plate_p"
	plate.target_ids = PackedStringArray(["crane"])
	plate.width = PLATE.y * CELL
	plate.label = "Z"
	plate.position = Vector2(PLATE.x * CELL, HALL_FLOOR_ROW * CELL)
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

	# The way out: the pressure door in the back wall on the platform; it
	# follows the crane (K's fall), and locks the zone until it is open.
	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = Vector2(exit_cells.size * CELL)
	exit.position = (Vector2(exit_cells.position) + Vector2(exit_cells.size) / 2.0) * CELL
	_own(root, exit)
	var door := ExitDoor.new()
	door.name = "ExitDoor"
	door.position = Vector2(0.0, exit.size.y / 2.0)
	door.follow_path = NodePath("../../Crane")
	exit.add_child(door)
	door.owner = root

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


## A thin wall of iron (the tank's left side over the hatch), in room px.
func _wall(rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	var look := Polygon2D.new()
	look.name = "Look"
	look.color = Color("#4a5058")
	var h := rect.size / 2.0
	look.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	body.add_child(look)
	return body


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
	for sub in child.get_children():
		if sub.owner == null:
			sub.owner = root
