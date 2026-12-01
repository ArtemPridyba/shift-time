extends SceneTree
## Builds level 03 «Нить» `levels/level_03.tscn` (card docs/levels/03.md,
## D177, D178, scheme v3 D193, scheme v4 D236): one screen, 30x17 cells.
##
## The hero walks out of a doorway onto the left floor. Beyond it a pit too
## wide to jump; a board on a hinge at its edge, raised and lowered by a winch
## under the roof: lying, it is a bridge to the lower floor on the right;
## upright, it closes the way. Right of the pit the lift: a second cage with a
## counterweight, tied down at the floor by a rope that hangs across the pit
## under the bridge to a cleat on a bollard on the entrance floor, at the
## height of a torch in her hands (D236): the torch is taken right of the
## pit, so it reaches the cleat only over the bridge, that is in the past,
## and she must come back over it to the lift before she lets go. The torch
## burns at the only gas burner, on the lower floor under the steel
## mezzanine; it lights a torch that went out again. The lit rope burns
## through fast and the weight pulls the lift up to the mezzanine. Over the
## mezzanine the fire detector and its sprinklers guard a stock of wooden
## crates: fire under it, a torch or a burning rope, starts the rain while
## time runs forward; under Shift it sees nothing. Past the rain, by the
## sprinklers' riser, a switch turns the detector off (E); it is recorded, so
## rewinding past the frame it was thrown turns the detector on again: to
## fetch fire from below and come back up by the lift (Shift), it must be
## thrown in the past. Among the crates the cleat of the shaft cage's stop
## rope (D236): lit under an armed
## detector, the rain puts it out; one rain empties the tank and the detector
## lets fire pass until it has filled again. The cage waits at the bottom of
## the shaft and its weight pulls it up to the gallery and the exit once the
## rope has burnt through. The floor under the mezzanine ends at a wall
## before the shaft.
##
## Run from the repository root after build_blockout.gd made the tile set:
##   godot --headless --path game --script $PWD/tools/build_level_03.gd
##
## Map legend: '#' block, '.' empty, 'S' spawn point (inside the entrance),
## 'E' the exit zone (centred on its cells). The pit is open to the bottom: a
## fall is death (D135). The board, the lift, the mezzanine, the ropes, the
## torch, the burners, the sprinkler and the cage are placed by the constants
## below.

const CELL := 64
const TILESET_RES := "res://levels/blockout/blockout_tileset.tres"
const SCENE_PATH := "res://levels/level_03.tscn"
const LEVEL_ID := "level_03"

const MAP := [
	"##############################",
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#..........................EE#",
	"#..........................EE#",
	"#..........................###",
	"#..........................###",
	"#..........................###",
	"#.......................#..###",
	"#.......................#..###",
	"#S......................#..###",
	"#########.....###########..###",
	"#########.....################",
	"#########.....################",
	"#########.....################",
]

## The doorway the hero walks out of (decoration only), in cells.
const ENTRANCE_CELLS := Rect2i(1, 11, 1, 2)
## The board's hinge: the left edge of the pit on the floor (column 9, row 13).
const HINGE := Vector2(9 * 64, 13 * 64)
## Lying, the board reaches this far onto the right bank.
const BOARD_PX := 373.0
## The mezzanine: its top on row 10 from the lift to the shaft (columns 17-24).
const MEZZANINE := Rect2(17 * 64, 10 * 64, 8 * 64, 24)
## The lift: a counterweight cage two cells wide (columns 15-16), its floor
## flush with the floor, up to the mezzanine's top; its pulley under the roof.
const LIFT_AT := Vector2(16 * 64, 13 * 64)
const LIFT_TRAVEL := 3 * 64
const LIFT_PULLEY_Y := 2.6 * 64
## The lift's rope (D236): from its cleat on a bollard on the entrance floor
## near the pit (its lit end at the height of a torch in her hands), down to
## the pit's edge, hanging across the pit under the bridge, and over the far
## bank to the lift's floor: in sight all the way, the bridge lying or
## upright. Lit there, the fire runs to the lift and the lift goes.
const LIFT_CLEAT := Vector2(8.0 * 64, 11.8 * 64)
## How deep the rope hangs under the floor in the middle of the pit, pixels.
const LIFT_ROPE_SAG := 70.0
## The torch's gas burner on the lower floor under the mezzanine, the only
## one (D236): it gives the torch and lights a torch that went out again.
const LOW_BURNER_X := 19.5 * 64
## The winch under the roof: the chain's pulley over the pit and the drum
## over the entrance floor.
const PULLEY := Vector2(11.25 * 64, 2.6 * 64)
const DRUM := Vector2(2.4375 * 64, 6 * 64)
## The cage's stop rope (D236): from its cleat on a post inside the rain, along
## the deck, over the edge down to the cage's floor; lit under an armed
## detector, the rain reaches the fire while it is still on the deck.
## Low on the painted deck (D258), not on its back edge, yet still inside the
## rain, which ends on the deck line.
const STOP_ROPE := [Vector2(21.5 * 64, 8.75 * 64), Vector2(21.5 * 64, 9.98 * 64),
	Vector2(24.97 * 64, 9.98 * 64), Vector2(25.13 * 64, 10.2 * 64), Vector2(25.2 * 64, 12.9 * 64)]
