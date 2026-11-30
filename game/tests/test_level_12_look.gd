extends RefCounted
## Tests of level 10 «Partner» v3 «Пуск» (card docs/levels/05_new.md, D244),
## scene `level_12`, session 6 of task С8: how the partner shows. The shop's
## board on both floors, the wood poured into the hopper, the sparks on levers
## and plates and the boot prints, her silhouette in the replay and the echoes
## under Shift, the window of the other floor, the dawn at the exit. All of it
## is only the look: none of it may change what the room records.

const LEVEL_PATH := "res://levels/level_12.tscn"
const CELL := 64.0

var failures: Array[String] = []
var _tree: SceneTree


func _init(tree: SceneTree) -> void:
	_tree = tree


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_partner_look_data() -> void:
	var time_data := Content.time()
	check(Content.validate_objects(Content.objects(), time_data).is_empty(), "objects.json is valid with partner_look")
	for bad: Array in [["ghost_alpha", 1.5], ["echo_count", 0], ["window_zoom", 2.0], ["dawn_seconds", -1]]:
		var data: Dictionary = Content.objects().duplicate(true)
		data["partner_look"][bad[0]] = bad[1]
		check(not Content.validate_objects(data, time_data).is_empty(), "a broken number is caught: partner_look.%s %s" % bad)


## The look adds nothing to the room's frames: no part of it is recorded but
## the tick of the wood's load in the plant.
func test_look_is_not_recorded() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var frame := room_time.world.timeline.current()
	for name in ["BoardHall", "BoardBoiler", "PartnerMarks", "PartnerTrace", "FloorWindow", "Dawn"]:
		var node := room.get_node_or_null(name)
		check(node != null, "%s is in the room" % name)
		check(node != null and not node.is_in_group("temporal"), "%s is not recorded" % name)
	check(frame.size() == room_time.temporal_objects().size(), "a frame holds the recorded parts only")
	await _free(room)


## The board reads the plant: after the prologue the pump, the light and the
## door are out and C shows its one division; at the start of the world, under
## Shift, all works.
func test_board_shows_the_plant() -> void:
	var room := await _load()
	var plant: Plant = room.get_node("Plant")
	for name in ["BoardHall", "BoardBoiler"]:
		var board: ShopBoard = room.get_node(name)
		check(board.shown() == [false, plant.divisions(), false, false, false], "%s after the prologue: all dark, C %d (%s)" % [name, plant.divisions(), board.shown()])
		check(board.size.x > board.size.y and board.size.y > 0.0, "%s has its size from the layout" % name)
	Input.action_press("rewind")
	await _ticks(900)
	Input.action_release("rewind")
	var hall: ShopBoard = room.get_node("BoardHall")
	check(plant.has_power() and hall.shown()[0] == true and hall.shown()[2] == true, "at the start of the world the pump runs and the light is on (%s)" % [hall.shown()])
	await _free(room)


## The wood of W2 pours into the hopper in the prologue: only the tick of the
## load is recorded, the logs fall by the world clock after it.
func test_wood_pours_into_the_hopper() -> void:
	var room := await _load()
	var plant: Plant = room.get_node("Plant")
	var room_time: RoomTime = room.get_node("RoomTime")
	var per_second := Content.world_ticks_per_second(Content.time())
	check(plant.wood_at > int(5.0 * per_second) and plant.wood_at < room_time.prelude_ticks(), "the wood is loaded in the prologue's crane run (tick %d)" % plant.wood_at)
	check(plant.pour_from.distance_to((room.get_node("Crane") as HoistCrane).down_point) < 80.0, "it pours from the tub at DOWN")
	var loaded := plant.wood_at
	Input.action_press("rewind")
	await _ticks(900)
	Input.action_release("rewind")
	check(plant.wood_at == -1, "rewound before the load: no wood has poured (%d)" % plant.wood_at)
	await _ticks(10)
	check(room_time.world.timeline.peek(room_time.world.timeline.head(), "plant", "wood_at") == loaded, "the recorded future still holds the load")
	await _free(room)


## A lever she moved flashes a spark when the replay or Shift moves it; a
## plate she held shows her boot print in the past, not at the head.
func test_sparks_and_boot_print() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var marks: PartnerMarks = room.get_node("PartnerMarks")
	var lever_s: Lever = room.get_node("LeverS")
	await _stand_on(room, "PlateD2", 60)
	check(marks.printed().is_empty(), "at the head her step shows no print")
	_put_player_away(room)
	room_time.apply_change("S", {"on": not lever_s.on})
	await _ticks(60)
	check(marks.spark_places().is_empty(), "at the head her own pull of S sparks nothing")
	Input.action_press("rewind")
	var saw_spark := false
	var saw_print := false
	for i in 200:
		await _tree.physics_frame
		saw_spark = saw_spark or not marks.spark_places().is_empty()
		saw_print = saw_print or "D2" in marks.printed()
	Input.action_release("rewind")
	check(saw_spark, "under Shift S flips back by itself and sparks")
	check(saw_print, "under Shift D2 shows her boot print while it is down in the past")
	check(not "D1" in marks.printed(), "D1, never pressed, shows no print")
	await _free(room)


