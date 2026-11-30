extends RefCounted
## Tests of level 10 «Partner» v3 «Пуск» (card docs/levels/05_new.md, D244),
## built in the scene `level_12` until it replaces v2. Session 1 of task С8:
## the two floors, the history of the whole level, the heights and gaps that
## keep the floors apart and the door's platform out of reach («Как
## проверить», «Раскладка»), and the step off a moving platform without its
## speed, in the whole game.

const LEVEL_PATH := "res://levels/level_12.tscn"
const LEVEL_ID := "level_12"
const CELL := 64.0
## The floors: the hall's rows end over row 15, the boiler room's over row 31.
const HALL_LAST_ROW := 14
const BOILER_FIRST_ROW := 17
## Columns of the shafts through the floor between (the crane's, the pan's).
const CRANE_SHAFT := Vector2i(12, 15)
const PAN_SHAFT := Vector2i(39, 42)

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_level_12_is_two_floors_out_of_the_list() -> void:
	var entry := _entry()
	check(not entry.is_empty(), "level_12 has its entry in levels.json")
	check(entry.get("listed", true) == false, "v3 stays out of the level list while it is built")
	check(is_equal_approx(float(entry.get("fatal_fall_cells", 0.0)), 5.0), "a fall of more than 5 cells kills (card)")
	var room := await _load()
	var blocks: TileMapLayer = room.get_node("Blocks")
	check(blocks.get_used_rect().size == Vector2i(52, 34), "the level is 52x34 cells (%s)" % blocks.get_used_rect().size)
	var spawn: Marker2D = room.get_node("SpawnPoint")
	check(spawn.position.y > BOILER_FIRST_ROW * CELL, "she starts down in the boiler room, in cage L")
	var exit: ExitZone = room.get_node("Exit")
	check(exit.position.y < HALL_LAST_ROW * CELL + CELL and exit.position.x > 48.0 * CELL, "the exit is up on the platform over the cage's shaft")
	await _free(room)


## «История на весь уровень»: the level's own `history_seconds`.
func test_level_12_history_holds_the_whole_level() -> void:
	var entry := _entry()
	var seconds := float(entry.get("history_seconds", 0.0))
	check(seconds >= 300.0, "the history holds at least five minutes (%.0f s)" % seconds)
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var expected := Timeline.capacity_for(Content.time_for_level(entry))
	check(room_time.world.timeline.capacity() == expected, "the room's timeline holds the level's history (%d of %d frames)" % [room_time.world.timeline.capacity(), expected])
	check(expected > Timeline.capacity_for(Content.time()), "longer than the usual history")
	var bad := entry.duplicate(true)
	bad["history_seconds"] = -1
	check(not Content.validate_levels([bad], 20.0).is_empty(), "a negative history_seconds is caught")
	bad["history_seconds"] = Content.MAX_LEVEL_HISTORY_SECONDS + 1
	check(not Content.validate_levels([bad], 20.0).is_empty(), "a history over the limit is caught")
	bad["history_seconds"] = 300
	bad["prelude_seconds"] = 100
	check(Content.validate_levels([bad], 20.0).is_empty(), "a prelude longer than time.json's history fits the level's own")
	await _free(room)