## A torch's foot stands this high over the floor at a burner.
const STAND_PX := 28.0
## The stock the detector guards (decoration, D236): crates on pallets on the
## mezzanine either side of the cage rope's cleat, in cells.
const STOCK_PILES := [Vector2(19.2, 20.9), Vector2(22.2, 23.6)]
## The detector's switch past the rain on the mezzanine, by the riser (cells),
## clear of the painted crates (D258).
const ALARM_SWITCH := Vector2(24.55, 10.0)
## The sprinklers' feed: a riser from the pipe's right end up into the roof.
const RISER_X := 23.85 * 64
## The fire detector and its sprinklers over the mezzanine: the pipe's height
## and the span it watches and rains on (columns 18.5-24, over the cleat).
const PIPE_Y := 4.7 * 64
const RAIN_SPAN := Vector2(18.5 * 64, 24.0 * 64)
## The cage: the middle of the shaft (columns 25-26), its floor on row 13, up
## to the gallery's floor on row 7.
const CAGE_AT := Vector2(26 * 64, 13 * 64)
const CAGE_TRAVEL := 6 * 64
## The beacon over the middle of the painted exit doorway (D258), from the
## door's foot: 15 px over the top of the opening, as in level 02 «Dive».
const BEACON_FROM_DOOR := Vector2(13.0, -202.0)
const MEZZANINE_COLOR := Color("#3a3f46")
const MEZZANINE_EDGE := Color("#5a616b")


