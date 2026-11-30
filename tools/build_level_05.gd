extends SceneTree
## Builds level 05 `levels/level_05.tscn` «Crane» (card docs/levels/05.md,
## D238): one screen of 30x17 cells in the Night shop, a puzzle that starts
## from its effect.
##
## Before she comes in, the empty crane at the upper right rides down its
## rail and the explosion flares up. Two burning scraps fly from it: one onto
## the end of rope A, which runs along the roof to the slab over the exit
## door on the ledge at the left; one onto rope B, which holds the bridge
## over the pit. The fire sensor sees the fire and the water goes where the
## two-way valve on the gallery points: onto A. A is put out just before the
## door, the slab stays; B burns through and the bridge drops into the pit.
##
## Under Shift it all goes back. Turning the valve to B in the past is
## interference: in the new branch the rain saves B and A burns through, the
## slab drops into its slot, and she walks over the bridge to the door.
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
	"#............................#",
	"#............................#",
	"#............................#",
	"######.........###...........#",
	"######.........###...........#",
	"######.........###...........#",
	"######.........###...........#",
	"######.........###...........#",
	"######.........###..........S#",
	"######.........###############",
	"######.........###############"
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(28, 13, 1, 2)
## The stairs from the entrance floor up to the gallery: top at the left.
const STAIR_CELLS := Rect2i(18, 9, 8, 6)
## The two-way valve on the gallery (cells: x, the floor's row): off sends
## the water to A, on to B.
const VALVE := Vector2(16.0, 9.0)
## The bridge over the pit: its deck's top middle at rest (cells), its width,
## and how far it drops once rope B has burnt (down, out of the room).
const BRIDGE := Vector2(10.5, 9.0)
const BRIDGE_WIDTH := 9.0
const BRIDGE_DROP := 8.5
## The exit zone on the ledge (cells) with the pressure door and its beacon
## (as in levels 02 and 03), and the gate across the ledge in front of it:
## standing on the floor, and how far it flies up once rope A has burnt.
const EXIT := Rect2(1.0, 6.0, 2.0, 3.0)
const BEACON_FROM_DOOR := Vector2(-40.0, -118.0)
const GATE := Rect2(4.0, 6.2, 0.6, 2.8)
const GATE_RISE := 2.9
## The ropes from the end the scrap lights to the end that holds (cells): A
## along the roof over the sprinkler pipes, then down through rain A to a
## cleat on the floor and to the gate's foot (it ties the gate down); B from
## its cleat under the roof down to the bridge.
const ROPE_A: Array[Vector2] = [Vector2(16.5, 2.4), Vector2(5.0, 2.4), Vector2(5.0, 8.7), Vector2(4.6, 8.7)]
const ROPE_B: Array[Vector2] = [Vector2(12.0, 2.7), Vector2(12.0, 9.0)]
## The sprinklers: the pipe's middle (cells), its length; the rain falls to
## the ledge's floor and to the bridge.
const SPRINKLER_A := Vector2(3.5, 3.2)
const SPRINKLER_B := Vector2(12.0, 3.2)
const SPRINKLER_LENGTH := 5.0
const RAIN_TO_ROW := 9.0
## The mains from the valve (cells): the riser to the junction, the branch to
## A (valve off) and to B (valve on); the fire sensor and what it watches.
const RISER: Array[Vector2] = [Vector2(16.0, 8.4), Vector2(16.0, 4.4)]
const BRANCH_A: Array[Vector2] = [Vector2(16.0, 4.4), Vector2(6.6, 4.4), Vector2(6.6, 3.2), Vector2(6.0, 3.2)]
const BRANCH_B: Array[Vector2] = [Vector2(16.0, 4.4), Vector2(16.0, 3.2), Vector2(14.5, 3.2)]
const SENSOR := Vector2(7.8, 3.3)
const SENSOR_WATCH: Array[Vector2] = [Vector2(5.0, 6.0), Vector2(12.0, 6.0)]
## The crane's load where it waits at the upper right (cells: x, top row,
## width, height), how far it rides down its rail, and the rail above it.
## The explosion (`collapse.blast` in the data) throws the scraps from
## `BLAST` to the ropes' lit ends.
const CRANE := Rect2(19.0, 4.0, 3.0, 0.4)
const CRANE_TRAVEL := Vector2(5.0, 2.5)
const SLING_CELLS := 2.0
const BLAST := Vector2(22.5, 5.0)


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

	var stairs := Stairs.new()
	stairs.name = "Stairs"
	stairs.cells = STAIR_CELLS
	stairs.descends_right = true
	_own(root, stairs)

	# The collapse (D144, D215): only the crane and its explosion here.
	var collapse := Collapse.new()
	collapse.name = "Collapse"
	collapse.crane_rect = Rect2(CRANE.position * CELL, CRANE.size * CELL)
	collapse.crane_travel = CRANE_TRAVEL * CELL
	collapse.sling_px = SLING_CELLS * CELL
	_own(root, collapse)

	# The ropes go before what they hold and before the sprinklers that watch
	# them: a slab, a bridge and a sensor read their rope in the same tick.
	var rope_a := _rope(root, "RopeA", "rope_a", ROPE_A)
	_rope(root, "RopeB", "rope_b", ROPE_B)

	var valve: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	valve.name = "Valve"
	valve.object_id = "valve"
	valve.look = 1
	valve.position = VALVE * CELL
	_own(root, valve)
	_sprinkler(root, "SprinklerA", "sprinkler_a", SPRINKLER_A, false)
	_sprinkler(root, "SprinklerB", "sprinkler_b", SPRINKLER_B, true)

	var bridge := RopeBridge.new()
	bridge.name = "Bridge"
	bridge.object_id = "bridge"
	bridge.rope_id = "rope_b"
	bridge.width = BRIDGE_WIDTH * CELL
	bridge.travel_px = -BRIDGE_DROP * CELL
	bridge.position = BRIDGE * CELL
	_own(root, bridge)

	var slab := RopeSlab.new()
	slab.name = "Slab"
	slab.object_id = "slab"
	slab.rope_id = rope_a.object_id
	slab.gate_rect = Rect2(GATE.position * CELL, GATE.size * CELL)
	slab.rise_px = GATE_RISE * CELL
	_own(root, slab)

	var mains := ValvePipes.new()
	mains.name = "Mains"
	mains.riser = _px(RISER)
	mains.branch_off = _px(BRANCH_A)
	mains.branch_on = _px(BRANCH_B)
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


func _px(cells: Array[Vector2]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for c in cells:
		points.append(c * CELL)
	return points


func _rope(root: Node, node_name: String, id: String, cells: Array[Vector2]) -> FireRope:
	var rope := FireRope.new()
	rope.name = node_name
	rope.object_id = id
	var points := PackedVector2Array()
	for c in cells:
		points.append(c * CELL)
	rope.points = points
	rope.ember_from = BLAST * CELL
	_own(root, rope)
	return rope


func _sprinkler(root: Node, node_name: String, id: String, at: Vector2, valve_on: bool) -> void:
	var sprinkler := Sprinkler.new()
	sprinkler.name = node_name
	sprinkler.object_id = id
	sprinkler.rope_sensor_ids = PackedStringArray(["rope_a", "rope_b"])
	sprinkler.valve_id = "valve"
	sprinkler.valve_on = valve_on
	sprinkler.size = Vector2(SPRINKLER_LENGTH, RAIN_TO_ROW - at.y) * CELL
	sprinkler.position = at * CELL
	_own(root, sprinkler)


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
