extends SceneTree
## Builds level 10 «Partner» v3 «Пуск» `levels/level_12.tscn` (card
## docs/levels/05_new.md, D244). The scene is `level_12` until v3 replaces
## v2 in `level_10` (a separate decision, D-question in docs/decisions.md);
## it stays out of the level list (`"listed": false`) while it is built.
##
## Two floors of one time, 52x34 cells: up top the crane's hall (rows 2-14),
## down below the boiler room (rows 17-30); between them only the shafts of
## the crane, the pan and the cage. The layout is data shared with the scheme,
## tools/level_12_layout.json.
##
## Session 1 of task С8 builds the walls and floors, the start in cage L, the
## exit on the platform and grey labelled markers where the parts will stand;
## the parts themselves come in the next sessions.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_12.gd

const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_12.tscn"
const LEVEL_ID := "level_12"
## The layout, next to this script (outside the Godot project).
const LAYOUT_FILE := "../tools/level_12_layout.json"

## Marker look: a grey box with its letter, never solid.
const MARKER_FILL := Color(0.55, 0.57, 0.6, 0.35)
const MARKER_EDGE := Color(0.8, 0.82, 0.86, 0.8)
const LINE_COLOURS := {
	"rails": Color(0.75, 0.7, 0.6, 0.8),
	"standpipe": Color(0.35, 0.55, 0.75, 0.8),
	"pipe_to_c": Color(0.35, 0.55, 0.75, 0.8),
	"pipe_z": Color(0.35, 0.55, 0.75, 0.8),
	"pipe_z_down": Color(0.35, 0.55, 0.75, 0.8),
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
	var rails: Dictionary = parts_data["rails"]
	for key: String in rails:
		_line(root, markers, "Rail_" + key, rails[key], cell, LINE_COLOURS["rails"], 6.0)
	for key: String in ["standpipe", "pipe_to_c", "pipe_z", "pipe_z_down", "cable", "rod_u"]:
		_line(root, markers, key.capitalize().replace(" ", ""), parts_data[key], cell, LINE_COLOURS[key], 4.0)
	for floor_name: String in ["hall", "boiler"]:
		var floor_parts: Dictionary = parts_data[floor_name]
		for key: String in floor_parts:
			if key.begins_with("_"):
				continue
			var part: Dictionary = floor_parts[key]
			_marker(root, markers, "%s_%s" % [floor_name.capitalize(), key], key, part["rect"], cell)

	# The way out: the door in the back wall of the platform over the cage's
	# shaft (it opens when she comes, until the door follows the current).
	var exit: ExitZone = (load("res://objects/exit_zone.tscn") as PackedScene).instantiate()
	exit.size = Vector2(exit_cells.size * cell)
	exit.position = (Vector2(exit_cells.position) + Vector2(exit_cells.size) / 2.0) * cell
	_own(root, exit)
	var door := ExitDoor.new()
	door.name = "ExitDoor"
	door.position = Vector2(0.0, exit.size.y / 2.0)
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