func _initialize() -> void:
	var root := Node2D.new()
	root.name = "Level03"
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

	# The Night shop world as in level 01: the blockout tiles stay the
	# collision and are hidden; the look is data, `world` in levels.json.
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

	# The mezzanine: a steel deck on the wall, solid, the sprinklers over it.
	var deck := StaticBody2D.new()
	deck.name = "Mezzanine"
	deck.position = MEZZANINE.get_center()
	var deck_shape := CollisionShape2D.new()
	var deck_box := RectangleShape2D.new()
	deck_box.size = MEZZANINE.size
	deck_shape.shape = deck_box
	deck.add_child(deck_shape)
	_own(root, deck)
	deck_shape.owner = root
	_box(root, "MezzanineLook", MEZZANINE, MEZZANINE_COLOR)
	_box(root, "MezzanineEdge", Rect2(MEZZANINE.position, Vector2(MEZZANINE.size.x, 4.0)), MEZZANINE_EDGE)

	# The ropes go before what they hold: a cage reads its rope in the same tick.
	var floor_y := float(HINGE.y)
	var lift_rope := FireRope.new()
	lift_rope.name = "LiftRope"
	lift_rope.object_id = "lift_rope"
	lift_rope.points = _lift_rope_points(floor_y)
	lift_rope.post_bottom_y = floor_y
	_own(root, lift_rope)
	var stop := FireRope.new()
	stop.name = "StopRope"
	stop.object_id = "stop_rope"
	stop.points = PackedVector2Array(STOP_ROPE)
	stop.post_bottom_y = MEZZANINE.position.y
	_own(root, stop)

	var ramp := WinchRamp.new()
	ramp.name = "Ramp"
	ramp.object_id = "ramp"
	ramp.brake_id = ""
	ramp.position = HINGE
	ramp.length_px = BOARD_PX
	ramp.pulley = PULLEY
	ramp.drum = DRUM
	_own(root, ramp)

	var lift := CounterweightCage.new()
	lift.name = "Lift"
	lift.object_id = "lift"
	lift.rope_id = "lift_rope"
	lift.position = LIFT_AT
	lift.travel_px = LIFT_TRAVEL
	lift.pulley_from_floor = Vector2(0.0, LIFT_PULLEY_Y - LIFT_AT.y)
	_own(root, lift)

	var torch := Torch.new()
	torch.name = "Torch"
	torch.object_id = "torch"
	torch.mounted = true
	torch.lit = true
	torch.burner = true
	# The only burner: it lights a torch that went out again (D236; D220 kept
	# it from that while it stood between the lift and the cleat).
	torch.relights = true
	torch.position = Vector2(LOW_BURNER_X, floor_y - STAND_PX)
	torch.floor_offset_px = STAND_PX
	_own(root, torch)

	var deck_y := MEZZANINE.position.y
	for i in STOCK_PILES.size():
		var span: Vector2 = STOCK_PILES[i]
		var store := StockPile.new()
		store.name = "StockPile%d" % (i + 1)
		store.position = Vector2(span.x * CELL, deck_y)
		store.width_px = (span.y - span.x) * CELL
		store.warning_sign = i == 0
		_own(root, store)
	var switch: Lever = (load("res://objects/lever.tscn") as PackedScene).instantiate()
	switch.name = "AlarmSwitch"
	switch.object_id = "alarm_switch"
	switch.target_id = "sprinkler"
	switch.power_key = "armed"
	switch.on = true
	switch.position = ALARM_SWITCH * CELL
	_own(root, switch)
	_box(root, "SprinklerRiser", Rect2(RISER_X - 4.0, 2.0 * CELL, 8.0, PIPE_Y - 2.0 * CELL), Color("#5a6068"))

	var sprinkler := Sprinkler.new()
	sprinkler.name = "Sprinkler"
	sprinkler.object_id = "sprinkler"
	sprinkler.torch_sensor = true
	sprinkler.size = Vector2(RAIN_SPAN.y - RAIN_SPAN.x, deck_y - PIPE_Y)
	sprinkler.position = Vector2((RAIN_SPAN.x + RAIN_SPAN.y) / 2.0, PIPE_Y)
	# The sheet P-03 riser (D258); the plain one above is the kit's fallback.
	sprinkler.riser_x = RISER_X - sprinkler.position.x
	sprinkler.riser_px = PIPE_Y - 2.0 * CELL
	_own(root, sprinkler)

	var cage := CounterweightCage.new()
	cage.name = "Cage"
	cage.object_id = "cage"
	cage.rope_id = "stop_rope"
	cage.position = CAGE_AT
	cage.travel_px = CAGE_TRAVEL
	cage.pulley_from_floor = Vector2(0.0, 2.6 * CELL - CAGE_AT.y)
	_own(root, cage)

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


## The lift's rope: from the cleat down to the pit's near edge, a sagging
## curve across the pit to its far edge, and along the floor to the lift.
func _lift_rope_points(floor_y: float) -> PackedVector2Array:
	var rope := PackedVector2Array([LIFT_CLEAT])
	var from := HINGE.x
	var to := 14.0 * CELL
	var lip := floor_y - 3.0
	for i in 9:
		var x := lerpf(from, to, float(i) / 8.0)
		var u := (x - (from + to) / 2.0) / ((to - from) / 2.0)
		rope.append(Vector2(x, lip + LIFT_ROPE_SAG * (1.0 - u * u)))
	rope.append(Vector2(15.25 * CELL, lip))
	return rope


## Decoration: a plain rectangle, never recorded.
func _box(root: Node, node_name: String, rect: Rect2, color: Color) -> void:
	var box := ColorRect.new()
	box.name = node_name
	box.color = color
	box.position = rect.position
	box.size = rect.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_own(root, box)


func _own(root: Node, child: Node) -> void:
	root.add_child(child)
	child.owner = root