## Her silhouette walks her recorded path while the room shows the past; an
## interference cuts its track, so it forgets the erased future.
func test_silhouette_and_echoes() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var trace: PartnerTrace = room.get_node("PartnerTrace")
	var player: CharacterBody2D = room.get_node("Player")
	check(is_zero_approx(trace.ghost_alpha()), "at the head no silhouette")
	_put_player_away(room)
	var start := player.position
	for i in 90:
		player.position = start + Vector2(3.0 * float(i), 0.0)
		player.velocity = Vector2.ZERO
		await _tree.physics_frame
	var end_tick := trace.track_end()
	check(trace.track_size() >= 80 and end_tick >= room_time.world_tick() - 1, "the track follows the head (%d ticks, to %d)" % [trace.track_size(), end_tick])
	Input.action_press("rewind")
	await _ticks(60)
	check(trace.echo_count() > 0, "under Shift echoes trail her")
	check(trace.ghost_alpha() > 0.0 and trace.feet.distance_to(Vector2(player.position.x, trace.feet.y)) > 60.0, "under Shift her silhouette stands where she was (%s, she at %s)" % [trace.feet, player.position])
	# Touch the past while Shift is held: the branch cuts the track.
	room_time.player_action("S", {"on": not (room.get_node("LeverS") as Lever).on})
	Input.action_release("rewind")
	await _ticks(2)
	check(trace.track_end() <= room_time.world_tick() and trace.track_end() < end_tick, "the interference cut her future from the track (%d < %d)" % [trace.track_end(), end_tick])
	check(is_zero_approx(trace.ghost_alpha()), "at the head again no silhouette")
	await _ticks(60)
	check(trace.echo_count() == 0, "in forward time the echoes fade away")
	await _free(room)


## The window of the other floor opens while the crane moves on a floor she is
## not on, and looks at its hook.
func test_floor_window() -> void:
	var room := await _load()
	var room_time: RoomTime = room.get_node("RoomTime")
	var crane: HoistCrane = room.get_node("Crane")
	var window: FloorWindow = room.get_node("FloorWindow")
	var player: CharacterBody2D = room.get_node("Player")
	check(window.floors.size() == 2 and window.floor_of(Vector2(10 * CELL, 14.9 * CELL)) == 0 and window.floor_of(Vector2(10 * CELL, 30.9 * CELL)) == 1, "two floors: the hall over the boiler room")
	await _ticks(5)
	check(not window.is_open(), "nothing moves: no window")
	# She stands on the hall's floor by the cab; the hook goes up from DOWN.
	var t_at := crane.lever_point
	player.position = Vector2(t_at.x + 2.0 * CELL, t_at.y)
	player.velocity = Vector2.ZERO
	room_time.apply_change("crane", crane.get_interaction_change([])[0]["state"])
	await _ticks(20)
	check(window.is_open() and window.floor_of(window.looks_at()) == 1, "the hook moves in the boiler room: its window opens (%s)" % window.looks_at())
	await _free(room)


## At the exit the shop's dark warms to morning and the level waits for it.
func test_dawn_at_the_exit() -> void:
	var room := await _load()
	var dawn: Dawn = room.get_node("Dawn")
	var dark: CanvasModulate = room.get_node("WorldLight/Darkness")
	var night := dark.color
	check(dawn.progress() < 0.0, "no dawn before the exit")
	room.call("_on_exit_reached")
	check(int(room.get("_exit_ticks_left")) >= int(dawn.seconds() * 60.0) - 1, "the level waits for the dawn")
	await _ticks(int(dawn.seconds() * 60.0 * 0.6))
	check(dawn.progress() > 0.3 and dark.color.get_luminance() > night.get_luminance(), "the dark warms to morning (%s)" % dark.color)
	await _free(room)


func _stand_on(room: Node, plate_name: String, count: int) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	var plate: WeightPlate = room.get_node(plate_name)
	for i in count:
		player.position = plate.position
		player.velocity = Vector2.ZERO
		await _tree.physics_frame


func _put_player_away(room: Node) -> void:
	var player: CharacterBody2D = room.get_node("Player")
	player.position = (room.get_node("SpawnPoint") as Marker2D).position + Vector2(-6.0 * CELL, 0.0)
	player.velocity = Vector2.ZERO


func _ticks(count: int) -> void:
	for i in count:
		await _tree.physics_frame


func _load() -> Node:
	Input.action_release("rewind")
	_reset_time()
	var room: Node = (load(LEVEL_PATH) as PackedScene).instantiate()
	_tree.root.add_child(room)
	for i in 2:
		await _tree.physics_frame
	return room


func _free(room: Node) -> void:
	Input.action_release("rewind")
	room.queue_free()
	await _tree.process_frame
	_reset_time()


func _reset_time() -> void:
	var manager := _tree.root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