## «Раскладка»: from below there is no way up but the machines; from the
## hall (also standing on the pan or the cradle up top) the door's platform
## is out of reach; on each floor every part she works is reachable.
func test_level_12_floors_and_platform_are_apart() -> void:
	var map := _map()
	var start := Vector2i(46, 30)
	var below := _reach_from(map, [start], {})
	var top_reached := false
	for at: Vector2i in below:
		if at.y <= HALL_LAST_ROW + 2:
			top_reached = true
	check(not top_reached, "from the boiler room no jump reaches the hall")
	for at: Vector2i in [Vector2i(17, 30), Vector2i(38, 30), Vector2i(43, 30), Vector2i(8, 30), Vector2i(34, 30)]:
		check(below.has(at), "down below she reaches cell %s" % at)
	# Up top with the pan and the cradle up: the hall is one floor, the
	# platform stays apart.
	var machines := {}
	for x in range(CRANE_SHAFT.x, CRANE_SHAFT.y + 1):
		machines[Vector2i(x, 15)] = true
	for x in range(PAN_SHAFT.x, PAN_SHAFT.y + 1):
		machines[Vector2i(x, 15)] = true
	var hall := _reach_from(map, [Vector2i(13, 14)], machines)
	for at: Vector2i in [Vector2i(3, 14), Vector2i(17, 14), Vector2i(19, 14), Vector2i(25, 14), Vector2i(37, 14), Vector2i(40, 14)]:
		check(hall.has(at), "up top she reaches cell %s" % at)
	var on_platform: Array[Vector2i] = []
	for at: Vector2i in hall:
		if at.x >= 45 and at.y <= HALL_LAST_ROW:
			on_platform.append(at)
	check(on_platform.is_empty(), "from the hall she never gets past the wall to the platform (%s)" % [on_platform])
	await _tree.process_frame


## Card, «Во всей игре» (Борис, вопрос 28): stepping off a moving platform
## keeps none of its speed.
func test_step_off_a_moving_platform_keeps_no_speed() -> void:
	var player: CharacterBody2D = (load("res://objects/player.tscn") as PackedScene).instantiate()
	_tree.root.add_child(player)
	await _tree.process_frame
	check(player.platform_on_leave == CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING, "the heroine leaves a platform without its velocity")
	player.queue_free()
	await _tree.process_frame


## The cells she can stand in, from `starts`: walk, a step of one cell, a
## jump of at most one cell up and four across, any fall. Generous on
## purpose, so «out of reach» holds for the real jump too. `extra` adds solid
## cells (machines standing in a shaft).
func _reach_from(map: Array, starts: Array, extra: Dictionary) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for start: Vector2i in starts:
		if _standable(map, start, extra):
			seen[start] = true
			queue.append(start)
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		for dx in range(-4, 5):
			for dy in [-1, 0]:
				var landing := _land(map, at + Vector2i(dx, dy), extra)
				if landing.x >= 0 and not seen.has(landing):
					seen[landing] = true
					queue.append(landing)
	return seen


## Where she ends up from the cell `at` in the air: falling to the first cell
## she can stand in; (-1, -1) inside a block or off the map.
func _land(map: Array, at: Vector2i, extra: Dictionary) -> Vector2i:
	var cell := at
	while cell.y < map.size() - 1:
		if not _empty(map, cell, extra):
			return Vector2i(-1, -1)
		if _standable(map, cell, extra):
			return cell
		cell.y += 1
	return Vector2i(-1, -1)


func _standable(map: Array, at: Vector2i, extra: Dictionary) -> bool:
	return _empty(map, at, extra) and not _empty(map, at + Vector2i.DOWN, extra)


func _empty(map: Array, at: Vector2i, extra: Dictionary) -> bool:
	if at.y < 0 or at.y >= map.size() or at.x < 0 or at.x >= (map[at.y] as String).length():
		return false
	if extra.has(at):
		return false
	return (map[at.y] as String)[at.x] != "#"


## The map of tools/level_12_layout.json, rebuilt from the scene's tiles.
func _map() -> Array:
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	var blocks: TileMapLayer = room.get_node("Blocks")
	var rect := blocks.get_used_rect()
	var rows: Array = []
	for y in range(rect.position.y, rect.end.y):
		var row := ""
		for x in range(rect.position.x, rect.end.x):
			row += "#" if blocks.get_cell_source_id(Vector2i(x, y)) >= 0 else "."
		rows.append(row)
	room.free()
	return rows


func _entry() -> Dictionary:
	for entry: Variant in Content.levels():
		if entry is Dictionary and entry.get("id") == LEVEL_ID:
			return entry
	return {}


func _load() -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	for i in 2:
		await _tree.physics_frame
	return room


func _free(room: Node) -> void:
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
